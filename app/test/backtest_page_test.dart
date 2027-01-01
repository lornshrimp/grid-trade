import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/backtest_page.dart';

void main() {
  testWidgets('回测页：配置项、开始按钮、历史区域与空结果提示', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: BacktestPage(controller: c))));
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
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: BacktestPage(controller: c))));
    await tester.pumpAndSettle();

    expect(find.text('配置'), findsOneWidget);
    expect(find.text('结果'), findsOneWidget);
    // 底部固定操作栏内的主按钮始终可见（窄屏不再溢出、不再被标的列表挤走）
    expect(find.descendant(of: find.byKey(const Key('backtest-pinned-bar')), matching: find.text('开始回测')), findsOneWidget);
  });

  testWidgets('回测页：字段级校验给出红字，非法值不提交', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: BacktestPage(controller: c))));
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