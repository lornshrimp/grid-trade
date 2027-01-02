// v1.1 自动估值 + 指数自动关联界面/控制器测试（内存库 / 假服务，零外网）。
import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';
import 'package:grid_trade_app/src/widgets/index_link_batch_dialog.dart';
import 'package:grid_trade_app/src/widgets/index_link_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  bool present() {
    try {
      return target.evaluate().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  for (var i = 0; i < 100 && !present(); i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 80));
  }
  if (present()) await tester.ensureVisible(target.first);
  await tester.pump(const Duration(milliseconds: 80));
}

Future<void> _seedBase(AppDatabase db, {bool bind510300 = true}) async {
  for (final r in [
    ('510300', '沪深300ETF', '基金', bind510300 ? '000300' : null, bind510300 ? '沪深300' : null),
    ('600001', '甲股', '股票', null, null),
    ('510500', '中证500ETF', '基金', '000905', '中证500'),
  ]) {
    await db.customStatement(
      'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name) VALUES (?, ?, ?, ?, ?, ?)',
      [r.$1, r.$2, r.$3, '场内', r.$4, r.$5],
    );
  }
  await db.customStatement(
      "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000300', '沪深300', '沪深300', '指数')");
  await db.customStatement(
      "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000905', '中证500', '中证500', '指数')");
  await db.customStatement(
      "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('399997', '中证白酒', '中证白酒', '指数')");
  for (final c in ['510300', '600001', '510500']) {
    await db.customStatement(
      'INSERT INTO tracked_instruments (code, created_at) VALUES (?, ?)',
      [c, '2026-12-25T00:00:00Z'],
    );
  }
}

/// 假自动评估服务：按脚本返回，支持取消（每只延迟 100ms）。
class _FakeAutoLinkService extends AutoIndexLinkService {
  _FakeAutoLinkService(super.db, this.script);

  final Map<String, AutoLinkEvaluation> script;
  final List<String> seenCodes = [];
  bool lastIncludeReevaluate = false;

  @override
  Future<List<AutoLinkEvaluation>> evaluateAll(
    List<String> codes, {
    bool includeAutoReevaluate = false,
    void Function(int done, int total, String code)? onProgress,
    bool Function()? isCancelled,
  }) async {
    lastIncludeReevaluate = includeAutoReevaluate;
    final out = <AutoLinkEvaluation>[];
    for (var i = 0; i < codes.length; i++) {
      if (isCancelled?.call() ?? false) break;
      final c = codes[i];
      seenCodes.add(c);
      onProgress?.call(i, codes.length, c);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final ev = script[c];
      if (ev != null) out.add(ev);
    }
    return out;
  }
}

class _FakeOnlineController extends AppController {
  _FakeOnlineController(super.db, this.svc) {
    debugAutoLinkServiceFactory = () => svc;
  }

  final _FakeAutoLinkService svc;
  List<IndexLinkBatchEdit>? autoEdits;
  bool? autoReeval;
  List<IndexLinkBatchEdit>? batchEdits;

  @override
  Future<void> applyAutoIndexLinks(List<IndexLinkBatchEdit> edits, {bool includeUnlockedReevaluate = false}) async {
    autoEdits = edits;
    autoReeval = includeUnlockedReevaluate;
    message = '已更新 ${edits.length} 只（清除 0 只），跳过 0 只；已失效 L4–L6 并重算：完成';
    messageIsError = false;
    revision++;
    notifyListeners();
  }

  @override
  Future<void> batchIndexLinks(List<IndexLinkBatchEdit> edits) async {
    batchEdits = edits;
  }
}

class _FakeValController extends AppController {
  _FakeValController(super.db);

  ValuationAlgo algo = ValuationAlgo.autoV2;
  ValuationAlgo? switchedTo;
  int syncCalls = 0;
  bool? lastForce;

  @override
  Future<ValuationAlgo> loadValuationAlgo() async => algo;

