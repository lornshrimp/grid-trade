// v1.0 任务 3.5–3.7：持仓表表头排序 / 列显隐与持久化 / 组合筛选 + 表尾合计 + 200 行上限；极限状态回归。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/ui_settings.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _seedHolding(
  AppDatabase db, {
  required int accountId,
  required String code,
  required String name,
  required String type,
  String? indexName,
  required double qty,
  required double cost,
  required double? balance,
  String date = '2026-12-25',
}) async {
  await db.customStatement(
    'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name, is_active, is_invested) VALUES (?, ?, ?, ?, ?, 1, 1)',
    [code, name, type, '场内', indexName],
  );
  await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (?, '我', '示例券商', ?)", [accountId, code]);
  await db.customStatement(
    'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (?, ?, ?, ?, ?)',
    [accountId, date, qty, cost, balance],
  );
}

/// 四只示例持仓（两股两基金，盈亏与指数绑定各不相同）。
Future<void> _seedFour(AppDatabase db) async {
  await _seedHolding(db, accountId: 1, code: '600001', name: '甲股', type: '股票', qty: 100, cost: 1000, balance: 1200);
  await _seedHolding(db, accountId: 2, code: '600002', name: '乙股', type: '股票', indexName: '沪深300', qty: 200, cost: 2000, balance: 1000);
  await _seedHolding(db, accountId: 3, code: '510001', name: '丙基金', type: '基金', indexName: '沪深300', qty: 300, cost: 3000, balance: 3300);
  await _seedHolding(db, accountId: 4, code: '510002', name: '丁基金', type: '基金', qty: 400, cost: 4000, balance: 3600);
  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");
}

String _cellText(Widget? w) {
  if (w is Text) return w.data ?? '';
  if (w is ConstrainedBox) return _cellText(w.child);
  if (w is Padding) return _cellText(w.child);
  if (w is Tooltip) return _cellText(w.child);
  return '';
}

DataTable _table(WidgetTester tester) => tester.widget<DataTable>(find.byKey(const Key('holdings-table')));

List<String> _codes(WidgetTester tester) => [for (final r in _table(tester).rows) _cellText(r.cells.first.child)];

List<String> _headers(WidgetTester tester) => [for (final c in _table(tester).columns) (c.label as Text).data ?? ''];

Future<void> _tapText(WidgetTester tester, String text, {Finder? within}) async {
  final base = within ?? find.byKey(const Key('holdings-table'));
  final f = find.descendant(of: base, matching: find.text(text)).first;
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 80));
  await tester.tap(f);
  await _settle(tester);
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 80));
  await tester.tap(f);
  await _settle(tester);
}

