import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:test/test.dart';

Future<void> _seedBase(AppDatabase db) async {
  await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, is_active, is_invested) VALUES ('510300', '沪深300ETF', '基金', '场内', '000300', 1, 1)");
  await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, is_active, is_invested) VALUES ('510500', '中证500ETF', '基金', '场内', '000905', 1, 0)");
  await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, is_active, is_invested) VALUES ('159915', '创业板ETF', '基金', '场内', '399006', 1, 0)");
  // 510300 持仓（自动追踪）；510500 手动添加；159915 未追踪
  await db.customStatement(
      "INSERT INTO fact_trades (code, date, trade_class, qty, price, amount, dedup_key) VALUES ('510300', '2026-01-02', '买入', 1000, 4.0, -4000, 'k1')");
  await db.customStatement("INSERT INTO tracked_instruments (code, created_at) VALUES ('510500', '2026-01-01')");
  await db.customStatement(
      "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('510300', '2026-01-04', 4, 4.1, 3.9, 4.0, 4.0, 4.0, 1)");
  await db.customStatement(
      "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('510500', '2026-01-04', 3, 3.1, 2.9, 3.0, 3.0, 3.0, 1)");
}

void main() {
  late AppDatabase db;
  late BriefQueries q;

  setUp(() async {
    db = AppDatabase.memory();
    q = BriefQueries(db);
    await _seedBase(db);
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(
          code: '510300',
          date: '2026-01-04',
          availableInvestAmount: const Value(10000),
          availablePosition: const Value(0.5),
          upStep: const Value(0.05),
          downStep: const Value(0.04),
          sellOrderQty: const Value(200),
          payloadJson: const Value('{}'),
        ));
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(
          code: '510500',
          date: '2026-01-04',
          availableInvestAmount: const Value(3000),
          availablePosition: const Value(0.2),
          upStep: const Value(0.05),
          downStep: const Value(0.05),
          buyOrderQty: const Value(100),
          buildBaseFlag: const Value(true),
          buildBaseQty: const Value(300),
          buildBaseAmount: const Value(900),
          payloadJson: const Value('{"basePositionPrice": 2.9}'),
        ));
    // 未追踪标的的决策不应进入简报
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(
          code: '159915',
          date: '2026-01-04',
          buyOrderQty: const Value(500),
          payloadJson: const Value('{}'),
        ));
  });

  tearDown(() async => db.close());

  test('简报：只含追踪标的，建底仓优先，参考价与金额按口径换算', () async {
    final s = await q.build();
    expect(s.date, '2026-01-04');
    expect(s.totalTracked, 2);
    expect(s.coveredDecisions, 2);
    expect(s.actions.map((a) => a.code), ['510500', '510300']);
    expect(s.actions[0].kind, ActionKind.buildBase);
    expect(s.actions[0].refPrice, 2.9); // 决策载荷基准价优先
    expect(s.actions[0].amount, 900); // 建底仓用决策金额
    expect(s.actions[1].kind, ActionKind.sell);
    expect(s.actions[1].refPrice, closeTo(4.2, 1e-9));
    expect(s.actions[1].amount, closeTo(840, 1e-9));
    expect(s.availableFunds, closeTo(13000, 1e-9));
    expect(s.orderTotal, closeTo(900, 1e-9));
    expect(s.fundGap, 0);
    expect(s.coverFirstN, 1);
    expect(s.sellCount, 1);
    expect(s.buildCount, 1);
  });

  test('简报：缺当日收盘价时价格为 null 并说明原因（不猜）', () async {
    await db.customStatement("DELETE FROM fact_quote_adj WHERE code = '510300'");
    final s = await q.build(date: '2026-01-04');
    final sell = s.actions.firstWhere((a) => a.code == '510300');
    expect(sell.refPrice, isNull);
    expect(sell.amount, isNull);
    expect(sell.priceNote, '缺当日收盘价，无法换算');
    // 建底仓仍可用决策基准价
    expect(s.actions.firstWhere((a) => a.code == '510500').refPrice, 2.9);
  });

  test('简报：资金不足时算缺口与可覆盖行数', () async {
    await db.customStatement("UPDATE fact_decision_daily SET available_invest_amount = 500 WHERE code = '510500'");
    final s = await q.build();
    expect(s.availableFunds, closeTo(10500, 1e-9));
    expect(s.orderTotal, closeTo(900, 1e-9));
    expect(s.fundGap, 0); // 建底仓 900 仍可覆盖
    await db.customStatement("UPDATE fact_decision_daily SET build_base_amount = 12000 WHERE code = '510500'");
    final s2 = await q.build();
    expect(s2.fundGap, closeTo(1500, 1e-9));
    expect(s2.coverFirstN, 0);
  });

  test('简报：无决策数据时为空态', () async {
    await db.customStatement('DELETE FROM fact_decision_daily');
    final s = await q.build();
    expect(s.date, isNull);
    expect(s.actions, isEmpty);
    expect(s.isEmpty, isTrue);
    expect(await q.latestDecisionDate(), isNull);
  });

  test('决策日列表倒序且可限定数量', () async {
    final dates = await q.decisionDates(limit: 5);
    expect(dates, ['2026-01-04']);
  });

  test('简报：持仓、单笔超可用备注、显示全部含无需动作', () async {
    // 510300 委托金额 840 > 可用金额 100 → 行备注提示，但不改数量
    await db.customStatement("UPDATE fact_decision_daily SET available_invest_amount = 100 WHERE code = '510300'");
    // 再追踪一只当日无动作的标的（0 股 + 非建底仓）
    await db.customStatement("DELETE FROM fact_decision_daily WHERE code = '159915'");
    await db.customStatement("INSERT INTO tracked_instruments (code, created_at) VALUES ('159915', '2026-01-01')");
    await db.customStatement(
      "INSERT INTO fact_decision_daily (code, date, buy_order_qty, sell_order_qty, payload_json) VALUES ('159915', '2026-01-04', 0, 0, '{}')",
    );

    final onlyActions = await q.build();
    expect(onlyActions.actions.map((a) => a.code), ['510500', '510300'], reason: '默认不显示无需动作的行');
    final sell = onlyActions.actions.firstWhere((a) => a.code == '510300');
    expect(sell.qty, 200, reason: '不自动改数量');
    expect(sell.note, contains('单笔超过可用金额'));
    expect(sell.holdingQty, 1000, reason: '持仓与交易流水同口径');

    final all = await q.build(includeNoAction: true);
    expect(all.actions.length, 3);
    final none = all.actions.last;
    expect(none.code, '159915');
    expect(none.kind, ActionKind.none);
    expect(none.note, '当日无需动作');
    expect(all.actionCount, 2, reason: '无需动作不计入动作条数');
  });

  test('一致性回归：简报行集合 == 决策台有动作行（代码/方向/数量）', () async {
    final s = await q.build();
    final rows = await db.customSelect(
      "SELECT code, buy_order_qty, sell_order_qty, build_base_flag FROM fact_decision_daily WHERE date = '2026-01-04'",
    ).get();
    final expected = <String>{};
    final tracked = await TrackingService(db).trackedCodes();
    for (final r in rows) {
      final code = r.read<String>('code');
      if (!tracked.contains(code)) continue;
      final buy = (r.data['buy_order_qty'] as num?)?.toDouble() ?? 0;
      final sell = (r.data['sell_order_qty'] as num?)?.toDouble() ?? 0;
      final build = ((r.data['build_base_flag'] as int?) ?? 0) == 1;
      if (build) {
        expected.add('$code|buildBase');
      } else if (sell > 0) {
        expected.add('$code|sell');
      } else if (buy > 0) {
        expected.add('$code|buy');
      }
    }
    final actual = {for (final a in s.actions) '${a.code}|${a.kind.name}'};
    expect(actual, expected);
    expect(s.actions.length, s.actionCount);
  });
}