  @override
  Future<void> setValuationAlgoVersion(ValuationAlgo a) async {
    switchedTo = a;
    algo = a;
    message = '已切换低估比例口径为「${AppController.valuationAlgoLabel(a)}」';
    messageIsError = false;
    revision++;
    notifyListeners();
  }

  @override
  Future<String> syncAutoValuations({bool force = true, bool overwriteManual = false}) async {
    syncCalls++;
    lastForce = force;
    message = '自动估值：写入 3 条，跳过手工 0 条，失败指数 0 个';
    messageIsError = false;
    revision++;
    notifyListeners();
    return message!;
  }
}

Future<void> _openDialog(WidgetTester tester, Widget Function() build) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (ctx) => Center(
          child: ElevatedButton(
            onPressed: () => showDialog<void>(context: ctx, builder: (_) => build()),
            child: const Text('打开'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('打开'));
  await _settle(tester);
}

void main() {
  testWidgets('批量弹窗在线模式：展示来源/置信度/依据、默认只勾 high、保存走 applyAutoIndexLinks(automatic 来源)', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedBase(db, bind510300: false);
    final svc = _FakeAutoLinkService(db, {
      '510300': const AutoLinkEvaluation(
        code: '510300',
        name: '沪深300ETF',
        indexCode: '000300',
        indexName: '沪深300',
        confidence: IndexLinkConfidence.high,
        source: AutoLinkSource.f10Benchmark,
        reason: '基金 F10 跟踪标的「沪深300指数」→ 000300 沪深300',
      ),
      '600001': const AutoLinkEvaluation(
        code: '600001',
        name: '甲股',
        indexCode: '399997',
        indexName: '中证白酒',
        confidence: IndexLinkConfidence.medium,
        source: AutoLinkSource.correlation,
        reason: '与 399997 中证白酒的 200 日收益率相关系数 0.82（需人工确认）',
      ),
    });
    final c = _FakeOnlineController(db, svc);

    await _openDialog(tester, () => IndexLinkBatchDialog(controller: c));
    expect(find.byKey(const Key('autolink-run-online')), findsOneWidget);
    expect(find.text('在线自动评估'), findsOneWidget);
    await tester.tap(find.byKey(const Key('autolink-run-online')));
    await _settle(tester);

    expect(svc.seenCodes.toSet(), {'510300', '600001'});
    expect(svc.lastIncludeReevaluate, isFalse);
    // 来源 chip 与中文依据
    expect(find.byKey(const ValueKey('batch-source-510300')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('batch-source-510300')), matching: find.text('跟踪标的')), findsOneWidget);
    expect(find.textContaining('依据：基金 F10 跟踪标的'), findsOneWidget);
    expect(find.textContaining('建议：000300 沪深300'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('batch-conf-510300')), matching: find.text('高')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('batch-conf-600001')), matching: find.text('中')), findsOneWidget);
    // 默认只勾 high：medium 的 600001 不勾
    expect(find.text('已勾选 1 只'), findsOneWidget);

    await tester.tap(find.byKey(const Key('batch-index-link-save')));
    await _settle(tester);
    expect(c.batchEdits, isNull);
    expect(c.autoEdits, isNotNull);
    expect(c.autoEdits!.length, 1);
    expect(c.autoEdits!.first.code, '510300');
    expect(c.autoEdits!.first.indexCode, '000300');
    expect(c.autoEdits!.first.source, 'f10_benchmark');
    expect(c.autoEdits!.first.refRatio, isNull);
    expect(c.autoReeval, isFalse);
    expect(find.byType(Dialog), findsNothing);
    // 让顶部提示自动消失的定时器走完，避免测试结束时留 pending timer。
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('批量弹窗在线模式：取消评估保留结果但零写库', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedBase(db, bind510300: false);
    final svc = _FakeAutoLinkService(db, {
      '510300': const AutoLinkEvaluation(
        code: '510300',
        name: '沪深300ETF',
        indexCode: '000300',
        indexName: '沪深300',
        confidence: IndexLinkConfidence.high,
        source: AutoLinkSource.f10Benchmark,
        reason: '跟踪标的命中',
      ),
      '600001': const AutoLinkEvaluation(code: '600001', name: '甲股', confidence: IndexLinkConfidence.none, reason: '无'),
    });
    final c = _FakeOnlineController(db, svc);
    await _openDialog(tester, () => IndexLinkBatchDialog(controller: c));

    await tester.tap(find.byKey(const Key('autolink-run-online')));
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.byKey(const Key('autolink-cancel')), findsOneWidget);
    await tester.tap(find.byKey(const Key('autolink-cancel')));
    await tester.pump(const Duration(milliseconds: 120));
    await _settle(tester);

    expect(find.textContaining('已取消在线评估：保留已返回的 1 只结果'), findsOneWidget);
    expect(c.autoEdits, isNull);
    expect(c.batchEdits, isNull);
    final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals('510300'))).getSingle();
    expect(row.indexCode, isNull);
    expect(row.indexLinkSource, isNull);
  });

  testWidgets('旧版渲染不变 + IndexLinkDialog 显示来源并支持解除锁定', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedBase(db);
    await db.customStatement("UPDATE dim_instruments SET index_link_source='f10_benchmark' WHERE code='510300'");
    await db.customStatement(
        "UPDATE dim_instruments SET index_link_source='manual', index_link_locked=1 WHERE code='510500'");
    final c = AppController(db);
    await _openDialog(tester, () => IndexLinkDialog(controller: c));

    expect(find.text('来源'), findsOneWidget);
    expect(find.text('跟踪标的'), findsOneWidget);
    expect(find.text('手工指定 · 已锁定'), findsOneWidget);
    expect(find.byKey(const ValueKey('unlock-link-510300')), findsNothing);
    final unlock = find.byKey(const ValueKey('unlock-link-510500'));
    expect(unlock, findsOneWidget);
    await tester.ensureVisible(unlock);
    await tester.tap(unlock);
    await _settle(tester);
    expect(find.textContaining('已解除 1 只标的的手工锁定'), findsOneWidget);
    final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals('510500'))).getSingle();
    expect(row.indexLinkLocked, isFalse);
    expect(row.indexCode, '000905'); // 保留当前绑定
    expect(find.byKey(const ValueKey('unlock-link-510500')), findsNothing);
  });

  testWidgets('数据管理页：自动估值摘要 / 未覆盖说明 / 立即同步 / 算法切换', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedBase(db);
    await db.customStatement(
      "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, source) VALUES ('沪深300', '2026-12-20', 0.66, 'danjuan')",
    );
    final c = _FakeValController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await _settle(tester);

    final syncBtn = find.byKey(const Key('valuation-sync-now'));
    await _scrollTo(tester, syncBtn);
    expect(find.textContaining('估值覆盖：1/2', findRichText: true), findsOneWidget);
    expect(find.textContaining('最近估值日期：2026-12-20', findRichText: true), findsOneWidget);
    expect(find.textContaining('当前口径：自动分位估值（推荐）', findRichText: true), findsOneWidget);
    expect(find.textContaining('未覆盖 1 只：000905'), findsOneWidget);
    expect(find.textContaining('未覆盖按价格位置计算，无需手工补录'), findsOneWidget);
    expect(find.byKey(const Key('valuation-manual-advanced')), findsOneWidget);
    expect(find.text('高级：手工估值与自定义接口'), findsOneWidget);
    // 手工表单默认折叠
    expect(find.text('保存估值'), findsNothing);

    await tester.ensureVisible(syncBtn);
    await tester.tap(syncBtn);
    await _settle(tester);
    expect(c.syncCalls, 1);
    expect(c.lastForce, isTrue);

    final sel = find.descendant(of: find.byKey(const Key('valuation-algo-selector')), matching: find.byType(DropdownButtonFormField<ValuationAlgo>));
    await tester.ensureVisible(sel);
    await tester.tap(sel);
    await tester.pumpAndSettle();
    await tester.tap(find.text('原 Excel 三指标合成').last);
    await _settle(tester);
    expect(c.switchedTo, ValuationAlgo.legacy);
  });

  group('AppController.syncAndCalc 自动估值编排（非阻断 / 节流 / force）', () {
    Future<(AppController, AppDatabase, List<String>, List<bool>)> setup({
      required Future<AutoValuationSyncResult> Function(Set<String> codes, {bool force, bool overwriteManual}) onVal,
    }) async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await _seedBase(db);
      final c = AppController(db);
      final jobs = <String>[];
      final forces = <bool>[];
      c.debugAutoSyncOverride = (force) async => const TradeAutoSyncResult(ran: true, summary: '已检查，无新增流水', unchanged: true);
      c.debugJobOverride = (kind, full) async {
        jobs.add('$kind/full=$full');
        return 'job done';
      };
      c.debugAutoValuationOverride = (codes, {force = false, overwriteManual = false}) {
        forces.add(force);
        return onVal(codes, force: force, overwriteManual: overwriteManual);
      };
      return (c, db, jobs, forces);
    }

    test('估值服务抛异常：不阻断后续 L2–L6 计算、不抛未捕获异常，并给出非阻断提示与脱敏日志', () async {
      final (c, db, jobs, forces) = await setup(onVal: (codes, {force = false, overwriteManual = false}) async {
        throw StateError('network down: /home/user/private/path');
      });
      await c.syncAndCalc();
      expect(c.busy, isFalse);
      expect(jobs, ['syncAndCalc/full=false']);
      expect(c.message, contains('自动估值未完全更新，已沿用已有估值与价格位置继续计算'));
      expect(c.message, contains('job done'));
      expect(c.messageIsError, isFalse);
      expect(forces, [false]);
      // 传给估值服务的本地指数：已绑定且非 BK
      expect(c.message, isNot(contains('/home/user')));
      final logs = await db.select(db.syncLogs).get();
      expect(logs.where((e) => e.kind == 'valuation' && !e.ok), isNotEmpty);
    });

    test('部分指数失败：仍执行计算并提示非阻断文案', () async {
      final (c, _, jobs, _) = await setup(onVal: (codes, {force = false, overwriteManual = false}) async {
        expect(codes, {'000300', '000905'});
        return const AutoValuationSyncResult(
          written: 5,
          failed: 1,
          failedIndices: ['000905'],
          coveredKeys: ['沪深300'],
        );
      });
      await c.syncAndCalc();
      expect(jobs, ['syncAndCalc/full=false']);
      expect(c.message, contains('自动估值未完全更新'));
      expect(c.message, contains('job done'));
    });

    test('全部成功：不追加非阻断提示；full 模式传 force=true', () async {
      final (c, _, jobs, forces) = await setup(onVal: (codes, {force = false, overwriteManual = false}) async {
        return const AutoValuationSyncResult(written: 3, coveredKeys: ['沪深300']);
      });
      await c.syncAndCalc();
      expect(c.message, isNot(contains('自动估值未完全更新')));
      expect(forces, [false]);
      await c.syncAndCalc(full: true);
      expect(forces, [false, true]);
      expect(jobs, ['syncAndCalc/full=false', 'syncAndCalc/full=true']);
    });

    test('legacy 口径下不调用自动估值；手动立即同步始终 force=true', () async {
      final (c, db, jobs, forces) = await setup(onVal: (codes, {force = false, overwriteManual = false}) async {
        return const AutoValuationSyncResult(written: 1);
      });
      await ValuationAlgoSetting.write(db, ValuationAlgo.legacy);
      await c.syncAndCalc();
      expect(forces, isEmpty);
      expect(jobs, ['syncAndCalc/full=false']);
      final msg = await c.syncAutoValuations();
      expect(forces, [true]);
      expect(msg, contains('写入 1 条'));
    });
  });
}