Future<void> _pumpPage(WidgetTester tester, AppController c, {UiSettings? settings}) async {
  tester.view.physicalSize = const Size(1500, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final page = PortfolioPage(key: UniqueKey(), controller: c, onOpenPage: (_) {});
  await tester.pumpWidget(MaterialApp(
    home: settings == null ? page : UiScope(settings: settings, child: page),
  ));
  await _settle(tester);
}

void main() {
  testWidgets('表头排序：默认市值降序；点「收益率」切换降序 / 再点升序；点「数量」从降序开始', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedFour(db);
    final c = AppController(db);
    await _pumpPage(tester, c);

    expect(_codes(tester), ['510002', '510001', '600001', '600002'], reason: '默认按市值降序');
    final dt = _table(tester);
    expect(dt.sortColumnIndex, _headers(tester).indexOf('市值'));
    expect(dt.sortAscending, isFalse);
    // 六列可点
    final sortable = dt.columns.where((c) => c.onSort != null).map((c) => (c.label as Text).data).toList();
    expect(sortable, ['数量', '市值', '权重', '浮动盈亏', '收益率', '今日']);

    await _tapText(tester, '收益率');
    expect(_codes(tester), ['600001', '510001', '510002', '600002'], reason: '收益率降序');
    expect(_table(tester).sortAscending, isFalse);
    await _tapText(tester, '收益率');
    expect(_codes(tester), ['600002', '510002', '510001', '600001'], reason: '再点切升序');

    await _tapText(tester, '数量');
    expect(_codes(tester), ['510002', '510001', '600002', '600001'], reason: '换列默认降序');
  });

  testWidgets('列显隐：「列」菜单可隐藏 类型 / 最近成交 / 账号数，并持久化到 ui.holdings_columns', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedFour(db);
    final c = AppController(db);

    final store = <String, String>{};
    final settings = UiSettings(
      read: (k) async => store[k],
      write: (k, v) async => store[k] = v,
    );
    await _pumpPage(tester, c, settings: settings);

    expect(_headers(tester), containsAll(['类型', '最近成交', '账号数']));

    Future<void> toggle(String id) async {
      await _tapKey(tester, 'holdings-columns-menu');
      await tester.tap(find.byKey(Key('col-toggle-$id')));
      await _settle(tester);
    }

    await toggle('type');
    expect(_headers(tester), isNot(contains('类型')));
    expect(store[UiSettings.kHoldingsColumnsKey], contains('type'));

    await toggle('lastTrade');
    await toggle('accounts');
    expect(_headers(tester), isNot(containsAll(['类型', '最近成交', '账号数'])));
    expect(_headers(tester), containsAll(['代码', '名称', '市值', '收益率']), reason: '核心列始终显示');

    // 再点一次恢复显示
    await toggle('type');
    expect(_headers(tester), contains('类型'));
    expect(store[UiSettings.kHoldingsColumnsKey], isNot(contains('"type"')));
  });

  testWidgets('列显隐：坏值回落全显示（ui.holdings_columns 非 JSON 数组）', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedFour(db);
    final c = AppController(db);
    final settings = UiSettings(
      read: (k) async => k == UiSettings.kHoldingsColumnsKey ? '{not-json' : null,
      write: (k, v) async {},
    );
    await settings.load();
    await _pumpPage(tester, c, settings: settings);
    expect(_headers(tester), containsAll(['类型', '成本价', '现价', '账号数', '最近成交']));
  });

  testWidgets('组合筛选：盈亏预设 × 类型 × 未绑指数可叠加；表尾合计随筛选变化；清空后恢复', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedFour(db);
    final c = AppController(db);
    await _pumpPage(tester, c);

    expect(_codes(tester).length, 4);
    expect(find.byKey(const Key('holdings-footer-total')), findsOneWidget);
    expect(find.textContaining('表尾合计：市值 ¥9,100.00'), findsOneWidget);

    // 深亏 >20%：仅 600002（-50%）
    await _tapKey(tester, 'filter-pnl-deepLoss');
    expect(_codes(tester), ['600002']);
    expect(find.textContaining('共 1 只'), findsOneWidget);
    expect(find.textContaining('表尾合计：市值 ¥1,000.00'), findsOneWidget);

    // 叠加类型「基金」→ 0 只
    await _tapKey(tester, 'filter-type-基金');
    expect(find.text('当前筛选下没有持仓。'), findsOneWidget);

    // 回到全部盈亏 + 改选类型「股票」→ 600001 / 600002
    await _tapKey(tester, 'filter-pnl-all');
    await _tapKey(tester, 'filter-type-股票');
    expect(_codes(tester), containsAll(['600001', '600002']));
    expect(_codes(tester).length, 2);
    expect(find.textContaining('表尾合计：市值 ¥2,200.00'), findsOneWidget);

    // 再叠加「未绑指数」→ 只剩 600001
    await _tapKey(tester, 'filter-unlinked');
    expect(_codes(tester), ['600001']);
    expect(find.textContaining('表尾合计：市值 ¥1,200.00'), findsOneWidget);

    // 类型回「全部类型」→ 未绑指数的 600001 + 510002
    await _tapKey(tester, 'filter-type-all');
    expect(_codes(tester), containsAll(['600001', '510002']));
    expect(_codes(tester).length, 2);
  });

  testWidgets('极限状态：单只持仓、205 只（前 200 行 + 显示全部）、全部缺行情时首屏不猜市值', (tester) async {
    // 1 只 + 无行情
    final db1 = AppDatabase.memory();
    addTearDown(db1.close);
    await _seedHolding(db1, accountId: 1, code: '600001', name: '甲股', type: '股票', qty: 100, cost: 1000, balance: null);
    await db1.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");
    final c1 = AppController(db1);
    await _pumpPage(tester, c1);
    expect(_codes(tester), ['600001']);
    expect(find.textContaining('1 只持仓都还没有行情'), findsOneWidget);

    // 205 只：默认只渲染前 200 行，按钮可展开全部
    final db2 = AppDatabase.memory();
    addTearDown(db2.close);
    for (var i = 1; i <= 205; i++) {
      final n = i.toString().padLeft(3, '0');
      await _seedHolding(
        db2,
        accountId: i,
        code: '60$n',
        name: '标的$n',
        type: '股票',
        qty: 100,
        cost: 1000,
        balance: 1000.0 + i,
      );
    }
    await db2.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");
    final c2 = AppController(db2);
    await _pumpPage(tester, c2);
    expect(_table(tester).rows.length, 200);
    final more = find.text('显示全部 205 只');
    expect(more, findsOneWidget);
    await tester.ensureVisible(more);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(more);
    await _settle(tester);
    expect(_table(tester).rows.length, 205);
    expect(find.text('收起，只看前 200 只'), findsOneWidget);
  });
}
