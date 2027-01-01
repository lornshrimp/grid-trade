import 'dart:convert';
import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('加密备份：导出 .gtbackup → 口令校验 → 还原并保留数据；错误口令/篡改被拒绝', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.customStatement(
      'INSERT INTO app_meta (key, value) VALUES (?, ?)',
      ['secret_marker', 'plain-before-restore'],
    );
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          investType: const Value('指数基金'),
          investWay: const Value('场内'),
        ));

    final tmp = await Directory.systemTemp.createTemp('grid_trade_gtbackup_');
    addTearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });
    final backupDir = '${tmp.path}${Platform.pathSeparator}backups';
    final svc = BackupService(db);
    final info = await svc.createBackup(password: 'pass1234', backupDir: backupDir, note: '单测');
    expect(info.name, endsWith('.gtbackup'));
    expect(info.sizeBytes, greaterThan(0));

    // 加密文件不应包含明文标记，也不应包含 ZIP 头（PK）
    final raw = await File(info.path).readAsBytes();
    final text = latin1.decode(raw, allowInvalid: true);
    expect(text.contains('plain-before-restore'), isFalse);
    expect(text.startsWith('PK'), isFalse);
    expect(text.contains('GTBKP001'), isTrue);

    // 错误口令
    await expectLater(
      BackupService.restoreToFile(
        backupPath: info.path,
        password: 'wrong-password',
        outSqlitePath: '${tmp.path}${Platform.pathSeparator}bad.sqlite',
      ),
      throwsA(isA<BackupException>().having((e) => e.message, 'message', contains('口令错误'))),
    );

    // 正确口令还原
    final outPath = '${tmp.path}${Platform.pathSeparator}restored.sqlite';
    final manifest = await BackupService.restoreToFile(
      backupPath: info.path,
      password: 'pass1234',
      outSqlitePath: outPath,
    );
    expect(manifest.formatVersion, 1);
    expect(manifest.note, '单测');

    final restored = openAppDatabase(DbOpenConfig(path: outPath));
    addTearDown(restored.close);
    final row = await restored.customSelect('SELECT value FROM app_meta WHERE key = ?', variables: [Variable.withString('secret_marker')]).getSingle();
    expect(row.read<String>('value'), 'plain-before-restore');
    final inst = await restored.select(restored.dimInstruments).get();
    expect(inst.map((e) => e.code), contains('510300'));

    // 截断/篡改文件
    final tampered = File('${tmp.path}${Platform.pathSeparator}tampered.gtbackup');
    final bytes = List<int>.from(await File(info.path).readAsBytes());
    bytes[bytes.length - 1] ^= 0xFF;
    await tampered.writeAsBytes(bytes);
    await expectLater(
      BackupService.restoreToFile(
        backupPath: tampered.path,
        password: 'pass1234',
        outSqlitePath: '${tmp.path}${Platform.pathSeparator}tampered.sqlite',
      ),
      throwsA(isA<BackupException>()),
    );

    // 非备份文件
    final fake = File('${tmp.path}${Platform.pathSeparator}fake.gtbackup');
    await fake.writeAsString('hello');
    await expectLater(
      BackupService.restoreToFile(
        backupPath: fake.path,
        password: 'pass1234',
        outSqlitePath: '${tmp.path}${Platform.pathSeparator}fake.sqlite',
      ),
      throwsA(isA<BackupException>()),
    );

    // 口令过短
    await expectLater(
      svc.createBackup(password: '123', backupDir: backupDir),
      throwsA(isA<BackupException>()),
    );
  });

  test('SQLCipher 加密库备份与跨密钥恢复：备份内为可移植明文快照，恢复时按目标机密钥重新加密', () async {
    final dir = await Directory.systemTemp.createTemp('grid_trade_enc_backup_');
    final dbPath = '${dir.path}${Platform.pathSeparator}grid_trade.sqlite';
    final backupDir = '${dir.path}${Platform.pathSeparator}backups';
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    final keyA = await loadOrCreateDatabaseKey(dbPath);
    final db = openAppDatabase(DbOpenConfig(path: dbPath, key: keyA));
    await db.customStatement('INSERT INTO app_meta (key, value) VALUES (?, ?)', ['marker', 'from-encrypted-db']);
    await db.close();
    expect(isPlaintextSqliteFile(dbPath), isFalse);

    final db2 = openAppDatabase(DbOpenConfig(path: dbPath, key: keyA));
    final info = await BackupService(db2).createBackup(password: 'pass1234', backupDir: backupDir);
    await db2.close();
    expect(info.name, endsWith('.gtbackup'));

    // 模拟新机器：不同本地密钥 keyB 恢复
    final keyB = generateDatabaseKeyHex();
    final outPath = '${dir.path}${Platform.pathSeparator}restored_on_new_machine.sqlite';
    await BackupService.restoreToFile(
      backupPath: info.path,
      password: 'pass1234',
      outSqlitePath: outPath,
      targetKey: keyB,
    );
    expect(isPlaintextSqliteFile(outPath), isFalse, reason: '恢复出的库必须按本地密钥加密');
    final restored = openAppDatabase(DbOpenConfig(path: outPath, key: keyB));
    try {
      final row = await restored.customSelect("SELECT value FROM app_meta WHERE key = 'marker'").getSingle();
      expect(row.read<String>('value'), 'from-encrypted-db');
    } finally {
      await restored.close();
    }

    // 用旧密钥 A 打不开新恢复的库
    final wrong = openAppDatabase(DbOpenConfig(path: outPath, key: keyA));
    try {
      await expectLater(wrong.customSelect('SELECT COUNT(*) FROM sqlite_master').get(), throwsA(anything));
    } finally {
      try {
        await wrong.close();
      } catch (_) {}
    }
  });
}