// v1.2 visual-system 需求 5.1：1440×900 下组合页首屏到粘性子导航顶部 ≤ 370px。
//
// 同时断言无 overflow 异常（tester.takeException() 为空）。
// 数据为合成示例（同 portfolio_page_test 的种子结构），不含任何真实资产。

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/widgets/portfolio_headline.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// 合成示例：3 只持仓（2 股 + 1 基金）+ 两日持仓/行情/账户日快照，够出「有持仓」首屏。
Future<void> _seed(AppDatabase db) async {
  Future<void> ins(String code, String name, String type, String? indexName) => db.customStatement(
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

  Future<void> pos(int account, String date, double qty, double cost, double bal) => db.customStatement(
        'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (?, ?, ?, ?, ?)',
        [account, date, qty, cost, bal],
      );
  await pos(1, '2026-12-24', 1000, 20000, 22000);
  await pos(2, '2026-12-24', 2000, 30000, 28000);
  await pos(1, '2026-12-25', 1000, 20000, 21000);
  await pos(2, '2026-12-25', 2000, 30000, 31000);
  await pos(3, '2026-12-25', 500, 15000, 15000);

  await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('601001', '2026-12-25', 'buy', 500, -15000, 'k1', 'jt-1')");
  await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('600001', '2026-12-24', 'buy', 1000, -20000, 'k2', 'tr-1')");

  Future<void> quote(String code, String date, double price) => db.customStatement(
        'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)',
        [code, date, price, price, price, price, price, price],
      );
  await quote('600001', '2026-12-24', 22);
  await quote('600001', '2026-12-25', 21);
  await quote('510001', '2026-12-24', 14);
  await quote('510001', '2026-12-25', 15.5);
  await quote('601001', '2026-12-25', 30);

  await db.customStatement(
      "INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-24', 1), ('2026-12-25', 1)");
  await db.customStatement(
      "INSERT INTO fact_decision_daily (code, date, up_step, down_step, buy_order_qty, sell_order_qty) "
      "VALUES ('600001', '2026-12-25', 0.05, -0.05, 0, 200)");

  Future<void> row(String date, double mv, double cost) => db.customStatement(
        'INSERT INTO fact_account_daily (account_id, date, balance, invest_cost) VALUES (1, ?, ?, ?)',
        [date, mv, cost],
      );
  await row('2026-01-05', 100000, 100000);
  await row('2026-01-06', 110000, 100000);
  await row('2026-01-07', 99000, 100000);
  await row('2026-01-08', 121000, 100000);
}

void main() {
  testWidgets('v1.2：1440×900 首屏到粘性子导航顶部 ≤ 370px，且无溢出', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    expect(tester.takeException(), isNull, reason: '首屏不应有布局溢出');
    expect(find.byType(PortfolioHeadline), findsOneWidget);

    // 粘性子导航（5 个段标签：体检/分布/走势/今日/明细）：按 Material 的 Key 量它的顶边
    final subNav = find.byKey(const Key('portfolio-subnav'));
    expect(subNav, findsOneWidget);
    final top = tester.getTopLeft(subNav).dy;
    expect(top, lessThanOrEqualTo(370), reason: '首屏到子导航顶部 $top px，超过 370px 预算');
  });
}
