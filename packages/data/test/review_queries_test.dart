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

  test('账户 = 投资人 × 券商（不含标的代码）：选项去重、跨标的过滤、key 往返', () async {
    // 同一投资人同一券商持有两只标的 → 账本里两行 dim_accounts，界面上只算一个账户
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (2, '爸爸', '证券', '510500'), (3, '妈妈', '证券', '510500')");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (2, '2026-01-04', 200, 5.0, 1000, 1100, 0, 0, 5.5)");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (3, '2026-01-04', 300, 5.0, 1500, 1650, 0, 0, 5.5)");

    // 选项去重且不含标的代码
    final all = await q.accountsOf();
    expect(all.length, 2);
    expect(all.map((e) => e.label).toSet(), {'爸爸 · 证券', '妈妈 · 证券'});
    for (final o in all) {
      expect(o.label.contains('510'), isFalse);
      expect(o.label.contains('510300'), isFalse);
      expect(o.label.contains('510500'), isFalse);
    }
    // 按标的列账户时同样不带代码
    final byCode = await q.accountsOf('510500');
    expect(byCode.map((e) => e.label).toSet(), {'爸爸 · 证券', '妈妈 · 证券'});

    // key 往返与坏值
    final dadKey = reviewAccountKey('爸爸', '证券');
    final parsed = parseReviewAccountKey(dadKey);
    expect(parsed?.holder, '爸爸');
    expect(parsed?.channel, '证券');
    expect(parseReviewAccountKey('') == null, isTrue);
    expect(parseReviewAccountKey(null) == null, isTrue);
    expect(parseReviewAccountKey('not-json') == null, isTrue);
    expect(parseReviewAccountKey('[1]') == null, isTrue);

    // 按 爸爸 · 证券 过滤：两只标的都在（跨品种）
    final dadRows = await q.positionReview(code: null, account: dadKey, endDate: '2026-01-04');
    expect(dadRows.map((e) => e.code).toSet(), {'510300', '510500'});
    expect(dadRows.every((e) => e.account == '爸爸 · 证券'), isTrue);
    expect(dadRows.firstWhere((e) => e.code == '510500').balance, 1100);

    // 按 妈妈 · 证券 过滤：只有 510500
    final momKey = reviewAccountKey('妈妈', '证券');
    final momRows = await q.positionReview(code: null, account: momKey, endDate: '2026-01-04');
    expect(momRows.single.code, '510500');
    expect(momRows.single.balance, 1650);
    // 妈妈没有 510300 → 选 510300 + 妈妈 时为空
    final none = await q.positionReview(code: '510300', account: momKey, endDate: '2026-01-04');
    expect(none, isEmpty);
    // 不过滤时两只都在
    final everyone = await q.positionReview(code: null, endDate: '2026-01-04');
    expect(everyone.map((e) => e.code).toSet(), {'510300', '510500'});

    // 效率 Tab 也跟随账户过滤：妈妈只有 510500 的账本行（fact_decision_daily 无 510500 → 年化为 0）
    final effMom = await q.efficiencyReview(account: momKey, endDate: '2026-01-04');
    expect(effMom.map((e) => e.code).toSet(), {'510500'});
    final effDad = await q.efficiencyReview(account: dadKey, endDate: '2026-01-04');
    expect(effDad.map((e) => e.code).toSet(), {'510300', '510500'});

    // 售出收益也按持有人 + 渠道过滤：妈妈名下没有 510300 的售出
    final momSells = await q.sellIncrementReview(code: null, account: momKey, startDate: '2026-01-03', endDate: '2026-01-04');
    expect(momSells.where((e) => e.code == '510300'), isEmpty);

    // 持仓/售出趋势按日聚合，用金额校验过滤：妈妈 1,650；爸爸 3,600 + 1,100 = 4,700；不过滤 6,350
    final momPosSeries = await q.positionSeries(code: null, account: momKey, startDate: '2026-01-04', endDate: '2026-01-04');
    expect(momPosSeries.single.balance, 1650);
    final dadPosSeries = await q.positionSeries(code: null, account: dadKey, startDate: '2026-01-04', endDate: '2026-01-04');
    expect(dadPosSeries.single.balance, 4700);
    final allPosSeries = await q.positionSeries(code: null, startDate: '2026-01-04', endDate: '2026-01-04');
    expect(allPosSeries.single.balance, 6350);
    final momSellSeries = await q.sellSeries(code: null, account: momKey, startDate: '2026-01-03', endDate: '2026-01-04');
    // 妈妈名下没有售出：即使有账本行，售出收益也全为 0
    expect(momSellSeries.every((e) => (e.value ?? 0) == 0), isTrue);
    final dadSellSeries = await q.sellSeries(code: null, account: dadKey, startDate: '2026-01-03', endDate: '2026-01-04');
    expect(dadSellSeries.fold<double>(0, (s, e) => s + (e.value ?? 0)), 210);
  });

  test('忽略清单里的代码不进复盘：标的 / 账户下拉与各表都不出现，手动添加后照常显示', () async {
    // 940018：被忽略、且在「示例券商」下只有它一只（模拟真实库：示例券商账户该从账户下拉里消失）
    // 940017：被忽略，但和 510300 共用 爸爸 · 证券 账户（账户保留，只隐藏这只标的的账本行）
    await db.customStatement("INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, is_active, is_invested) VALUES ('940018', '示例货基A', '基金', '场外', '000300', '沪深300', 1, 0)");
    await db.customStatement("INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, is_active, is_invested) VALUES ('940017', '示例货基B', '基金', '场外', '000300', '沪深300', 1, 0)");
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (4, '爸爸', '示例券商', '940018'), (5, '爸爸', '证券', '940017')");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (4, '2026-01-04', 500, 1.0, 500, 510, 0, 0, 1.02)");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (5, '2026-01-04', 600, 1.0, 600, 620, 300, 55, 1.03)");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (5, '2026-01-03', 600, 1.0, 600, 610, 0, 0, 1.01)");
    // 被忽略前可能残留的指标 / 决策行（历史遗留），复盘也不应再展示
    await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
      code: '940018',
      date: '2026-01-04',
      closeQfq: 1.02,
      payloadJson: Value(jsonEncode({'close': 1.02})),
    ));
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(
      code: '940018',
      date: '2026-01-04',
      payloadJson: Value(jsonEncode({'incrementalReturn': 0.01, 'annualizedReturn': 0.02})),
    ));
    await TradeAutoSyncService(db).saveSettings(const TradeAutoSyncSettings(excludedCodes: {'949999', '940018', '940017'}));

    // 1) 隐藏集合 = 忽略清单（手动添加的除外；默认清单里的 949999 也在，但账本里没有它所以不影响展示）
    final hidden = await q.hiddenCodes();
    expect(hidden.containsAll({'940018', '940017'}), isTrue);

    // 2) 账户选项：只有被忽略代码的「爸爸 · 示例券商」消失；共用账户「爸爸 · 证券」保留
    final accs = await q.accountsOf();
    expect(accs.map((e) => e.label).toSet(), {'爸爸 · 证券'});
    expect(accs.any((e) => e.label.contains('示例券商')), isFalse);
    expect(await q.accountsOf('940018'), isEmpty);
    // 被忽略的代码即便用代码去查账户也查不到（隐藏优先于按代码筛账户）
    expect(await q.accountsOf('940017'), isEmpty);

    // 3) 标的选项：被忽略的 940018 / 940017 不在列表里
    final opts = await q.reviewInstruments();
    expect(opts.map((e) => e.value).toSet(), {'510300'});

    // 4) 持仓收益：全部 / 按账户都不含被忽略代码；按 爸爸 · 证券 只剩 510300
    final posAll = await q.positionReview(endDate: '2026-01-04');
    expect(posAll.map((e) => e.code).toSet(), {'510300'});
    expect(posAll.single.balance, 3600);
    final posDad = await q.positionReview(account: reviewAccountKey('爸爸', '证券'), endDate: '2026-01-04');
    expect(posDad.map((e) => e.code).toSet(), {'510300'});
    expect(await q.positionReview(code: '940018', endDate: '2026-01-04'), isEmpty);

    // 5) 售出与增量、投资效率、持仓 / 售出趋势：都只算 510300
    final sells = await q.sellIncrementReview(endDate: '2026-01-04');
    expect(sells.map((e) => e.code).toSet(), {'510300'});
    expect(sells.single.sellProfit, closeTo(210, 1e-9));
    final eff = await q.efficiencyReview(endDate: '2026-01-04');
    expect(eff.map((e) => e.code).toSet(), {'510300'});
    expect(eff.single.balance, closeTo(3600, 1e-9));
    // 2026-01-04 持仓市值：不过滤 = 3600 + 510 + 620；过滤后只剩 3600
    final ps = await q.positionSeries(startDate: '2026-01-04', endDate: '2026-01-04');
    expect(ps.single.balance, 3600);
    final ss = await q.sellSeries(startDate: '2026-01-04', endDate: '2026-01-04');
    expect(ss.single.value, closeTo(90, 1e-9));

    // 6) 价格与估值、计算过程：940018 的历史残留行也不出现
    final mkt = await q.marketReview();
    expect(mkt.map((e) => e.code).toSet(), {'510300'});
    final proc = await q.processRows();
    expect(proc.map((e) => e.code).toSet(), {'510300'});

    // 7) 手动添加优先：把 940018 加入追踪 → 不再隐藏，账户与标的都回来
    await db.customStatement("INSERT INTO tracked_instruments (code, created_at) VALUES ('940018', '2026-01-04')");
    final hidden2 = await q.hiddenCodes();
    expect(hidden2.contains('940018'), isFalse);
    expect(hidden2.contains('940017'), isTrue);
    final accs2 = await q.accountsOf();
    expect(accs2.map((e) => e.label).toSet(), {'爸爸 · 证券', '爸爸 · 示例券商'});
    final opts2 = await q.reviewInstruments();
    expect(opts2.map((e) => e.value).toSet(), {'510300', '940018'});
    final posAll2 = await q.positionReview(endDate: '2026-01-04');
    expect(posAll2.map((e) => e.code).toSet(), {'510300', '940018'});
  });
}