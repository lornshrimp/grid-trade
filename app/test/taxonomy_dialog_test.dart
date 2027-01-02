// v0.9.2 任务 2.2：TaxonomyDialog 弹窗（标签表 / 新增 / 重命名 / 目标非法 / 合计超限 / 重名 / 空名 /
// 容差 / 归类与搜索 / 批量 / 候选只合并不落库 / 取消不写入 / 保存失败 / 800×600 不溢出 / 无持仓）。
//
// 所有代码、名称、金额均为合成示例值。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/widgets/taxonomy_dialog.dart';
import 'package:grid_trade_app/src/widgets/top_toast.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Widget _host(AppController c) => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () async {
                final msg = await showTaxonomyDialog(ctx, c);
                if (msg != null && ctx.mounted) showTopToast(ctx, msg);
              },
              child: const Text('打开赛道'),
            ),
          ),
        ),
      ),
    );

Future<void> _open(WidgetTester tester, AppController c) async {
  await tester.pumpWidget(_host(c));
  await tester.tap(find.text('打开赛道'));
  await _settle(tester);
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

/// 三只示例持仓：600001 股票（未绑指数）、510001 基金（沪深300）、510002 基金（沪深300）。
Future<void> _seedThree(AppDatabase db) async {
  await _seedHolding(db, accountId: 1, code: '600001', name: '甲股', type: '股票', qty: 100, cost: 1000, balance: 1200);
  await _seedHolding(db, accountId: 2, code: '510001', name: '丙基金', type: '基金', indexName: '沪深300', qty: 300, cost: 3000, balance: 3300);
  await _seedHolding(db, accountId: 3, code: '510002', name: '丁基金', type: '基金', indexName: '沪深300', qty: 400, cost: 4000, balance: 3600);
  await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");
}

Future<void> _pickAssign(WidgetTester tester, String code, String label) async {
  await tester.tap(find.byKey(Key('taxonomy-assign-$code')));
  await _settle(tester);
  await tester.tap(find.text(label).last);
  await _settle(tester);
}

FilledButton _saveBtn(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const Key('taxonomy-save')));

