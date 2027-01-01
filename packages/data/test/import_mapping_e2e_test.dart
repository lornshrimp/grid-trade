// v0.6 列映射向导端到端（task 4.3）：
// 两份模拟券商对账单（列名不是模板名、表头不在第 1 行）——
// 一份资金视角（买负卖正）、一份交易视角（买正卖负），经同一套映射 + 口径选择导入后，
// 入库流水与逐日决策结果完全一致。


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

List<List<Object?>> _brokerFile({required bool fundsView}) => [
      ['某券商 交易对账单（示例）', '', '', '', '', '', '', '', '', '', ''],
      ['资金账号：***', '查询区间：2025-01-01 至 2025-01-31', '', '', '', '', '', '', '', '', ''],
      ['成交日期', '证券代码', '证券名称', '业务名称', '成交数量', '成交均价', '发生金额', '佣金', '印花税', '过户费', '备注'],
      ['2025-01-06', '510300', '沪深300ETF', '证券买入', 1000, 4.05, fundsView ? -4052.5 : 4052.5, 2.5, 0, 0, '建仓'],
      ['2025-01-10', '510300', '沪深300ETF', '证券买入', 500, 4.00, fundsView ? -2000 : 2000, 0, 0, 0, '加仓'],
      ['2025-01-20', '510300', '沪深300ETF', '证券卖出', 600, 4.20, fundsView ? 2517.5 : -2517.5, 2.5, 0, 0, '减仓'],
      ['2025-01-22', '510300', '沪深300ETF', '股息入账', 0, 0, 30, 0, 0, 0, ''],
    ];

TradeMapping _mapping(AmountConvention convention) => TradeMapping(
      sheetName: '对账单',
      headerRowIndex: 3,
      columns: const {
        TradeField.date: '成交日期',
        TradeField.code: '证券代码',
        TradeField.name: '证券名称',
        TradeField.direction: '业务名称',
        TradeField.qty: '成交数量',
        TradeField.price: '成交均价',
        TradeField.amount: '发生金额',
        TradeField.fee: '佣金',
        TradeField.stampTax: '印花税',
        TradeField.transferFee: '过户费',
        TradeField.remark: '备注',
      },
      amountConvention: convention,
      label: '成交日期 / 证券代码 / 证券名称',
    );

List<String> _tradingDays(int n) {
  final out = <String>[];
  var d = DateTime(2025, 1, 2);
  while (out.length < n) {
    if (d.weekday <= 5) {
      out.add('${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
    }
    d = d.add(const Duration(days: 1));
  }
  return out;
}

Future<void> _seedMarket(AppDatabase db, List<String> days) async {
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '510300',
        name: const Value('沪深300ETF'),
        investType: const Value('指数基金'),
        investWay: const Value('场内'),
        indexName: const Value('沪深300'),
        refRatio: const Value(1.0),
        isInvested: const Value(true),
        groupName: const Value('A股'),
      ));
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '000300',
        name: const Value('沪深300'),
        investType: const Value('指数'),
        investWay: const Value('指数'),
        isInvested: const Value(false),
      ));
  await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));
  for (var i = 0; i < days.length; i++) {
    await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
    final px = 4.0 + i * 0.01 + (i % 5) * 0.005;
    final idxPx = 3800.0 + i * 8.0 + (i % 7) * 4.0;
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '510300',
          date: days[i],
          qfqOpen: px,
          qfqHigh: px * 1.01,
          qfqLow: px * 0.99,
          qfqClose: px,
          hfqClose: px,
          rawClose: px,
          adjFactor: 1.0,
          volume: const Value(1000000),
        ));
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '000300',
          date: days[i],
          qfqOpen: idxPx,
          qfqHigh: idxPx * 1.01,
          qfqLow: idxPx * 0.99,
          qfqClose: idxPx,
          hfqClose: idxPx,
          rawClose: idxPx,
          adjFactor: 1.0,
        ));
  }
  await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
        indexName: '沪深300',
        date: days[5],
        undervalueRatio: const Value(0.30),
        prosperity: const Value(55.0),
        pePbPct: const Value(0.35),
      ));
  await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
        indexName: '沪深300',
        date: days[20],
        undervalueRatio: const Value(0.42),
        prosperity: const Value(60.0),
        pePbPct: const Value(0.38),
      ));
}

Future<AppDatabase> _importAndCalc({required bool fundsView}) async {
  final db = AppDatabase.memory();
  final days = _tradingDays(40);
  await _seedMarket(db, days);
  final bytes = _xlsx('对账单', _brokerFile(fundsView: fundsView));
  final mapping = _mapping(fundsView ? AmountConvention.fundsView : AmountConvention.tradeView);
  final mp = ExcelImporters.parseTradesMapped(bytes, mapping);
  expect(mp.errors, isEmpty, reason: mp.errors.join('\n'));
  expect(mp.rows.length, 4);
  final s = await ImportService(db).importTrades(mp.rows, sourceFile: '对账单.xlsx', note: '本次使用映射：对账单.xlsx · 工作表「对账单」· 表头第 3 行');
  expect(s.inserted, 4);
  final pipe = CalcPipeline(db);
  final r = await pipe.run(full: true);
  expect(r.decisionRows, greaterThan(0));
  return db;
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('同一份数据两种金额口径（资金视角 / 交易视角）导入后：入库流水与逐日决策一致', () async {
    final dbFunds = await _importAndCalc(fundsView: true);
    addTearDown(dbFunds.close);
    final dbTrade = await _importAndCalc(fundsView: false);
    addTearDown(dbTrade.close);

    // 入库流水逐行一致（qty 已补符号、amount 为资金视角）
    Future<List<String>> tradeLines(AppDatabase db) async {
      return db
          .select(db.factTrades)
          .get()
          .then((rows) => rows
              .map((t) => '${t.date}|${t.code}|${t.tradeClass}|${t.qty}|${t.amount}|${t.fee}|${t.remark}')
              .toList()
            ..sort());
    }

    final tf = await tradeLines(dbFunds);
    final tt = await tradeLines(dbTrade);
    expect(tf, tt);
    expect(tf.length, 4);
    // 抽查：买入 qty 正 / amount 负，卖出 qty 负 / amount 正，股息 amount 正
    expect(tf[0], startsWith('2025-01-06|510300|buy|1000.0|-4052.5'));
    expect(tf.any((l) => l.startsWith('2025-01-20|510300|sell|-600.0|2517.5')), isTrue);
    expect(tf.any((l) => l.startsWith('2025-01-22|510300|cashDividend|0.0|30.0')), isTrue);

    // 逐日决策逐行一致
    Future<List<String>> decisionLines(AppDatabase db) async {
      return db
          .select(db.factDecisionDaily)
          .get()
          .then((rows) => rows
              .map((d) => '${d.date}|${d.code}|${d.buyOrderQty}|${d.sellOrderQty}|${d.buildBaseQty}|${d.buildBaseFlag}|${d.availablePosition}|${d.payloadJson}')
              .toList()
            ..sort());
    }

    final df = await decisionLines(dbFunds);
    final dt = await decisionLines(dbTrade);
    expect(df.length, greaterThan(0));
    expect(df, dt);
    // 买入日之后应有过持仓：存在非空决策
    expect(df.any((l) => l.startsWith('2025-01-20|510300')), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
