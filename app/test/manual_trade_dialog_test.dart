import 'package:core_calc/core_calc.dart' show ActionKind;
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/decision_summary.dart';
import 'package:grid_trade_app/src/widgets/manual_trade_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('记一笔弹窗（决策带入）：带入方向/数量/参考价，保存后写入 fact_trades 并返回结果', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    final controller = AppController(db);
    ManualTradeResult? result;
    const sum = DecisionSummary(
      tone: DecisionTone.buy,
      conclusion: '测试结论',
      kind: ActionKind.buy,
      code: '510300',
      name: '沪深300ETF',
      qty: 1200,
      refPrice: 3.851,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () async {
              result = await showDialog<ManualTradeResult>(
                context: ctx,
                builder: (_) => ManualTradeDialog(controller: controller, preset: sum),
              );
            },
            child: const Text('打开'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('记一笔：已按此单成交'), findsOneWidget);
    expect(find.text('510300'), findsWidgets, reason: '代码带入');
    expect(find.text('1200'), findsWidgets, reason: '数量带入');
    expect(find.text('3.851'), findsWidgets, reason: '参考价带入成交价');

    // 抽两只按钮（「保存并重算」）。内存库会直接在主 isolate 里跑增量计算，用 runAsync 等真实异步完成。
    final saveBtn = find.text('保存并重算');
    expect(saveBtn, findsOneWidget);
    await tester.tap(saveBtn);
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && result == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();

    expect(result, isNotNull, reason: '保存成功后弹窗应带着结果关闭');
    expect(result!.recorded, isTrue);
    expect(result!.code, '510300');
    expect(result!.tracked, isTrue, reason: '买入后 510300 持仓 > 0，自动纳入追踪范围');

    final rows = await db.select(db.factTrades).get();
    expect(rows.length, 1);
    expect(rows.first.date, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    expect(rows.first.code, '510300');
    expect(rows.first.name, '沪深300ETF');
    expect(rows.first.tradeClass, 'buy');
    expect(rows.first.qty, 1200);
    expect(rows.first.price, 3.851);
    expect(rows.first.amount, closeTo(-4621.2, 0.01), reason: '资金视角：买入为负（付出），金额 = 数量 × 成交价');
    expect(rows.first.importBatch, startsWith(kManualBatchPrefix));
  });
}