// v0.9 组合看板数据层测试：口径、权重、分布、TWR 走势与回撤、健康度阈值。
import 'dart:math' as math;

import 'package:core_calc/core_calc.dart' show ValuationAlgo;
import 'package:data/data.dart';
import 'package:test/test.dart';

/// 三个品种：A 甲股（股票）、B 乙基金（基金，已绑指数）、C 丙股（股票，当日新建仓）。
/// 12-24 为上一持仓日：A 1000 股成本 2 万市值 2.2 万；B 2000 份成本 3 万市值 2.8 万（合计市值 5 万）。
/// 12-25 为最新持仓日：A 市值 2.1 万、B 市值 3.1 万、C 新建 500 股成本/市值 1.5 万，
/// 当日买入 C 的现金流 −1.5 万 → 今日盈亏 = 6.7万 − 5万 + (−1.5万) = +2000，涨跌 +4%。
Future<void> _seed(AppDatabase db) async {
  Future<void> ins(String code, String name, String type, String? indexName) =>
      db.customStatement(
        'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name, is_active, is_invested) '
        'VALUES (?, ?, ?, ?, ?, 1, 1)',
        [code, name, type, '场内', indexName],
      );
  await ins('600001', '甲股', '股票', null);
  await ins('510001', '乙基金', '基金', '沪深300');
  await ins('601001', '丙股', '股票', null);

  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (2, '我', '示例券商', '510001')");
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (3, '我', '示例券商', '601001')");

  Future<void> pos(int account, String date, double qty, double cost, double? bal) => db.customStatement(
        'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (?, ?, ?, ?, ?)',
        [account, date, qty, cost, bal],
      );
  await pos(1, '2026-12-24', 1000, 20000, 22000);
  await pos(2, '2026-12-24', 2000, 30000, 28000);
  await pos(1, '2026-12-25', 1000, 20000, 21000);
  await pos(2, '2026-12-25', 2000, 30000, 31000);
  await pos(3, '2026-12-25', 500, 15000, 15000);
  // 零持仓行不应计入（单独账户，避免与上面的持仓行冲突）
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (4, '我', '示例券商', '159999')");
  await pos(4, '2026-12-25', 0, 0, 0);

  Future<void> trade(String date, String code, double qty, double amount, String batch) => db.customStatement(
        'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
        "VALUES (?, ?, 'buy', ?, ?, ?, ?)",
        [code, date, qty, amount, 'k-$date-$code', batch],
      );
  await trade('2026-12-24', '600001', 1000, -20000, 'jt-1');
  await trade('2026-12-25', '601001', 500, -15000, 'jt-2');

  Future<void> quote(String code, String date, double qfq, double raw) => db.customStatement(
        'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)',
        [code, date, qfq, qfq, qfq, qfq, qfq, raw],
      );
  await quote('600001', '2026-12-24', 22, 22);
  await quote('600001', '2026-12-25', 21, 21); // −4.55%
  await quote('510001', '2026-12-24', 14, 14);
  await quote('510001', '2026-12-25', 15.5, 15.5); // +10.71%
  await quote('601001', '2026-12-25', 30, 30); // 新仓，无前一日行情

  await db.customStatement(
      "INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-24', 1), ('2026-12-25', 1)");
  await db.customStatement(
      '''INSERT INTO fact_decision_daily (code, date, up_step, down_step, buy_order_qty, sell_order_qty, build_base_flag)
         VALUES ('600001', '2026-12-25', 0.05, -0.05, 0, 200, 0),
                ('510001', '2026-12-25', 0.05, -0.04, 100, 100, 0),
                ('601001', '2026-12-25', 0.05, -0.05, 0, 0, 1)''');
}

Future<void> _seedAccountDaily(AppDatabase db) async {
  Future<void> row(String date, double mv, double cost) => db.customStatement(
        'INSERT INTO fact_account_daily (account_id, date, balance, invest_cost, holding_qty) VALUES (1, ?, ?, ?, 1)',
        [date, mv, cost],
      );
  await row('2026-01-05', 100000, 100000);
  await row('2026-01-06', 110000, 100000);
  await row('2026-01-07', 99000, 100000);
  await row('2026-01-08', 121000, 100000);
}

