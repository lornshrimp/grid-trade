// v1.0 任务 4.2：单只持仓详情抽屉（宽屏右抽屉五块内容 / 两个跳转 / Esc 关闭 / 窄屏单测渲染）。
import 'package:data/data.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/nav.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/widgets/holding_detail_drawer.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _seed(AppDatabase db) async {
  await db.customStatement(
    "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('600001', '甲股', '股票', '场内', 1, 1)",
  );
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
  for (final e in <(String, double)>[('2026-12-23', 1100), ('2026-12-24', 1150), ('2026-12-25', 1200)]) {
    await db.customStatement(
      'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (1, ?, 100, 1000, ?)',
      [e.$1, e.$2],
    );
  }
  for (final d in ['2026-12-23', '2026-12-24', '2026-12-25']) {
    await db.customStatement(
      'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
      "VALUES ('600001', ?, 12, 12, 12, 12, 12, 12, 1)",
      [d],
    );
  }
  await db.customStatement(
    'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
    "VALUES ('600001', '2026-12-25', 'buy', 100, -1000, 'k1', 'jt-1')",
  );
  await db.customStatement(
    "INSERT INTO fact_decision_daily (code, date, up_step, down_step, payload_json) "
    """VALUES ('600001', '2026-12-25', 0.05, -0.04, '{"basePositionPrice": 11.2}')""",
  );
  await db.customStatement("INSERT INTO fact_threshold_daily (code, date, undervalue_ratio) VALUES ('600001', '2026-12-25', 0.4)");
  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");
}

Future<void> _openDrawer(WidgetTester tester, AppController c, {ValueChanged<int>? onOpen}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: PortfolioPage(key: UniqueKey(), controller: c, onOpenPage: (i) => onOpen?.call(i))));
  await _settle(tester);
  final cell = find.descendant(of: find.byType(DataTable), matching: find.text('600001')).first;
  await tester.ensureVisible(cell);
  await tester.pump(const Duration(milliseconds: 80));
  await tester.tap(cell);
  await _settle(tester);
}

void main() {
  testWidgets('抽屉五块：概览 / 最近流水 / 成本线图 / 今日网格区间 / 动作；宽屏右抽屉', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await _openDrawer(tester, c);

    expect(find.byKey(const Key('holding-drawer')), findsOneWidget);
    expect(find.byKey(const Key('drawer-overview')), findsOneWidget);
    expect(find.byKey(const Key('drawer-trades')), findsOneWidget);
    expect(find.byKey(const Key('drawer-price-chart')), findsOneWidget);
    expect(find.byKey(const Key('drawer-grid-range')), findsOneWidget);
    expect(find.byKey(const Key('drawer-actions')), findsOneWidget);

    // 概览（限定在抽屉内，页面上其他位置也有同名文字）
    final drawer = find.byKey(const Key('holding-drawer'));
    Finder inDrawer(String t) => find.descendant(of: drawer, matching: find.text(t));
    expect(inDrawer('成本价'), findsWidgets);
    expect(inDrawer('现价'), findsWidgets); // 概览标签 + 迷你图图例
    expect(inDrawer('持仓市值'), findsOneWidget);
    // 最近流水
    expect(inDrawer('最近 1 笔流水'), findsOneWidget);
    expect(inDrawer('交割单'), findsOneWidget);
    // 今日网格区间（参考买入价 12×0.96=11.52 / 卖出价 12.6 / 建底仓 11.20）
    expect(inDrawer('参考买入价'), findsOneWidget);
    expect(inDrawer('参考卖出价'), findsOneWidget);
    expect(inDrawer('建底仓基准价'), findsOneWidget);
    expect(inDrawer('11.520'), findsOneWidget);
    expect(inDrawer('12.600'), findsOneWidget);
    expect(inDrawer('11.200'), findsOneWidget);
    // 动作
    expect(find.byKey(const Key('drawer-copy-code')), findsOneWidget);
  });

  testWidgets('两个跳转：在数据管理查看 → NavPage.data（并预置代码过滤）；去决策台 → NavPage.dashboard', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    var opened = -1;
    await _openDrawer(tester, c, onOpen: (i) => opened = i);

    await tester.ensureVisible(find.byKey(const Key('drawer-open-data')));
    await tester.tap(find.byKey(const Key('drawer-open-data')));
    await _settle(tester);
    expect(find.byKey(const Key('holding-drawer')), findsNothing, reason: '抽屉关闭');
    expect(c.pendingTradeFocus?.code, '600001', reason: '预置代码过滤（数据管理页取走）');
    expect(c.pendingTradeFocus?.date, isNull);
    expect(opened, NavPage.data);

    // 重新打开 → 去决策台
    final cell = find.descendant(of: find.byType(DataTable), matching: find.text('600001')).first;
    await tester.ensureVisible(cell);
    await tester.tap(cell);
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('drawer-open-decision')));
    await tester.tap(find.byKey(const Key('drawer-open-decision')));
    await _settle(tester);
    expect(find.byKey(const Key('holding-drawer')), findsNothing);
    expect(opened, NavPage.dashboard);
    // 上一次的焦点被重新打开时清掉了
    c.takeTradeFocus();
  });

  testWidgets('Esc 关闭抽屉；关闭按钮同样关闭', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await _openDrawer(tester, c);
    expect(find.byKey(const Key('holding-drawer')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);
    expect(find.byKey(const Key('holding-drawer')), findsNothing);

    final cell = find.descendant(of: find.byType(DataTable), matching: find.text('600001')).first;
    await tester.ensureVisible(cell);
    await tester.tap(cell);
    await _settle(tester);
    await tester.tap(find.byKey(const Key('drawer-close')));
    await _settle(tester);
    expect(find.byKey(const Key('holding-drawer')), findsNothing);
  });

  testWidgets('窄屏渲染（底部 sheet 内容）：无阈值时写明原因；缺行情只画成本线', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    // 只保留成本日期（删掉行情与阈值）→ 成本线仍画、区间给原因
    await db.customStatement("DELETE FROM fact_quote_adj");
    await db.customStatement("DELETE FROM fact_threshold_daily");
    final c = AppController(db);
    final row = (await c.portfolio.holdingDetail('600001'))!.row;

    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HoldingDetailDrawer(queries: c.portfolio, row: row, asOf: '2026-12-25', narrow: true),
      ),
    ));
    await _settle(tester);

    expect(find.byKey(const Key('holding-drawer')), findsNothing, reason: '窄屏走 sheet，不出现宽屏抽屉 key');
    expect(find.byKey(const Key('drawer-grid-range')), findsOneWidget);
    expect(find.textContaining('没有阈值数据'), findsOneWidget);
    expect(find.byKey(const Key('drawer-price-chart')), findsOneWidget);
    expect(find.textContaining('缺行情：只画成本线'), findsOneWidget);
  });
}
