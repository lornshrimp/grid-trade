// v1.0 任务 4.4–4.5：手工流水编辑（弹窗编辑态 + 单事务更新）/ 非手工行只读 / 「记一笔」8 秒内撤销。
import 'package:core_calc/core_calc.dart' show TradeClass;
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';
import 'package:grid_trade_app/src/widgets/manual_trade_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Finder _fieldByLabel(String label) => find.ancestor(of: find.text(label), matching: find.byType(TextField));

Future<void> _seedManualAndImported(AppDatabase db) async {
  final svc = ImportService(db);
  await svc.addManualTrade(const ManualTradeInput(
    date: '2026-12-25',
    code: '510300',
    name: '沪深300ETF',
    tradeClass: TradeClass.buy,
    qty: 100,
    price: 5,
    holder: '张三',
    channel: '证券',
    remark: '备注甲',
  ));
  await db.customStatement(
    "INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) "
    "VALUES ('510500', '2026-12-24', 'buy', 100, -400, 'jt-k', 'jt-1')",
  );
}

void main() {
  testWidgets('编辑态：预填原记录，改数量 / 成交价并清空金额 → 保存后原地更新（数量、金额、dedupKey 不变）', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedManualAndImported(db);
    final c = AppController(db);
    final row = (await db.select(db.factTrades).get()).firstWhere((t) => t.code == '510300');

    ManualTradeResult? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () async {
              result = await showDialog<ManualTradeResult>(
                context: ctx,
                builder: (_) => ManualTradeDialog(controller: c, initial: row),
              );
            },
            child: const Text('打开编辑'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('打开编辑'));
    await tester.pumpAndSettle();

    expect(find.text('编辑手工记录'), findsOneWidget);
    expect(find.text('510300'), findsWidgets, reason: '代码预填');
    expect(find.text('100'), findsWidgets, reason: '数量预填 100');
    expect(find.text('5'), findsWidgets, reason: '成交价预填 5');
    expect(find.text('500'), findsWidgets, reason: '金额预填 500');

    await tester.enterText(_fieldByLabel('数量 *'), '200');
    await tester.enterText(_fieldByLabel('成交价'), '2.5');
    await tester.enterText(_fieldByLabel('金额（选填）'), '');
    await tester.pump();
    await tester.tap(find.text('保存并重算'));
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 150 && result == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await _settle(tester);

    expect(result, isNotNull, reason: '保存成功后弹窗带结果关闭');
    expect(result!.recorded, isTrue);
    expect(result!.tradeId, row.id);
    final after = await (db.select(db.factTrades)..where((t) => t.id.equals(row.id))).getSingle();
    expect(after.qty, closeTo(200, 1e-9));
    expect(after.price, closeTo(2.5, 1e-9));
    expect(after.amount, closeTo(-500, 1e-6), reason: '金额清空后按 数量 × 成交价 重算');
    expect(after.importBatch, row.importBatch, reason: '来源批次不变');
    expect(after.dedupKey, row.dedupKey, reason: 'dedupKey 不变');
    expect((await db.select(db.factTrades).get()).length, 2, reason: '只更新，不新增');
  });

  testWidgets('数据管理流水表：手工行有可用的「编辑 / 删除」；交割单行「编辑」禁用并带提示', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedManualAndImported(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await _settle(tester);

    final rows = await db.select(db.factTrades).get();
    final manual = rows.firstWhere((t) => t.code == '510300');
    final imported = rows.firstWhere((t) => t.code == '510500');

    final editBtn = tester.widget<TextButton>(find.byKey(Key('trade-edit-${manual.id}')));
    expect(editBtn.onPressed, isNotNull, reason: '手工行可编辑');
    expect(find.byKey(Key('trade-delete-${manual.id}')), findsOneWidget);

    final roBtn = tester.widget<TextButton>(find.byKey(Key('trade-edit-readonly-${imported.id}')));
    expect(roBtn.onPressed, isNull, reason: '非手工行编辑禁用');
    final tip = tester.widget<Tooltip>(
      find.ancestor(of: find.byKey(Key('trade-edit-readonly-${imported.id}')), matching: find.byType(Tooltip)).first,
    );
    expect(tip.message, contains('改源文件后重新同步'));

    // 手工行点「编辑」→ 弹出编辑态弹窗（预填原记录）
    await tester.ensureVisible(find.byKey(Key('trade-edit-${manual.id}')));
    await tester.tap(find.byKey(Key('trade-edit-${manual.id}')));
    await _settle(tester);
    expect(find.text('编辑手工记录'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await _settle(tester);
  });

  testWidgets('「记一笔」保存后顶部提示提供「撤销」（超过 2.6 秒仍可见）；点撤销删掉本批这一条并重算', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await _settle(tester);

    await tester.ensureVisible(find.text('记一笔'));
    await tester.tap(find.text('记一笔'));
    await _settle(tester);
    expect(find.text('记一笔'), findsWidgets);

    await tester.enterText(_fieldByLabel('代码 *（可输入代码 / 名称在线搜索）'), '510300');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(_fieldByLabel('数量 *'), '100');
    await tester.enterText(_fieldByLabel('成交价'), '4');
    await tester.pump();

    await tester.tap(find.text('保存并重算'));
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 200; i++) {
        final rows = await db.select(db.factTrades).get();
        if (rows.isNotEmpty && !find.text('记一笔').evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await _settle(tester);

    expect(await db.select(db.factTrades).get(), hasLength(1), reason: '记账成功写入 1 条');
    expect(find.byKey(const Key('toast-action')), findsOneWidget, reason: '顶部提示带「撤销」');
    expect(find.text('撤销'), findsOneWidget);

    // 超过普通 toast 的 2.6 秒仍然可见（撤销窗口 8 秒）
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('toast-action')), findsOneWidget);

    await tester.tap(find.byKey(const Key('toast-action')));
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 200; i++) {
        final rows = await db.select(db.factTrades).get();
        if (rows.isEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await _settle(tester);
    expect(await db.select(db.factTrades).get(), isEmpty, reason: '撤销删掉了这条');

    // 走完剩余定时器（8 秒撤销窗口），避免遗留 pending timer
    await tester.pump(const Duration(seconds: 9));
  });
}
