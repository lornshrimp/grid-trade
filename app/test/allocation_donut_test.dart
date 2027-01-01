// v1.0 任务 3.4：资产分布环形图——四维切换、≤8 片 + 其余、点击与行联动、Semantics 标签、中心总额。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/widgets/allocation_donut.dart';
import 'package:material_ui/material_ui.dart';

PortfolioAllocation _alloc({int extraTypes = 0}) {
  final types = <TypeAllocation>[
    const TypeAllocation(label: '股票', count: 2, marketValue: 600, investCost: 500, weight: 0.6),
    const TypeAllocation(label: '基金', count: 1, marketValue: 400, investCost: 500, weight: 0.4),
    for (var i = 0; i < extraTypes; i++)
      TypeAllocation(label: '类型$i', count: 1, marketValue: 10, investCost: 10, weight: 0.01),
  ];
  return PortfolioAllocation(
    total: 1000,
    types: types,
    topSlices: const [
      PositionSlice(code: '600001', name: '甲股', marketValue: 600, weight: 0.6, pnlRate: 0.2),
      PositionSlice(code: '510001', name: '乙基金', marketValue: 400, weight: 0.4, pnlRate: -0.2),
    ],
    topLimit: 15,
    restSlices: const [],
    restCount: 0,
    restValue: 0,
    buckets: const [
      PnlBucket(key: 'profit', label: '盈利', count: 1, marketValue: 600, weight: 0.6),
      PnlBucket(key: 'loss10to20', label: '浮亏 10~20%', count: 1, marketValue: 400, weight: 0.4),
    ],
    accounts: const [
      AccountSlice(label: '示例券商', count: 2, marketValue: 1000, weight: 1.0),
    ],
    indexes: const [
      IndexSlice(indexName: '沪深300', count: 1, marketValue: 600, weight: 0.6),
    ],
    unclassifiedCount: 1,
    unclassifiedValue: 400,
  );
}

void main() {
  test('buildDonutSlices：≤8 片原样返回；超过 8 片时前 7 + 其余（合计值 / 只数）', () {
    final few = [
      for (var i = 0; i < 3; i++)
        AllocationSlice(key: 'k$i', label: 'L$i', value: 10, weight: 0.1),
    ];
    expect(buildDonutSlices(few).length, 3);
    expect(buildDonutSlices(few).any((s) => s.isRest), isFalse);

    final many = [
      for (var i = 0; i < 10; i++)
        AllocationSlice(key: 'k$i', label: 'L$i', value: 10, weight: 0.1, count: i == 0 ? 1 : 1),
    ];
    final out = buildDonutSlices(many);
    expect(out.length, kDonutMaxSlices);
    expect(out.last.isRest, isTrue);
    expect(out.last.label, '其余 3 只');
    expect(out.last.value, 30);
    expect(out.take(7).every((s) => !s.isRest), isTrue);
  });

  testWidgets('环形图：默认按类型、中心总额、图例四维切换、点击图例回调、其余片可回调', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final selected = <String>[];
    var restTapped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AllocationChart(
            allocation: _alloc(extraTypes: 8),
            accounts: const [AccountSlice(label: '示例券商', count: 2, marketValue: 1000, weight: 1.0)],
            onSelect: (s) => selected.add(s.label),
            onSelectRest: () => restTapped++,
          ),
        ),
      ),
    ));

    // 默认维度：按类型；中心显示维度 + 合计
    expect(find.byKey(const Key('donut-canvas')), findsOneWidget);
    expect(find.text('按类型 · 合计'), findsOneWidget);
    expect(find.text('¥1,000.00'), findsOneWidget);
    expect(find.byKey(const Key('donut-legend-type:股票')), findsOneWidget);
    expect(find.byKey(const Key('donut-legend-type:基金')), findsOneWidget);

    // 点击图例 → 回调该片
    await tester.tap(find.byKey(const Key('donut-legend-type:基金')));
    await tester.pump();
    expect(selected, ['基金']);

    // 切到按指数：列出来自 allocation.indexes + 未绑定指数
    await tester.tap(find.byKey(const Key('donut-dim-byIndex')));
    await tester.pump();
    expect(find.byKey(const Key('donut-legend-index:沪深300')), findsOneWidget);
    expect(find.byKey(const Key('donut-legend-index:__none__')), findsOneWidget);
    expect(find.text('按指数 · 合计'), findsOneWidget);

    // 切到按盈亏 / 按账户
    await tester.tap(find.byKey(const Key('donut-dim-byPnl')));
    await tester.pump();
    expect(find.byKey(const Key('donut-legend-bucket:profit')), findsOneWidget);
    await tester.tap(find.byKey(const Key('donut-dim-byAccount')));
    await tester.pump();
    expect(find.byKey(const Key('donut-legend-account:示例券商')), findsOneWidget);

    // 回到按类型：9 个类型 → 8 片，最后一片「其余」
    await tester.tap(find.byKey(const Key('donut-dim-byType')));
    await tester.pump();
    expect(find.byKey(const Key('donut-legend-__rest__')), findsOneWidget);
    expect(find.textContaining('其余 '), findsOneWidget);
    await tester.tap(find.byKey(const Key('donut-legend-__rest__')));
    await tester.pump();
    expect(restTapped, 1);
  });

  testWidgets('环形图：Semantics 标签（图 + 每行图例）、空数据显示提示', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AllocationChart(
            allocation: _alloc(),
            accounts: const [],
          ),
        ),
      ),
    ));
    expect(find.bySemanticsLabel(RegExp(r'资产分布环形图（按类型）')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'股票 ¥600\.00 60\.0%')), findsWidgets);
    handle.dispose();

    // 空分布：给提示，不画
    final empty = PortfolioAllocation(
      total: 0,
      types: const [],
      topSlices: const [],
      topLimit: 15,
      restSlices: const [],
      restCount: 0,
      restValue: 0,
      buckets: const [],
      accounts: const [],
      indexes: const [],
      unclassifiedCount: 0,
      unclassifiedValue: 0,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: AllocationChart(allocation: empty, accounts: const []))),
    ));
    expect(find.text('当前维度没有可分的市值。'), findsOneWidget);
    expect(find.byKey(const Key('donut-canvas')), findsNothing);
  });
}
