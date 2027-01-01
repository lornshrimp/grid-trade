import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/backtest_page.dart';

void main() {
  testWidgets('回测页：配置项、开始按钮、历史区域与空结果提示', (tester) async {
    // 带 AppBar 后可用高度变少，把测试窗口开高一点，让「运行历史」也在首屏渲染范围内。
    tester.view.physicalSize = const Size(1400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: BacktestPage(controller: c)));
    await tester.pumpAndSettle();
    expect(find.text('回测配置'), findsOneWidget);
    expect(find.text('开始日期（YYYY-MM-DD）'), findsOneWidget);
    expect(find.text('结束日期（YYYY-MM-DD）'), findsOneWidget);
    expect(find.text('成交价'), findsOneWidget);
    expect(find.text('网格锚点'), findsOneWidget);
    expect(find.text('开始回测'), findsOneWidget);
    expect(find.text('运行历史'), findsOneWidget);
    expect(find.text('暂无可用标的，请先同步行情并维护追踪标的'), findsOneWidget);
    expect(find.textContaining('在配置区设置区间与标的后点「开始回测」'), findsOneWidget);
  });

  testWidgets('回测页窄屏：配置/结果可切换，开始回测固定在底部操作栏', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: BacktestPage(controller: c)));
    await tester.pumpAndSettle();

    expect(find.text('配置'), findsOneWidget);
    expect(find.text('结果'), findsOneWidget);
    // 底部固定操作栏内的主按钮始终可见（窄屏不再溢出、不再被标的列表挤走）
    expect(find.descendant(of: find.byKey(const Key('backtest-pinned-bar')), matching: find.text('开始回测')), findsOneWidget);
  });

  testWidgets('回测页：作为二级页推进来时带返回入口（返回箭头 + 「返回主界面」），点了能回到主界面', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => BacktestPage(controller: c))),
              child: const Text('去回测'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('去回测'));
    await tester.pumpAndSettle();

    // 标题栏 + 系统返回箭头 + 写明的「返回主界面」
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('回测'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byKey(const Key('backtest-back')), findsOneWidget);

    await tester.tap(find.byKey(const Key('backtest-back')));
    await tester.pumpAndSettle();
    expect(find.text('去回测'), findsOneWidget, reason: '回到推进来的页面（主界面）');
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('回测页：字段级校验给出红字，非法值不提交', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: BacktestPage(controller: c)));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.ancestor(of: find.text('初始资金'), matching: find.byType(TextField)),
      '-5',
    );
    await tester.pump();
    await tester.tap(find.text('开始回测'));
    await tester.pump();

    // 字段下方红字（日期为空 + 资金不合法）
    expect(find.text('请填写开始日期，格式 YYYY-MM-DD'), findsOneWidget);
    expect(find.text('初始资金需大于 0'), findsOneWidget);
    // 固定操作栏汇总，且没有发起回测
    expect(find.textContaining('项配置不合法'), findsOneWidget);
    expect(c.busy, isFalse);
    expect(c.lastBacktestRunId, isNull);
  });
}