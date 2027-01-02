// v0.10-cash-position 任务 2.2：CashDialog 弹窗（追加 / 删除行 / 类型切换 / 实时合计 / 校验禁用保存 /
// 保存 / 清空二次确认 / 取消不改配置 / 800×600 不溢出）。
//
// 所有金额、名称均为合成示例值。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/widgets/cash_dialog.dart';
import 'package:grid_trade_app/src/widgets/top_toast.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// 测试用的「今天」：固定为 2026-12-25（经 [showCashDialog] 的 today 参数注入，与控制器校验口径一致）。
final DateTime _today = DateTime(2026, 12, 25, 10, 30);

Widget _host(AppController c) => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () async {
                // 与组合页一致：弹窗返回文案后由宿主用 showTopToast 显示。
                final msg = await showCashDialog(ctx, c, today: _today);
                if (msg != null && ctx.mounted) showTopToast(ctx, msg);
              },
              child: const Text('打开现金'),
            ),
          ),
        ),
      ),
    );

Future<void> _open(WidgetTester tester, AppController c) async {
  await tester.pumpWidget(_host(c));
  await tester.tap(find.text('打开现金'));
  await _settle(tester);
}

/// 弹出菜单里选一个类型（DropdownButtonFormField 展开后点同名菜单项）。
Future<void> _pickKind(WidgetTester tester, int i, CashKind kind) async {
  await tester.tap(find.byKey(Key('cash-kind-$i')));
  await _settle(tester);
  await tester.tap(find.text(kind.label).last);
  await _settle(tester);
}

