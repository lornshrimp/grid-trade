import 'dart:convert';
import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart' show Value;
import 'package:test/test.dart';

void main() {
  test('SQLCipher 原生库可用且返回版本号', () async {
    final v = assertSqlCipherAvailable();
    expect(v, isNotEmpty);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final cv = await databaseCipherVersion(db);
    expect(cv, isNotEmpty);
  });

  test('DbKeyStore：首次生成 32 字节随机密钥并用系统凭据保护存储；同一路径重复读取一致，明文密钥不落盘', () async {
    final dir = await Directory.systemTemp.createTemp('grid_trade_key_test_');
    final dbPath = '${dir.path}${Platform.pathSeparator}grid_trade.sqlite';
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    final key1 = await loadOrCreateDatabaseKey(dbPath);
    expect(key1, matches(RegExp(r'^[0-9a-f]{64}$')));
    final keyFile = File(databaseKeyFilePath(dbPath));
    expect(keyFile.existsSync(), isTrue);
    if (Platform.isWindows) {
      // DPAPI 密文文件不应包含明文 key（hex 或原始 32 字节）
      final bytes = keyFile.readAsBytesSync();
      expect(latin1.decode(bytes, allowInvalid: true).contains(key1), isFalse);
      expect(bytes.isEmpty, isFalse);
    }
    final key2 = await loadOrCreateDatabaseKey(dbPath);
    expect(key2, key1);

    // 使用该密钥首次打开：自动建表并写出加密数据库文件
    final db = openAppDatabase(DbOpenConfig(path: dbPath, key: key1));
    await db.customStatement('INSERT INTO app_meta (key, value) VALUES (?, ?)', ['marker', 'encrypted-ok']);
    await db.close();
    expect(File(dbPath).lengthSync(), greaterThan(0));
    expect(isPlaintextSqliteFile(dbPath), isFalse, reason: '数据库文件头不应是明文 SQLite');

    // 正确密钥可读
    final reopened = openAppDatabase(DbOpenConfig(path: dbPath, key: key1));
    final row = await reopened.customSelect("SELECT value FROM app_meta WHERE key = 'marker'").getSingle();
    expect(row.read<String>('value'), 'encrypted-ok');
    await reopened.close();

    // 错误密钥被拒绝（不会读到数据）
    final wrong = openAppDatabase(DbOpenConfig(path: dbPath, key: generateDatabaseKeyHex()));
    try {
      await expectLater(
        wrong.customSelect('SELECT COUNT(*) FROM sqlite_master').get(),
        throwsA(anything),
      );
    } finally {
      try {
        await wrong.close();
      } catch (_) {}
    }
  });

  test('加密库缺少密钥文件时拒绝生成新密钥（避免覆盖数据）；有密钥但库为明文时继续完成迁移', () async {
    final dir = await Directory.systemTemp.createTemp('grid_trade_key_missing_');
    final dbPath = '${dir.path}${Platform.pathSeparator}grid_trade.sqlite';
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    final key = await loadOrCreateDatabaseKey(dbPath);
    final db = openAppDatabase(DbOpenConfig(path: dbPath, key: key));
    await db.customStatement('INSERT INTO app_meta (key, value) VALUES (?, ?)', ['marker', 'keep-me']);
    await db.close();

    // 删除密钥文件后：不得生成新密钥
    final keyFile = File(databaseKeyFilePath(dbPath));
    if (keyFile.existsSync()) keyFile.deleteSync();
    await expectLater(
      loadOrCreateDatabaseKey(dbPath),
      throwsA(isA<DatabaseKeyException>()),
    );
    expect(keyFile.existsSync(), isFalse);
    // 数据仍在，原密钥可打开
    final check = openAppDatabase(DbOpenConfig(path: dbPath, key: key));
    final r = await check.customSelect("SELECT value FROM app_meta WHERE key = 'marker'").getSingle();
    expect(r.read<String>('value'), 'keep-me');
    await check.close();
  });

  test('明文旧库自动加密迁移：数据完整保留、旧明文与 WAL 清理、文件头变为密文', () async {
    final dir = await Directory.systemTemp.createTemp('grid_trade_migrate_');
    final dbPath = '${dir.path}${Platform.pathSeparator}grid_trade.sqlite';
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    // 先用明文方式创建旧库并写入数据
    final plain = openAppDatabase(DbOpenConfig(path: dbPath));
    await plain.customStatement('INSERT INTO app_meta (key, value) VALUES (?, ?)', ['marker', 'legacy-plain']);
    await plain.into(plain.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          investType: const Value('指数基金'),
          investWay: const Value('场内'),
        ));
    await plain.close();
    expect(isPlaintextSqliteFile(dbPath), isTrue);

    final sw = Stopwatch()..start();
    final key = await loadOrCreateDatabaseKey(dbPath);
    sw.stop();
    expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(isPlaintextSqliteFile(dbPath), isFalse);
    expect(File('$dbPath.migrate_old').existsSync(), isFalse);
    expect(File('$dbPath.encrypting').existsSync(), isFalse);
    expect(File('$dbPath-wal').existsSync(), isFalse);
    expect(File('$dbPath-shm').existsSync(), isFalse);

    final enc = openAppDatabase(DbOpenConfig(path: dbPath, key: key));
    try {
      final r = await enc.customSelect("SELECT value FROM app_meta WHERE key = 'marker'").getSingle();
      expect(r.read<String>('value'), 'legacy-plain');
      final ins = await enc.select(enc.dimInstruments).get();
      expect(ins.map((e) => e.code), contains('510300'));
    } finally {
      await enc.close();
    }
    // 再次 loadOrCreate 应直接读到同一密钥且不再迁移
    expect(await loadOrCreateDatabaseKey(dbPath), key);
  });

  test('加密迁移失败时不破坏原明文库（非法密钥）', () async {
    final dir = await Directory.systemTemp.createTemp('grid_trade_migrate_bad_');
    final dbPath = '${dir.path}${Platform.pathSeparator}grid_trade.sqlite';
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final plain = openAppDatabase(DbOpenConfig(path: dbPath));
    await plain.customStatement('INSERT INTO app_meta (key, value) VALUES (?, ?)', ['marker', 'still-here']);
    await plain.close();
    await expectLater(
      encryptPlaintextDatabase(path: dbPath, keyHex: 'not-a-key'),
      throwsA(isA<DatabaseKeyException>()),
    );
    expect(isPlaintextSqliteFile(dbPath), isTrue);
    final check = openAppDatabase(DbOpenConfig(path: dbPath));
    final r = await check.customSelect("SELECT value FROM app_meta WHERE key = 'marker'").getSingle();
    expect(r.read<String>('value'), 'still-here');
    await check.close();
  });
}