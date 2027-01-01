
import 'package:core_calc/core_calc.dart' show TradeClass;
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:excel/excel.dart';
import 'package:test/test.dart';

Uint8List _xlsx(String sheetName, List<List<Object?>> rows) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet();
  final sheet = excel[sheetName];
  for (final r in rows) {
    sheet.appendRow([
      for (final c in r) c is num ? DoubleCellValue(c.toDouble()) : TextCellValue('${c ?? ''}'),
    ]);
  }
  if (defaultSheet != null && defaultSheet != sheetName) excel.delete(defaultSheet);
  return Uint8List.fromList(excel.save() ?? const []);
}

/// 构造一条与手工记账等值的 Excel 交易草稿（买入 510300 1200 股 @3.851，资金视角 -4621.2）。
TradeDraft _excelDraft() {
  final bytes = _xlsx('交易流水', [
    ['日期', '编码', '投资名称', '委托方向', '交易数量(股)', '交易单价', '成交金额', '手续费', '持有人', '投资渠道'],
    ['2026-12-26', '510300', '沪深300ETF', '买入', 1200, 3.851, -4621.2, 0, '张三', '证券'],
  ]);
  final prev = ExcelImporters.parseTrades(bytes);
  expect(prev.errors, isEmpty);
  return prev.rows.single;
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('金额与数量符号推导：买入负 / 卖出正 / 股息正 / 红利税负 / 送转股 0', () {
    // 买入：付出 = 数量×价格 + 费用
    expect(manualTradeAmount(tradeClass: TradeClass.buy, qty: 1200, price: 3.851), closeTo(-4621.2, 1e-9));
    expect(
      manualTradeAmount(tradeClass: TradeClass.buy, qty: 100, price: 10, fee: 5, stampTax: 1, transferFee: 0.5),
      closeTo(-1006.5, 1e-9),
    );
    // 卖出：收到 = 数量×价格 − 费用
    expect(manualTradeAmount(tradeClass: TradeClass.sell, qty: 100, price: 10, fee: 5, stampTax: 1), closeTo(994, 1e-9));
    // 手工填写金额时以填写为准（正数按方向补符号）
    expect(manualTradeAmount(tradeClass: TradeClass.buy, qty: 100, price: 10, amount: 1005), closeTo(-1005, 1e-9));
    expect(manualTradeAmount(tradeClass: TradeClass.sell, qty: 100, price: 10, amount: 1005), closeTo(1005, 1e-9));
    // 股息 / 红利税 / 送转股
    expect(manualTradeAmount(tradeClass: TradeClass.cashDividend, qty: 0, price: 0, amount: 88.8), closeTo(88.8, 1e-9));
    expect(manualTradeAmount(tradeClass: TradeClass.dividendTax, qty: 0, price: 0, amount: 12.3), closeTo(-12.3, 1e-9));
    expect(manualTradeAmount(tradeClass: TradeClass.shareBonus, qty: 30, price: 0), 0);
    expect(manualTradeAmount(tradeClass: TradeClass.other, qty: 0, price: 0, amount: -5.5), -5.5);

    expect(manualTradeQty(TradeClass.buy, 1200), 1200);
    expect(manualTradeQty(TradeClass.sell, 1200), -1200);
    expect(manualTradeQty(TradeClass.cashDividend, 500), 0);
    expect(manualTradeQty(TradeClass.dividendTax, 500), 0);
    expect(manualTradeQty(TradeClass.shareBonus, 30), 30);
  });

  test('addManualTrade：入库 fact_trades（qty 正、amount 负、manual- 前缀、source_row 为空）并登记手工批次', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    final s = await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      name: '沪深300ETF',
      tradeClass: TradeClass.buy,
      qty: 1200,
      price: 3.851,
      amount: 4621.2,
      holder: '张三',
      channel: '证券',
      remark: '先买底仓',
    ));
    expect(s.inserted, 1);
    expect(s.total, 1);
    expect(s.skipped, 0);

    final t = await db.select(db.factTrades).getSingle();
    expect(t.date, '2026-12-26');
    expect(t.code, '510300');
    expect(t.tradeClass, 'buy');
    expect(t.qty, 1200);
    expect(t.price, closeTo(3.851, 1e-9));
    expect(t.amount, closeTo(-4621.2, 1e-9));
    expect(t.dedupKey, startsWith('manual-'));
    expect(t.importBatch, startsWith('manual-'));
    expect(t.sourceRow, isNull);

    final b = await db.select(db.importBatches).getSingle();
    expect(b.kind, 'manual');
    expect(b.sourceFile, '手工录入');
    expect(b.totalRows, 1);
    expect(b.insertedRows, 1);
    expect(b.skippedRows, 0);
    expect(b.ok, isTrue);
    expect(b.message, contains('买入'));
    expect(b.message, contains('510300'));

    final acc = await db.select(db.dimAccounts).getSingle();
    expect(acc.holder, '张三');
    expect(acc.channel, '证券');
    expect(acc.code, '510300');
    final ins = await db.select(db.dimInstruments).getSingle();
    expect(ins.code, '510300');
    expect(ins.name, '沪深300ETF');
  });

  test('手工记一笔 与 Excel 导入同一笔：amount 与 trade_class 一致', () async {
    final dbManual = AppDatabase.memory();
    final dbExcel = AppDatabase.memory();
    addTearDown(dbManual.close);
    addTearDown(dbExcel.close);

    await ImportService(dbManual).addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      name: '沪深300ETF',
      tradeClass: TradeClass.buy,
      qty: 1200,
      price: 3.851,
      amount: 4621.2,
      holder: '张三',
      channel: '证券',
    ));
    final draft = _excelDraft();
    await ImportService(dbExcel).importTrades([draft], sourceFile: 'x.xlsx');

    final a = await dbManual.select(dbManual.factTrades).getSingle();
    final b = await dbExcel.select(dbExcel.factTrades).getSingle();
    expect(a.tradeClass, b.tradeClass);
    expect(a.qty, b.qty);
    expect(a.amount, b.amount);
    expect(a.amount, lessThan(0));
  });

  test('findDuplicateTrades：同日期+代码+方向+数量(±0.001)+金额差<1 元 才算重复', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      tradeClass: TradeClass.buy,
      qty: 1200,
      price: 3.851,
      amount: 4621.2,
    ));
    final hitManual = await svc.findDuplicateTrades(
        date: '2026-12-26', code: '510300', tradeClass: TradeClass.buy, qty: 1200.0005, amount: -4620.7);
    expect(hitManual.length, 1);
    expect(hitManual.single.describe, '手工录入 2026-12-26');

    // 数量差 0.002 → 不命中；金额差 1.5 元 → 不命中；方向不同 → 不命中
    expect(await svc.findDuplicateTrades(date: '2026-12-26', code: '510300', tradeClass: TradeClass.buy, qty: 1201.002, amount: -4621.2), isEmpty);
    expect(await svc.findDuplicateTrades(date: '2026-12-26', code: '510300', tradeClass: TradeClass.buy, qty: 1200, amount: -4619.7), isEmpty);
    expect(await svc.findDuplicateTrades(date: '2026-12-26', code: '510300', tradeClass: TradeClass.sell, qty: 1200, amount: -4621.2), isEmpty);

    // Excel 导入的行：describe 带行号
    await svc.importTrades([
      TradeDraft(
        date: '2026-12-25',
        code: '510300',
        name: '',
        holder: '',
        channel: '',
        qty: 100,
        price: 3.9,
        amount: -390,
        fee: 0,
        stampTax: 0,
        transferFee: 0,
        tradeClass: TradeClass.buy,
        remark: '',
        dedupKey: 'excel-x',
        sourceRow: 2,
      ),
    ], sourceFile: 'x.xlsx');
    final hitExcel = await svc.findDuplicateTrades(
        date: '2026-12-25', code: '510300', tradeClass: TradeClass.buy, qty: 100, amount: -390);
    expect(hitExcel.single.describe, 'Excel 导入 第 2 行');
  });

  test('Excel 导入反向查重：与手工记录语义相同的行被跳过并在结果里标明', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      name: '沪深300ETF',
      tradeClass: TradeClass.buy,
      qty: 1200,
      price: 3.851,
      amount: 4621.2,
      holder: '张三',
      channel: '证券',
    ));
    final same = _excelDraft();
    final other = TradeDraft(
      date: '2026-12-27',
      code: '510300',
      name: '沪深300ETF',
      holder: '张三',
      channel: '证券',
      qty: 100,
      price: 3.9,
      amount: -390,
      fee: 0,
      stampTax: 0,
      transferFee: 0,
      tradeClass: TradeClass.buy,
      remark: '',
      dedupKey: 'other-key-1',
      sourceRow: 3,
    );
    final s1 = await svc.importTrades([same, other], sourceFile: 'x.xlsx');
    expect(s1.total, 2);
    expect(s1.inserted, 1);
    expect(s1.skipped, 1);
    expect(s1.manualDuplicates, 1);
    expect(s1.manualDuplicateHints.length, 1);
    expect(s1.manualDuplicateHints.single.date, '2026-12-26');
    expect(s1.manualDuplicateHints.single.code, '510300');
    expect(s1.manualDuplicateHints.single.qty, 1200);
    expect(await db.factTrades.count().getSingle(), 2); // 手工 1 + 新导入 1，没有两条 12-26
    final dec26 = await (db.select(db.factTrades)..where((t) => t.date.equals('2026-12-26'))).get();
    expect(dec26.length, 1);
    final batch = await (db.select(db.importBatches)..where((t) => t.kind.equals('trades'))).getSingle();
    expect(batch.message, contains('疑似与手工记录重复 1 行'));
    expect(batch.skippedRows, 1);

    // 再次导入：全部跳过；skipDedupKeys 指定的行也不入库
    final s2 = await svc.importTrades([same, other], sourceFile: 'x.xlsx');
    expect(s2.inserted, 0);
    expect(s2.skipped, 2);
    final s3 = await svc.importTrades([other], sourceFile: 'x.xlsx', skipDedupKeys: {'other-key-1'});
    expect(s3.inserted, 0);
    expect(await db.factTrades.count().getSingle(), 2);
  });

  test('deleteManualTrade：只删手工记录（连手工批次一起删），Excel 行拒绝删除', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      tradeClass: TradeClass.buy,
      qty: 1200,
      price: 3.851,
      amount: 4621.2,
    ));
    await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-27',
      code: '510300',
      tradeClass: TradeClass.sell,
      qty: 100,
      price: 3.9,
    ));
    // 第 3 条：Excel 导入（不同日期，避免触发反向查重）
    await svc.importTrades([
      TradeDraft(
        date: '2026-12-28',
        code: '510300',
        name: '',
        holder: '',
        channel: '',
        qty: 100,
        price: 3.9,
        amount: -390,
        fee: 0,
        stampTax: 0,
        transferFee: 0,
        tradeClass: TradeClass.buy,
        remark: '',
        dedupKey: 'excel-1',
        sourceRow: 2,
      ),
    ], sourceFile: 'x.xlsx');

    final rows = await db.select(db.factTrades).get();
    final manualRow = rows.firstWhere((r) => (r.importBatch ?? '').startsWith('manual-') && r.date == '2026-12-26');
    final excelRow = rows.firstWhere((r) => r.date == '2026-12-28');

    await expectLater(() => svc.deleteManualTrade(excelRow.id), throwsA(isA<StateError>()));
    expect(await db.factTrades.count().getSingle(), 3);

    expect(await svc.deleteManualTrade(manualRow.id), isTrue);
    expect(await db.factTrades.count().getSingle(), 2);
    final manualBatches = await (db.select(db.importBatches)..where((t) => t.kind.equals('manual'))).get();
    final manualTrades = await (db.select(db.factTrades)..where((t) => t.importBatch.like('manual-%'))).get();
    expect(manualBatches.length, manualTrades.length); // 查重 8.6：手工批次与手工记录数一致
    expect(manualBatches.length, 1);
    expect(await svc.deleteManualTrade(99999), isFalse);
  });

  test('TradeLedgerQueries：来源派生（手工 / Excel / 历史迁移）与筛选计数', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      tradeClass: TradeClass.buy,
      qty: 1200,
      price: 3.851,
      amount: 4621.2,
    ));
    await svc.importTrades([
      TradeDraft(
        date: '2026-12-29',
        code: '510300',
        name: '',
        holder: '',
        channel: '',
        qty: -100,
        price: 3.95,
        amount: 395,
        fee: 0,
        stampTax: 0,
        transferFee: 0,
        tradeClass: TradeClass.sell,
        remark: '',
        dedupKey: 'excel-2',
        sourceRow: 5,
      ),
    ], sourceFile: 'x.xlsx');
    // 历史迁移行：没有批次（或未知前缀）
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: '2020-01-10',
          code: '510300',
          qty: 500,
          amount: -2000,
          tradeClass: 'buy',
          dedupKey: 'migrated-1',
        ));

    final q = TradeLedgerQueries(db);
    final counts = await q.sourceCounts();
    expect(counts[TradeSource.manual], 1);
    expect(counts[TradeSource.excel], 1);
    expect(counts[TradeSource.migrated], 1);

    final all = await q.recent();
    expect(all.map((r) => r.trade.date).toList(), ['2026-12-29', '2026-12-26', '2020-01-10']);
    expect(all.map((r) => r.source).toList(), [TradeSource.excel, TradeSource.manual, TradeSource.migrated]);
    expect(all.map((r) => r.sourceLabel).toList(), ['Excel 导入', '手工录入', '历史迁移']);
    expect(all.where((r) => r.deletable).map((r) => r.trade.date).toList(), ['2026-12-26']);

    final onlyManual = await q.recent(source: TradeSource.manual);
    expect(onlyManual.length, 1);
    expect(onlyManual.single.trade.date, '2026-12-26');

    final latest = await q.latestOfCode('510300');
    expect(latest?.date, '2026-12-29');
  });
}