void main() {
  late AppDatabase db;
  late PortfolioQueries q;

  setUp(() async {
    db = AppDatabase.memory();
    q = PortfolioQueries(db);
    await _seed(db);
    await _seedAccountDaily(db);
  });

  tearDown(() async => db.close());

  test('总览：市值 / 成本 / 浮动盈亏 / 今日盈亏（含资金流）/ 权重与 HHI', () async {
    final s = await q.snapshot();
    expect(s.asOf, '2026-12-25');
    expect(s.prevDate, '2026-12-24');
    expect(s.marketValue, closeTo(67000, 1e-9));
    expect(s.investCost, closeTo(65000, 1e-9));
    expect(s.pnl, closeTo(2000, 1e-9));
    expect(s.pnlRate, closeTo(2000 / 65000, 1e-9));
    // 今日盈亏 = 67000 − 50000 − 15000（当日买入的现金流出抵消市值增加）
    expect(s.todayPnl, closeTo(2000, 1e-9));
    expect(s.todayPct, closeTo(2000 / 50000, 1e-9));
    expect(s.holdingsCount, 3);
    expect(s.stockCount, 2);
    expect(s.fundCount, 1);
    expect(s.top1Weight, closeTo(31000 / 67000, 1e-9));
    expect(s.top5Weight, closeTo(1, 1e-9));
    expect(s.hhi, closeTo(math.pow(31 / 67, 2) + math.pow(21 / 67, 2) + math.pow(15 / 67, 2), 1e-9));
    expect(s.effectiveHoldings, greaterThan(1));
    expect(s.staleTradingDays, 0);
    expect(s.cumulativeNetInvest, closeTo(35000, 1e-9));
    expect(s.cumulativeTotalPnl, closeTo(32000, 1e-9));
    expect(s.realizedAndDividend, closeTo(30000, 1e-9));
    expect(s.firstTradeDate, '2026-12-24');
    expect(s.isEmpty, isFalse);
  });

  test('明细：按代码聚合、权重降序、成本价 / 现价 / 今日涨跌', () async {
    final rows = await q.holdings();
    expect(rows.map((r) => r.code), ['510001', '600001', '601001']);
    final b = rows.first;
    expect(b.name, '乙基金');
    expect(b.typeLabel, '基金');
    expect(b.qty, 2000);
    expect(b.avgCost, closeTo(15, 1e-9));
    expect(b.price, closeTo(15.5, 1e-9));
    expect(b.weight, closeTo(31000 / 67000, 1e-9));
    expect(b.todayPct, closeTo(15.5 / 14 - 1, 1e-9));
    expect(b.lastTradeDate, isNull); // B 自身没有任何流水
    final a = rows[1];
    expect(a.todayPct, closeTo(21 / 22 - 1, 1e-9));
    expect(a.lastTradeDate, '2026-12-24');
    final c = rows[2];
    expect(c.todayPct, isNull, reason: '新建仓无前一日行情');
    expect(c.lastTradeDate, '2026-12-25');
    expect(c.pnlRate, closeTo(0, 1e-9));
  });

  test('分布：按类型 / 盈亏分桶 / Top N + 其余 / 指数归属 / 账户', () async {
    final alloc = await q.allocation();
    expect(alloc.total, closeTo(67000, 1e-9));
    expect(alloc.types.map((t) => t.label), ['股票', '基金']);
    expect(alloc.types.first.marketValue, closeTo(36000, 1e-9));
    expect(alloc.types.last.weight, closeTo(31000 / 67000, 1e-9));
    expect(alloc.topSlices.length, 3);
    expect(alloc.restCount, 0);
    expect(alloc.buckets.map((b) => b.key), ['profit', 'loss0to10', 'loss10to20', 'lossOver20']);
    expect(alloc.buckets[0].count, 2);
    expect(alloc.buckets[1].count, 1); // 丙股 0% 归入「浮亏 0~10%」
    expect(alloc.buckets[3].count, 0);
    expect(alloc.indexes.single.indexName, '沪深300');
    expect(alloc.unclassifiedCount, 2);
    expect(alloc.unclassifiedValue, closeTo(36000, 1e-9));

    final accounts = await q.accountAllocation();
    expect(accounts.single.label, '我 · 示例券商');
    expect(accounts.single.count, 3);
    expect(accounts.single.marketValue, closeTo(67000, 1e-9));
  });

  test('健康度：分项红黄绿 + 计数概览（不出综合分）', () async {
    final h = await q.health();
    expect(h.checks.length, 9);
    final byKey = {for (final c in h.checks) c.key: c};
    expect(byKey['top1']!.level, PortfolioLevel.alert); // 46.3% > 15%
    expect(byKey['top5']!.level, PortfolioLevel.alert); // 100% > 60%
    expect(byKey['deepLoss']!.level, PortfolioLevel.good);
    expect(byKey['lossBreadth']!.level, PortfolioLevel.good);
    expect(byKey['indexCoverage']!.level, PortfolioLevel.watch); // 1/3
    expect(byKey['valuation']!.level, PortfolioLevel.missing); // 没有估值记录
    expect(byKey['actionSignal']!.level, PortfolioLevel.info);
    expect(byKey['freshness']!.level, PortfolioLevel.good);
    // 估值分位排在指数关联覆盖之后、网格行动信号之前（第 8 项）
    expect(h.checks.map((c) => c.key).toList().indexOf('valuation'), h.checks.length - 2);
    expect(h.checks.map((c) => c.key).toList().indexOf('indexCoverage'), h.checks.length - 3);
    expect(h.checks.map((c) => c.key).toList().indexOf('actionSignal'), h.checks.length - 1);
    expect(h.alertCount, 2);
    expect(h.watchCount, 1);
    expect(h.missingCount, 1);
    expect(h.goodCount, greaterThanOrEqualTo(3));
    expect(h.summary, contains('2 预警'));
    // 建议动作最多 3 条、预警优先
    expect(h.suggestions.length, lessThanOrEqualTo(3));
    expect(h.suggestions.first.text, anyOf(contains('最大单一持仓'), contains('前五持仓')));
    expect(h.suggestions.every((s) => !s.text.contains('买入') && !s.text.contains('卖出')), isTrue);
  });

  test('健康度阈值可被 app_meta 覆盖（不注入规则时也会读）', () async {
    await db.customStatement(
      "INSERT INTO app_meta (key, value) VALUES ('portfolio.health_rules', '{\"top1Good\": 0.5, \"top1Watch\": 0.6}')",
    );
    final h = await PortfolioQueries(db).health();
    final top1 = h.checks.firstWhere((c) => c.key == 'top1');
    expect(top1.level, PortfolioLevel.good); // 46.3% ≤ 50%
    expect(top1.ruleText, contains('50.0%'));
  });

  test('走势：资金流调整 TWR、回撤与最大回撤', () async {
    final h = await q.history();
    expect(h.from, '2026-01-05');
    expect(h.lastDate, '2026-01-08');
    expect(h.points.length, 4);
    expect(h.points.first.index, closeTo(1, 1e-9));
    expect(h.points[1].index, closeTo(1.1, 1e-9)); // +10%
    expect(h.points[2].index, closeTo(0.99, 1e-9)); // −10%
    expect(h.points[2].drawdown, closeTo(1 - 0.99 / 1.1, 1e-9));
    expect(h.points.last.index, closeTo(1.21, 1e-9));
    expect(h.points.last.drawdown, closeTo(0, 1e-9));
    expect(h.periodReturn, closeTo(0.21, 1e-9));
    expect(h.maxDrawdown, closeTo(1 - 0.99 / 1.1, 1e-9));
    expect(h.maxDrawdownDate, '2026-01-07');
    expect(h.peakDate, '2026-01-08'); // 末点指数 1.21 为区间新高
    expect(h.currentDrawdown, closeTo(0, 1e-9));
    expect(h.near20, isNull, reason: '样本不足 20 个交易日');
    expect(h.skippedDays, 0);
  });

  test('走势：当天 >5% 账户缺市值时跳过，不用假市值算收益', () async {
    // 加一个账户，01-07 只它缺 balance（1/2 行 → 50% > 5%）→ 该日跳过
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (9, '我', '示例券商', '159998')");
    await db.customStatement(
      'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (9, ?, 100, 1000, NULL)',
      ['2026-01-07'],
    );
    final h = await q.history();
    expect(h.skippedDays, 1);
    expect(h.points.map((p) => p.date), ['2026-01-05', '2026-01-06', '2026-01-08']);
    // 跳过日后基准仍为 01-06 的 110000 → 01-08 收益 = 121000/110000 − 1 = +10%
    expect(h.points.last.index, closeTo(1.1 * 1.1, 1e-9));
  });

  test('今日变化：涨跌贡献、成交汇总、新建仓清单与今日关注', () async {
    final c = await q.changes();
    expect(c.asOf, '2026-12-25');
    expect(c.gainers.single.code, '510001');
    expect(c.gainers.single.delta, closeTo((15.5 - 14) * 2000, 1e-9));
    expect(c.losers.single.code, '600001');
    expect(c.losers.single.delta, closeTo((21 - 22) * 1000, 1e-9));
    expect(c.tradeCount, 1);
    expect(c.tradeAmount, closeTo(15000, 1e-9));
    expect(c.tradeSources, ['交割单']);
    expect(c.addedCodes, ['601001']);
    expect(c.removedCodes, isEmpty);
    expect(c.todayPnl, closeTo(2000, 1e-9));
    // 关注项：甲股当日 −4.5% 达到每跌 5% 的 70%（临近买入），乙基金 +10.7% 同时命中临近卖出与单日异动
    expect(c.watchItems.any((w) => w.code == '600001' && w.kind == '临近买入阈值'), isTrue);
    expect(c.watchItems.any((w) => w.code == '510001' && w.kind == '临近卖出阈值'), isTrue);
    expect(c.watchItems.any((w) => w.code == '510001' && w.kind == '单日异动'), isTrue);
    expect(c.watchItems.length, lessThanOrEqualTo(8));
  });

  test('空库：不抛异常，返回空态与全待补数据', () async {
    final empty = AppDatabase.memory();
    addTearDown(empty.close);
    final v = await PortfolioQueries(empty).load();
    expect(v.snapshot.asOf, isNull);
    expect(v.snapshot.isEmpty, isTrue);
    expect(v.holdings, isEmpty);
    expect(v.history.isEmpty, isTrue);
    expect(v.health.checks.length, 9);
    expect(v.health.checks.every((c) => c.level != PortfolioLevel.alert), isTrue);
    expect(v.changes.tradeCount, 0);
  });

  // v0.10 任务 1.3：现金快照 → 含现金总资产 / 仓位比例 / 现金比例（只派生展示值）。
  group('现金与仓位比例（v0.10-cash-position）', () {
    Future<void> putCash(AppDatabase db, double amount, {String? asOf}) async {
      final s = CashSettings(asOf: asOf ?? '2026-12-25', items: [
        CashItem(id: 'c1', label: '活期存款', kind: CashKind.bank, amount: amount),
      ]);
      await CashService(db).save(s);
    }

    test('未配置现金：5 个字段全 null、hasCash=false，既有数字不变', () async {
      final s = await q.snapshot();
      expect(s.hasCash, isFalse);
      expect(s.cashBalance, isNull);
      expect(s.totalAssets, isNull);
      expect(s.positionRatio, isNull);
      expect(s.cashRatio, isNull);
      expect(s.cashAsOf, isNull);
      expect(s.marketValue, closeTo(67000, 1e-9));
      expect(s.investCost, closeTo(65000, 1e-9));
      expect(s.todayPnl, closeTo(2000, 1e-9));
    });

    test('有现金（合成值）：总资产 / 仓位比例 / 现金比例 / cashAsOf 正确', () async {
      await putCash(db, 33000, asOf: '2026-12-25');
      final s = await q.snapshot();
      expect(s.hasCash, isTrue);
      expect(s.cashBalance, closeTo(33000, 1e-9));
      expect(s.totalAssets, closeTo(100000, 1e-9));
      expect(s.totalAssets, closeTo(s.marketValue + s.cashBalance!, 0.01));
      expect(s.positionRatio, closeTo(0.67, 1e-9));
      expect(s.cashRatio, closeTo(0.33, 1e-9));
      expect(s.positionRatio! + s.cashRatio!, closeTo(1, 1e-6));
      expect(s.cashAsOf, '2026-12-25');
      // 既有字段口径不变：marketValue 仍只含场内持仓
      expect(s.marketValue, closeTo(67000, 1e-9));
      expect(s.investCost, closeTo(65000, 1e-9));
      expect(s.todayPnl, closeTo(2000, 1e-9));
    });

    test('总资产为 0：两项比率为 null，但 cashBalance / totalAssets / cashAsOf 仍返回', () async {
      final empty = AppDatabase.memory();
      addTearDown(empty.close);
      await CashService(empty).save(CashSettings(asOf: '2026-12-25', items: const [
        CashItem(id: 'c1', label: '活期存款', kind: CashKind.bank, amount: 0),
      ]));
      // 空库没有持仓日 → snapshot() 走 _emptySnapshot（无现金字段）；造一个零市值持仓日。
      await empty.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
      await empty.customStatement(
          "INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (1, '2026-12-25', 0, 0, 0)");
      final s = await PortfolioQueries(empty).snapshot();
      expect(s.asOf, '2026-12-25');
      expect(s.cashBalance, 0);
      expect(s.totalAssets, 0);
      expect(s.positionRatio, isNull);
      expect(s.cashRatio, isNull);
      expect(s.cashAsOf, '2026-12-25');
    });

    test('load / snapshot 轻量路径都带现金字段；changes / history / health 值不受影响', () async {
      final before = await q.load();
      await putCash(db, 33000, asOf: '2026-12-25');
      final after = await q.load();
      final light = await q.snapshot();
      expect(after.snapshot.cashBalance, closeTo(33000, 1e-9));
      expect(light.cashBalance, closeTo(33000, 1e-9));
      expect(light.totalAssets, closeTo(after.snapshot.totalAssets!, 1e-9));
      expect(light.positionRatio, closeTo(after.snapshot.positionRatio!, 1e-9));
      expect(light.cashRatio, closeTo(after.snapshot.cashRatio!, 1e-9));

      // 既有口径完全不变
      expect(after.snapshot.marketValue, closeTo(before.snapshot.marketValue, 1e-9));
      expect(after.snapshot.investCost, closeTo(before.snapshot.investCost, 1e-9));
      expect(after.snapshot.todayPnl, closeTo(before.snapshot.todayPnl!, 1e-9));
      expect(after.snapshot.cumulativeTotalPnl, closeTo(before.snapshot.cumulativeTotalPnl!, 1e-9));
      expect(after.snapshot.hhi, closeTo(before.snapshot.hhi, 1e-9));
      expect(after.changes.todayPnl, closeTo(before.changes.todayPnl!, 1e-9));
      expect(after.changes.watchItems.length, before.changes.watchItems.length);
      expect(after.health.goodCount, before.health.goodCount);
      expect(after.health.checks.map((c) => c.level).toList(), before.health.checks.map((c) => c.level).toList());
      expect(after.history.maxDrawdown, closeTo(before.history.maxDrawdown!, 1e-9));
      expect(after.history.periodReturn, closeTo(before.history.periodReturn!, 1e-9));
      expect(after.history.points.length, before.history.points.length);
    });

    test('损坏的现金 JSON：snapshot 正常返回且现金字段全 null，不覆盖原值', () async {
      await db.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('portfolio.cash', '{bad json') "
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      );
      final s = await q.snapshot();
      expect(s.hasCash, isFalse);
      expect(s.cashBalance, isNull);
      expect(s.totalAssets, isNull);
      expect(s.positionRatio, isNull);
      expect(s.cashAsOf, isNull);
      expect(s.marketValue, closeTo(67000, 1e-9));
      final rows = await db.customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.cash'").get();
      expect(rows.first.data['value'], '{bad json', reason: '读取不覆盖原值');
    });

    test('空明细设置（items 为空）等同未配置：字段全 null', () async {
      await CashService(db).save(const CashSettings(asOf: '2026-12-25'));
      final s = await q.snapshot();
      expect(s.hasCash, isFalse);
      expect(s.cashBalance, isNull);
      expect(s.totalAssets, isNull);
    });
  });

  group('健康度·估值分位（v0.9.1）', () {
    late AppDatabase vdb;
    setUp(() async {
      vdb = AppDatabase.memory();
      await _seedValuationBase(vdb);
    });
    tearDown(() async => vdb.close());

    Future<PortfolioCheck> valuationCheck() async =>
        (await PortfolioQueries(vdb).health()).checks.firstWhere((c) => c.key == 'valuation');

    test('良好：取各指数最新一条估值，空值按公式合成，按 valuation_name 兜底，市值加权', () async {
      await _val(vdb, '沪深300', '2026-12-01', ratio: 0.4);
      await _val(vdb, '沪深300', '2026-12-20', ratio: 0.6); // 最新一条生效
      // 中证500 持仓的 index_name 与估值表名不同 → 经 dim_indices.valuation_name 兜底；
      // 低估比例为空 → 按 (1−0.3 + 0.12/0.3 + 80/100)/3 = 0.6333… 合成
      await _val(vdb, '中证500指数', '2026-12-20', pe: 0.3, roe: 0.12, prosperity: 80);
      final c = await valuationCheck();
      // (0.6×20000 + 0.6333×60000) / 80000 = 0.625
      expect(c.level, PortfolioLevel.good);
      expect(c.valueText, 'V 0.63（2/3 只有估值）');
      expect(c.title, '估值分位');
      expect(c.ruleText, contains('≥ 0.50 良好'));
      expect(c.ruleText, contains('≥ 0.30 留意'));
      expect(c.ruleText, contains('< 0.30 预警'));
      expect(c.target, PortfolioTarget.dataPage);
    });

    test('留意：加权 V 在 [0.30, 0.50)；建议动作含 valuation 文案', () async {
      await _val(vdb, '沪深300', '2026-12-20', ratio: 0.2);
      await _val(vdb, '中证500', '2026-12-20', ratio: 0.4);
      final h = await PortfolioQueries(vdb).health();
      final c = h.checks.firstWhere((x) => x.key == 'valuation');
      // (0.2×20000 + 0.4×60000) / 80000 = 0.35
      expect(c.level, PortfolioLevel.watch);
      expect(c.valueText, 'V 0.35（2/3 只有估值）');
      final s = h.suggestions.firstWhere((x) => x.text.contains('估值加权'));
      expect(s.text, '估值加权 V=0.35 偏高（2/3 只有估值），去核对或补录估值');
      expect(s.target, PortfolioTarget.dataPage);
    });

    test('预警：加权 V < 0.30', () async {
      await _val(vdb, '沪深300', '2026-12-20', ratio: 0.1);
      await _val(vdb, '中证500', '2026-12-20', ratio: 0.2);
      final c = await valuationCheck();
      // (0.1×20000 + 0.2×60000) / 80000 = 0.175 → 两位小数 0.17（IEEE 754 略小于 0.175）
      expect(c.level, PortfolioLevel.alert);
      expect(c.valueText, 'V 0.17（2/3 只有估值）');
    });

    test('阈值可被 app_meta 覆盖（valuationGood / valuationWatch）+ toJson 往返', () async {
      await _val(vdb, '沪深300', '2026-12-20', ratio: 0.6);
      await _val(vdb, '中证500', '2026-12-20', ratio: 0.6333);
      // 默认 V=0.625 为良好；收紧到 0.9 / 0.7 后变预警
      await vdb.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('portfolio.health_rules', '{\"valuationGood\": 0.9, \"valuationWatch\": 0.7}')",
      );
      final c = await valuationCheck();
      expect(c.level, PortfolioLevel.alert);
      expect(c.ruleText, contains('≥ 0.90 良好'));
      expect(c.ruleText, contains('≥ 0.70 留意'));
      expect(c.ruleText, contains('< 0.70 预警'));
      final r = PortfolioRules.fromJson(const {'valuationGood': 0.9, 'valuationWatch': 0.7});
      expect(r.valuationGood, 0.9);
      expect(r.valuationWatch, 0.7);
      expect(r.toJson().keys, containsAll(['valuationGood', 'valuationWatch', 'indexCoverageGood']));
      final back = PortfolioRules.fromJson(r.toJson());
      expect(back.valuationGood, 0.9);
      expect(back.valuationWatch, 0.7);
      expect(back.top1Good, PortfolioRules.defaults.top1Good);
      expect(back.historyStart, '2022-01-04');
      expect(PortfolioRules.defaults.valuationGood, 0.5);
      expect(PortfolioRules.defaults.valuationWatch, 0.3);
    });

    test('v1.1 估值口径：auto_v2 取新分位 V_auto；切 legacy 按旧列/旧公式；与管线同一 resolveValuationLowRate', () async {
      await vdb.customStatement(
        "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, pe_pb_pct, roe, prosperity, pe_pct, pb_pct, source) "
        "VALUES ('沪深300', '2026-12-20', 0.2, 0.4, 0.15, 40, 0.2, 0.4, 'manual')",
      );
      await _val(vdb, '中证500指数', '2026-12-20', ratio: 0.2);
      // auto_v2：沪深300 V_auto = 0.5625×0.8 + 0.4375×0.6 = 0.7125；(0.7125×2万 + 0.2×6万)/8万 = 0.328125 → 0.33
      var c = await valuationCheck();
      expect(c.valueText, contains('V 0.33'));
      expect(c.level, PortfolioLevel.watch);
      await ValuationAlgoSetting.write(vdb, ValuationAlgo.legacy);
      // legacy：沪深300 取 lowRate 0.2（优先于旧公式）；(0.2×2万 + 0.2×6万)/8万 = 0.20 → 预警
      c = await valuationCheck();
      expect(c.valueText, contains('V 0.20'));
      expect(c.level, PortfolioLevel.alert);
    });

    test('待补数据：绑定但无估值记录 / 未绑定任何指数', () async {
      final c = await valuationCheck();
      expect(c.level, PortfolioLevel.missing);
      expect(c.valueText, '已绑定 2 只，其中 0 只有估值记录');
      expect(c.detail, contains('还没有估值记录'));
      expect(c.target, PortfolioTarget.dataPage);

      final db2 = AppDatabase.memory();
      addTearDown(db2.close);
      await _seedUnlinked(db2);
      final c2 = (await PortfolioQueries(db2).health()).checks.firstWhere((x) => x.key == 'valuation');
      expect(c2.level, PortfolioLevel.missing);
      expect(c2.valueText, '已绑定 0 只，其中 0 只有估值记录');
      expect(c2.detail, contains('还没有给持仓绑定对应指数'));
      expect(c2.ruleText, contains('0.50'));
    });
  });

  group('分类与目标（v0.9.2，任务 1.4 / 1.5）', () {
    Future<void> writeTaxonomy(AppDatabase db, String raw) => db.customStatement(
          "INSERT INTO app_meta (key, value) VALUES ('portfolio.taxonomy', ?) "
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [raw],
        );

    // 种子 3 只：510001 乙基金（市值 3.1 万，已绑沪深300）、600001 甲股（2.1 万）、601001 丙股（1.5 万），合计 6.7 万。
    // 给 510001 → 宽基（目标 40%、实测 46.27% → +6.27 → 留意）、600001 → 医药（目标 20%、实测 31.34% → +11.34 → 预警）、
    // 601001 不归类（未分类 22.39%）。
    const settingsJson = '{"version":1,"tolerancePp":5.0,"tags":['
        '{"id":"tag-wide","name":"宽基","targetPct":40.0},'
        '{"id":"tag-med","name":"医药","targetPct":20.0},'
        '{"id":"tag-cons","name":"消费"}'
        '],"assignments":{"510001":"tag-wide","600001":"tag-med"}}';

    test('无 taxonomy：hasTaxonomy=false、tags 空、健康度仍 9 项且字段与现状一致', () async {
      final alloc = await q.allocation();
      expect(alloc.hasTaxonomy, isFalse);
      expect(alloc.tags, isEmpty);
      expect(alloc.targetTotalPct, 0);
      final h = await q.health();
      expect(h.checks.length, 9);
      expect(h.checks.any((c) => c.key == 'targets'), isFalse);
      final rows = await q.holdings();
      expect(rows.every((r) => r.tagId == null && r.tagName == null), isTrue);
    });

    test('配置标签后：HoldingRow 带 tagId/tagName，alloc.tags 按市值降序且含未分类项', () async {
      await writeTaxonomy(db, settingsJson);
      final rows = await q.holdings();
      final byCode = {for (final r in rows) r.code: r};
      expect(byCode['510001']!.tagId, 'tag-wide');
      expect(byCode['510001']!.tagName, '宽基');
      expect(byCode['600001']!.tagId, 'tag-med');
      expect(byCode['601001']!.tagId, isNull);
      expect(byCode['601001']!.tagName, isNull);

      final alloc = await q.allocation();
      expect(alloc.hasTaxonomy, isTrue);
      expect(alloc.targetTotalPct, 60.0);
      // 市值降序：宽基 3.1 万 > 医药 2.1 万 > 未分类 1.5 万 > 消费 0。
      expect(alloc.tags.map((t) => t.tagId).toList(), ['tag-wide', 'tag-med', kUnclassifiedTagId, 'tag-cons']);
      final wide = alloc.tags.first;
      expect(wide.marketValue, closeTo(31000, 1e-9));
      expect(wide.weight, closeTo(31000 / 67000, 1e-9));
      expect(wide.level, TargetDeviationLevel.watch); // +6.27pp > 5、≤ 10
      final med = alloc.tags.firstWhere((t) => t.tagId == 'tag-med');
      expect(med.level, TargetDeviationLevel.alert); // +11.34pp > 10
      final un = alloc.tags.firstWhere((t) => t.tagId == kUnclassifiedTagId);
      expect(un.count, 1);
      expect(un.marketValue, closeTo(15000, 1e-9));
      expect(un.level, TargetDeviationLevel.missing);
      final cons = alloc.tags.firstWhere((t) => t.tagId == 'tag-cons');
      expect(cons.count, 0);
      expect(cons.marketValue, 0);
      // 守恒：各标签 + 未分类之和 ≈ 总市值。
      final sum = alloc.tags.fold<double>(0, (s, t) => s + t.marketValue);
      expect((sum - alloc.total).abs(), lessThanOrEqualTo(0.01));
      // 既有维度不受影响。
      expect(alloc.types.map((t) => t.label), ['股票', '基金']);
      expect(alloc.indexes.single.indexName, '沪深300');
    });

    test('健康度追加 targets 项：level=最差（预警）、detail 每标签一行、target=taxonomy、建议在末尾', () async {
      await writeTaxonomy(db, settingsJson);
      final h = await q.health();
      expect(h.checks.length, 10);
      final targets = h.checks.firstWhere((c) => c.key == 'targets');
      expect(targets.title, '目标偏离');
      expect(targets.level, PortfolioLevel.alert);
      expect(targets.target, PortfolioTarget.taxonomy);
      expect(targets.valueText, contains('医药'));
      expect(targets.valueText, contains('超配'));
      expect(targets.detail, isNotNull);
      final lines = targets.detail!.split('\n');
      expect(lines.length, 2); // 只有设了目标的 2 个标签
      expect(lines.any((l) => l.startsWith('宽基 · 实际 46.3% / 目标 40.0%')), isTrue);
      expect(lines.any((l) => l.startsWith('医药 · 实际 31.3% / 目标 20.0%')), isTrue);
      expect(targets.ruleText, contains('容差'));
      // 新检查项排在第 10 位（actionSignal 之后），既有 9 项顺序不动。
      expect(h.checks.map((c) => c.key).toList().indexOf('actionSignal'), 8);
      expect(h.checks.map((c) => c.key).toList().indexOf('targets'), 9);
      // 建议：既有建议不变，追加一条目标偏离建议在末尾。
      expect(h.suggestions.last.target, PortfolioTarget.taxonomy);
      expect(h.suggestions.last.text, contains('医药 超配'));
      expect(h.suggestions.last.text, contains('宽基 超配'));
      expect(h.suggestions.last.text, isNot(contains('买入')));
      expect(h.suggestions.last.text, isNot(contains('卖出')));
    });

    test('有目标但全部达标 → targets=良好，不出现目标偏离建议', () async {
      // 三只全归宽基：实际 100%，目标 100% → 偏离 0 ≤ 容差 5 → 良好。
      await writeTaxonomy(
        db,
        '{"version":1,"tags":[{"id":"tag-wide","name":"宽基","targetPct":100.0}],'
        '"assignments":{"510001":"tag-wide","600001":"tag-wide","601001":"tag-wide"}}',
      );
      // 全部持仓已归类：未分类项恒列（0 值、排末尾），不参与偏离、不影响 targets 档位。
      final alloc = await q.allocation();
      expect(alloc.tags.last.tagId, kUnclassifiedTagId);
      expect(alloc.tags.last.weight, 0);
      expect(alloc.tags.last.count, 0);
      final h = await q.health();
      final targets = h.checks.firstWhere((c) => c.key == 'targets');
      expect(targets.level, PortfolioLevel.good);
      expect(h.suggestions.any((s) => s.target == PortfolioTarget.taxonomy), isFalse);
    });

    test('有标签但无目标：不追加 targets 项（健康度仍 9 项），alloc.tags 仍可用', () async {
      await writeTaxonomy(
        db,
        '{"version":1,"tags":[{"id":"tag-wide","name":"宽基"}],"assignments":{"510001":"tag-wide"}}',
      );
      final alloc = await q.allocation();
      expect(alloc.hasTaxonomy, isTrue);
      expect(alloc.tags, isNotEmpty);
      final h = await q.health();
      expect(h.checks.length, 9);
      expect(h.checks.any((c) => c.key == 'targets'), isFalse);
    });

    test('坏 JSON：回落空设置，组合页正常返回，原值不被覆盖', () async {
      await writeTaxonomy(db, '{bad json');
      final alloc = await q.allocation();
      expect(alloc.hasTaxonomy, isFalse);
      expect(alloc.tags, isEmpty);
      final h = await q.health();
      expect(h.checks.length, 9);
      final rows = await q.holdings();
      expect(rows.every((r) => r.tagId == null), isTrue);
      final raw = await db
          .customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.taxonomy'")
          .get();
      expect(raw.first.data['value'], '{bad json');
    });

    test('空持仓：有目标也不加 targets 项', () async {
      final db2 = AppDatabase.memory();
      addTearDown(db2.close);
      await db2.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('portfolio.taxonomy', ?)",
        [
          '{"version":1,"tags":[{"id":"tag-a","name":"宽基","targetPct":50.0}],"assignments":{}}',
        ],
      );
      final h2 = await PortfolioQueries(db2).health();
      expect(h2.checks.any((c) => c.key == 'targets'), isFalse);
    });

    test('snapshot() 保持轻量：不因 taxonomy 改变既有快照字段', () async {
      final before = await q.snapshot();
      await writeTaxonomy(db, settingsJson);
      final after = await q.snapshot();
      expect(after.marketValue, before.marketValue);
      expect(after.holdingsCount, before.holdingsCount);
      expect(after.top1Weight, before.top1Weight);
      expect(after.todayPnl, before.todayPnl);
    });
  });
}

