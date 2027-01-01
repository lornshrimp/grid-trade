// v1.0.2 人工试用反馈 ②③：决策→明细里的建底仓三档表（低 / 中 / 高），以及「需调整」「建底仓」标签不再上下摞叠遮挡。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/dashboard_page.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

const _payload = '{"basePositionPrice": 11.2, "downBasePositionPrice": 9.806, "upBasePositionPrice": 13.45, '
    '"downBuildQty": 2000, "upBuildQty": 1500, "latestReturnRate": 0.05, "annualizedReturn": 0.1}';

Future<void> _seed(AppDatabase db) async {
  await db.customStatement(
    "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('600001', '甲股', '股票', '场内', 1, 1)",
  );
  await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('600001', '2026-12-25', 'buy', 100, -1000, 'k1', 'tr-1')");
  for (final d in ['2026-12-24', '2026-12-25']) {
    await db.customStatement(
      'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
      "VALUES ('600001', ?, 11, 11, 11, 11, 11, 11, 1)",
      [d],
    );
  }
  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-24', 1), ('2026-12-25', 1)");
  await db.customStatement(
    'INSERT INTO fact_decision_daily (code, date, up_step, down_step, buy_order_qty, sell_order_qty, '
    'invest_amount, available_invest_amount, available_position, build_base_flag, build_base_qty, build_base_amount, '
    'adjust_flag, payload_json) '
    "VALUES ('600001', '2026-12-25', 0.05, -0.04, 200, 0, 10000, 8000, 0.3, 1, 2000, 62187, 1, ?)",
    [_payload],
  );
}

Future<AppController> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1500, 1100);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final db = AppDatabase.memory();
  addTearDown(db.close);
  await _seed(db);
  final c = AppController(db);
  await tester.pumpWidget(MaterialApp(home: DashboardPage(controller: c)));
  await _settle(tester);
  return c;
}

