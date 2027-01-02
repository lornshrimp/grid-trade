// v0.10-cash-position 任务 2.3 / 2.4：组合页现金集成 widget 测试。
//
// 断言：
//   - 未配置现金时组合页与既有基线一致（无两张现金卡、口径原文、可直接断言健康计数与 4 主卡）；
//   - 通过 `cash-edit` 打开弹窗录入保存后：口径条换含现金文案、更多指标出现「含现金总资产」
//     「仓位比例」两张卡且数字与 PortfolioSnapshot 一致、入口文案切换为「编辑现金与仓位」；
//   - 清空后回到无现金基线；
//   - `cashAsOf` 早于最新持仓日时显示过期提示；保存更新日期后提示消失；
//   - 1440×900 与 800×600 两种窗口均不溢出。
//
// 合成夹具复用 portfolio_page_test 的三只标的（甲股 600001 / 乙基金 510001 / 丙股 601001），
// 金额为合成值：持仓市值 67,000（21,000 + 31,000 + 15,000），现金 33,000 → 总资产 100,000，仓位 67%。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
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

Future<void> _expandMore(WidgetTester tester) async {
  final toggle = find.byKey(const Key('kpi-more-toggle'));
  if (find.text('更多指标').evaluate().isNotEmpty) {
    await tester.tap(toggle);
    await _settle(tester);
  }
}

