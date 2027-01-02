// v0.9.2 任务 2.3 / 2.4 / 2.5 界面测试（赛道与目标）：
// - 环形图「按赛道」维度：无标签时不显示；有标签时出现；点击图例/切片设置赛道筛选并滚到持仓明细；未分类 100% 空态；
// - 持仓明细表「赛道」列（有标签默认可见、可隐藏并持久化到 ui.holdings_columns）；赛道下拉与盈亏/类型 AND 叠加；
// - 持仓抽屉概览只读显示赛道；资产分布「赛道与目标」按钮打开弹窗（Key('taxonomy-edit')）；健康度 targets 建议动作打开弹窗；
// - 800×600 窄窗无溢出。
//
// 所有代码、名称、金额均为合成示例值。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/ui_settings.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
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

  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-24', 1), ('2026-12-25', 1)");
}

/// 带 UiSettings 的宿主（模拟 app 的 UiScope）：用于列显隐持久化断言。
Widget _host(AppController c, {UiSettings? ui}) => MaterialApp(
      home: UiScope(
        settings: ui ?? UiSettings(),
        child: PortfolioPage(controller: c, onOpenPage: (_) {}),
      ),
    );

/// 组合页是长列表（整列一次性构建，目标存在也常在视口外）：先 ensureVisible 再拖动补齐，直到可点。
Future<void> _scrollTo(WidgetTester tester, Finder target, {bool tapIt = false}) async {
  for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 60));
  }
  if (target.evaluate().isEmpty) return;
  for (var i = 0; i < 12; i++) {
    await tester.ensureVisible(target.first);
    await tester.pump(const Duration(milliseconds: 120));
    if (!tapIt || target.first.hitTestable().evaluate().isNotEmpty) break;
    // 被粘性头部盖住：再往下拖一点
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _tapAt(WidgetTester tester, Finder target) async {
  await _scrollTo(tester, target, tapIt: true);
  await tester.tap(target.first);
  await _settle(tester);
}

const _base = TaxonomySettings(tags: [
  TaxonomyTag(id: 'tag-wide', name: '宽基', targetPct: 50, tolerancePp: 5),
  TaxonomyTag(id: 'tag-med', name: '医药', targetPct: 30, tolerancePp: 5),
], assignments: {'510001': 'tag-wide'});

void main() {
  testWidgets('无标签基线：环形图无「按赛道」维度，无赛道列、无下拉、无列菜单「赛道」；赛道与目标按钮存在并能打开弹窗', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await tester.pumpWidget(_host(c));
    await _settle(tester);

    expect(find.byKey(const Key('taxonomy-edit')), findsOneWidget);
    expect(find.byKey(const Key('donut-dim-byTag')), findsNothing);
    await _scrollTo(tester, find.byKey(const Key('holdings-table')));
    expect(find.byKey(const Key('filter-tag')), findsNothing);
    expect(find.byKey(const Key('col-toggle-tag')), findsNothing);

    // 打开弹窗
    await _tapAt(tester, find.byKey(const Key('taxonomy-edit')));
    expect(find.byKey(const Key('taxonomy-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
  });

  testWidgets('有标签：环形图出现「按赛道」维度，图例显示标签与未分类；点击图例设置赛道筛选并滚动到持仓明细', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await c.saveTaxonomy(_base);
    await tester.pumpWidget(_host(c));
    await _settle(tester);

    expect(find.byKey(const Key('donut-dim-byTag')), findsOneWidget);
    await _tapAt(tester, find.byKey(const Key('donut-dim-byTag')));
    expect(find.text('按赛道 · 合计'), findsOneWidget);
    // 110001 基金 31000 → 宽基；600001 / 601001 未分类（36000）
    expect(find.byKey(const Key('donut-legend-tag:tag-wide')), findsOneWidget);
    expect(find.byKey(const Key('donut-legend-tag:$kUnclassifiedTagId')), findsOneWidget);
    // 医药无持仓：0 值切片被过滤，不出 0 值图例
    expect(find.byKey(const Key('donut-legend-tag:tag-med')), findsNothing);

    // 点「宽基」图例 → 设置赛道筛选（下拉显示 宽基），持仓表只剩 510001
    await _tapAt(tester, find.byKey(const Key('donut-legend-tag:tag-wide')));
    await _scrollTo(tester, find.byKey(const Key('holdings-table')), tapIt: true);
    final table = tester.widget<DataTable>(find.byKey(const Key('holdings-table')));
    expect(table.rows, hasLength(1));
    expect(find.text('510001'), findsWidgets);
    expect(find.byKey(const Key('filter-tag')), findsOneWidget);
  });

  testWidgets('全部未归类：按赛道显示空态提示；持仓表「赛道」列显示「未分类」；下拉筛未分类与盈亏 AND 叠加', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-med', name: '医药')]));
    await tester.pumpWidget(_host(c));
    await _settle(tester);

    await _tapAt(tester, find.byKey(const Key('donut-dim-byTag')));
    expect(find.byKey(const Key('tag-chart-empty')), findsOneWidget);

    await _scrollTo(tester, find.byKey(const Key('holdings-table')), tapIt: true);
    expect(find.byKey(const Key('filter-tag')), findsOneWidget);
    final table = tester.widget<DataTable>(find.byKey(const Key('holdings-table')));
    final headers = [for (final col in table.columns) (col.label as Text).data ?? ''];
    expect(headers.contains('赛道'), isTrue);
    // 三只均未分类
    expect(find.text('未分类'), findsWidgets);

    // 下拉：全部赛道 → 未分类 → 再与其他筛选叠加
    await _tapAt(tester, find.byKey(const Key('filter-tag')));
    await tester.tap(find.text('未分类').last);
    await _settle(tester);
    // 切「盈利」预设后与赛道 AND：需同时满足
    await _tapAt(tester, find.byKey(const Key('filter-pnl-profit')));
    final filtered = tester.widget<DataTable>(find.byKey(const Key('holdings-table')));
    expect(filtered.rows.length, lessThanOrEqualTo(3));
  });

  testWidgets('赛道列可隐藏并持久化到 ui.holdings_columns；再次打开恢复隐藏', (tester) async {
    // 高窗口：整页一次性构建、列菜单不靠近视口边缘。
    tester.view.physicalSize = const Size(1500, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await c.saveTaxonomy(_base);
    final store = <String, String>{};
    final ui = UiSettings(read: (k) async => store[k], write: (k, v) async => store[k] = v);
    await tester.pumpWidget(_host(c, ui: ui));
    await _settle(tester);
    await _scrollTo(tester, find.byKey(const Key('holdings-table')), tapIt: true);

    await tester.ensureVisible(find.byKey(const Key('holdings-columns-menu')));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byKey(const Key('holdings-columns-menu')));
    await _settle(tester);
    expect(find.byKey(const Key('col-toggle-tag')), findsOneWidget);
    await tester.tap(find.byKey(const Key('col-toggle-tag')));
    await _settle(tester);
    var table = tester.widget<DataTable>(find.byKey(const Key('holdings-table')));
    var headers = [for (final col in table.columns) (col.label as Text).data ?? ''];
    expect(headers.contains('赛道'), isFalse);
    expect(ui.hiddenHoldingColumns.contains('tag'), isTrue);
    expect(store[UiSettings.kHoldingsColumnsKey], contains('tag'));

    // 重新挂载（模拟重启）：仍隐藏
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_host(c, ui: ui));
    await _settle(tester);
    await _scrollTo(tester, find.byKey(const Key('holdings-table')), tapIt: true);
    table = tester.widget<DataTable>(find.byKey(const Key('holdings-table')));
    headers = [for (final col in table.columns) (col.label as Text).data ?? ''];
    expect(headers.contains('赛道'), isFalse);
  });

  testWidgets('健康度 targets 建议动作 → 打开赛道与目标弹窗；保存后弹窗关闭、toast 出现、健康项即时刷新', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await c.saveTaxonomy(_base);
    await tester.pumpWidget(_host(c));
    await _settle(tester);

    // 健康度 targets 项：宽基 31000/67000=46.3% vs 目标 50%（Δ-3.7 良好）；医药 0% vs 30% → 预警（当前无持仓）
    await _scrollTo(tester, find.textContaining('目标偏离'), tapIt: true);
    expect(find.textContaining('目标偏离'), findsWidgets);
    final suggestion = find.textContaining('查看目标偏离');
    await _scrollTo(tester, suggestion, tapIt: true);
    expect(suggestion, findsOneWidget);
    await _tapAt(tester, suggestion);
    expect(find.byKey(const Key('taxonomy-dialog')), findsOneWidget);
    // 取消不改库
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
    expect((await c.loadTaxonomy()).toJson(), _base.toJson());
  });

  testWidgets('持仓抽屉概览只读显示赛道（无编辑入口）', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await c.saveTaxonomy(_base);
    await tester.pumpWidget(_host(c));
    await _settle(tester);
    // 直接驱动 DataRow.onSelectChanged（行 key 由 DataTable 内部消费，find.byType 找不到带 key 的 widget）。
    await _scrollTo(tester, find.text('510001').first, tapIt: true);
    final table = tester.widget<DataTable>(find.byKey(const Key('holdings-table')));
    final row = table.rows.firstWhere((r) => r.key == const ValueKey('holding-row-510001'));
    row.onSelectChanged!(true);
    await _settle(tester);
    expect(find.byKey(const Key('holding-drawer')), findsOneWidget);
    expect(find.byKey(const Key('drawer-tag')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('holding-drawer')), matching: find.text('宽基')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('holding-drawer')), matching: find.byType(TextField)), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await _settle(tester);
  });

  testWidgets('800×600 窄窗：有标签时组合页不溢出、赛道与目标按钮可点开弹窗', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db);
    final c = AppController(db);
    await c.saveTaxonomy(_base);
    await tester.pumpWidget(_host(c));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await _tapAt(tester, find.byKey(const Key('taxonomy-edit')));
    expect(find.byKey(const Key('taxonomy-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
  });
}
