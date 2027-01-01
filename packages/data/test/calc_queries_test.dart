import 'package:core_models/core_models.dart';
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('CalcQueries：决策/阈值/日级/指标/行情/估值/计数/参数集', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);

    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          investType: const Value('基金'),
          investWay: const Value('场内'),
          isInvested: const Value(true),
        ));
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '000300',
          name: const Value('沪深300'),
          investType: const Value('指数'),
          investWay: const Value('指数'),
        ));
    final accId = await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(holder: '我', channel: '示例券商', code: '510300'));

    for (final d in ['2025-01-02', '2025-01-03']) {
      await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(
            code: '510300',
            date: d,
            investAmount: const Value(50000),
            upStep: const Value(0.05),
            downStep: const Value(-0.08),
            buyOrderQty: const Value(300),
            sellOrderQty: const Value(100),
            adjustFlag: const Value(true),
          ));
      await db.into(db.factThresholdDaily).insert(FactThresholdDailyCompanion.insert(
            code: '510300',
            date: d,
            undervalueRatio: const Value(0.35),
            stopLossThreshold: const Value(-0.07),
          ));
      await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
            code: '510300',
            date: d,
            closeQfq: 4.0,
            maShort: const Value(3.98),
          ));
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '510300',
            date: d,
            qfqOpen: 4.0,
            qfqHigh: 4.1,
            qfqLow: 3.9,
            qfqClose: 4.05,
            hfqClose: 4.05,
            rawClose: 4.05,
            adjFactor: 1.0,
          ));
      await db.into(db.factAccountDaily).insert(FactAccountDailyCompanion.insert(
            accountId: accId,
            date: d,
            investCost: const Value(4000),
            balance: const Value(4050),
            profit: const Value(50),
            profitDelta: const Value(20),
          ));
    }
    await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
          indexName: '沪深300',
          date: '2025-01-02',
          undervalueRatio: const Value(0.3),
          prosperity: const Value(55),
        ));

    final q = CalcQueries(db);
    expect(await q.latestDecisionDate(), '2025-01-03');
    expect(await q.latestQuoteDate(), '2025-01-03');
    expect(await q.decisionDates(), ['2025-01-03', '2025-01-02']);
    final dateCounts = await q.decisionDateCounts();
    expect(dateCounts.map((e) => (e.date, e.count)).toList(), [('2025-01-03', 1), ('2025-01-02', 1)]);
    expect(await q.hasGridHistory(), isFalse);

    final decs = await q.decisionsOn('2025-01-03');
    expect(decs.length, 1);
    expect(decs.first.name, '沪深300ETF');
    expect(decs.first.investType, '基金');
    expect(decs.first.dec.buyOrderQty, 300);
    expect(decs.first.dec.adjustFlag, isTrue);

    final thr = await q.thresholdOn('510300', '2025-01-03');
    expect(thr, isNotNull);
    expect(thr!.undervalueRatio, 0.35);
    expect((await q.thresholdsOn('2025-01-02')).keys, contains('510300'));

    final accs = await q.accountsOf('510300');
    expect(accs.length, 1);
    final daily = await q.accountDailySeries('510300', from: '2025-01-03');
    expect(daily.length, 1);
    expect(daily.first.profit, 50);

    final pos = await q.positionSeries(accId);
    expect(pos, isEmpty);

    final inds = await q.indicatorSeries('510300', to: '2025-01-02');
    expect(inds.length, 1);
    expect(inds.first.closeQfq, 4.0);

    final quotes = await q.quoteSeries('510300');
    expect(quotes.length, 2);
    expect(quotes.first.date, '2025-01-02');

    expect(await q.valuationIndexNames(), ['沪深300']);
    expect((await q.recentValuations()).length, 1);

    final counts = await q.factRowCounts();
    expect(counts['fact_decision_daily'], 2);
    expect(counts['dim_instruments'], 2);
    expect(counts['fact_trades'], 0);

    // 参数集：默认= PBIX 默认；保存后读取到修改值；重置恢复默认
    final ps = ParamSetService(db);
    expect((await ps.loadDefault()).defaultInvestTotal, 20000);
    expect(await ps.defaultUpdatedAt(), isNull);

    final custom = const CalcParams().copyWith(patch: {'defaultInvestTotal': 50000.0, 'basePositionRatio': 0.6});
    await ps.saveDefault(custom);
    final loaded = await ps.loadDefault();
    expect(loaded.defaultInvestTotal, 50000);
    expect(loaded.basePositionRatio, 0.6);
    expect(loaded.ma84Days, 84);
    expect(await ps.defaultUpdatedAt(), isNotNull);
    expect(await db.paramSets.count().getSingle(), 1);

    // 再保存：更新同一行，version +1，仍然只有一个默认
    await ps.saveDefault(custom.copyWith(patch: {'defaultInvestTotal': 60000.0}));
    expect(await db.paramSets.count().getSingle(), 1);
    expect((await ps.loadDefault()).defaultInvestTotal, 60000);

    await ps.resetDefault();
    expect((await ps.loadDefault()).defaultInvestTotal, 20000);
    expect((await ps.loadDefault()).basePositionRatio, 0.67);
    final rows = await db.select(db.paramSets).get();
    expect(rows.where((r) => r.isDefault).length, 1);
    expect(rows.first.version, 3);
  });
}