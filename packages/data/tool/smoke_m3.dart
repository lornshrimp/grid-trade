// M3 实数据冒烟工具（不参与生产，仅开发验证）：
//   dart run tool/smoke_m3.dart
// 用真实迁移数据（家庭财务 Excel + tools/migration_data）+ PBIX 对拍导出的前复权行情（_analysis/parity/px_prices.csv）
// 在本地 sqlite 文件中跑通 CalcPipeline 全量/增量与 SuggestionService，并打印耗时与行数。
import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart';

const String _parityDir = r'X:\_analysis\parity';
const String _dbPath = r'X:\_analysis\smoke_m3.sqlite';

/// 源目录：环境变量优先，否则按 OneDrive 环境变量探测（不写死本机用户名）。
String _financeDir() {
  final env = Platform.environment['GRID_TRADE_FINANCE_DIR'];
  if (env != null && env.isNotEmpty) return env;
  final oneDrive = Platform.environment['OneDrive'] ?? '';
  if (oneDrive.isNotEmpty) return '$oneDrive${Platform.pathSeparator}Documents${Platform.pathSeparator}家庭财务';
  final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
  return home.isEmpty ? '' : '$home${Platform.pathSeparator}OneDrive${Platform.pathSeparator}Documents${Platform.pathSeparator}家庭财务';
}

String _migrationDir() {
  final env = Platform.environment['GRID_TRADE_MIGRATION_DIR'];
  if (env != null && env.isNotEmpty) return env;
  var dir = Directory.current;
  for (var i = 0; i < 8; i++) {
    final cand = Directory(dir.uri.resolve('tools/migration_data/').toFilePath());
    if (cand.existsSync()) return cand.path.replaceFirst(RegExp(r'[\\/]$'), '');
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  return '';
}

void main(List<String> args) async {
  final sw = Stopwatch()..start();
  final f = File(_dbPath);
  if (f.existsSync()) f.deleteSync();
  final db = openAppDatabase(const DbOpenConfig(path: _dbPath));
  try {
    final mig = await MigrationService(db).run(excelDir: _financeDir(), migrationDataDir: _migrationDir());
    // ignore: avoid_print
    print('migration: $mig (${sw.elapsedMilliseconds}ms)');

    // 真实数据里 Excel「股指估值数据」的 低估比例 列当前全空（由用户在东财 App 手工抄录，尚未录入）。
    // 冒烟时用 1 − PE/PB百分位 合成一个假低估比例，让阈值/决策的非空路径也能被验证。
    final filled = await db.customUpdate(
      'UPDATE fact_valuations SET undervalue_ratio = 1.0 - pe_pb_pct '
      'WHERE undervalue_ratio IS NULL AND pe_pb_pct IS NOT NULL',
    );
    // ignore: avoid_print
    print('smoke: filled synthetic undervalue_ratio for $filled rows');

    // 行情 CSV → fact_quote_adj（列：投资索引,编码,日期,收盘价,最新价,开盘价,最高价,最低价,涨跌幅,昨收）
    var count = 0;
    final buf = <FactQuoteAdjCompanion>[];
    final lines = File('$_parityDir/px_prices.csv').readAsLinesSync();
    for (var i = 1; i < lines.length; i++) {
      final c = lines[i].split(',');
      if (c.length < 8) continue;
      final code = c[1].trim();
      final date = c[2].trim();
      final close = double.tryParse(c[3]);
      if (close == null) continue;
      final open = double.tryParse(c[5]) ?? close;
      final high = double.tryParse(c[6]) ?? close;
      final low = double.tryParse(c[7]) ?? close;
      buf.add(FactQuoteAdjCompanion.insert(
        code: code,
        date: date,
        qfqOpen: open,
        qfqHigh: high,
        qfqLow: low,
        qfqClose: close,
        hfqClose: close,
        rawClose: close,
        adjFactor: 1.0,
      ));
      if (buf.length >= 4000) {
        await db.batch((b) => b.insertAll(db.factQuoteAdj, buf, mode: InsertMode.insertOrReplace));
        count += buf.length;
        buf.clear();
      }
    }
    if (buf.isNotEmpty) {
      await db.batch((b) => b.insertAll(db.factQuoteAdj, buf, mode: InsertMode.insertOrReplace));
      count += buf.length;
    }
    // 日历：行情日期并集（简化冒烟；生产由 syncCalendar 写 dim_calendar）
    final dates = await db.customSelect('SELECT DISTINCT date FROM fact_quote_adj ORDER BY date').get();
    final cal = <DimCalendarCompanion>[];
    for (final r in dates) {
      cal.add(DimCalendarCompanion.insert(date: r.read<String>('date'), isTradingDay: const Value(true)));
    }
    for (var i = 0; i < cal.length; i += 2000) {
      final chunk = cal.sublist(i, i + 2000 > cal.length ? cal.length : i + 2000);
      await db.batch((b) => b.insertAll(db.dimCalendar, chunk, mode: InsertMode.insertOrReplace));
    }
    // ignore: avoid_print
    print('quotes: $count rows, calendar days: ${cal.length} (${sw.elapsedMilliseconds}ms)');

    final pipe = CalcPipeline(db);
    final r1 = await pipe.run(full: true);
    // ignore: avoid_print
    print('full run: $r1');

    final r2 = await pipe.run();
    // ignore: avoid_print
    print('incremental run: $r2');

    final svc = SuggestionService(db);
    final before = await svc.latestDecisionDate();
    final rep = await svc.generate(note: 'smoke');
    // ignore: avoid_print
    print('latest decision date: $before; suggestion: $rep');
    final latest = await (db.select(db.factDecisionDaily)
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(3))
        .get();
    for (final d in latest) {
      // ignore: avoid_print
      print('  ${d.code} ${d.date} invest=${d.investAmount} avail=${d.availableInvestAmount} '
          'pos=${d.availablePosition} up=${d.upStep} down=${d.downStep} buy=${d.buyOrderQty} sell=${d.sellOrderQty} '
          'flag=${d.adjustFlag}');
    }
    final items = await svc.itemsOf(rep.versionId);
    for (final it in items.take(8)) {
      // ignore: avoid_print
      print('  item ${it.code} ${it.name} ${it.changeFlag} up=${it.upStep} down=${it.downStep} '
          'buy=${it.buyOrderQty} sell=${it.sellOrderQty} old=${it.oldValuesJson}');
    }
    // ignore: avoid_print
    print('total ${sw.elapsedMilliseconds}ms');
  } finally {
    await db.close();
  }
}