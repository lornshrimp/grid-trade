import 'dart:io';

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/background_jobs.dart';

void main() {
  test('行情/计算后台 isolate：使用加密 SQLite 文件与密钥重开连接并回报进度', () async {
    final dir = await Directory.systemTemp.createTemp('grid_trade_bg_');
    final path = '${dir.path}${Platform.pathSeparator}grid_trade.sqlite';
    final key = await loadOrCreateDatabaseKey(path);
    final db = openAppDatabase(DbOpenConfig(path: path, key: key));
    addTearDown(() async {
      await db.close();
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    final labels = <String>[];
    final message = await runBackgroundJob(
      dbPath: path,
      dbKey: key,
      kind: 'calc',
      full: false,
      onProgress: (label, progress, [stage]) async {
        labels.add(label);
      },
    );
    expect(message, contains('计算完成'));
    expect(labels, isNotEmpty);
    expect(isPlaintextSqliteFile(path), isFalse);

    // 后台 isolate 关闭连接后，主连接仍可正常查询
    final rows = await db.select(db.dimCalendar).get();
    expect(rows, isEmpty);
  });
}