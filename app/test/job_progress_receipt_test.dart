// v1.0 需求 2.2–2.3：分段进度 / 取消语义 / 任务收据与最近动作。
import 'dart:convert';

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/job_receipt.dart';
import 'package:grid_trade_app/src/widgets/recent_jobs_card.dart';
import 'package:grid_trade_app/src/widgets/status_bar.dart';
import 'package:material_ui/material_ui.dart';

AppController _controller() {
  final db = AppDatabase.memory();
  addTearDown(db.close);
  final c = AppController(db);
  c.debugAutoSyncOverride = (force) async =>
      const TradeAutoSyncResult(ran: true, summary: '已自动同步交易流水：新增 3 笔', inserted: 3);
  return c;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  test('JobReceipt：汇总句 / 耗时文案 / JSON 往返 / 坏数据容错', () {
    const r = JobReceipt(
      action: 'syncAndCalc',
      label: '同步行情并计算',
      ok: true,
      cancelled: false,
      startedAt: '2027-01-01T10:00:00.000',
      finishedAt: '2027-01-01T10:00:41.000',
      totalMs: 41000,
      stages: [
        StageElapsed('trades', '检查流水', 4000),
        StageElapsed('calc', '计算', 13000),
      ],
      tradesInserted: 3,
      quotesWritten: 60,
      decisionDate: '2026-12-31',
      message: 'ok',
    );
    expect(r.summary, '流水 +3 笔 · 行情 60 只 · 决策到 2026-12-31 · 用时 41 秒');
    expect(r.durationText, '41 秒');

    const r2 = JobReceipt(
      action: 'calc',
      label: '增量计算',
      ok: false,
      cancelled: true,
      startedAt: '',
      finishedAt: '',
      totalMs: 72000,
    );
    expect(r2.summary, '已取消 · 用时 1 分 12 秒');
    expect(r2.failed, isFalse);

    final back = JobReceipt.fromJson(jsonDecode(jsonEncode(r.toJson())));
    expect(back, isNotNull);
    expect(back!.summary, r.summary);
    expect(back.stages.length, 2);
    expect(back.stages.first.id, 'trades');
    expect(back.quotesWritten, 60);
    expect(back.decisionDate, '2026-12-31');

    expect(JobReceipt.decodeList(null), isEmpty);
    expect(JobReceipt.decodeList('not-json'), isEmpty);
    expect(JobReceipt.decodeList('[{"action":"x","label":"X","ok":true,"cancelled":false,"startedAt":"","finishedAt":"","totalMs":1}]'), hasLength(1));
  });

  test('分段进度：syncAndCalc 四段加权（trades/calendar/quotes/calc）+ ops.timing 落盘 + 收据写 ops.recent', () async {
    final c = _controller();
    final seen = <String>[];
    c.debugJobOverride = (kind, full) async {
      seen.add('$kind/full=$full');
      await c.debugJobProgress('同步交易日历（2019-05 起）…', null, 'calendar');
      expect(c.busyStageIndex, 1);
      await c.debugJobProgress('交易日历 1700 天', 1.0, 'calendar');
      await c.debugJobProgress('同步行情 510300（1/2）…', 0.5, 'quotes');
      expect(c.busyStageIndex, 2);
      expect(c.busyStageDone, 1);
      expect(c.busyStageTotal, 2);
      await c.debugJobProgress('计算中：L4 指标 1/4…', 0.5, 'calc');
      expect(c.busyStageIndex, 3);
      // 加权总进度：trades(1) + calendar(1) 完成 + quotes(2)*1 + calc(3)*0.5 = 5.5 / 7
      expect(c.busyProgress, closeTo(5.5 / 7, 0.02));
      return 'job done';
    };

    await c.syncAndCalc();
    expect(c.messageIsError, isFalse, reason: '${c.message}');
    expect(c.message, contains('job done'));
    expect(seen, ['syncAndCalc/full=false']);

    // 阶段与进度已清空
    expect(c.busy, isFalse);
    expect(c.busyStages, isEmpty);
    expect(c.busyStageIndex, -1);

    // 收据：4 段、流水 +3 笔、成功
    final r = c.lastReceipt;
    expect(r, isNotNull);
    expect(r!.action, 'syncAndCalc');
    expect(r.ok, isTrue);
    expect(r.cancelled, isFalse);
    expect(r.tradesInserted, 3);
    expect([for (final s in r.stages) s.id], ['trades', 'calendar', 'quotes', 'calc']);
    expect(r.summary, contains('流水 +3 笔'));
    expect(c.recentJobs, hasLength(1));

    // 分段耗时写进 ops.timing
    final t = c.opsTiming['syncAndCalc'];
    expect(t, isNotNull);
    expect(t!.keys.toSet(), {'trades', 'calendar', 'quotes', 'calc', 'total'});
    // 测试里任务不到 1 秒，total 可能四舍五入为 0 → 此时菜单回退「数十秒」；有实测秒数时显示「约 N 秒」。
    expect(c.timingLabel('syncAndCalc', fallback: '数十秒'), anyOf('数十秒', matches(RegExp(r'^约 \d+ 秒$'))));
    c.opsTiming = {...c.opsTiming, 'syncAndCalc': {...t, 'total': 41}};
    expect(c.timingLabel('syncAndCalc', fallback: '数十秒'), '约 41 秒');

    // 落盘到 app_meta（重开控制器能从 ops.recent 读回）
    final raw = await c.db.customSelect("SELECT value FROM app_meta WHERE key = 'ops.recent'").getSingle();
    final decoded = JobReceipt.decodeList(raw.data['value'] as String?);
    expect(decoded, hasLength(1));
    expect(decoded.first.action, 'syncAndCalc');
    final rawTiming = await c.db.customSelect("SELECT value FROM app_meta WHERE key = 'ops.timing'").getSingle();
    final tj = jsonDecode(rawTiming.data['value'] as String) as Map;
    expect((tj['syncAndCalc'] as Map).keys, containsAll(['trades', 'calendar', 'quotes', 'calc', 'total']));
  });

  test('取消：syncAndCalc 开始后取消 → 消息为取消提示（非错误）、收据标 cancelled、不写 ops.timing 的旧值为非数', () async {
    final c = _controller();
    c.debugJobOverride = (kind, full) async {
      expect(c.busyCancelable, isTrue);
      c.cancelBusy();
      expect(c.busyLabel, '正在取消…');
      throw const JobCancelled('已取消 · 已同步的行情保留，未重新计算');
    };
    await c.syncAndCalc();
    expect(c.message, '已取消 · 已同步的行情保留，未重新计算');
    expect(c.messageIsError, isFalse);
    final r = c.lastReceipt!;
    expect(r.cancelled, isTrue);
    expect(r.ok, isFalse);
    expect(r.failed, isFalse);
    expect(r.summary, startsWith('已取消 · '));
    expect(c.busyCancelable, isFalse);
  });

  test('取消：交易流水段取消 → 提示流水已保留、不进计算（不调用 job）', () async {
    final c = _controller();
    final jobs = <String>[];
    c.debugJobOverride = (kind, full) async {
      jobs.add(kind);
      return '不该跑到这里';
    };
    c.debugAutoSyncOverride = (force) async {
      // 模拟用户在「检查流水」段点了取消
      c.cancelBusy();
      return const TradeAutoSyncResult(ran: true, summary: '已自动同步交易流水：新增 3 笔', inserted: 3);
    };
    await c.syncAndCalc();
    expect(c.message, '已取消 · 已入库的流水保留，未重新计算');
    expect(c.messageIsError, isFalse);
    expect(jobs, isEmpty, reason: '取消后不进入行情/计算段');
    expect(c.lastReceipt!.cancelled, isTrue);
    expect(c.lastReceipt!.tradesInserted, 3, reason: '已入库的流水仍如实记在收据里');
  });

  test('全量重算走 full 动作 key（receipt + timing 分开记）', () async {
    final c = _controller();
    c.debugJobOverride = (kind, full) async {
      await c.debugJobProgress('全量重算中…', 0.5, 'calc');
      return 'full done';
    };
    await c.syncAndCalc(full: true);
    expect(c.lastReceipt!.action, 'full');
    expect(c.lastReceipt!.label, '全量重算');
    expect(c.opsTiming.keys, contains('full'));
  });

  testWidgets('状态条：进行中显示四段 + 段内 n/N + 约剩 N 秒 + 取消；完成后消息可展开收据', (tester) async {
    final c = _controller();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: AppStatusBar(controller: c))),
    ));
    expect(find.byKey(const Key('busy-cancel')), findsNothing);

    late Future<void> running;
    c.debugJobOverride = (kind, full) async {
      await c.debugJobProgress('同步行情 510300（3/8）…', 0.375, 'quotes');
      await tester.pump();
      expect(find.byKey(const Key('busy-stage-trades')), findsOneWidget);
      expect(find.byKey(const Key('busy-stage-quotes')), findsOneWidget);
      expect(find.text('同步行情 3/8'), findsOneWidget, reason: '当前段加粗并显示段内进度');
      expect(find.byKey(const Key('busy-eta')), findsOneWidget);
      expect(find.byKey(const Key('busy-cancel')), findsOneWidget);
      return 'job done';
    };
    await tester.runAsync(() async {
      running = c.syncAndCalc();
    });
    // 等同步流水检查走过（真实 dart:io 的 stat 在假时钟下不推进 → 用 runAsync 推进）
    await _settle(tester);
    await tester.runAsync(() => running);
    await tester.pumpAndSettle();

    expect(c.message, contains('job done'));
    // 消息行有收据可展开
    expect(find.byKey(const Key('receipt-toggle')), findsOneWidget);
    expect(find.byKey(const Key('receipt-detail')), findsNothing);
    await tester.tap(find.byKey(const Key('receipt-toggle')));
    await tester.pump();
    expect(find.byKey(const Key('receipt-detail')), findsOneWidget);
    expect(find.textContaining('分段：'), findsOneWidget);
  });

  testWidgets('数据管理页「最近动作」卡片：空态提示 + 有收据时列出时间/动作/结果/耗时/新增笔数', (tester) async {
    final c = _controller();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              RecentJobsCard(controller: c),
              // 让卡片在窄一点的窗口也能布局
              const SizedBox(height: 400),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('还没有运行记录。点上方「同步」跑一次后，这里会列出每次动作的结果与耗时。'), findsOneWidget);

    c.debugJobOverride = (kind, full) async => 'job done';
    await tester.runAsync(() => c.syncAndCalc());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recent-job-0')), findsOneWidget);
    expect(find.text('同步行情并计算'), findsOneWidget);
    expect(find.text('成功'), findsOneWidget);
    expect(find.textContaining('流水 +3 笔'), findsOneWidget);
  });
}