void main() {
  testWidgets('空配置首开：弹窗出现、无标签提示、合计 0/100、无错误；新增标签填名保存 → 写库 + toast + 不触发任务', (tester) async {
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
    await _seedThree(db);

    await _open(tester, c);
    expect(find.byKey(const Key('taxonomy-dialog')), findsOneWidget);
    expect(find.textContaining('还没有标签'), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-add-tag')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-suggest')), findsOneWidget);
    expect(find.text('目标合计 0.0% · 余量 100.0%'), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-errors')), findsNothing);
    expect(_saveBtn(tester).onPressed, isNotNull, reason: '无标签（清空配置）也可保存');

    await tester.tap(find.byKey(const Key('taxonomy-add-tag')));
    await _settle(tester);
    // 新行名称为空：不提前亮红，但保存禁用
    expect(find.byKey(const Key('taxonomy-tag-name-0')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-tag-error-0')), findsNothing);
    expect(_saveBtn(tester).onPressed, isNull);

    await tester.enterText(find.byKey(const Key('taxonomy-tag-name-0')), '宽基');
    await _settle(tester);
    expect(_saveBtn(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byKey(const Key('taxonomy-dialog')), findsNothing);
    expect(jobs, isEmpty, reason: '保存不触发同步 / 计算 / 备份');
    final stored = await c.loadTaxonomy();
    expect(stored.tags, hasLength(1));
    expect(stored.tags.first.name, '宽基');
    expect(stored.tags.first.targetPct, isNull, reason: '目标留空 = 未设');
    expect(find.textContaining('已保存 1 个标签、0 只已归类'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('重命名不改 id；目标 120 / abc / -5 报错并禁用保存，改 40 恢复；合计 60+50 超限变错误色且禁用，60+40 恢复', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: 40, tolerancePp: 5),
    ]));

    await _open(tester, c);
    expect(find.text('目标合计 40.0% · 余量 60.0%'), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-tag-actual-0')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('taxonomy-tag-actual-0'))).data, contains('实际'));

    // 重命名：id 不变
    await tester.enterText(find.byKey(const Key('taxonomy-tag-name-0')), '大盘宽基');
    await _settle(tester);
    expect(_saveBtn(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-dialog')), findsNothing);
    final stored = await c.loadTaxonomy();
    expect(stored.tags.first.id, 'tag-a');
    expect(stored.tags.first.name, '大盘宽基');
    await tester.pump(const Duration(seconds: 3));

    // 再次打开：非法目标
    await _open(tester, c);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-0')), '120');
    await _settle(tester);
    expect(find.textContaining('目标占比必须在 0–100 之间'), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-tag-error-0')), findsOneWidget);
    expect(_saveBtn(tester).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-0')), 'abc');
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-tag-error-0')), findsOneWidget);
    expect(_saveBtn(tester).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-0')), '-5');
    await _settle(tester);
    expect(_saveBtn(tester).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-0')), '40');
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-tag-error-0')), findsNothing);
    expect(_saveBtn(tester).onPressed, isNotNull);

    // 新增第二个标签 医药 50：合计 90 ok；把第一行改成 60 → 合计 110 超限
    await tester.tap(find.byKey(const Key('taxonomy-add-tag')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-name-1')), '医药');
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-1')), '50');
    await _settle(tester);
    expect(find.text('目标合计 90.0% · 余量 10.0%'), findsOneWidget);
    expect(_saveBtn(tester).onPressed, isNotNull);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-0')), '60');
    await _settle(tester);
    expect(find.text('目标合计 110.0% · 超出 10.0 个百分点'), findsOneWidget);
    final cs = Theme.of(tester.element(find.byKey(const Key('taxonomy-total')))).colorScheme;
    expect(tester.widget<Text>(find.byKey(const Key('taxonomy-total'))).style?.color, cs.error);
    expect(_saveBtn(tester).onPressed, isNull);
    // 调回 40 → 恢复
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-0')), '40');
    await _settle(tester);
    expect(find.text('目标合计 90.0% · 余量 10.0%'), findsOneWidget);
    expect(_saveBtn(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
  });

  testWidgets('重名与空名：两行同名报「标签名称重复」并禁用保存；清空名称报「名称不能为空」', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-a', name: '宽基'),
      TaxonomyTag(id: 'tag-b', name: '医药'),
    ]));

    await _open(tester, c);
    // 重名
    await tester.enterText(find.byKey(const Key('taxonomy-tag-name-1')), '宽基');
    await _settle(tester);
    expect(find.textContaining('标签名称重复：宽基'), findsWidgets);
    expect(find.byKey(const Key('taxonomy-tag-error-0')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-tag-error-1')), findsOneWidget);
    expect(_saveBtn(tester).onPressed, isNull);

    // 空名（已编辑过）
    await tester.enterText(find.byKey(const Key('taxonomy-tag-name-0')), '');
    await _settle(tester);
    expect(find.textContaining('第 1 个标签的名称不能为空'), findsOneWidget);
    expect(_saveBtn(tester).onPressed, isNull);
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
  });

  testWidgets('容差：填 0 报错；清空容差后保存 = null（用默认）', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-a', name: '宽基', tolerancePp: 3),
    ]));

    await _open(tester, c);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-tol-0')), '0');
    await _settle(tester);
    expect(find.textContaining('容差必须在 0.5–50 个百分点之间'), findsOneWidget);
    expect(_saveBtn(tester).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-tol-0')), '');
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-tag-error-0')), findsNothing);
    expect(_saveBtn(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    final stored = await c.loadTaxonomy();
    expect(stored.tags.first.tolerancePp, isNull);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('归类与搜索：搜索 510 只剩两只基金；逐行下拉设标签保存落库，再设回「未分类」保存即移除', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-wide', name: '宽基'),
      TaxonomyTag(id: 'tag-med', name: '医药'),
    ]));

    await _open(tester, c);
    // 三只都在
    expect(find.byKey(const Key('taxonomy-assign-600001')), findsOneWidget);
    // 搜索
    await tester.enterText(find.byKey(const Key('taxonomy-search')), '510');
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-assign-600001')), findsNothing);
    expect(find.byKey(const Key('taxonomy-assign-510001')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-assign-510002')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('taxonomy-search')), '甲股');
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-assign-600001')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-assign-510001')), findsNothing);
    await tester.enterText(find.byKey(const Key('taxonomy-search')), '');
    await _settle(tester);

    await _pickAssign(tester, '510001', '宽基');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-dialog')), findsNothing);
    var stored = await c.loadTaxonomy();
    expect(stored.assignments, {'510001': 'tag-wide'});
    await tester.pump(const Duration(seconds: 3));

    // 再开：设回未分类
    await _open(tester, c);
    await _pickAssign(tester, '510001', '未分类');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    stored = await c.loadTaxonomy();
    expect(stored.assignments, isEmpty);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('批量设为：无勾选时作用于当前筛选出的全部行；有勾选时只作用于勾选行', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-wide', name: '宽基'),
      TaxonomyTag(id: 'tag-med', name: '医药'),
    ]));

    await _open(tester, c);
    // 筛选 510 → 批量设为 宽基
    await tester.enterText(find.byKey(const Key('taxonomy-search')), '510');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-bulk-tag')));
    await _settle(tester);
    await tester.tap(find.text('宽基').last);
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-bulk-apply')));
    await _settle(tester);
    expect(find.text('宽基'), findsWidgets);
    // 清除筛选后看 600001 仍为未分类
    await tester.enterText(find.byKey(const Key('taxonomy-search')), '');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    var stored = await c.loadTaxonomy();
    expect(stored.assignments, {'510001': 'tag-wide', '510002': 'tag-wide'});
    await tester.pump(const Duration(seconds: 3));

    // 勾选 600001 → 设为 医药（只改勾选行）
    await _open(tester, c);
    await tester.tap(find.byKey(const Key('taxonomy-pick-600001')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-bulk-tag')));
    await _settle(tester);
    await tester.tap(find.text('医药').last);
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-bulk-apply')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    stored = await c.loadTaxonomy();
    expect(stored.assignments, {'600001': 'tag-med', '510001': 'tag-wide', '510002': 'tag-wide'});
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('候选只合并不落库：生成候选后出现「沪深300」标签与两只基金归属，未保存前库里仍为空；保存后落库；已有归属不被覆盖', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-med', name: '医药'),
    ], assignments: {'510002': 'tag-med'}));

    await _open(tester, c);
    await tester.tap(find.byKey(const Key('taxonomy-suggest')));
    await _settle(tester);
    // 候选：新增「沪深300」标签行（id 来自 slugify），510001 归属它；510002 已归属 tag-med 不变
    expect(find.byKey(const Key('taxonomy-suggest-note')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-tag-name-1')), findsOneWidget);
    expect((await c.loadTaxonomy()).tags, hasLength(1), reason: '候选不落库');
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    final stored = await c.loadTaxonomy();
    expect(stored.tags, hasLength(2));
    final hs = stored.tags.firstWhere((t) => t.name == '沪深300');
    expect(stored.assignments['510001'], hs.id);
    expect(stored.assignments['510002'], 'tag-med', reason: '已有归属不被覆盖');
    expect(stored.assignments.containsKey('600001'), isFalse);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('取消不写入：改名称/目标/归属后取消 → 库内设置逐字段不变、宿主无 toast', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    const before = TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-wide', name: '宽基', targetPct: 40),
    ], assignments: {'600001': 'tag-wide'});
    await c.saveTaxonomy(before);

    await _open(tester, c);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-name-0')), '改名');
    await tester.enterText(find.byKey(const Key('taxonomy-tag-target-0')), '55');
    await _settle(tester);
    await _pickAssign(tester, '510001', '改名');
    await tester.enterText(find.byKey(const Key('taxonomy-search')), 'x');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-dialog')), findsNothing);
    expect(find.textContaining('已保存'), findsNothing);
    final stored = await c.loadTaxonomy();
    expect(stored.toJson(), before.toJson());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('保存失败（ArgumentError）：弹窗保留、显示错误文案、输入仍在', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = _ThrowingController(db);
    await _seedThree(db);

    await _open(tester, c);
    await tester.tap(find.byKey(const Key('taxonomy-add-tag')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('taxonomy-tag-name-0')), '宽基');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-dialog')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-errors')), findsOneWidget);
    expect(find.textContaining('写入失败：模拟错误'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('taxonomy-tag-name-0'))).controller!.text, '宽基');
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
  });

  testWidgets('无持仓：显示「当前无持仓，无需归类」、无归类行；保存空标签成功', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);

    await _open(tester, c);
    expect(find.byKey(const Key('taxonomy-no-holdings')), findsOneWidget);
    expect(find.byKey(const Key('taxonomy-assign-600001')), findsNothing);
    expect(tester.widget<OutlinedButton>(find.byKey(const Key('taxonomy-suggest'))).onPressed, isNull);
    expect(_saveBtn(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-dialog')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('800×600 窄窗：打开与新增标签后不溢出，保存按钮可见可点', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await _seedThree(db);
    await c.saveTaxonomy(const TaxonomySettings(tags: [
      TaxonomyTag(id: 'tag-wide', name: '宽基', targetPct: 40),
      TaxonomyTag(id: 'tag-med', name: '医药', targetPct: 20),
    ], assignments: {'510001': 'tag-wide'}));

    await _open(tester, c);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('taxonomy-add-tag')));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('taxonomy-save')));
    await _settle(tester);
    expect(find.byKey(const Key('taxonomy-save')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('taxonomy-cancel')));
    await _settle(tester);
  });
}

class _ThrowingController extends AppController {
  _ThrowingController(super.db);

  @override
  Future<String> saveTaxonomy(TaxonomySettings settings) async {
    throw ArgumentError('写入失败：模拟错误');
  }
}
