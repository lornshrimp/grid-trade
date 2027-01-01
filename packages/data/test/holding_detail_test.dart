// v1.0 任务 4.1：PortfolioQueries.holdingDetail(code)（最近 10 笔流水 / 近 60 日成本线 / 今日网格区间）
// 与 TradeLedgerQueries.recent(code:) 可选代码过滤。
import 'package:data/data.dart';
import 'package:test/test.dart';

/// 3 只持仓：
///  - 600001：跨 2 个账户，持仓日 12-22..12-25（有成本线），有决策 + 阈值 + 收盘价 + 12 笔流水（验证只取 10 笔）；
///  - 510001：有决策、缺阈值 → 说明原因；
///  - 601001：无决策 → 说明原因。
Future<void> _seed(AppDatabase db) async {
  Future<void> ins(String code, String name, String type) => db.customStatement(
        'INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES (?, ?, ?, ?, 1, 1)',
        [code, name, type, '场内'],
      );
  await ins('600001', '甲股', '股票');
  await ins('510001', '乙基金', '基金');
  await ins('601001', '丙股', '股票');

  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (2, '我', '另一券商', '600001')");
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (3, '我', '示例券商', '510001')");
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (4, '我', '示例券商', '601001')");

  Future<void> pos(int account, String date, double qty, double cost, double? bal) => db.customStatement(
        'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (?, ?, ?, ?, ?)',
        [account, date, qty, cost, bal],
      );
  // 600001：两个账户合并，单位成本随日期变化（12-22: 20/1=20；12-23: (20+10)/(1+0.5)=20；12-25: 33/2=16.5）
  await pos(1, '2026-12-22', 1000, 20000, 21000);
  await pos(1, '2026-12-23', 1000, 20000, 20500);
  await pos(2, '2026-12-23', 500, 10000, 10250);
  await pos(1, '2026-12-24', 1000, 20000, 22000);
  await pos(2, '2026-12-24', 500, 10000, 11000);
  await pos(1, '2026-12-25', 1000, 20000, 21500);
  await pos(2, '2026-12-25', 1000, 13000, 13000);
  // 510001 / 601001：最新日持仓
  await pos(3, '2026-12-25', 2000, 30000, 31000);
  await pos(4, '2026-12-25', 500, 15000, 15000);

  // 600001：12 笔流水（12-14..12-25 每日一笔），应只返回最近 10 笔、按日期倒序
  for (var i = 0; i < 12; i++) {
    final d = '2026-12-${(14 + i).toString().padLeft(2, '0')}';
    await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('600001', ?, 'buy', 100, -1000, ?, 'jt-1')",
      [d, 'k-600001-$i'],
    );
  }
  // 510001 一笔手工流水
  await db.customStatement(
    'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
    "VALUES ('510001', '2026-12-25', 'buy', 2000, -30000, 'k-510001', 'manual-1')",
  );

  // 行情（原始收盘价）
  Future<void> quote(String code, String date, double raw) => db.customStatement(
        'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)',
        [code, date, raw, raw, raw, raw, raw, raw],
      );
  await quote('600001', '2026-12-22', 21);
  await quote('600001', '2026-12-25', 20);
  // 12-23 与 12-24 故意缺行情 → 成本线仍有点，price 为 null

  // 600001：有决策 + 阈值；510001：只有决策没有阈值；601001：没有决策
  await db.customStatement(
    '''INSERT INTO fact_decision_daily (code, date, up_step, down_step, payload_json) VALUES
       ('600001', '2026-12-25', 0.05, -0.04, '{"basePositionPrice": 19.5}'),
       ('510001', '2026-12-25', 0.05, -0.05, NULL)''',
  );
  await db.customStatement(
    "INSERT INTO fact_threshold_daily (code, date, undervalue_ratio) VALUES ('600001', '2026-12-25', 0.4)",
  );
}

void main() {
  late AppDatabase db;
  late PortfolioQueries q;

  setUp(() async {
    db = AppDatabase.memory();
    q = PortfolioQueries(db);
    await _seed(db);
  });

  tearDown(() async => db.close());

  test('holdingDetail：持仓行 + 最近 10 笔流水（日期倒序、含来源）', () async {
    final d = await q.holdingDetail('600001');
    expect(d, isNotNull);
    expect(d!.asOf, '2026-12-25');
    expect(d.row.code, '600001');
    expect(d.row.qty, closeTo(2000, 1e-9));
    expect(d.row.accountCount, 2);
    expect(d.row.investCost, closeTo(33000, 1e-9));
    expect(d.row.marketValue, closeTo(34500, 1e-9));
    expect(d.recentTrades, hasLength(10));
    expect(d.recentTrades.first.trade.date, '2026-12-25');
    expect(d.recentTrades.last.trade.date, '2026-12-16');
    expect(d.recentTrades.every((t) => t.trade.code == '600001'), isTrue);
    expect(d.recentTrades.first.sourceLabel, '交割单');
  });

  test('holdingDetail：近 60 日成本线（跨账户汇总、日期升序、缺行情点 price 为 null）', () async {
    final d = (await q.holdingDetail('600001'))!;
    expect(d.costLine.map((p) => p.date), ['2026-12-22', '2026-12-23', '2026-12-24', '2026-12-25']);
    expect(d.costLine[0].cost, closeTo(20, 1e-9));
    expect(d.costLine[1].cost, closeTo(20, 1e-9));
    expect(d.costLine[3].cost, closeTo(16.5, 1e-9));
    expect(d.costLine[0].price, closeTo(21, 1e-9));
    expect(d.costLine[1].price, isNull);
    expect(d.costLine[2].price, isNull);
    expect(d.costLine[3].price, closeTo(20, 1e-9));
  });

  test('holdingDetail：今日网格区间（参考买入价 / 卖出价 / 建底仓基准价）', () async {
    final g = (await q.holdingDetail('600001'))!.gridRange;
    expect(g.hasData, isTrue);
    expect(g.date, '2026-12-25');
    expect(g.close, closeTo(20, 1e-9));
    expect(g.buyPrice, closeTo(20 * 0.96, 1e-9));
    expect(g.sellPrice, closeTo(20 * 1.05, 1e-9));
    expect(g.buildBasePrice, closeTo(19.5, 1e-9));
    expect(g.missingReason, isNull);
  });

  test('holdingDetail：缺阈值 / 缺决策给原因；代码不在持仓返回 null', () async {
    final noThr = (await q.holdingDetail('510001'))!.gridRange;
    expect(noThr.date, '2026-12-25');
    expect(noThr.missingReason, contains('没有阈值数据'));
    expect(noThr.buyPrice, isNull);

    final noDec = (await q.holdingDetail('601001'))!.gridRange;
    expect(noDec.hasData, isFalse);
    expect(noDec.missingReason, contains('还没有决策数据'));

    expect(await q.holdingDetail('999999'), isNull);
    expect(await q.holdingDetail(' 600001 '), isNotNull);
  });

  test('TradeLedgerQueries.recent(code:) 只返回该代码、limit 生效、不传 code 行为不变', () async {
    final ledger = TradeLedgerQueries(db);
    final only = await ledger.recent(code: '510001');
    expect(only, hasLength(1));
    expect(only.single.trade.code, '510001');
    expect(only.single.source, TradeSource.manual);

    final top3 = await ledger.recent(code: '600001', limit: 3);
    expect(top3, hasLength(3));
    expect(top3.first.trade.date, '2026-12-25');

    final all = await ledger.recent(limit: 200);
    expect(all, hasLength(13));
  });
}