void main() {
  testWidgets('未配置现金：基线不变（无两张卡 / 口径原文 / 四主卡与健康计数不变），cash-edit 打开弹窗', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    // 基线：口径原文、入口文案、无两张现金卡
    expect(find.textContaining('未纳入现金与场外资产'), findsOneWidget);
    expect(find.textContaining('手工录入现金'), findsNothing);
    expect(find.byKey(const Key('cash-edit')), findsOneWidget);
    expect(find.text('录入现金与仓位'), findsOneWidget);
    await _expandMore(tester);
    expect(find.byKey(const Key('cash-kpi-total-assets')), findsNothing);
    expect(find.byKey(const Key('cash-kpi-position-ratio')), findsNothing);
    expect(find.text('含现金总资产'), findsNothing);
    expect(find.text('仓位比例'), findsNothing);
    // 四张主数字卡与健康计数不变
    expect(find.text('持仓总市值（场内）'), findsOneWidget);
    expect(find.text('今日盈亏'), findsOneWidget);
    expect(find.text('浮动盈亏'), findsWidgets);
    expect(find.text('累计总收益'), findsOneWidget);
    expect(find.textContaining('体检 4 良好 / 1 留意 / 2 预警 / 1 待补数据'), findsWidgets);

    // 点击入口：打开现金弹窗（默认今天 + 一条空行）
    await tester.tap(find.byKey(const Key('cash-edit')));
    await _settle(tester);
    expect(find.byKey(const Key('cash-dialog')), findsOneWidget);
    await tester.tap(find.text('取消'));
    await _settle(tester);
    expect(find.byKey(const Key('cash-dialog')), findsNothing);
  });

  testWidgets('录入 33,000 并保存：口径换含现金文案、两张卡出现且数字一致（总资产 100,000 / 仓位 67.0%），入口切换', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    // 打开弹窗录入：名称「活期存款」，金额 33000，日期默认今天 → 改成 2026-12-25
    await tester.tap(find.byKey(const Key('cash-edit')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('cash-label-0')), '活期存款');
    await tester.enterText(find.byKey(const Key('cash-amount-0')), '33000');
    await tester.enterText(find.byKey(const Key('cash-asof')), '2026-12-25');
    await _settle(tester);
    expect(find.text('现金合计 ¥33,000.00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cash-save')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    // 弹窗关闭、toast 文案、页面随 revision 刷新
    expect(find.byKey(const Key('cash-dialog')), findsNothing);
    expect(find.textContaining('已保存现金余额 ¥33,000.00（截至 2026-12-25）'), findsOneWidget);
    await _settle(tester);

    // 口径条：含现金文案；不再出现「未纳入现金与场外资产」
    expect(find.textContaining('未纳入现金与场外资产'), findsNothing);
    expect(find.textContaining('场内持仓 + 手工录入现金（截至 2026-12-25，合计 ¥33,000.00）'), findsOneWidget);
    expect(find.textContaining('现金只用于计算仓位比例，不参与收益与决策'), findsOneWidget);
    // 不把含现金总资产叫「家庭总资产」
    expect(find.textContaining('家庭总资产'), findsNothing);

    // 入口文案切换
    final edit = find.byKey(const Key('cash-edit'));
    expect(edit, findsOneWidget);
    expect(find.text('编辑现金与仓位'), findsOneWidget);
    expect(find.text('录入现金与仓位'), findsNothing);

    // 更多指标：两张现金卡 + 与快照一致的合成值
    await _expandMore(tester);
    final totalCard = find.byKey(const Key('cash-kpi-total-assets'));
    final ratioCard = find.byKey(const Key('cash-kpi-position-ratio'));
    expect(totalCard, findsOneWidget);
    expect(ratioCard, findsOneWidget);
    expect(find.descendant(of: totalCard, matching: find.text('含现金总资产')), findsOneWidget);
    expect(find.descendant(of: totalCard, matching: find.text('¥100,000.00')), findsOneWidget);
    expect(
      find.descendant(of: totalCard, matching: find.text('场内 ¥67,000.00 + 手工现金 ¥33,000.00（截至 2026-12-25）')),
      findsOneWidget,
    );
    expect(find.descendant(of: ratioCard, matching: find.text('仓位比例')), findsOneWidget);
    expect(find.descendant(of: ratioCard, matching: find.text('67.0%')), findsOneWidget);
    expect(find.descendant(of: ratioCard, matching: find.text('持仓 67.0% · 现金 33.0%')), findsOneWidget);
    // 日期相同（2026-12-25 = 最新持仓日）→ 无过期提示
    expect(find.textContaining('早于持仓日'), findsNothing);
    expect(find.textContaining('现金数据截至'), findsNothing);

    // 四张主数字卡口径不变：持仓总市值仍是场内 67,000（现金没有并入 marketValue）
    expect(find.text('持仓总市值（场内）'), findsOneWidget);
    expect(find.text('¥67,000.00'), findsWidgets);

    // 清空 → 回到无现金基线
    await tester.tap(edit);
    await _settle(tester);
    await tester.tap(find.byKey(const Key('cash-clear')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('cash-clear-confirm')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.text('已清除现金设置'), findsOneWidget);
    await _settle(tester);
    expect(find.textContaining('未纳入现金与场外资产'), findsOneWidget);
    expect(find.text('录入现金与仓位'), findsOneWidget);
    expect(find.byKey(const Key('cash-kpi-total-assets')), findsNothing);
    expect(find.byKey(const Key('cash-kpi-position-ratio')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('过期提示：cashAsOf 早于最新持仓日显示；更新日期保存后消失', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    // 现金快照日期 2026-12-20，早于最新持仓日 2026-12-25
    await c.saveCashSettings(const CashSettings(
      asOf: '2026-12-20',
      items: [CashItem(id: 'cash-a', label: '活期存款', kind: CashKind.bank, amount: 33000)],
    ));
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    await _expandMore(tester);
    final totalCard = find.byKey(const Key('cash-kpi-total-assets'));
    final ratioCard = find.byKey(const Key('cash-kpi-position-ratio'));
    // 口径行与两张卡副标题都带过期提示（不阻断，仍按快照计算）
    expect(find.textContaining('现金数据截至 2026-12-20，早于持仓日 2026-12-25'), findsWidgets);
    expect(
      find.descendant(of: totalCard, matching: find.textContaining('现金数据截至 2026-12-20，早于持仓日 2026-12-25')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ratioCard, matching: find.textContaining('现金数据截至 2026-12-20，早于持仓日 2026-12-25')),
      findsOneWidget,
    );
    expect(find.descendant(of: ratioCard, matching: find.text('67.0%')), findsOneWidget);

    // 更新日期到 2026-12-25 再保存 → 提示消失
    await tester.tap(find.byKey(const Key('cash-edit')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('cash-asof')), '2026-12-25');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('cash-save')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await _settle(tester);
    expect(find.textContaining('早于持仓日'), findsNothing);
    expect(find.textContaining('现金数据截至'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('800×600 窄窗：有现金状态口径条与卡片不溢出，可展开更多指标', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await c.saveCashSettings(const CashSettings(
      asOf: '2026-12-20',
      items: [CashItem(id: 'cash-a', label: '活期存款', kind: CashKind.bank, amount: 33000)],
    ));
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('cash-edit')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('kpi-more-toggle')));
    await tester.tap(find.byKey(const Key('kpi-more-toggle')));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('cash-kpi-total-assets')), findsOneWidget);
    expect(find.byKey(const Key('cash-kpi-position-ratio')), findsOneWidget);

    // 窄屏点口径条入口：滚回顶部后打开现金弹窗，验证弹窗在 800×600 下也不溢出
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.ensureVisible(find.byKey(const Key('cash-edit')));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byKey(const Key('cash-edit')));
    await _settle(tester);
    expect(find.byKey(const Key('cash-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('取消'));
    await _settle(tester);
    expect(find.byKey(const Key('cash-dialog')), findsNothing);
  });
}
