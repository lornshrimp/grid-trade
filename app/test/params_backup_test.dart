import 'dart:io';

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';

void main() {
  test('保存参数：内存库自动失效并重算（L4–L6），无变化时不重算', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);

    await c.saveParams(const CalcParams());
    expect(c.messageIsError, isFalse);
    expect(c.message, contains('参数未变化'));

    final changed = const CalcParams().copyWith(patch: {'ma7Days': 10});
    await c.saveParams(changed);
    expect(c.messageIsError, isFalse, reason: c.message ?? '');
    expect(c.message, contains('指标 / 阈值 / 决策三层已自动重算'));
    expect(c.message, contains('自动重算'));

    final saved = await c.paramSets.loadDefault();
    expect(saved.ma7Days, 10);
    final queue = await db.select(db.recalcQueue).get();
    expect(queue.length, 3);
    expect(queue.every((e) => e.state == 'done'), isTrue);

    // 再次保存相同参数 → 不重算
    await c.saveParams(changed);
    expect(c.message, contains('参数未变化'));
    expect(await db.select(db.recalcQueue).get(), hasLength(3));

    // 恢复默认：参数回到默认并再次触发重算
    await c.resetParams();
    expect(c.messageIsError, isFalse, reason: c.message ?? '');
    expect(c.message, contains('已恢复为出厂默认参数'));
    expect((await c.paramSets.loadDefault()).ma7Days, 7);
    expect(await db.select(db.recalcQueue).get(), hasLength(6));
  });

  test('加密备份与原地恢复：后台 isolate 生成 .gtbackup，错误口令不破坏当前库，正确口令覆盖并按本机密钥重载', () async {
    final dir = await Directory.systemTemp.createTemp('grid_trade_restore_test_');
    final path = '${dir.path}${Platform.pathSeparator}grid_trade.sqlite';
    final key = await loadOrCreateDatabaseKey(path);
    final db = openAppDatabase(DbOpenConfig(path: path, key: key));
    final c = AppController(db, dbPath: path, dbKey: key);
    addTearDown(() async {
      try {
        await c.db.close();
      } catch (_) {}
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    Future<String> marker() async {
      final row = await c.db.customSelect("SELECT value FROM app_meta WHERE key = 'restore_marker'").getSingle();
      return row.read<String>('value');
    }

    await c.db.customStatement('INSERT INTO app_meta (key, value) VALUES (?, ?)', ['restore_marker', 'v1']);

    await c.createBackup('secret123');
    expect(c.messageIsError, isFalse, reason: c.message ?? '');
    expect(c.message, contains('已创建加密备份'));
    final backups = await c.listBackups();
    expect(backups, hasLength(1));
    final backup = backups.first;
    expect(backup.name, endsWith('.gtbackup'));

    // 当前库改为 v2，之后恢复应回到 v1
    await c.db.customStatement('UPDATE app_meta SET value = ? WHERE key = ?', ['v2', 'restore_marker']);
    expect(await marker(), 'v2');

    // 错误口令：恢复失败但不破坏当前库
    await c.restoreBackup(backup.path, 'wrong-pass');
    expect(c.messageIsError, isTrue);
    expect(c.message, contains('口令错误'));
    expect(await marker(), 'v2');

    // 正确口令：替换数据库、重新绑定服务
    await c.restoreBackup(backup.path, 'secret123');
    expect(c.messageIsError, isFalse, reason: c.message ?? '');
    expect(c.message, contains('恢复数据库'));
    expect(await marker(), 'v1');
    expect(isPlaintextSqliteFile(path), isFalse, reason: '恢复后的数据库必须仍为本机密钥加密');
    // 备份文件仍在；旧库临时文件已清理
    expect(File(backup.path).existsSync(), isTrue);
    expect(File('$path.restore_old').existsSync(), isFalse);

    // 恢复后通过重新绑定的服务查询仍正常
    expect(await c.listBackups(), hasLength(1));
  });
}