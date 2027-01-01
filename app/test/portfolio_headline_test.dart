// v1.0 任务 3.2 / 3.3：组合页首屏——结论句四种句式、4 个主数字（带比较）、下一步（NextActionTile）。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/widgets/portfolio_headline.dart';
import 'package:grid_trade_app/src/widgets/portfolio_snapshot_bar.dart';
import 'package:material_ui/material_ui.dart';

PortfolioSnapshot _snap({
  String? asOf = '2026-12-25',
  String? prev = '2026-12-24',
  int count = 3,
  int unpriced = 0,
  double marketValue = 67000,
  double investCost = 65000,
  double? todayPnl = 500,
  double? todayPct = 0.0075,
  double? cumulative = 32000,
}) =>
    PortfolioSnapshot(
      asOf: asOf,
      prevDate: prev,
      calendarLatest: '2026-12-25',
      staleTradingDays: 0,
      marketValue: marketValue,
      investCost: investCost,
      holdingsCount: count,
      stockCount: count,
      fundCount: 0,
      otherCount: 0,
      top1Weight: 0.4,
      top5Weight: 1.0,
      top10Weight: 1.0,
      hhi: 0.34,
      todayPnl: todayPnl,
      todayPct: todayPct,
      cumulativeNetInvest: 35000,
      cumulativeTotalPnl: cumulative,
      firstTradeDate: '2026-01-05',
      unpricedCount: unpriced,
    );

PortfolioHealth _health({
  int good = 1,
  int watch = 1,
  int alert = 1,
  int missing = 0,
  List<PortfolioSuggestion> suggestions = const [],
}) {
  PortfolioCheck c(String key, PortfolioLevel lvl) => PortfolioCheck(
        key: key,
        title: key,
        level: lvl,
        valueText: '—',
        ruleText: '—',
        detail: null,
        target: PortfolioTarget.none,
      );
  return PortfolioHealth(
    checks: [
      for (var i = 0; i < good; i++) c('g$i', PortfolioLevel.good),
      for (var i = 0; i < watch; i++) c('w$i', PortfolioLevel.watch),
      for (var i = 0; i < alert; i++) c('a$i', PortfolioLevel.alert),
      for (var i = 0; i < missing; i++) c('m$i', PortfolioLevel.missing),
    ],
    suggestions: suggestions,
  );
}

PortfolioChanges _changes({double? todayPnl = 500, double? todayPct = 0.0075}) => PortfolioChanges(
      asOf: '2026-12-25',
      prevDate: '2026-12-24',
      todayPnl: todayPnl,
      todayPct: todayPct,
      gainers: const [],
      losers: const [],
      tradeCount: 0,
      tradeAmount: 0,
      tradeSources: const [],
      addedCodes: const [],
      removedCodes: const [],
      watchItems: const [],
    );

