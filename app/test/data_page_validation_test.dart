import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';

Finder _fieldByLabel(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byType(TextField),
    );

/// v1.1：手工估值表单默认收进「高级：手工估值与自定义接口」折叠区，先展开再操作。
Future<void> _expandValuationAdvanced(WidgetTester tester) async {
  final tile = find.byKey(const Key('valuation-manual-advanced'));
  await tester.ensureVisible(tile);
  await tester.tap(find.text('高级：手工估值与自定义接口'));
  await tester.pumpAndSettle();
  expect(find.text('保存估值'), findsOneWidget);
}

void main() {
  testWidgets('手工估值：非法输入不落库，字段下方给出原因', (tester) async {
    tester.view.physicalSize = const Size(1400, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await tester.pumpAndSettle();
    await _expandValuationAdvanced(tester);

    await tester.enterText(_fieldByLabel('指数名称（如 沪深300）'), '沪深300');
    await tester.enterText(_fieldByLabel('PE/PB百分位'), 'abc');
    await tester.pump();

    await tester.ensureVisible(find.text('保存估值'));
    await tester.tap(find.text('保存估值'));
    await tester.pumpAndSettle();

    // 字段下方红字 + 汇总提示，且没有写库
    expect(find.textContaining('请填数字'), findsWidgets);
    expect(find.textContaining('有输入不合法'), findsOneWidget);
    // 顶部就近提示（UX-13）
    expect(find.textContaining('估值未保存'), findsOneWidget);
    // 等提示自动消失，避免测试结束时有未完成的定时器
    await tester.pump(const Duration(seconds: 3));
    final count = (await db.customSelect('SELECT COUNT(*) AS c FROM fact_valuations').getSingle()).read<int>('c');
    expect(count, 0, reason: '非法输入不得写入估值表');
  });

  testWidgets('手工估值：合法输入保存成功并在卡片内给出生效提示', (tester) async {
    tester.view.physicalSize = const Size(1400, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await tester.pumpAndSettle();
    await _expandValuationAdvanced(tester);

    await tester.enterText(_fieldByLabel('指数名称（如 沪深300）'), '沪深300');
    await tester.enterText(_fieldByLabel('PE/PB百分位'), '0.35');
    await tester.enterText(_fieldByLabel('ROE'), '0.15');
    await tester.enterText(_fieldByLabel('景气度'), '60');
    await tester.pump();

    await tester.ensureVisible(find.text('保存估值'));
    await tester.tap(find.text('保存估值'));
    await tester.pumpAndSettle();

    expect(find.textContaining('✓ 估值已保存'), findsOneWidget);
    final count = (await db.customSelect('SELECT COUNT(*) AS c FROM fact_valuations').getSingle()).read<int>('c');
    expect(count, 1);
  });
}
