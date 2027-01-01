import 'dart:io';

import 'package:core_models/core_models.dart';
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// 本地源文件测试（只读）：文件不存在时自动跳过（例如在 CI 上）。
/// 目录查找顺序：环境变量 `GRID_TRADE_FINANCE_DIR` → `%OneDrive%\Documents\家庭财务` → `%USERPROFILE%\OneDrive\Documents\家庭财务`。
String _financeDir() {
  final env = Platform.environment['GRID_TRADE_FINANCE_DIR'];
  if (env != null && env.isNotEmpty) return env;
  final sep = Platform.pathSeparator;
  final oneDrive = Platform.environment['OneDrive'] ?? '';
  if (oneDrive.isNotEmpty) {
    final p = '$oneDrive$sep' 'Documents' '$sep' '家庭财务';
    if (Directory(p).existsSync()) return p;
  }
  final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
  if (home.isNotEmpty) {
    final p = '$home$sep' 'OneDrive' '$sep' 'Documents' '$sep' '家庭财务';
    if (Directory(p).existsSync()) return p;
  }
  return '';
}

final String _assetsXlsx = _financeDir().isEmpty ? '' : '${_financeDir()}/家庭资产数据.xlsx';
final String _investXlsx = _financeDir().isEmpty ? '' : '${_financeDir()}/家庭投资数据.xlsx';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('日期序列号转换', () {
    expect(excelSerialToDate(43840), '2020-01-10');
    expect(excelSerialToDate(43831), '2020-01-01');
    expect(normalizeDateText('2026/1/5'), '2026-01-05');
    expect(normalizeDateText('44672'), '2022-04-21');
    expect(normalizeDateText('abc'), isNull);
  });

  test('分类规则：委托方向 → 交易分类', () {
    expect(ExcelImporters.classifyDirection('证券买入', 100, -3910.08), TradeClass.buy);
    expect(ExcelImporters.classifyDirection('证券卖出', -100, 2129.82), TradeClass.sell);
    expect(ExcelImporters.classifyDirection('股息入帐', 0, 20), TradeClass.cashDividend);
    expect(ExcelImporters.classifyDirection('股息红利税补缴', 0, -1.4), TradeClass.dividendTax);
    expect(ExcelImporters.classifyDirection('股息红利税', 0, -3.7), TradeClass.dividendTax);
    expect(ExcelImporters.classifyDirection('红股入帐', 40, 0), TradeClass.shareBonus);
    expect(ExcelImporters.classifyDirection('托管转出', -17332, 0), TradeClass.other);
    expect(ExcelImporters.classifyDirection('交收资金修正', 0, 0), TradeClass.other);
    // 无方向文本时按特征兜底
    expect(ExcelImporters.classifyDirection('', 0, 5), TradeClass.cashDividend);
    expect(ExcelImporters.classifyDirection('', 0, -5), TradeClass.dividendTax);
    expect(ExcelImporters.classifyDirection('', 10, 0), TradeClass.shareBonus);
  });

  test('解析 家庭资产数据.xlsx：交易流水与网格历史（不变量校验，不写死具体行数）', () {
    if (!File(_assetsXlsx).existsSync()) {
      markTestSkipped('源文件不在本机');
      return;
    }
    final bytes = File(_assetsXlsx).readAsBytesSync();
    final sw = Stopwatch()..start();
    final trades = ExcelImporters.parseTrades(bytes);
    final grid = ExcelImporters.parseGridHistory(bytes);
    // ignore: avoid_print
    print('解析耗时 ${sw.elapsedMilliseconds}ms');
    expect(trades.errors, isEmpty, reason: trades.errors.take(5).join('\n'));
    expect(trades.rows, isNotEmpty);
    expect(grid.errors, isEmpty, reason: grid.errors.take(5).join('\n'));
    expect(grid.rows, isNotEmpty);

    final byClass = <TradeClass, int>{};
    for (final t in trades.rows) {
      byClass[t.tradeClass] = (byClass[t.tradeClass] ?? 0) + 1;
    }
    // 数量=0 且金额≠0 的现金类行存在（股息 / 红利税 / 费用等）
    final zeroQty = trades.rows.where((t) => t.qty == 0 && t.amount != 0).toList();
    expect(zeroQty, isNotEmpty);
    expect(zeroQty.every((t) => t.qty == 0 && t.amount != 0), isTrue);
    // 其中有一部分归为除息 / 红利税
    expect((byClass[TradeClass.cashDividend] ?? 0) + (byClass[TradeClass.dividendTax] ?? 0), greaterThan(0));
    // 金额=0 且数量≠0 的公司行为行存在（红股入帐 / 份额拆分 / 托管转出等）
    final zeroAmtQty = trades.rows.where((t) => t.amount == 0 && t.qty != 0).toList();
    expect(zeroAmtQty, isNotEmpty);
    // 去重键在整表内唯一
    expect(trades.rows.map((t) => t.dedupKey).toSet().length, trades.rows.length);
    // 日期范围合法
    final dates = trades.rows.map((t) => t.date).toList()..sort();
    expect(dates.first, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    expect(dates.last, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    expect(dates.first.compareTo(dates.last) <= 0, isTrue);

    final gd = grid.rows.map((r) => r.effectiveDate).toList()..sort();
    expect(gd, isNotEmpty);
    expect(gd.first.compareTo(gd.last) <= 0, isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('解析 家庭投资数据.xlsx：估值行可解析且每行低估比例由公式合成', () {
    if (!File(_investXlsx).existsSync()) {
      markTestSkipped('源文件不在本机');
      return;
    }
    final bytes = File(_investXlsx).readAsBytesSync();
    final val = ExcelImporters.parseValuations(bytes);
    expect(val.errors, isEmpty, reason: val.errors.take(5).join('\n'));
    expect(val.rows, isNotEmpty);
    final names = val.rows.map((r) => r.indexName).toSet();
    expect(names, isNotEmpty);
    final dates = val.rows.map((r) => r.date).toList()..sort();
    expect(dates.first, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    expect(dates.last, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    final withUndervalue = val.rows.where((r) => r.undervalueRatio != null).length;
    final withProsperity = val.rows.where((r) => r.prosperity != null).length;
    final withPe = val.rows.where((r) => r.pePbPct != null).length;
    final withRoe = val.rows.where((r) => r.roe != null).length;
    // ignore: avoid_print
    print('估值行=${val.rows.length} 指数=${names.length} 景气度非空=$withProsperity PE非空=$withPe ROE非空=$withRoe 低估比例非空=$withUndervalue');
    // 原始 Excel 中估值字段是稀疏录入（按需抄录），但至少有部分非空
    expect(withProsperity, greaterThan(0));
    expect(withPe, greaterThan(0));
    expect(withRoe, greaterThan(0));
    // 「低估比例」列是 Excel 公式（无缓存值读出为空），导入时按原表公式由 PE/ROE/景气度合成，每行非空
    expect(withUndervalue, val.rows.length);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('导入入库（幂等）：交易 → 估值 → 网格历史（含版本 diff）', () async {
    if (!File(_assetsXlsx).existsSync() || !File(_investXlsx).existsSync()) {
      markTestSkipped('源文件不在本机');
      return;
    }
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);

    final trades = ExcelImporters.parseTrades(File(_assetsXlsx).readAsBytesSync());
    final tradeRows = trades.rows.length;
    final s1 = await svc.importTrades(trades.rows, sourceFile: '家庭资产数据.xlsx');
    expect(s1.inserted, tradeRows);
    // 重复导入：全部跳过
    final s2 = await svc.importTrades(trades.rows, sourceFile: '家庭资产数据.xlsx');
    expect(s2.inserted, 0);
    expect(s2.skipped, tradeRows);
    final tradeCount = await db.factTrades.count().getSingle();
    expect(tradeCount, tradeRows);

    final val = ExcelImporters.parseValuations(File(_investXlsx).readAsBytesSync());
    final valRows = val.rows.length;
    final vs = await svc.importValuations(val.rows, sourceFile: '家庭投资数据.xlsx');
    expect(vs.inserted, valRows);
    expect(await db.factValuations.count().getSingle(), valRows);

    final grid = ExcelImporters.parseGridHistory(File(_assetsXlsx).readAsBytesSync());
    final gridRows = grid.rows.length;
    final gs = await svc.importGridHistory(grid.rows);
    expect(gs.inserted, gridRows);
    final versions = await db.select(db.suggestionVersions).get();
    expect(versions.length, greaterThan(1));
    // 每个版本内：changed/none/added/removed 标记至少有其一；且首版全为 added
    final firstVid = versions.reduce((a, b) => a.effectiveDate.compareTo(b.effectiveDate) <= 0 ? a : b).id;
    final firstItems = await (db.select(db.suggestionItems)..where((t) => t.versionId.equals(firstVid))).get();
    expect(firstItems.every((it) => it.changeFlag == 'added'), isTrue);
    final changed = await (db.select(db.suggestionItems)..where((t) => t.changeFlag.equals('changed'))).get();
    final removed = await (db.select(db.suggestionItems)..where((t) => t.changeFlag.equals('removed'))).get();
    // ignore: avoid_print
    print('历史版本=${versions.length} 首版条数=${firstItems.length} changed=${changed.length} removed=${removed.length}');
    expect(changed, isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}