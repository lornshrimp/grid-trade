// v1.0 任务 4.3：组合页「今日成交」→ 数据管理流水区并预置「今日 + 来源」过滤（带过滤参数的页内跳转契约）。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/nav.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _seedPortfolio(AppDatabase db) async {
  await db.customStatement(
    "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('600001', '甲股', '股票', '场内', 1, 1)",
  );
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
  for (final e in <(String, double)>[('2026-12-24', 1100), ('2026-12-25', 1200)]) {
    await db.customStatement(
      'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (1, ?, 100, 1000, ?)',
      [e.$1, e.$2],
    );
  }
  for (final d in ['2026-12-24', '2026-12-25']) {
    await db.customStatement(
      'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
      "VALUES ('600001', ?, 12, 12, 12, 12, 12, 12, 1)",
      [d],
    );
  }
  await db.customStatement(
    'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
    "VALUES ('600001', '2026-12-24', 'buy', 100, -1000, 'k0', 'jt-1')",
  );
  await db.customStatement(
    'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
    "VALUES ('600001', '2026-12-25', 'buy', 100, -1000, 'manual-0', 'manual-0')",
  );
  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-24', 1)");
  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");
}

void main() {
  testWidgets('组合页「今日成交」可点：跳到数据管理并预置 今日 + 来源 过滤（不新增页号）', (tester) async {
    tester.view.physicalSize = const Size(1500, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedPortfolio(db);
    final c = AppController(db);
    var opened = -1;
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(key: UniqueKey(), controller: c, onOpenPage: (i) => opened = i)));
    await _settle(tester);

    final link = find.byKey(const Key('changes-trades-link'));
    await tester.ensureVisible(link);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(link);
    await _settle(tester);

    expect(opened, NavPage.data, reason: '数据管理是 NavPage.data');
    expect(c.pendingTradeFocus?.date, '2026-12-25');
    expect(c.pendingTradeFocus?.source, TradeSource.manual, reason: '当天只有一个来源时预置该来源');
    expect(c.pendingTradeFocus?.code, isNull);
  });

  testWidgets('数据管理页取走过滤：只列当天该来源的流水并显示「筛选」chip；点 ✕ 恢复全部', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedPortfolio(db);
    // 再加 2 条：12-25 交割单 1 条、12-24 手工 1 条
    await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('600001', '2026-12-25', 'buy', 100, -1000, 'k1', 'jt-1')",
    );
    await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('600001', '2026-12-24', 'buy', 100, -1000, 'manual-x', 'manual-x')",
    );
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await _settle(tester);
    expect(find.text('交易流水（最近 4 / 共 4 条）'), findsOneWidget);

    c.openTradeList(date: '2026-12-25', source: TradeSource.manual);
    await _settle(tester);
    expect(find.text('交易流水（最近 1 / 共 4 条）'), findsOneWidget);
    expect(find.byKey(const Key('trade-focus-chip')), findsOneWidget);
    expect(find.textContaining('筛选：2026-12-25'), findsOneWidget);
    // 只剩手工录入的那条（12-25 手工）
    expect(find.text('2026-12-25'), findsOneWidget);

    // 点 chip 的 ✕ 清掉预置过滤
    final del = find.descendant(of: find.byKey(const Key('trade-focus-chip')), matching: find.byType(Icon)).last;
    await tester.tap(del);
    await _settle(tester);
    expect(find.byKey(const Key('trade-focus-chip')), findsNothing);
    expect(find.text('交易流水（最近 4 / 共 4 条）'), findsOneWidget);
  });
}
