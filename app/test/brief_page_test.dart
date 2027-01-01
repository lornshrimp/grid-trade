import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/brief_page.dart';
import 'package:grid_trade_app/src/nav.dart';
import 'package:grid_trade_app/src/widgets/health_card.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _seed(AppDatabase db) async {
  await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('510300', '沪深300ETF', '基金', '场内', 1, 1)");
  await db.customStatement(
      "INSERT INTO fact_trades (code, date, trade_class, qty, price, amount, dedup_key) VALUES ('510300', '2026-01-02', '买入', 1000, 4.0, -4000, 'b1')");
  await db.customStatement(
      "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('510300', '2026-01-04', 4, 4.1, 3.9, 4.0, 4.0, 4.0, 1)");
  await db.customStatement(
      "INSERT INTO fact_decision_daily (code, date, available_invest_amount, available_position, up_step, down_step, sell_order_qty, payload_json) VALUES ('510300', '2026-01-04', 10000, 0.5, 0.05, 0.04, 200, '{}')");
}

void main() {
  testWidgets('盘后简报：摘要四数 + 动作清单 + 参考价口径', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final controller = AppController(db);
    await tester.pumpWidget(MaterialApp(home: BriefPage(controller: controller, onOpenPage: (_) {})));
    await _settle(tester);

    expect(find.text('盘后简报'), findsOneWidget);
    expect(find.text('动作清单'), findsOneWidget);
    expect(find.text('1 条'), findsOneWidget);
    // 可用金额 / 需投入：卖出不占资金
    expect(find.textContaining('10,000'), findsWidgets);
    expect(find.text('资金充足'), findsOneWidget);
    // 动作行：卖出 200 股，参考价 4.2
    expect(find.text('卖出'), findsOneWidget);
    expect(find.text('200'), findsOneWidget);
    expect(find.text('4.200'), findsOneWidget);
    expect(find.text('¥840.00'), findsOneWidget);
    expect(find.text('收盘价 × (1+每涨)'), findsOneWidget);
    // 无风险提示：只读、不下单
    expect(find.textContaining('只读，不会自动下单'), findsOneWidget);
  });

  testWidgets('盘后简报：无决策数据时给出空态与数据管理入口', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final controller = AppController(db);
    var opened = -1;
    await tester.pumpWidget(MaterialApp(home: BriefPage(controller: controller, onOpenPage: (i) => opened = i)));
    await _settle(tester);

    expect(find.text('还没有决策数据，无法生成盘后简报'), findsOneWidget);
    await tester.tap(find.text('去数据管理（同步并计算）'));
    expect(opened, NavPage.data);
  });

  testWidgets('数据体检卡：折叠/展开与修复入口', (tester) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.customStatement(
        "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000300', '沪深300指数', '沪深300', '指数')");
    await db.customStatement(
        "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, source) VALUES ('沪深300', '2025-01-01', 0.5, 'manual')");
    final c = AppController(db);
    HealthFix? fix;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: HealthCard(queries: c.health, initiallyExpanded: true, onFix: (f) => fix = f),
        ),
      ),
    ));
    await _settle(tester);

    expect(find.text('数据体检'), findsOneWidget);
    expect(find.text('指数估值新鲜度'), findsOneWidget);
    expect(find.textContaining('已超过 30 天'), findsOneWidget);
    await tester.tap(find.text('去填写/同步估值'));
    expect(fix, HealthFix.valuation);
  });
}
