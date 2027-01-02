// v0.9 投资组合看板界面测试：总览 KPI、健康度概览、分布、走势、今日关注与持仓明细；
// 以及决策台顶部的组合快照条。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/nav.dart';
import 'package:grid_trade_app/src/pages/dashboard_page.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/widgets/line_chart.dart';
import 'package:grid_trade_app/src/widgets/portfolio_snapshot_bar.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// 组合页是长列表，靠滚动把目标区块带进视口再断言。
/// v1.0 起组合页整列一次性构建（CustomScrollView + Column）：目标存在也要 ensureVisible 才算进视口。
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  bool present() {
    try {
      return target.evaluate().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  for (var i = 0; i < 80 && !present(); i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 120));
  }
  if (present()) {
    await tester.ensureVisible(target.first);
  }
  await tester.pump(const Duration(milliseconds: 120));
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

void main() {
  testWidgets('投资组合页：总览 KPI / 健康度概览 / 分布 / 走势 / 今日关注 / 持仓明细', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    // 顶部：页面标题 + 一句结论（PortfolioHeadline）+ 未纳入现金/场外资产
    expect(find.text('投资组合'), findsOneWidget);
    expect(find.byKey(const Key('portfolio-headline')), findsOneWidget);
    expect(find.textContaining('浮动盈亏 +¥2,000.00'), findsWidgets);
    expect(find.textContaining('体检 4 良好 / 1 留意 / 2 预警 / 1 待补数据'), findsWidgets);
    expect(find.textContaining('未纳入现金与场外资产'), findsOneWidget);

    // 首屏 4 个主数字（总市值 / 今日盈亏 / 浮动盈亏 / 累计总收益）
    expect(find.text('持仓总市值（场内）'), findsOneWidget);
    expect(find.text('¥67,000.00'), findsWidgets);
    expect(find.text('浮动盈亏'), findsWidgets);
    expect(find.text('¥2,000.00'), findsWidgets);
    expect(find.text('今日盈亏'), findsOneWidget);
    expect(find.text('累计总收益'), findsOneWidget);
    expect(find.text('¥32,000.00'), findsWidgets);
    // 其余 4 项收在「更多指标 ▾」里，点击展开
    expect(find.text('已实现 + 分红'), findsNothing);
    await tester.tap(find.byKey(const Key('kpi-more-toggle')));
    await _settle(tester);
    expect(find.text('已实现 + 分红'), findsOneWidget);
    expect(find.text('¥30,000.00'), findsWidgets);
    expect(find.text('投入成本'), findsOneWidget);
    expect(find.text('等效等权只数'), findsOneWidget);
    // 再收起，恢复默认首屏
    await tester.tap(find.byKey(const Key('kpi-more-toggle')));
    await _settle(tester);
    expect(find.text('已实现 + 分红'), findsNothing);

    // 健康度：分项 + 计数概览（不出综合分）
    await _scrollTo(tester, find.text('健康度体检'));
    expect(find.text('健康度体检'), findsOneWidget);
    // v1.2：计数概览改为 StatPill 逐枚显示（soft 底 + 语义色），四项各一枚
    expect(find.text('2 预警'), findsOneWidget);
    expect(find.text('1 留意'), findsOneWidget);
    expect(find.text('4 良好'), findsOneWidget);
    expect(find.text('1 待补数据'), findsOneWidget);
    expect(find.text('单一集中度'), findsOneWidget);
    await _scrollTo(tester, find.text('指数关联覆盖'));
    expect(find.text('指数关联覆盖'), findsOneWidget);
    // 第 8 项：估值分位（有绑定、无估值记录 → 待补数据）
    await _scrollTo(tester, find.text('估值分位'));
    expect(find.text('估值分位'), findsOneWidget);
    expect(find.text('已绑定 1 只，其中 0 只有估值记录'), findsOneWidget);
    await _scrollTo(tester, find.text('网格行动信号'));
    expect(find.text('网格行动信号'), findsOneWidget);

    // 资产分布
    await _scrollTo(tester, find.text('资产分布'));
    expect(find.text('资产分布'), findsOneWidget);
    expect(find.text('按类型'), findsOneWidget);
    await _scrollTo(tester, find.text('Top 15 与其余'));
    expect(find.text('Top 15 与其余'), findsOneWidget);
    await _scrollTo(tester, find.text('浮亏 >20%'));
    expect(find.text('浮亏 >20%'), findsWidgets);

    // 走势：有图 + 回撤口径说明
    await _scrollTo(tester, find.text('组合走势与回撤'));
    expect(find.text('组合走势与回撤'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.textContaining('按资金流调整'), findsWidgets);

    // 今日变化与关注
    await _scrollTo(tester, find.text('今日变化与关注'));
    expect(find.text('今日变化与关注'), findsOneWidget);
    await _scrollTo(tester, find.text('今日关注'));
    expect(find.text('今日关注'), findsWidgets);
    expect(find.textContaining('单日异动'), findsWidgets);

    // 持仓明细：三只都在
    await _scrollTo(tester, find.text('持仓明细'));
    expect(find.text('持仓明细'), findsOneWidget);
    for (final code in ['600001', '510001', '601001']) {
      await _scrollTo(tester, find.text(code));
      expect(find.text(code), findsWidgets);
    }
    await _scrollTo(tester, find.textContaining('共 3 只'));
    expect(find.textContaining('共 3 只'), findsOneWidget);
  });

  testWidgets('决策台顶部组合快照条：给出总市值 / 浮盈 / 今日盈亏并可看组合', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    var opened = -1;
    await tester.pumpWidget(MaterialApp(home: DashboardPage(controller: c, onOpenPage: (i) => opened = i)));
    await _settle(tester);

    expect(find.byType(PortfolioSnapshotBar), findsOneWidget);
    expect(find.text('持仓总市值（场内）'), findsOneWidget);
    expect(find.text('¥67,000.00'), findsWidgets);
    await tester.tap(find.text('看组合'));
    await _settle(tester);
    expect(opened, 0, reason: '组合是导航 0 号位');
  });

  testWidgets('持仓明细：搜索 / 快捷筛选 / 行详情弹窗', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    await _scrollTo(tester, find.text('持仓明细'));
    expect(find.text('全部（3）'), findsOneWidget);
    expect(find.text('盈利（2）'), findsOneWidget);
    expect(find.text('浮亏（0）'), findsOneWidget);

    // 搜索：按代码收窄到 1 只
    await tester.enterText(find.byType(TextField).last, '601001');
    await _settle(tester);
    await _scrollTo(tester, find.textContaining('共 1 只'));
    expect(find.textContaining('共 1 只'), findsOneWidget);

    // 清空搜索 + 快捷筛选：盈利 2 只
    await tester.enterText(find.byType(TextField).last, '');
    await _settle(tester);
    await _scrollTo(tester, find.text('盈利（2）'));
    await tester.tap(find.text('盈利（2）'));
    await _settle(tester);
    await _scrollTo(tester, find.textContaining('共 2 只'));
    expect(find.textContaining('共 2 只'), findsOneWidget);

    // 回到全部，点表格里的那一行看单只账目详情
    await tester.tap(find.text('全部（3）'));
    await _settle(tester);
    await _scrollTo(tester, find.text('601001'));
    final rowCell = find.descendant(of: find.byType(DataTable), matching: find.text('601001')).first;
    await tester.ensureVisible(rowCell);
    await _settle(tester);
    await tester.tap(rowCell);
    await _settle(tester);
    expect(find.text('持仓数量'), findsOneWidget);
    expect(find.text('涉及账户'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await _settle(tester);
    expect(find.text('持仓数量'), findsNothing);
  });

  testWidgets('口径自检：KPI 去掉「待与 PBIX 对拍」，入口打开弹窗展示 A/B、差额、结论与原因', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    // 1) 旧标注「待与 PBIX 对拍」不再出现；入口按钮常在
    expect(find.textContaining('口径待与历史 PBIX 对拍'), findsNothing);
    expect(find.byKey(const Key('pnl-audit-entry')), findsOneWidget);
    expect(find.text('口径自检'), findsOneWidget);

    // 2) 打开弹窗：A 列（累计总收益 / 已实现+分红）与 B 列（账本路径）
    await tester.tap(find.byKey(const Key('pnl-audit-entry')));
    await _settle(tester);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('口径自检（2026-12-25）'), findsOneWidget);
    expect(find.text('显示口径 A（现金流恒等式）'), findsOneWidget);
    expect(find.text('账本路径 B'), findsOneWidget);
    Finder inDialog(String t) => find.descendant(of: find.byType(Dialog), matching: find.text(t));
    expect(inDialog('累计总收益'), findsOneWidget);
    expect(inDialog('已实现 + 分红'), findsOneWidget);
    // A1 = 67000 + (−35000) = 32000；A2 = 65000 − 35000 = 30000；B = 0（无 sell_profit、无股息）
    expect(inDialog('¥32,000.00'), findsOneWidget);
    expect(inDialog('¥30,000.00'), findsWidgets); // A 列「已实现 + 分红」与差额行
    expect(inDialog('¥0.00'), findsWidgets);
    expect(inDialog('差额（A2 − B）'), findsOneWidget);
    expect(find.textContaining('结论：有差额'), findsOneWidget);
    expect(find.textContaining('两条路径相差 ¥30,000.00'), findsOneWidget);
    expect(find.textContaining('账本没有非零售出收益记录'), findsOneWidget);
    expect(find.textContaining('只展示不自改数'), findsOneWidget);

    // 3) 关闭弹窗
    await tester.tap(inDialog('关闭'));
    await _settle(tester);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('估值分位：健康度第 9 项渲染、建议动作可点并跳转数据管理', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    // 三只都绑定「沪深300」（覆盖率 3/3 良好），并录一条估值 V=0.35（留意）
    await db.customStatement("UPDATE dim_instruments SET index_name = '沪深300' WHERE code IN ('600001', '601001')");
    await db.customStatement(
      "INSERT INTO fact_valuations (index_name, date, undervalue_ratio) VALUES ('沪深300', '2026-12-20', 0.35)",
    );
    final c = AppController(db);
    var opened = -1;
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (i) => opened = i)));
    await _settle(tester);

    await _scrollTo(tester, find.text('估值分位'));
    expect(find.text('估值分位'), findsOneWidget);
    expect(find.text('V 0.35（3/3 只有估值）'), findsOneWidget);
    expect(find.textContaining('≥ 0.50 良好（低估）'), findsOneWidget);
    // v1.2：计数概览改为 StatPill 逐枚显示
    expect(find.text('2 预警'), findsOneWidget);
    expect(find.text('1 留意'), findsOneWidget);
    expect(find.text('5 良好'), findsOneWidget);

    // 建议动作 chip：估值加权 V 偏高 → 点它跳数据管理
    final chip = find.text('估值加权 V=0.35 偏高（3/3 只有估值），去核对或补录估值');
    expect(chip, findsOneWidget);
    await tester.ensureVisible(chip);
    await _settle(tester);
    await tester.tap(chip);
    await _settle(tester);
    expect(opened, NavPage.data);

    // 检查行本身也可点：同样跳数据管理
    opened = -1;
    await _scrollTo(tester, find.text('估值分位'));
    await tester.tap(find.text('估值分位'));
    await _settle(tester);
    expect(opened, NavPage.data);
  });

  testWidgets('资产分布：其余 X 只可点开看每只的市值与占比', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    // 18 只持仓（> Top 15）：值越大越靠前，其余 = 600001 / 600002 / 600003 三只
    for (var i = 1; i <= 18; i++) {
      final n = i.toString().padLeft(2, '0');
      final code = '6000$n';
      await db.customStatement(
        'INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES (?, ?, ?, ?, 1, 1)',
        [code, '标的$n', '股票', '场内'],
      );
      await db.customStatement(
        "INSERT INTO dim_accounts (id, holder, channel, code) VALUES ($i, '我', '示例券商', '$code')",
      );
      await db.customStatement(
        'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (?, ?, ?, ?, ?)',
        [i, '2026-12-25', 100, 1000, 100 * (10 + i)],
      );
      final px = 10.0 + i;
      await db.customStatement(
        'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)',
        [code, '2026-12-25', px, px, px, px, px, px],
      );
    }
    await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");

    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);

    await _scrollTo(tester, find.text('Top 15 与其余'));
    final toggle = find.byKey(const Key('allocation-rest-toggle'));
    await _scrollTo(tester, toggle);
    expect(toggle, findsOneWidget);
    expect(find.textContaining('其余 3 只'), findsOneWidget);
    expect(find.text('600003 标的03'), findsNothing);

    await tester.ensureVisible(toggle);
    await _settle(tester);
    await tester.tap(toggle);
    await _settle(tester);
    expect(find.textContaining('其余 3 只'), findsOneWidget);
    for (final code in ['600001', '600002', '600003']) {
      final n = code.substring(4);
      await _scrollTo(tester, find.text('$code 标的$n'));
      expect(find.text('$code 标的$n'), findsOneWidget);
    }

    // 再点一次收起
    await tester.ensureVisible(toggle);
    await _settle(tester);
    await tester.tap(toggle);
    await _settle(tester);
    expect(find.text('600001 标的01'), findsNothing);
  });

  testWidgets('空库时组合页与快照条都给出空态，不抛异常', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);
    expect(find.text('这里会显示你的持仓总市值、成本与分布'), findsOneWidget);
    expect(find.text('去数据管理'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(home: DashboardPage(controller: c, onOpenPage: (_) {})));
    await _settle(tester);
    expect(find.textContaining('还没有持仓数据'), findsOneWidget);
  });
}