void main() {
  testWidgets('新建且未配置：默认今天 + 一条空行，未填金额时保存禁用且不显示报错；录入并保存写库、关闭、toast', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    final jobs = <String>[];
    c.debugJobOverride = (kind, full) async {
      jobs.add(kind);
      return 'unexpected';
    };

    await _open(tester, c);
    expect(find.byKey(const Key('cash-dialog')), findsOneWidget);
    expect(find.textContaining('只用于计算含现金总资产与仓位比例'), findsOneWidget);

    final asOf = tester.widget<TextField>(find.byKey(const Key('cash-asof')));
    expect(asOf.controller!.text, '2026-12-25', reason: '默认今天');

    // 初始：一条空行；保存禁用；不提前亮红
    expect(find.byKey(const Key('cash-amount-0')), findsOneWidget);
    FilledButton saveBtn() => tester.widget<FilledButton>(find.byKey(const Key('cash-save')));
    expect(saveBtn().onPressed, isNull);
    expect(find.byKey(const Key('cash-errors')), findsNothing);

    // 名称已填、金额留空：仍不提前亮红
    await tester.enterText(find.byKey(const Key('cash-label-0')), '活期存款');
    await _settle(tester);
    expect(saveBtn().onPressed, isNull);
    expect(find.byKey(const Key('cash-errors')), findsNothing);

    // 金额填 50000：合计实时更新，保存可用
    await tester.enterText(find.byKey(const Key('cash-amount-0')), '50000');
    await _settle(tester);
    expect(find.text('现金合计 ¥50,000.00'), findsOneWidget);
    expect(saveBtn().onPressed, isNotNull);

    // 加一条：默认 bank，改成货币基金，填 30000.5 → 合计累加
    await tester.tap(find.byKey(const Key('cash-add-item')));
    await _settle(tester);
    expect(find.byKey(const Key('cash-label-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cash-add-item')));
    await _settle(tester);
    expect(find.byKey(const Key('cash-amount-2')), findsOneWidget);
    // 第三行先删掉，回到 2 行
    await tester.tap(find.byKey(const Key('cash-remove-2')));
    await _settle(tester);
    expect(find.byKey(const Key('cash-amount-2')), findsNothing);
    await tester.enterText(find.byKey(const Key('cash-label-1')), '货币基金');
    await tester.enterText(find.byKey(const Key('cash-amount-1')), '30,000.5');
    await tester.enterText(find.byKey(const Key('cash-note-1')), 'T+0 可取');
    await _pickKind(tester, 1, CashKind.moneyFund);
    await _settle(tester);
    expect(find.text('现金合计 ¥80,000.50'), findsOneWidget);
    expect(saveBtn().onPressed, isNotNull);

    // 保存：写库、关闭弹窗、顶部 toast
    await tester.tap(find.byKey(const Key('cash-save')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byKey(const Key('cash-dialog')), findsNothing);
    expect(jobs, isEmpty, reason: '保存不触发同步 / 计算 / 备份');
    final stored = await c.loadCashSettings();
    expect(stored.asOf, '2026-12-25');
    expect(stored.items, hasLength(2));
    expect(stored.items[0].label, '活期存款');
    expect(stored.items[0].kind, CashKind.bank);
    expect(stored.items[0].amount, 50000);
    expect(stored.items[1].label, '货币基金');
    expect(stored.items[1].kind, CashKind.moneyFund);
    expect(stored.items[1].amount, closeTo(30000.5, 1e-9));
    expect(stored.items[1].note, 'T+0 可取');
    expect(find.textContaining('已保存现金余额 ¥80,000.50（截至 2026-12-25）'), findsOneWidget);
    // 让 toast 定时器走完，避免 pending timer。
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('已有配置：预填明细与日期；非法日期 / 负金额 / 重名显示中文错误并禁用保存；取消不改配置', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    c.cashClock = () => _today;
    await c.saveCashSettings(const CashSettings(
      asOf: '2026-12-20',
      items: [
        CashItem(id: 'cash-a', label: '活期存款', kind: CashKind.bank, amount: 50000),
        CashItem(id: 'cash-b', label: '货币基金', kind: CashKind.moneyFund, amount: 20000),
      ],
    ));

    await _open(tester, c);
    final asOf = tester.widget<TextField>(find.byKey(const Key('cash-asof')));
    expect(asOf.controller!.text, '2026-12-20', reason: '预填既有日期');
    expect(tester.widget<TextField>(find.byKey(const Key('cash-label-0'))).controller!.text, '活期存款');
    expect(tester.widget<TextField>(find.byKey(const Key('cash-amount-0'))).controller!.text, '50000');
    expect(tester.widget<TextField>(find.byKey(const Key('cash-label-1'))).controller!.text, '货币基金');
    expect(find.text('现金合计 ¥70,000.00'), findsOneWidget);

    FilledButton saveBtn() => tester.widget<FilledButton>(find.byKey(const Key('cash-save')));

    // 未来日期（晚于今天 2026-12-25）
    await tester.enterText(find.byKey(const Key('cash-asof')), '2026-12-26');
    await _settle(tester);
    expect(find.text('现金数据日期不能晚于今天'), findsOneWidget);
    expect(saveBtn().onPressed, isNull);

    // 非法日期
    await tester.enterText(find.byKey(const Key('cash-asof')), '2026-02-30');
    await _settle(tester);
    expect(find.text('现金数据日期格式应为 YYYY-MM-DD'), findsOneWidget);
    expect(saveBtn().onPressed, isNull);

    // 恢复合法日期
    await tester.enterText(find.byKey(const Key('cash-asof')), '2026-12-24');
    await _settle(tester);
    expect(find.byKey(const Key('cash-errors')), findsNothing);
    expect(saveBtn().onPressed, isNotNull);

    // 负金额
    await tester.enterText(find.byKey(const Key('cash-amount-0')), '-5');
    await _settle(tester);
    expect(find.text('第 1 条现金明细的金额必须是不小于 0 的数字'), findsOneWidget);
    expect(saveBtn().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('cash-amount-0')), '50000');
    await _settle(tester);

    // 非数字金额
    await tester.enterText(find.byKey(const Key('cash-amount-1')), 'abc');
    await _settle(tester);
    expect(find.text('第 2 条现金明细的金额必须是不小于 0 的数字'), findsOneWidget);
    expect(saveBtn().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('cash-amount-1')), '20000');
    await _settle(tester);

    // 重名（不区分大小写：用英文名演示）
    await tester.enterText(find.byKey(const Key('cash-label-1')), '活期存款');
    await _settle(tester);
    expect(find.text('现金明细名称重复：活期存款'), findsOneWidget);
    expect(saveBtn().onPressed, isNull);

    // 取消：不改库、弹窗关闭
    await tester.tap(find.text('取消'));
    await _settle(tester);
    expect(find.byKey(const Key('cash-dialog')), findsNothing);
    final after = await c.loadCashSettings();
    expect(after.asOf, '2026-12-20');
    expect(after.items, hasLength(2));
    expect(after.items[1].label, '货币基金');
    expect(after.items[0].amount, 50000);
  });

  testWidgets('清空：无配置时按钮禁用；有配置时二次确认后清空并关闭（取消确认不清空）', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);

    // 无配置 + 空行：清空按钮禁用；取消关闭
    await _open(tester, c);
    final clearNothing = tester.widget<ButtonStyleButton>(
      find.byWidgetPredicate((w) => w is TextButton && w.key == const Key('cash-clear')),
    );
    expect(clearNothing.onPressed, isNull);
    await tester.tap(find.text('取消'));
    await _settle(tester);
    expect(find.byKey(const Key('cash-dialog')), findsNothing);

    // 已有配置
    await c.saveCashSettings(const CashSettings(
      asOf: '2026-12-24',
      items: [CashItem(id: 'cash-a', label: '活期存款', kind: CashKind.bank, amount: 1000)],
    ));
    await _open(tester, c);
    final clearEnabled = tester.widget<ButtonStyleButton>(
      find.byWidgetPredicate((w) => w is TextButton && w.key == const Key('cash-clear')),
    );
    expect(clearEnabled.onPressed, isNotNull);

    // 点清空 → 二次确认 → 取消：不清空
    await tester.tap(find.byKey(const Key('cash-clear')));
    await _settle(tester);
    expect(find.text('清空现金设置？'), findsOneWidget);
    await tester.tap(find.text('取消').last);
    await _settle(tester);
    expect(find.text('清空现金设置？'), findsNothing);
    expect((await c.loadCashSettings()).hasCash, isTrue);

    // 再点清空 → 确认：清空并关闭、toast
    await tester.tap(find.byKey(const Key('cash-clear')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('cash-clear-confirm')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byKey(const Key('cash-dialog')), findsNothing);
    expect((await c.loadCashSettings()).hasCash, isFalse);
    expect(find.text('已清除现金设置'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('保存失败（控制器抛错）：弹窗保留、显示中文错误', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = _ThrowingController(db);
    c.cashClock = () => _today;

    await _open(tester, c);
    await tester.enterText(find.byKey(const Key('cash-label-0')), '活期存款');
    await tester.enterText(find.byKey(const Key('cash-amount-0')), '100');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('cash-save')));
    await _settle(tester);
    expect(find.byKey(const Key('cash-dialog')), findsOneWidget, reason: '失败保留弹窗与输入');
    expect(find.textContaining('写入失败'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('cash-label-0'))).controller!.text, '活期存款');
  });

  testWidgets('800×600 窄窗不溢出：弹窗打开、加多条、空行不显示报错', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    c.cashClock = () => _today;
    await c.saveCashSettings(const CashSettings(
      asOf: '2026-12-24',
      items: [
        CashItem(id: 'cash-a', label: '活期存款', kind: CashKind.bank, amount: 50000, note: '工资卡'),
        CashItem(id: 'cash-b', label: '货币基金', kind: CashKind.moneyFund, amount: 30000),
      ],
    ));

    await _open(tester, c);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('cash-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cash-add-item')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('cash-add-item')));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    // 纵向滚动到底部操作区，按钮仍可点到
    await tester.ensureVisible(find.byKey(const Key('cash-save')));
    await _settle(tester);
    expect(find.byKey(const Key('cash-save')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// 保存总是失败的假控制器（验证失败路径保留弹窗与输入）。
class _ThrowingController extends AppController {
  _ThrowingController(super.db);

  @override
  Future<String> saveCashSettings(CashSettings settings) async {
    throw ArgumentError('写入失败：模拟错误');
  }
}