void main() {
  testWidgets('建底仓三档表：低/中/高 各自的价格与数量 + 建底仓金额合计', (tester) async {
    await _pump(tester);

    expect(find.text('建底仓三档（低 / 中 / 高）'), findsOneWidget);
    expect(find.text('1 只'), findsOneWidget);
    final table = find.byKey(const Key('base-position-table'));
    expect(table, findsOneWidget);
    Finder inTable(String t) => find.descendant(of: table, matching: find.text(t));

    for (final h in ['低档·下浮价', '低档·量', '中档·基准价', '中档·量', '高档·上浮价', '高档·量', '建底仓金额合计']) {
      expect(inTable(h), findsOneWidget, reason: '表头 $h');
    }
    // 价格（3 位小数）与数量（千分位）
    expect(inTable('9.806'), findsOneWidget, reason: '低档 = 下浮建底仓价');
    expect(inTable('11.200'), findsOneWidget, reason: '中档 = 建底仓基准价');
    expect(inTable('13.450'), findsOneWidget, reason: '高档 = 上浮建底仓价');
    expect(inTable('2,000'), findsNWidgets(2), reason: '低档量 + 中档量');
    expect(inTable('1,500'), findsOneWidget, reason: '高档量');
    expect(inTable('¥62,187.00'), findsOneWidget, reason: '金额合计取决策表的建底仓金额');
  });

  testWidgets('标签列：「需调整」与「建底仓」横向并排在同一行，不再上下摞叠被裁切', (tester) async {
    await _pump(tester);

    final adjust = find.text('需调整');
    final base = find.text('建底仓');
    expect(adjust, findsOneWidget);
    expect(base, findsOneWidget);

    final r1 = tester.getRect(adjust);
    final r2 = tester.getRect(base);
    expect((r1.center.dy - r2.center.dy).abs() <= 1.0, isTrue,
        reason: '两个标签在同一水平线上（dy ${r1.center.dy} vs ${r2.center.dy}）');
    expect(r2.left, greaterThanOrEqualTo(r1.right), reason: '并排：建底仓在需调整右侧');
    // 徽标完整露出：文字高度大于 0 且两枚徽标各占一行内的高度
    expect(r1.height, greaterThan(8));
    expect(r2.height, greaterThan(8));
  });

  testWidgets('行详情弹窗：建底仓三档逐行给出「价 × 量 ≈ 金额」与合计', (tester) async {
    await _pump(tester);

    final cell = find.descendant(of: find.byType(DataTable).first, matching: find.text('甲股'));
    await tester.ensureVisible(cell);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(cell);
    await _settle(tester);

    // 数字明细默认折叠：展开后看建底仓三档
    await tester.tap(find.text('数字明细（阈值与中间值）'));
    await _settle(tester);

    expect(find.text('建底仓 · 低档（下浮）'), findsOneWidget);
    expect(find.text('建底仓 · 中档（基准）'), findsOneWidget);
    expect(find.text('建底仓 · 高档（上浮）'), findsOneWidget);
    expect(find.text('9.806 × 2,000 股 ≈ ¥19,612.00'), findsOneWidget);
    expect(find.text('11.200 × 2,000 股 ≈ ¥22,400.00'), findsOneWidget);
    expect(find.text('13.450 × 1,500 股 ≈ ¥20,175.00'), findsOneWidget);
    expect(find.text('¥62,187.00'), findsWidgets);
  });

  testWidgets('被忽略的持仓（不取行情）不出现在决策明细的「追踪中但暂无决策」清单里', (tester) async {
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    // 再记一只已持仓、但被列进「忽略的证券代码」的品种（如场外货币基金）：不取行情、无决策
    await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('940018', '某货币基金', '基金', '场外', 1, 1)",
    );
    await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('940018', '2026-12-25', 'buy', 10000, -10000, 'k2', 'tr-1')",
    );
    await TradeAutoSyncService(db).saveSettings(const TradeAutoSyncSettings(excludedCodes: {'940018'}));

    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DashboardPage(controller: c)));
    await _settle(tester);

    // 正常标的在表里；被忽略的不在表里，也不在「追踪中但暂无决策」清单里
    expect(find.text('甲股'), findsWidgets);
    expect(find.textContaining('940018'), findsNothing);
    expect(find.textContaining('暂无决策的标的'), findsNothing);
    // 追踪口径已经是过滤后的 1 只（持仓 1 · 手动 0）
    expect(find.textContaining('追踪 1 只'), findsWidgets);
  });

  testWidgets('决策 → 明细「采纳当前网格」：采纳后成为历史网格，当日「需调整」立刻消失，详情写出对比基准', (tester) async {
    final c = await _pump(tester);

    // 采纳前：还没有历史网格 → 标「需调整」，并有引导提示
    expect(find.text('需调整'), findsOneWidget);
    expect(find.textContaining('还没有历史网格'), findsOneWidget);

    // 点「采纳当前网格」→ 确认弹窗（生效日 + 备注）
    await tester.tap(find.byKey(const Key('decision-adopt-grid')));
    await _settle(tester);
    expect(find.text('采纳当前网格'), findsWidgets);
    expect(find.textContaining('生效日：2026-12-25'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('adopt-grid-note')), '按建议调完');
    await tester.tap(find.byKey(const Key('adopt-grid-confirm')));
    await _settle(tester);

    // 数据层：生成已采纳版本；决策行 adjust_flag 由 1 → 0
    final vs = await c.suggestions.versions();
    expect(vs.length, 1);
    expect(vs.first.status, 'adopted');
    expect(vs.first.effectiveDate, '2026-12-25');
    expect(vs.first.note, '按建议调完');
    final dec = await _decisionRow(c);
    expect(dec.adjustFlag, isFalse, reason: '与刚采纳的网格一致 → 不再需调整');

    // 界面：刷新后「需调整」标签消失，「建底仓」还在；提示改为对比基准
    expect(find.text('需调整'), findsNothing);
    expect(find.text('建底仓'), findsOneWidget);
    expect(find.textContaining('对比基准：历史网格 v1（生效日 2026-12-25）'), findsOneWidget);

    // 点开行详情：数字明细里「对比基准」写明与 v1 一致
    final cell = find.descendant(of: find.byType(DataTable).first, matching: find.text('甲股'));
    await tester.ensureVisible(cell);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(cell);
    await _settle(tester);
    await tester.tap(find.text('数字明细（阈值与中间值）'));
    await _settle(tester);
    expect(find.text('对比基准'), findsOneWidget);
    expect(find.text('与历史网格 v1（2026-12-25）一致'), findsOneWidget);
  });
}

Future<FactDecisionDailyData> _decisionRow(AppController c) async {
  final rows = await c.db.select(c.db.factDecisionDaily).get();
  return rows.firstWhere((r) => r.code == '600001');
}