void main() {
  group('结论句四种句式（同一函数）', () {
    test('正常：浮动盈亏 + 今日 + 体检计数', () {
      final t = portfolioHeadlineText(s: _snap(), h: _health(missing: 2), busy: false);
      expect(t, '浮动盈亏 +¥2,000.00（+3.08%） · 今日 +¥500.00 · 体检 1 良好 / 1 留意 / 1 预警 / 2 待补数据');
    });

    test('无持仓：给出去哪里开始', () {
      final t = portfolioHeadlineText(s: _snap(asOf: null, count: 0), h: _health(), busy: false);
      expect(t, contains('还没有持仓数据'));
    });

    test('计算中：先显示上一次结果', () {
      expect(portfolioHeadlineText(s: _snap(), h: _health(), busy: true), kHeadlineBusyText);
    });

    test('行情未同步（全部持仓缺行情）：不猜市值', () {
      final t = portfolioHeadlineText(s: _snap(count: 4, unpriced: 4, marketValue: 0), h: _health(), busy: false);
      expect(t, contains('4 只持仓都还没有行情'));
      expect(t, isNot(contains('浮动盈亏')));
    });

    test('今日盈亏缺失时不出「今日」段（不猜）', () {
      final t = portfolioHeadlineText(s: _snap(todayPnl: null), h: _health(), busy: false);
      expect(t, isNot(contains('今日')));
    });
  });

  testWidgets('PortfolioHeadline：4 个主数字 + 较上一交易日比较（缺失不猜）', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PortfolioHeadline(
            snapshot: _snap(),
            health: _health(),
            changes: _changes(todayPnl: 500, todayPct: 0.0075),
            busy: false,
          ),
        ),
      ),
    ));
    expect(find.byKey(const Key('portfolio-headline')), findsOneWidget);
    expect(find.byKey(const Key('headline-kpi-marketValue')), findsOneWidget);
    expect(find.byKey(const Key('headline-kpi-todayPnl')), findsOneWidget);
    expect(find.byKey(const Key('headline-kpi-pnl')), findsOneWidget);
    expect(find.byKey(const Key('headline-kpi-cumulative')), findsOneWidget);
    expect(find.text('较上一交易日 +¥500.00（+0.75%）'), findsOneWidget);
    expect(find.text('¥67,000.00'), findsOneWidget);
    expect(find.text('¥32,000.00'), findsOneWidget);

    // todayPnl 缺失 → 总市值卡不显示比较，改用持仓只数说明（不猜）
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PortfolioHeadline(
            snapshot: _snap(todayPnl: null, todayPct: null),
            health: _health(),
            changes: _changes(todayPnl: null, todayPct: null),
            busy: false,
          ),
        ),
      ),
    ));
    expect(find.textContaining('较上一交易日'), findsNothing);
    expect(find.textContaining('3 只 · 股票 3 · 基金 0'), findsOneWidget);
  });

  testWidgets('NextActionTile：优先决策清单类建议 → 按钮「去决策清单」；否则看体检 / 看分布', (tester) async {
    PortfolioTarget? tapped;
    String? jumped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NextActionTile(
          health: _health(suggestions: const [
            PortfolioSuggestion(text: '最大单一持仓 40.0%，查看权重分布', target: PortfolioTarget.holdingsAll),
            PortfolioSuggestion(text: '有 2 只需要调整', target: PortfolioTarget.decisionPage),
          ]),
          onTarget: (t) => tapped = t,
          onJump: (id) => jumped = id,
        ),
      ),
    ));
    expect(find.byKey(const Key('next-action-tile')), findsOneWidget);
    expect(find.text('去决策清单'), findsOneWidget);
    await tester.tap(find.byKey(const Key('next-action-primary')));
    expect(tapped, PortfolioTarget.decisionPage);

    // 没有建议 → 看体检 / 看分布
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NextActionTile(health: _health(), onTarget: (_) {}, onJump: (id) => jumped = id),
      ),
    ));
    expect(find.byKey(const Key('next-action-primary')), findsNothing);
    await tester.tap(find.byKey(const Key('next-action-health')));
    expect(jumped, 'health');
    await tester.tap(find.byKey(const Key('next-action-allocation')));
    expect(jumped, 'allocation');
  });

  testWidgets('组合页：首屏有结论句与下一步，且不再出现组合快照条、今日变化里不再重复今日盈亏大字', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('600001', '甲股', '股票', '场内', 1, 1)",
    );
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
    await db.customStatement(
      'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (1, ?, 1000, 20000, 21000)',
      ['2026-12-25'],
    );
    await db.customStatement(
      'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
      "VALUES ('600001', '2026-12-25', 'buy', 1000, -20000, 'k1', 'tr-1')",
    );
    await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");

    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c, onOpenPage: (_) {})));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(find.byKey(const Key('portfolio-headline')), findsOneWidget);
    expect(find.byKey(const Key('next-action-tile')), findsOneWidget);
    expect(find.byType(PortfolioSnapshotBar), findsNothing, reason: '组合页去重：组合快照条只留在别的页');
    expect(find.text('不含资金流影响'), findsNothing, reason: '今日变化段不再重复今日盈亏大字');
    expect(find.byKey(const Key('subnav-health')), findsOneWidget);
    expect(find.byKey(const Key('donut-canvas')), findsOneWidget);
  });
}