/// 估值分位用例：510001 沪深300ETF（市值 2 万）/ 510002 中证500ETF（市值 6 万，index_name=中证500，
/// 估值表里用 valuation_name「中证500指数」）/ 600001 甲股（未绑定，市值 2 万）。
/// 合计 10 万，仅前两只计入估值加权 → 权重 2.5 万 : 7.5 万 = 1 : 3。
Future<void> _seedValuationBase(AppDatabase db) async {
  await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name, is_active, is_invested) "
      "VALUES ('510001', '沪深300ETF', '基金', '场内', '沪深300', 1, 1), "
      "('510002', '中证500ETF', '基金', '场内', '中证500', 1, 1), "
      "('600001', '甲股', '股票', '场内', NULL, 1, 1)");
  await db.customStatement(
      "INSERT INTO dim_indices (code, name, valuation_name, invest_type) "
      "VALUES ('000300', '沪深300', '沪深300', '指数'), ('000905', '中证500', '中证500指数', '指数')");
  await db.customStatement(
      "INSERT INTO dim_accounts (id, holder, channel, code) VALUES "
      "(1, '我', '示例券商', '510001'), (2, '我', '示例券商', '510002'), (3, '我', '示例券商', '600001')");
  await db.customStatement(
      "INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES "
      "(1, '2026-12-25', 1000, 20000, 20000), (2, '2026-12-25', 2000, 60000, 60000), (3, '2026-12-25', 500, 20000, 20000)");
}

Future<void> _val(AppDatabase db, String name, String date,
        {double? ratio, double? pe, double? roe, double? prosperity}) =>
    db.customStatement(
      'INSERT INTO fact_valuations (index_name, date, undervalue_ratio, pe_pb_pct, roe, prosperity) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [name, date, ratio, pe, roe, prosperity],
    );

/// 仅一只未绑定指数的持仓（无 dim_indices、无估值记录）。
Future<void> _seedUnlinked(AppDatabase db) async {
  await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) "
      "VALUES ('600001', '甲股', '股票', '场内', 1, 1)");
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
  await db.customStatement(
      "INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) "
      "VALUES (1, '2026-12-25', 500, 20000, 20000)");
}
