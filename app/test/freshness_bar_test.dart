// v1.0 需求 3.2 / 3.3 / 3.4：FreshnessBar 三格（流水 / 行情 / 决策）渲染、颜色语义、缓存落盘与手动重检。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/trade_colors.dart';
import 'package:grid_trade_app/src/widgets/freshness_bar.dart';
import 'package:grid_trade_app/src/widgets/sync_menu_button.dart';
import 'package:material_ui/material_ui.dart';

String _d(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

String _md(DateTime t) => _d(t).substring(5, 10);

void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final d1 = today.subtract(const Duration(days: 1));
  final d2 = today.subtract(const Duration(days: 2));

  Future<void> calendar(AppDatabase db) => db.customStatement(
        "INSERT INTO dim_calendar (date, is_trading_day) VALUES ('${_d(d2)}', 1), ('${_d(d1)}', 1), ('${_d(today)}', 1)",
      );
  Future<void> trade(AppDatabase db, DateTime date) => db.customStatement(
        'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
        "VALUES ('600001', ?, 'buy', 100, -1000, 'k1', 'jt-1')",
        [_d(date)],
      );
  Future<void> quote(AppDatabase db, DateTime date) => db.customStatement(
        'INSERT INTO fact_quote_raw (code, date, close, fetched_at) VALUES (?, ?, 10, ?)',
        ['600001', _d(date), '${_d(today)}T07:00:00.000Z'],
      );
  Future<void> decision(AppDatabase db, DateTime date) => db.customStatement(
        'INSERT INTO fact_decision_daily (code, date) VALUES (?, ?)',
        ['600001', _d(date)],
      );

  testWidgets('三格渲染：新鲜用良好色、落后标黄、缺失灰色；带紧凑同步入口；结果写入 freshness 缓存', (tester) async {
    tester.view.physicalSize = const Size(1400, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await calendar(db);
    await trade(db, d1); // 流水到上一交易日 → fresh
    await quote(db, d2); // 行情落后 2 个交易日 → stale
    // 决策缺失 → missing
    final c = AppController(db);
    final refreshed = <int>[];
    c.revision; // ignore: unnecessary_statements

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FreshnessBar(
          controller: c,
          scope: '投资组合',
          onRefreshPage: () => refreshed.add(1),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // 三格都在（用 key 定位）
    expect(find.byKey(const Key('freshness-trades')), findsOneWidget);
    expect(find.byKey(const Key('freshness-quotes')), findsOneWidget);
    expect(find.byKey(const Key('freshness-decisions')), findsOneWidget);

    // 文案：流水摘要 / 行情落后 n 天 / 决策缺失
    expect(find.textContaining('流水 ${_md(d1)}'), findsOneWidget);
    expect(find.text('行情 ${_md(d2)} · 落后 2 个交易日'), findsOneWidget);
    expect(find.text('尚无决策'), findsOneWidget);

    // 颜色语义：状态色（不随涨跌方案变）
    Color cellColor(String key) =>
        ((tester.widget<Container>(find.byKey(Key('freshness-$key'))).decoration) as BoxDecoration).color!;
    expect(cellColor('trades'), StatusColors.goodBg);
    expect(cellColor('quotes'), StatusColors.watchBg);
    expect(cellColor('decisions'), isNot(StatusColors.goodBg));
    expect(cellColor('decisions'), isNot(StatusColors.watchBg));

    // 紧凑形态里有 SyncMenuButton（图标主按钮 + 菜单）
    expect(find.byType(SyncMenuButton), findsOneWidget);
    expect(find.byKey(const Key('sync-main-compact')), findsOneWidget);
    expect(find.byKey(const Key('freshness-recheck')), findsOneWidget);

    // 打开菜单，「只刷新本页」可用
    await tester.tap(find.byTooltip('更多同步方式'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('只刷新「投资组合」页面'));
    await tester.pumpAndSettle();
    expect(refreshed, [1]);

    // 缓存写入 app_meta['ops.freshness_cache']，新控制器可先读缓存渲染
    final cached = await c.loadCachedFreshness();
    expect(cached, isNotNull);
    expect(cached!.trades.status, FreshnessStatus.fresh);
    expect(cached.quotes.status, FreshnessStatus.stale);
    expect(cached.decisions.status, FreshnessStatus.missing);

    final c2 = AppController(db);
    final fromCache = await c2.loadCachedFreshness();
    expect(fromCache, isNotNull);
    expect(c2.freshness, isNotNull, reason: '首帧即可用上次缓存');
    expect(fromCache!.decisions.summary, '尚无决策');
    c2.dispose();
  });

  testWidgets('空库显示 missing 文案；补齐数据后点「重新检查」原地更新为 fresh', (tester) async {
    tester.view.physicalSize = const Size(1400, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: FreshnessBar(controller: c, scope: '数据管理', compact: true)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('尚无交易流水'), findsOneWidget);
    expect(find.text('尚无行情'), findsOneWidget);
    expect(find.text('尚无决策'), findsOneWidget);

    // 补数据：交易日历 + 流水（上一交易日）+ 行情 / 决策（最新交易日）
    await calendar(db);
    await trade(db, d1);
    await quote(db, today);
    await decision(db, today);

    await tester.tap(find.byKey(const Key('freshness-recheck')));
    await tester.pumpAndSettle();

    expect(find.text('尚无行情'), findsNothing);
    expect(find.text('行情 ${_md(today)}'), findsOneWidget);
    expect(find.text('决策 ${_md(today)}'), findsOneWidget);
    expect(find.textContaining('流水 ${_md(d1)}'), findsOneWidget);
    // compact: true 时不内嵌同步按钮，但重检按钮仍在
    expect(find.byType(SyncMenuButton), findsNothing);
    expect(find.byKey(const Key('freshness-recheck')), findsOneWidget);
  });
}
