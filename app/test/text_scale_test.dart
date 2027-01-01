// 字号三档与窄窗适配（v1.0 Wave 5，需求 9.1 / 9.4 / 9.5）。
//
// 守的是「放大字之后还能不能用」：1.0 / 1.12 / 1.26 三档 × 宽屏(1440×900) / 窄屏(400×800)，
// 组合页（KPI 卡 + 持仓表）与数据管理页（长表单 + 状态条）都不出现 RenderFlex 溢出。
// 溢出在 widget 测试里会以异常形式抛出，所以「跑完没异常」就是断言本身。

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/ui_settings.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _seed(AppDatabase db) async {
  Future<void> ins(String code, String name, String type, String? indexName) => db.customStatement(
        'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name, is_active, is_invested) '
        'VALUES (?, ?, ?, ?, ?, 1, 1)',
        [code, name, type, '场内', indexName],
      );
  await ins('600001', '甲股', '股票', null);
  await ins('510001', '乙基金', '基金', '沪深300');

  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (2, '我', '示例券商', '510001')");

  Future<void> pos(int account, String date, double qty, double cost, double bal) => db.customStatement(
        'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (?, ?, ?, ?, ?)',
        [account, date, qty, cost, bal],
      );
  await pos(1, '2026-12-25', 1000, 20000, 21000);
  await pos(2, '2026-12-25', 2000, 30000, 31000);

  Future<void> quote(String code, String date, double price) => db.customStatement(
        'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)',
        [code, date, price, price, price, price, price, price],
      );
  await quote('600001', '2026-12-25', 21);
  await quote('510001', '2026-12-25', 15.5);

  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-24', 1), ('2026-12-25', 1)");
  await db.customStatement(
      "INSERT INTO fact_decision_daily (code, date, up_step, down_step, buy_order_qty, sell_order_qty) "
      "VALUES ('600001', '2026-12-25', 0.05, -0.05, 0, 200)");
}

Widget _host(AppController c, Widget page) => UiScope(
      settings: c.ui,
      child: MaterialApp(home: page),
    );

void main() {
  for (final scale in UiSettings.kTextScales) {
    testWidgets('字号 ${(scale * 100).round()}%：组合页 KPI 卡与持仓表不溢出（1440×900）', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase.memory();
      await _seed(db);
      final c = AppController(db);
      await c.ui.setTextScale(scale);
      await tester.pumpWidget(_host(c, PortfolioPage(controller: c, onOpenPage: (_) {})));
      await _settle(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('持仓总市值（场内）'), findsWidgets);
    });

    testWidgets('字号 ${(scale * 100).round()}%：窄窗 400×800 下组合页与数据管理页不溢出', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase.memory();
      await _seed(db);
      final c = AppController(db);
      await c.ui.setTextScale(scale);

      await tester.pumpWidget(_host(c, PortfolioPage(controller: c, onOpenPage: (_) {})));
      await _settle(tester);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(c, DataPage(controller: c)));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      // 窄窗下同步卡片默认收起，只剩一行状态 + 两个折叠入口（需求 8.1）。
      expect(find.byKey(const Key('sync-setup-toggle')), findsOneWidget);
      expect(find.byKey(const Key('sync-help-toggle')), findsOneWidget);
    });
  }
}
