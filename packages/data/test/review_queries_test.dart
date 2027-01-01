import 'dart:convert';

import 'package:data/data.dart';
import 'package:drift/drift.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;
  late ReviewQueries q;

  setUp(() async {
    db = AppDatabase.memory();
    q = ReviewQueries(db);
    await db.customStatement("INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, is_active, is_invested) VALUES ('510300', '沪深300ETF', '基金', '场内', '000300', '沪深300', 1, 1)");
    await db.customStatement("INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000300', '沪深300指数', '沪深300', '指数')");
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '爸爸', '证券', '510300')");
    await db.customStatement("INSERT INTO tracked_instruments (code, created_at) VALUES ('510300', '2026-01-01')");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (1, '2026-01-02', 1000, 3.8, 3800, 4200, 0, 0, 3.85)");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (1, '2026-01-03', 1000, 3.8, 3800, 4300, 500, 120, 4.02)");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (1, '2026-01-04', 800, 3.8, 3040, 3600, 350, 90, 4.1)");
    await db.customStatement(
      "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, pe_pb_pct, roe, prosperity, source) VALUES ('沪深300', '2026-01-04', 0.62, 0.35, 0.12, 60, 'manual')",
    );
    await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
      code: '510300',
      date: '2026-01-04',
      closeQfq: 4.2,
      payloadJson: Value(jsonEncode({'close': 4.2, 'ma7': 4.1, 'ma84': 4.0, 'macdPct': 0.5, 'pos2y': 0.6, 'klinePatterns': ['十字星']})),
    ));
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(
      code: '510300',
      date: '2026-01-04',
      payloadJson: Value(jsonEncode({'adjustFlag': 0, 'incrementalReturn': 0.05, 'annualizedReturn': 0.12, 'latestReturnRate': 0.03, 'avgAvailableAmount84': 10000, 'avgHoldQty28': 900})),
    ));
  });

  tearDown(() async => db.close());

  test('复盘查询：标的/账户选项、持仓、行情估值、K线形态、售出与效率、计算过程宽表', () async {
    final opts = await q.reviewInstruments();
    expect(opts.map((e) => e.value), contains('510300'));
    final acc = await q.accountsOf('510300');
    expect(acc.single.label, contains('证券'));

    final pos = await q.positionReview(code: '510300', endDate: '2026-01-04');
    expect(pos.length, 1);
    expect(pos.single.date, '2026-01-04');
    expect(pos.single.balance, 3600);
    expect(pos.single.name, '沪深300ETF');

    final mkt = await q.marketReview(code: '510300');
    expect(mkt.single.close, 4.2);
    expect(mkt.single.klinePatterns, ['十字星']);
    expect(mkt.single.indexName, '沪深300指数');
    expect(mkt.single.lowRate, 0.62);

    final sells = await q.sellIncrementReview(code: '510300', startDate: '2026-01-03', endDate: '2026-01-04');
    expect(sells.single.sellProfit, closeTo(210, 1e-9));
    expect(sells.single.sellCost, closeTo(850, 1e-9));
    expect(sells.single.incrementalReturn, 0.05);

    final eff = await q.efficiencyReview(code: '510300');
    expect(eff.single.annualizedReturn, 0.12);
    expect(eff.single.balance, closeTo(3600, 1e-9));

    final rows = await q.processRows(code: '510300');
    expect(rows.single.values['close'], 4.2);
    expect(rows.single.values['incrementalReturn'], 0.05);
    expect(rows.single.values['annualizedReturn'], 0.12);
  });

  test('价格序列带 K 线形态与最新形态下标；买卖点只取 buy/sell 流水', () async {
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: '2026-01-03',
          code: '510300',
          qty: 500,
          amount: -2000,
          tradeClass: 'buy',
          dedupKey: 'k1',
          price: const Value(4.0),
        ));
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: '2026-01-04',
          code: '510300',
          qty: 200,
          amount: 820,
          tradeClass: 'sell',
          dedupKey: 'k2',
          price: const Value(4.1),
        ));
    // 分红流水不是买卖点
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: '2026-01-04',
          code: '510300',
          qty: 0,
          amount: 50,
          tradeClass: 'cashDividend',
          dedupKey: 'k3',
        ));

    final s = await q.marketSeriesFull('510300');
    expect(s.labels, ['2026-01-04']);
    expect(s.close.single, 4.2);
    expect(s.patterns.single, ['十字星']);
    expect(s.latestPatternIndex, 0);
    // 无形态时 latestPatternIndex 返回 -1
    const empty = MarketSeriesData(
      labels: ['2026-01-05'],
      close: [4.0],
      ma7: [null],
      ma28: [null],
      ma84: [null],
      ma120: [null],
      ma250: [null],
      amplitude: [null],
      patterns: [[]],
    );
    expect(empty.latestPatternIndex, -1);

    final marks = await q.tradeMarks('510300', startDate: '2026-01-03', endDate: '2026-01-04');
    expect(marks.map((e) => e.side), ['buy', 'sell']);
    expect(marks.first.date, '2026-01-03');
    expect(marks.first.price, 4.0);
    expect(marks.first.qty, 500);
    // 区间过滤
    final onlyLast = await q.tradeMarks('510300', startDate: '2026-01-04');
    expect(onlyLast.single.side, 'sell');
  });
}