// 决策台：选交易日看追踪标的的网格建议；右上角「添加标的」在线搜索自动补全加入追踪，
// 表格行内与「暂无决策」清单可直接移除手动添加的标的（当前持仓自动纳入且不可移除）。

import 'dart:convert';

import 'package:core_calc/core_calc.dart' show ActionKind, DecisionEngine;
import 'package:data/data.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import '../app_controller.dart';
import '../decision_summary.dart';
import '../format.dart';
import '../nav.dart';
import '../shortcuts.dart';
import '../trade_colors.dart';
import '../widgets/add_tracked_dialog.dart';
import '../widgets/freshness_bar.dart';
import '../widgets/index_link_dialog.dart';
import '../widgets/info_tip.dart';
import '../widgets/manual_trade_dialog.dart';
import '../widgets/portfolio_snapshot_bar.dart';
import '../widgets/top_toast.dart';
import '../ui_error.dart';
import 'help_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.controller,
    this.onOpenPage,
    this.embedded = false,
  });
  final AppController controller;

  /// 跳转到其他页面（`NavPage` 里的页号）。
  final ValueChanged<int>? onOpenPage;

  /// v1.0 Wave 5：作为「决策」页的「明细」Tab 内嵌时不再自建 `Scaffold`/`AppBar`，
  /// 本页自己的动作（添加标的 / 导出 / 更多）改为在正文上方的一行小工具条里；
  /// 顶部快照条也交给 `DecisionPage` 统一画。
  final bool embedded;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashData {
  _DashData({
    required this.dates,
    required this.dateCounts,
    required this.date,
    required this.tracked,
    this.hasGridHistory = false,
    this.baseline,
    this.baselineItems = const {},
    this.decisions = const [],
    this.thresholds = const {},
    this.health,
  });
  final List<String> dates;
  final List<({String date, int count})> dateCounts;
  final String? date;
  final List<TrackedInstrumentView> tracked;
  final bool hasGridHistory;

  /// 所选日对应的历史网格基准：生效日不晚于所选日、最近一个已采纳 / 迁移版本；没有则 null。
  /// 「需调整」就是与它对比得出的（一致不标、变化才标）。
  final SuggestionVersion? baseline;

  /// 基准版本的明细（代码 → 条目），详情弹窗里用来写清「和上期差在哪」。
  final Map<String, SuggestionItem> baselineItems;

  final List<DecisionView> decisions;
  final Map<String, FactThresholdDailyData> thresholds;

  /// 数据体检结论（行情是否更新到目标交易日、计算层是否落后等），用于顶部新鲜度横幅。
  final HealthReport? health;
}

class _DashboardPageState extends State<DashboardPage> {
  String? _date;
  bool _onlyAction = false;
  String _query = '';
  Future<_DashData>? _future;

  /// Ctrl+F 聚焦用（登记到 SearchFocusRegistry，页号按「决策」页算）。
  final FocusNode _searchFocus = FocusNode();

  /// 所选日的收盘价（代码 → 价格），用于明细里的参考委托价；缺失时显示「—」，不猜。
  Map<String, double> _closes = const {};

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    SearchFocusRegistry.register(NavPage.decision, _searchFocus);
    _reload();
  }

  @override
  void dispose() {
    SearchFocusRegistry.unregister(NavPage.decision, _searchFocus);
    _searchFocus.dispose();
    widget.controller.removeListener(_onController);
    super.dispose();
  }

  void _onController() {
    if (!mounted || widget.controller.busy) return;
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<_DashData> _load() async {
    final q = widget.controller.queries;
    // 决策台只认真正进入追踪范围的标的：被列入「忽略的证券代码」（不取行情）的持仓
    // 不在追踪范围里（TrackingService.trackedCodes 会减掉它们），决策表、日期覆盖数与
    // 「暂无决策」清单都不应再出现它们 —— 它们仍是一条真实持仓，只在组合页体现。
    final tracked = (await widget.controller.tracking.list()).where((t) => !t.isExcluded).toList();
    final trackedCodes = {for (final t in tracked) t.code};
    final dateCounts = await q.decisionDateCounts(limit: 250);
    final dates = [for (final e in dateCounts) e.date];
    String? date;
    if (_date != null && dates.contains(_date)) {
      date = _date;
    } else if (dates.isNotEmpty) {
      // 默认选「最新完整交易日」：所有追踪标的当日都有决策；盘中只有部分标的更新到当日时，
      // 自动回退到上一个完整交易日，避免把 29/83 的盘中部分数据误读成当日结论。
      final full = dateCounts.where((e) => tracked.isNotEmpty && e.count >= tracked.length);
      if (full.isNotEmpty) {
        date = full.first.date;
      } else {
        final recent = dateCounts.take(10).toList()
          ..sort((a, b) {
            final c = b.count.compareTo(a.count);
            return c != 0 ? c : b.date.compareTo(a.date);
          });
        date = recent.first.date;
      }
    }
    final hasGridHistory = await q.hasGridHistory();
    final health = await widget.controller.health.check();
    if (date == null) {
      return _DashData(dates: dates, dateCounts: dateCounts, date: null, tracked: tracked, hasGridHistory: hasGridHistory, health: health);
    }
    // 只展示当前追踪范围（当前持仓 ∪ 手动添加）内的标的
    final decs = (await q.decisionsOn(date)).where((d) => trackedCodes.contains(d.code)).toList();
    final thr = await q.thresholdsOn(date);
    _closes = await _loadCloses(date);
    // 「需调整」的对比基准：所选日生效的最近一个已采纳 / 迁移历史网格（与计算层同一份数据）
    final baseline = await widget.controller.suggestions.adoptedAsOf(date);
    final baselineItems = <String, SuggestionItem>{
      if (baseline != null)
        for (final it in await widget.controller.suggestions.itemsOf(baseline.id))
          if (it.changeFlag != 'removed') it.code: it,
    };
    return _DashData(
      dates: dates,
      dateCounts: dateCounts,
      date: date,
      tracked: tracked,
      hasGridHistory: hasGridHistory,
      baseline: baseline,
      baselineItems: baselineItems,
      decisions: decs,
      thresholds: thr,
      health: health,
    );
  }

  /// 该交易日的收盘价（与「盘后简报」参考价同口径：fact_quote_adj.raw_close）。
  Future<Map<String, double>> _loadCloses(String date) async {
    try {
      return await widget.controller.queries.rawClosesOn(date);
    } catch (_) {
      return const {};
    }
  }

  Future<void> _openAddDialog() async {
    if (widget.controller.busy) return;
    final trackedCodes = await widget.controller.tracking.trackedCodes();
    if (!mounted) return;
    final picked = await showDialog<SymbolSuggestion>(
      context: context,
      builder: (_) => AddTrackedDialog(controller: widget.controller, trackedCodes: trackedCodes),
    );
    if (picked != null) await widget.controller.addTrackedFromSearch(picked);
  }

  Future<void> _openIndexLink() async {
    if (widget.controller.busy) return;
    await showDialog<void>(
      context: context,
      builder: (_) => IndexLinkDialog(controller: widget.controller),
    );
    _reload();
  }

  /// 「采纳当前网格」（v1.0.3，决策 → 明细）：在决策台看完建议、照着调好之后一键标记为已采纳。
  ///
  /// 采纳的是**当前所选交易日**的决策结果：存成一个已采纳的历史网格版本（同一天重复采纳原地更新），
  /// 并立刻刷新「需调整」——与它一致的标的马上不再标「需调整」，以后也只标与它不同的标的。
  /// 所选日不是最新交易日时弹窗内红字提醒。
  Future<void> _openAdoptDialog() async {
    final c = widget.controller;
    if (c.busy) return;
    _DashData? data;
    try {
      data = await _future;
    } catch (e) {
      if (mounted) showTopToast(context, '读取决策数据失败：${fmtError(e)}', isError: true);
      return;
    }
    if (!mounted) return;
    if (data == null || data.date == null || data.decisions.isEmpty) {
      showTopToast(context, '当前没有可采纳的决策数据：请先「同步行情并计算」', isError: true);
      return;
    }
    final date = data.date!;
    final latest = data.dates.isNotEmpty ? data.dates.first : date;
    final notLatest = date != latest;
    final prev = data.baseline;
    final total = data.decisions.length;
    final adjustCount = data.decisions.where((d) => d.dec.adjustFlag).length;
    String? note;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final tt = Theme.of(ctx).textTheme;
        return AlertDialog(
          title: const Text('采纳当前网格'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('生效日：$date（共 $total 只追踪标的）', style: tt.bodyMedium),
                  const SizedBox(height: 8),
                  Text(
                    prev == null
                        ? '这会是第一个历史网格。采纳后，「需调整」只标以后与它不同的标的；'
                            '当前${adjustCount > 0 ? '标了「需调整」的 $adjustCount 只' : '没有标「需调整」的标的'}在采纳后按与它一致处理。'
                        : '会存为历史网格，并与上一版 v${prev.id}（${prev.effectiveDate}）对比出 新增 / 变化 / 移除；'
                            '采纳后「需调整」只标与它不同的标的${adjustCount > 0 ? '（当前 $adjustCount 只标了「需调整」，照调好并同步后就会消失）' : ''}。'
                            '同一天再次采纳会更新这一版，不新增版本。',
                    style: tt.bodySmall,
                  ),
                  if (notLatest) ...[
                    const SizedBox(height: 8),
                    Text(
                      '注意：所选日 $date 不是最新交易日（$latest）。建议先切到最新交易日再采纳，否则以后的「需调整」会以这一天的网格为基准。',
                      style: tt.bodySmall?.copyWith(color: cs.error),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('adopt-grid-note'),
                    decoration: const InputDecoration(
                      labelText: '备注（可选，如：2026-01 月度调网格）',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => note = v,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
            FilledButton(
              key: const Key('adopt-grid-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('采纳为历史网格'),
            ),
          ],
        );
      },
    );
    if (ok != true) return;
    await c.adoptCurrentGrid(date: date, note: note);
    if (!mounted) return;
    showTopToast(context, c.message ?? '已采纳当前网格', isError: c.messageIsError);
  }

  Future<void> _confirmRemove(TrackedInstrumentView v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除追踪标的'),
        content: Text('确认移除 ${v.code} ${v.name ?? ''}？\n\n移除后会重新计算追踪标的的指标/阈值/决策；若该标的日后重新产生持仓，会自动重新纳入。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('移除')),
        ],
      ),
    );
    if (ok == true) await widget.controller.removeTracked([v.code]);
  }

  /// 界面上当前可见的行（与表格使用同一套筛选，导出必须复用，避免导出与所见不一致）。
  List<DecisionView> _visibleDecisions(List<DecisionView> decs) {
    final q = _query.trim();
    return decs.where((d) {
      if (_onlyAction && !(d.dec.adjustFlag || d.dec.buildBaseFlag)) return false;
      if (q.isEmpty) return true;
      return d.code.contains(q) || d.name.contains(q);
    }).toList();
  }

  /// 导出范围说明：写明筛选条件与行数，写到 XLSX 元信息里。
  String _exportScopeLabel(int rows, int total) {
    final parts = <String>[];
    if (_onlyAction) parts.add('仅需调整/建底仓');
    final q = _query.trim();
    if (q.isNotEmpty) parts.add('搜索「$q」');
    final scope = parts.isEmpty ? '全部标的' : parts.join(' · ');
    return '$scope（导出 $rows/$total 行，与界面当前筛选一致）';
  }

  Future<void> _exportDecisions() async {
    try {
      final data = await _future;
      if (data == null || data.date == null) {
        if (mounted) showTopToast(context, '暂无决策数据可导出', isError: true);
        return;
      }
      final rows = _visibleDecisions(data.decisions);
      if (rows.isEmpty) {
        if (mounted) showTopToast(context, '当前筛选下没有可导出的决策行（所选日共 ${data.decisions.length} 条）', isError: true);
        return;
      }
      final meta = ExportMeta(
        title: '决策台 · ${data.date}',
        exportedAt: DateTime.now().toIso8601String(),
        dataDate: data.date,
        mode: 'v2（按当前默认参数）',
        instrument: _exportScopeLabel(rows.length, data.decisions.length),
      );
      final table = ExportTable(
        sheetName: '当日决策',
        headers: const [
          '代码', '名称', '投资金额', '可用投资金额', '可用持仓', '每涨', '每跌', '买入量', '卖出量',
          '建底仓', '建底仓量', '建底仓金额',
          // v1.0.2：建底仓三档（低 / 中 / 高）各档价格与数量，对齐 PBIX「建底仓计算过程」
          '低档价', '低档量', '中档价', '中档量', '高档价', '高档量',
          '调整网格',
        ],
        rows: [for (final d in rows) _decisionExportRow(d)],
      );
      final res = await widget.controller.exporter.export(format: ExportFormat.xlsx, baseName: '决策台_${data.date}', meta: meta, table: table);
      await ExportService.revealInExplorer(res.path);
      if (mounted) showTopToast(context, '已导出 ${res.rows} 行（当前筛选）');
    } catch (e) {
      if (mounted) showTopToast(context, '导出失败：${fmtError(e)}', isError: true);
    }
  }

  /// 一行导出数据（列序与 [_exportDecisions] 的 `headers` 一一对应）。
  List<Object?> _decisionExportRow(DecisionView d) {
    final dp = _payload(d.dec.payloadJson);
    return <Object?>[
      d.code, d.name, d.dec.investAmount, d.dec.availableInvestAmount, d.dec.availablePosition,
      d.dec.upStep, d.dec.downStep, d.dec.buyOrderQty, d.dec.sellOrderQty,
      d.dec.buildBaseFlag ? '是' : '否', d.dec.buildBaseQty, d.dec.buildBaseAmount,
      _d(dp['downBasePositionPrice']), _d(dp['downBuildQty']),
      _d(dp['basePositionPrice']), d.dec.buildBaseQty,
      _d(dp['upBasePositionPrice']), _d(dp['upBuildQty']),
      d.dec.adjustFlag ? '是' : '否',
    ];
  }

  @override
  Widget build(BuildContext context) {
    // 窄屏（底部导航的手机/小窗）AppBar 放不下四个文字按钮，退化为图标按钮。
    final narrow = MediaQuery.sizeOf(context).width < 720;
    Widget action({
      required IconData icon,
      required String label,
      required String tip,
      required VoidCallback? onPressed,
    }) {
      final cb = onPressed;
      return narrow
          ? IconButton(tooltip: tip, onPressed: cb, icon: Icon(icon, size: 20))
          : Tooltip(
              message: tip,
              child: TextButton.icon(
                onPressed: cb,
                icon: Icon(icon, size: 18),
                label: Text(label),
              ),
            );
    }

    final actions = <Widget>[
          // 主操作（v1.0.3）：看完建议、照着调好之后直接在这里标记为已采纳 → 成为历史网格与新基准。
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final busy = widget.controller.busy;
              return narrow
                  ? IconButton.filledTonal(
                      key: const Key('decision-adopt-grid'),
                      tooltip: '采纳当前网格（按所选交易日的决策结果，成为历史网格与「需调整」对比基准）',
                      onPressed: busy ? null : _openAdoptDialog,
                      icon: const Icon(Icons.verified_outlined, size: 20),
                    )
                  : Tooltip(
                      message: '看完建议、照着调好之后点这里：把所选交易日的网格标记为已采纳，成为历史网格与「需调整」的对比基准',
                      child: FilledButton.tonalIcon(
                        key: const Key('decision-adopt-grid'),
                        onPressed: busy ? null : _openAdoptDialog,
                        icon: const Icon(Icons.verified_outlined, size: 18),
                        label: const Text('采纳当前网格'),
                      ),
                    );
            },
          ),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => action(
              icon: Icons.add,
              label: '添加标的',
              tip: '在线搜索代码/名称/拼音后加入追踪',
              onPressed: widget.controller.busy ? null : _openAddDialog,
            ),
          ),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => action(
              icon: Icons.today_outlined,
              label: '今天做什么',
              tip: '切到「今天做什么」看今日动作清单（买入/卖出/建底仓 + 资金缺口）',
              onPressed: () {
                kDecisionTabRequest.value = DecisionTab.today;
                widget.onOpenPage?.call(NavPage.decision);
              },
            ),
          ),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => action(
              icon: Icons.file_download_outlined,
              label: '导出',
              tip: '导出当前筛选结果（与界面可见行一致）',
              onPressed: widget.controller.busy ? null : _exportDecisions,
            ),
          ),
          // 低频/维护类操作收进「更多」，避免首屏五个入口平铺（新手不知道点哪个）
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final busy = widget.controller.busy;
              return PopupMenuButton<String>(
                tooltip: '更多',
                enabled: !busy,
                onSelected: (v) {
                  switch (v) {
                    case 'index':
                      _openIndexLink();
                    case 'help':
                      kHelpFocus.value = 'decision';
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => HelpPage(dbPath: widget.controller.dbPath),
                        ),
                      );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'index', child: Text('维护对应指数 / 参考比例')),
                  PopupMenuItem(value: 'help', child: Text('帮助：决策是怎么来的')),
                ],
              );
            },
          ),
        ];

    final content = Column(
        children: [
          // 先说自己有什么：这一行每隔一会儿就看一眼，比翻决策更常用。
          if (!widget.embedded)
            PortfolioSnapshotBar(
              controller: widget.controller,
              onOpenPortfolio:
                  widget.onOpenPage == null ? null : () => widget.onOpenPage!(NavPage.portfolio),
            ),
          // v1.0：数据新鲜度（流水 / 行情 / 决策）+ 紧凑同步入口；同步入口已从「更多」菜单移到这里。
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: FreshnessBar(controller: widget.controller, scope: '决策台', onRefreshPage: _reload),
          ),
          Expanded(
            child: FutureBuilder<_DashData>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasError) {
                  return CenteredErrorPanel(error: snap.error, retry: _reload);
                }
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final data = snap.data!;
                final decCodes = {for (final d in data.decisions) d.code};
                if (data.date == null) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _emptyView(context, noDecisionData: true),
                        if (data.tracked.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _trackedPanel(context, data, decCodes: decCodes, currentDate: false),
                        ],
                      ],
                    ),
                  );
                }
                if (data.decisions.isEmpty) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _emptyView(context, noDecisionData: false),
                        if (data.tracked.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _trackedPanel(context, data, decCodes: decCodes, currentDate: true),
                        ],
                      ],
                    ),
                  );
                }
                return _body(context, data);
              },
            ),
          ),
        ],
      );

    if (widget.embedded) {
      // 内嵌在「决策」页的「明细」Tab：AppBar 由 DecisionPage 提供，
      // 本页动作放成正文右上角一行小工具条，位置与原来的 AppBar 动作一致（右对齐）。
      return Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: Wrap(spacing: 4, children: actions),
            ),
          ),
          Expanded(child: content),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('决策台'), actions: actions),
      body: content,
    );
  }

  /// 数据新鲜度横幅：先说清「数据到哪天、能不能直接用、要动就点这里」，再谈表格细节。
  Widget _freshnessBanner(BuildContext context, _DashData data) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = data.health;
    if (h == null) return const SizedBox.shrink();
    HealthItem? quote;
    for (final i in h.items) {
      if (i.key == 'quote_missing') quote = i;
    }
    final (Color bg, Color fg, IconData icon, String head, String body) = switch (h.worst) {
      HealthLevel.error => (
          cs.errorContainer,
          cs.onErrorContainer,
          Icons.error_outline,
          '数据有问题，结果可能不可用',
          h.topIssue?.message ?? '请到「数据管理 → 数据体检」查看原因',
        ),
      HealthLevel.warn => (
          StatusColors.watchBg,
          StatusColors.watchFg,
          Icons.warning_amber_outlined,
          '数据不是最新的（${h.issues.length} 项待处理）',
          h.topIssue?.message ?? '',
        ),
      HealthLevel.ok => (
          StatusColors.goodBg,
          StatusColors.goodFg,
          Icons.verified_outlined,
          '数据可用',
          '${quote?.message ?? ''}，下表决策基于 ${data.date} 收盘数据',
        ),
    };
    final busy = widget.controller.busy;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(head, style: tt.bodyMedium?.copyWith(color: fg, fontWeight: FontWeight.w700)),
                if (body.isNotEmpty) Text(body, style: tt.bodySmall?.copyWith(color: fg)),
              ],
            ),
          ),
          if (h.worst != HealthLevel.ok) ...[
            TextButton(
              onPressed: busy ? null : () => widget.controller.syncAndCalc(),
              child: const Text('立即同步并计算'),
            ),
            if (widget.onOpenPage != null)
              TextButton(
                onPressed: () => widget.onOpenPage!(NavPage.data),
                child: const Text('看体检详情'),
              ),
          ] else if (widget.onOpenPage != null)
            TextButton(
              onPressed: () => widget.onOpenPage!(NavPage.data),
              child: const Text('数据体检'),
            ),
        ],
      ),
    );
  }

  Widget _emptyView(BuildContext context, {required bool noDecisionData}) {
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: 56),
            const SizedBox(height: 12),
            Text(noDecisionData ? '还没有决策数据' : '当前追踪的标的还没有决策数据'),
            const SizedBox(height: 8),
            Text(
              noDecisionData
                  ? '还没有决策数据。任选一种开始：\n'
                      '① 点下方「添加标的」搜几只你关注的票 —— 不需要任何文件就能出决策；\n'
                      '② 有交易记录想贴合实际持仓：到「数据管理」导入 Excel（可用模板）；\n'
                      '③ 想先看效果：到「数据管理」点「一键体验」，用 3 只常见 ETF 跑一遍。\n'
                      '行情与交易日历由公开行情接口自动获取，无需导入。'
                  : '只有「追踪中」的标的才会生成阈值与决策。请点右上角「添加标的」搜索关注标的，'
                      '或到「数据管理」同步行情并重新计算。',
              style: tt.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _openAddDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('添加标的'),
                ),
                if (widget.onOpenPage != null)
                  OutlinedButton.icon(
                    onPressed: () => widget.onOpenPage!(NavPage.data),
                    icon: const Icon(Icons.storage_outlined, size: 18),
                    label: const Text('去数据管理（导入交易流水 / 同步并计算）'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 追踪中但当前交易日暂无决策的标的（如刚添加、尚未同步到行情 / 尚未计算）。
  Widget _trackedPanel(
    BuildContext context,
    _DashData data, {
    required Set<String> decCodes,
    required bool currentDate,
  }) {
    final tt = Theme.of(context).textTheme;
    final pending = data.tracked.where((t) => !decCodes.contains(t.code)).toList();
    if (pending.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              currentDate
                  ? '追踪中但当前交易日（${data.date}）暂无决策的标的（${pending.length}）'
                  : '已追踪但尚无决策的标的（${pending.length}）',
              style: tt.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              currentDate
                  ? '可能尚未同步行情、上市晚于该交易日或行情不足；可移除不需要的标的。'
                  : '请到「数据管理」同步交易日历与行情并计算；或移除不需要的标的。',
              style: tt.bodySmall,
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 36,
                dataRowMinHeight: 34,
                dataRowMaxHeight: 40,
                columnSpacing: 18,
                columns: const [
                  DataColumn(label: Text('代码')),
                  DataColumn(label: Text('名称')),
                  DataColumn(label: Text('类型 / 方式')),
                  DataColumn(label: Text('来源')),
                  DataColumn(label: Text('当前持仓'), numeric: true),
                  DataColumn(label: Text('操作')),
                ],
                rows: [
                  for (final v in pending)
                    DataRow(cells: [
                      DataCell(Text(v.code)),
                      DataCell(Text(v.name ?? '—')),
                      DataCell(Text('${v.investType ?? '—'} / ${v.investWay ?? '—'}')),
                      DataCell(_sourceChip(context, v)),
                      DataCell(Text(v.isHeld ? fmtQty(v.heldQty) : '—')),
                      DataCell(_removeCell(v)),
                    ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sourceChip(BuildContext context, TrackedInstrumentView v) {
    final labelStyle = Theme.of(context).textTheme.labelSmall;
    if (v.isHeld) {
      return Chip(
        avatar: const Icon(Icons.lock_outline, size: 14),
        label: Text('持仓中·锁定', style: labelStyle),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
      );
    }
    return Chip(
      label: Text('手动添加', style: labelStyle),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }

  Widget _removeCell(TrackedInstrumentView v) {
    if (v.isHeld) {
      return const Tooltip(message: '当前持仓的标的不可移除', child: Icon(Icons.lock, size: 16));
    }
    return TextButton(
      onPressed: widget.controller.busy ? null : () => _confirmRemove(v),
      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
      child: const Text('移除'),
    );
  }

  Widget _body(BuildContext context, _DashData data) {
    final tt = Theme.of(context).textTheme;
    final decs = data.decisions;
    final decCodes = {for (final d in decs) d.code};
    final byCode = {for (final t in data.tracked) t.code: t};
    final filtered = _visibleDecisions(decs);

    final buildCount = decs.where((d) => d.dec.buildBaseFlag).length;
    final actionCount = decs.where((d) => d.dec.adjustFlag || d.dec.buildBaseFlag).length;
    final buyCount = decs.where((d) => (d.dec.buyOrderQty ?? 0) > 0).length;
    final sellCount = decs.where((d) => (d.dec.sellOrderQty ?? 0) > 0).length;
    final heldCount = data.tracked.where((t) => t.isHeld).length;
    final manualCount = data.tracked.where((t) => t.isManual && !t.isHeld).length;
    double? sumInvest;
    for (final d in decs) {
      if (d.dec.investAmount != null) sumInvest = (sumInvest ?? 0) + d.dec.investAmount!;
    }
    final latestDate = data.dates.isNotEmpty ? data.dates.first : null;
    final missingCount = data.tracked.where((t) => !decCodes.contains(t.code)).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _freshnessBanner(context, data),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: DropdownButtonFormField<String>(
                  key: ValueKey('date-${data.date}'),
                  initialValue: data.date,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '交易日（决策覆盖/追踪数）', isDense: true, border: OutlineInputBorder()),
                  items: [
                    for (final e in data.dateCounts)
                      DropdownMenuItem(
                        value: e.date,
                        child: Text(
                          '${e.date}（决策 ${e.count}/${data.tracked.length}）${e.count >= data.tracked.length ? '' : ' · 部分更新'}',
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() => _date = v);
                    _reload();
                  },
                ),
              ),
              SizedBox(
                width: 220,
                child: TextField(
                  key: const Key('decision-search'),
                  focusNode: _searchFocus,
                  decoration: const InputDecoration(labelText: '搜索代码/名称', isDense: true, border: OutlineInputBorder(), prefixIcon: Icon(Icons.search, size: 18)),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              FilterChip(
                label: Text('只看需调整/建底仓（$actionCount）'),
                selected: _onlyAction,
                onSelected: (v) => setState(() => _onlyAction = v),
              ),
              if (data.date != latestDate)
                Text('最新交易日：$latestDate', style: tt.bodySmall),
            ],
          ),
          if (data.baseline == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '提示：${data.hasGridHistory ? '所选交易日之前还没有已采纳的历史网格' : '还没有历史网格'}，所以现在没有「上期网格」可比，有买卖量的标的都会标成「需调整」（首期建网格）。'
                '在「明细」里看完建议、照着调好之后，点上方「采纳当前网格」；采纳后「需调整」只标与它不同的标的。',
                style: tt.bodySmall,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '对比基准：历史网格 v${data.baseline!.id}（生效日 ${data.baseline!.effectiveDate}）——'
                '「需调整」只标与它不同的标的（每涨 / 每跌 / 买入量 / 卖出量任一变化），一致的不标。',
                style: tt.bodySmall,
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _StatCard(
                title: '今天要动',
                value: '$actionCount',
                sub: '买入 $buyCount · 卖出 $sellCount · 建底仓 $buildCount · 共 ${decs.length} 条决策',
              ),
              _StatCard(
                title: '本期投资金额合计',
                value: fmtMoney(sumInvest),
                sub: '追踪 ${data.tracked.length} 只（持仓 $heldCount · 手动 $manualCount）',
                termId: 'investAmount',
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (missingCount > 0) ...[
            _trackedPanel(context, data, decCodes: decCodes, currentDate: true),
            const SizedBox(height: 12),
          ],
          Card(
            child: SizedBox(
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 46,
                  dataRowMinHeight: 38,
                  dataRowMaxHeight: 44,
                  columnSpacing: 18,
                  columns: const [
                    DataColumn(label: Text('代码')),
                    DataColumn(label: Text('名称')),
                    DataColumn(label: Text('最新收益'), numeric: true),
                    DataColumn(label: Text('年化'), numeric: true),
                    DataColumn(label: LabelWithTip(text: '投资金额', termId: 'investAmount')),
                    DataColumn(label: LabelWithTip(text: '可用金额', termId: 'availableAmount'), numeric: true),
                    DataColumn(label: LabelWithTip(text: '可用仓位', termId: 'availablePosition'), numeric: true),
                    DataColumn(label: LabelWithTip(text: '每涨', termId: 'step'), numeric: true),
                    DataColumn(label: LabelWithTip(text: '每跌', termId: 'step'), numeric: true),
                    DataColumn(label: Text('买入量'), numeric: true),
                    DataColumn(label: Text('卖出量'), numeric: true),
                    DataColumn(label: Text('标签')),
                    DataColumn(label: Text('来源')),
                    DataColumn(label: Text('操作')),
                  ],
                  rows: [
                    for (final d in filtered)
                      DataRow(
                        onSelectChanged: (_) => _showDetail(context, d, data.thresholds[d.code], data.baseline, data.baselineItems[d.code]),
                        cells: [
                          DataCell(Text(d.code)),
                          DataCell(Text(d.name)),
                          DataCell(Text(fmtPct(d.dec.payloadJson == null ? null : _d(_payload(d.dec.payloadJson)['latestReturnRate']), signed: true))),
                          DataCell(Text(fmtPct(d.dec.payloadJson == null ? null : _d(_payload(d.dec.payloadJson)['annualizedReturn']), signed: true))),
                          DataCell(Text(fmtMoney(d.dec.investAmount))),
                          DataCell(Text(fmtMoney(d.dec.availableInvestAmount))),
                          DataCell(Text(fmtPct(d.dec.availablePosition))),
                          DataCell(Text(fmtPct(d.dec.upStep))),
                          DataCell(Text(fmtPct(d.dec.downStep))),
                          DataCell(Text(fmtQty(d.dec.buyOrderQty))),
                          DataCell(Text(fmtQty(d.dec.sellOrderQty))),
                          DataCell(_tags(d.dec)),
                          DataCell(byCode[d.code] == null ? const Text('—') : _sourceChip(context, byCode[d.code]!)),
                          DataCell(byCode[d.code] == null ? const Text('—') : _removeCell(byCode[d.code]!)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '共 ${filtered.length} 行（追踪 ${data.tracked.length} 只 · 所选日决策 ${decs.length} 条'
            '${_onlyAction ? ' · 已筛选 ${filtered.length}/${decs.length}' : ''}'
            '${missingCount > 0 ? ' · ${data.date} 尚未更新 $missingCount 只' : ''}）；点击行（“操作”列除外）查看阈值与决策明细。',
            style: tt.bodySmall,
          ),
          const SizedBox(height: 20),
          _buildBasePositionTable(context, data, filtered),
        ],
      ),
    );
  }

  /// 建底仓三档表（低 / 中 / 高）—— 对齐原 Power BI「建底仓计算过程」页（见 docs/01 §5.7）。
  ///
  /// 建底仓分三档下单：低档 = 下浮建底仓价（取 1 年最低价与中档的较低者）、中档 = 建底仓基准价、
  /// 高档 = 上浮建底仓价；每档各有自己的价格与数量。数值由计算阶段写进决策 payload
  /// （downBasePositionPrice / basePositionPrice / upBasePositionPrice 与 downBuildQty / buildBaseQty / upBuildQty），
  /// 这里只负责展示；只有「建底仓 = 是」的标的有值。筛选（只看需调整/建底仓、搜索）对这张表同样生效。
  Widget _buildBasePositionTable(BuildContext context, _DashData data, List<DecisionView> filtered) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final rows = [
      for (final d in filtered)
        if (d.dec.buildBaseFlag) d,
    ];
    final muted = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('建底仓三档（低 / 中 / 高）', style: tt.titleMedium),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text('${rows.length} 只', style: muted),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '低档 = 下浮建底仓价（1 年最低价与中档取较低者）· 中档 = 建底仓基准价 · 高档 = 上浮建底仓价；'
          '每档各自的价格与数量按原 PBIX 公式计算，金额合计 = 三档「价 × 量」之和。',
          style: muted,
        ),
        const SizedBox(height: 8),
        Card(
          child: SizedBox(
            width: double.infinity,
            child: rows.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _onlyAction || _query.trim().isNotEmpty
                          ? '当前筛选条件下没有需要建底仓的标的（清空搜索 / 关闭筛选可看全部）。'
                          : '所选交易日没有标的触发建底仓（条件：最近投入成本 < 投资金额 × 0.67 ÷ 2，即仓位很轻、价格已到建底仓价）。',
                      style: tt.bodyMedium,
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      key: const Key('base-position-table'),
                      headingRowHeight: 44,
                      dataRowMinHeight: 38,
                      dataRowMaxHeight: 44,
                      columnSpacing: 18,
                      columns: const [
                        DataColumn(label: Text('代码')),
                        DataColumn(label: Text('名称')),
                        DataColumn(label: Text('低档·下浮价'), numeric: true),
                        DataColumn(label: Text('低档·量'), numeric: true),
                        DataColumn(label: Text('中档·基准价'), numeric: true),
                        DataColumn(label: Text('中档·量'), numeric: true),
                        DataColumn(label: Text('高档·上浮价'), numeric: true),
                        DataColumn(label: Text('高档·量'), numeric: true),
                        DataColumn(label: Text('建底仓金额合计'), numeric: true),
                      ],
                      rows: [
                        for (final d in rows) _basePositionRow(context, d, data),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  DataRow _basePositionRow(BuildContext context, DecisionView d, _DashData data) {
    final dp = _payload(d.dec.payloadJson);
    return DataRow(
      onSelectChanged: (_) => _showDetail(context, d, data.thresholds[d.code], data.baseline, data.baselineItems[d.code]),
      cells: [
        DataCell(Text(d.code)),
        DataCell(Text(d.name)),
        DataCell(Text(fmtPrice(_d(dp['downBasePositionPrice'])))),
        DataCell(Text(fmtQty(_d(dp['downBuildQty'])))),
        DataCell(Text(fmtPrice(_d(dp['basePositionPrice'])))),
        DataCell(Text(fmtQty(d.dec.buildBaseQty))),
        DataCell(Text(fmtPrice(_d(dp['upBasePositionPrice'])))),
        DataCell(Text(fmtQty(_d(dp['upBuildQty'])))),
        DataCell(Text(fmtMoney(d.dec.buildBaseAmount))),
      ],
    );
  }

  /// 标签列：横向并排的紧凑徽标（v1.0.2）。
  ///
  /// 原来用两个 Material Chip 放在 Wrap 里：列宽一窄就摞成两行，而表格行高上限 44 会把第二行裁掉，
  /// 于是「需调整」「建底仓」叠在一起被遮挡。改为自绘小胶囊（单行约 20 高、不换行），
  /// 两个标签并排显示；都没有时显示「—」不留空白。
  Widget _tags(FactDecisionDailyData dec) {
    final cs = Theme.of(context).colorScheme;
    final items = <(String, Color, Color, String)>[
      if (dec.adjustFlag) ('需调整', StatusColors.watchBg, StatusColors.watchFg, '与最近一个已采纳的历史网格相比，每涨 / 每跌 / 买入量 / 卖出量有变化（或还没采纳过任何网格）'),
      if (dec.buildBaseFlag) ('建底仓', cs.primaryContainer, cs.onPrimaryContainer, '建底仓条件满足：见下方「建底仓三档（低 / 中 / 高）」表'),
    ];
    if (items.isEmpty) {
      return Text('—', style: TextStyle(color: cs.onSurfaceVariant));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Tooltip(
            message: items[i].$4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: items[i].$2, borderRadius: BorderRadius.circular(6)),
              child: Text(
                items[i].$1,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(height: 1.2, fontWeight: FontWeight.w500, color: items[i].$3),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// 「需调整」差在哪：与历史网格基准逐项比较（口径同 DecisionEngine.adjustFlag：数量取整、比例取 2 位）。
  /// 返回如「与历史网格 v12（2026-12-20）相比：每涨 5.00%→6.00%、买入量 1,000→1,200 股」；无基准返回 null。
  String? _gridDiffText(FactDecisionDailyData dec, SuggestionVersion? baseline, SuggestionItem? prev) {
    if (baseline == null) return null;
    final tag = '历史网格 v${baseline.id}（${baseline.effectiveDate}）';
    if (prev == null) return '与 $tag 相比：上期没有这只（新增）';
    final parts = <String>[];
    final pb = prev.buyOrderQty ?? 0, ps = prev.sellOrderQty ?? 0;
    final nb = dec.buyOrderQty, ns = dec.sellOrderQty;
    final hasOrder = (nb != null && nb != 0) || (ns != null && ns != 0);
    if (nb == null || DecisionEngine.roundAway(nb, 0) != DecisionEngine.roundAway(pb, 0)) {
      parts.add('买入量 ${fmtQty(pb)}→${fmtQty(nb)}');
    }
    if (ns == null || DecisionEngine.roundAway(ns, 0) != DecisionEngine.roundAway(ps, 0)) {
      parts.add('卖出量 ${fmtQty(ps)}→${fmtQty(ns)}');
    }
    if (hasOrder) {
      if (dec.upStep == null || DecisionEngine.roundAway(dec.upStep!, 2) != DecisionEngine.roundAway(prev.upStep ?? 0, 2)) {
        parts.add('每涨 ${fmtPct(prev.upStep)}→${fmtPct(dec.upStep)}');
      }
      if (dec.downStep == null || DecisionEngine.roundAway(dec.downStep!, 2) != DecisionEngine.roundAway(prev.downStep ?? 0, 2)) {
        parts.add('每跌 ${fmtPct(prev.downStep)}→${fmtPct(dec.downStep)}');
      }
    }
    if (parts.isEmpty) return '与 $tag 相比：一致（无变化）';
    return '与 $tag 相比：${parts.join('、')}';
  }

  void _showDetail(
    BuildContext context,
    DecisionView d,
    FactThresholdDailyData? thr, [
    SuggestionVersion? baseline,
    SuggestionItem? prevItem,
  ]) {
    final dec = d.dec;
    final dp = _payload(dec.payloadJson);
    final tp = _payload(thr?.payloadJson);
    final close = _closes[d.code];
    final basePrice = _d(dp['basePositionPrice']);
    final sum = summarizeDecision(
      code: d.code,
      name: d.name,
      buildBase: dec.buildBaseFlag,
      buyQty: dec.buyOrderQty,
      sellQty: dec.sellOrderQty,
      buildBaseQty: dec.buildBaseQty,
      buildBaseAmount: dec.buildBaseAmount,
      latestReturnRate: _d(dp['latestReturnRate']),
      undervalueRatio: thr?.undervalueRatio,
      close: close,
      upStep: dec.upStep,
      downStep: dec.downStep,
      basePrice: basePrice,
    );
    final conclusion = sum.conclusion;
    final cIcon = switch (sum.tone) {
      DecisionTone.buildBase => Icons.foundation_outlined,
      DecisionTone.sell => Icons.trending_up,
      DecisionTone.buy => Icons.trending_down,
      DecisionTone.none => Icons.check_circle_outline,
    };
    final orderLine = sum.orderLine;
    // 建底仓三档（低 / 中 / 高）各一行：价格 × 数量 ≈ 金额（缺任一则为「—」）。
    String tier(double? price, double? qty) {
      if (price == null || qty == null || qty == 0) return '—';
      return '${fmtPrice(price)} × ${fmtQty(qty)} 股 ≈ ${fmtMoney(price * qty)}';
    }

    final detailRows = <(String, String)>[
      ('类型 / 方式', '${d.investType} / ${d.investWay}'),
      ('收盘价', fmtPrice(close)),
      ('投资金额', fmtNum(dec.investAmount, digits: 2)),
      ('可用投资金额', fmtNum(dec.availableInvestAmount, digits: 2)),
      ('可用仓位', fmtPct(dec.availablePosition)),
      ('最近持仓收益率', fmtPct(_d(dp['latestReturnRate']), signed: true)),
      ('增量收益率', fmtPct(_d(dp['incrementalReturn']), signed: true)),
      ('年化增量收益率', fmtPct(_d(dp['annualizedReturn']), signed: true)),
      ('上一统计日收益率', fmtPct(_d(dp['prevStatReturnRate']), signed: true)),
      ('上一统计日最低收益率', fmtPct(_d(dp['prevStatMinReturnRate']), signed: true)),
      ('84日平均可用金额', fmtNum(_d(dp['avgAvailableAmount84']))),
      ('28日平均持仓数量', fmtQty(_d(dp['avgHoldQty28']))),
      ('每下跌（加仓）', fmtPct(dec.downStep)),
      ('每上涨（减仓）', fmtPct(dec.upStep)),
      ('买入委托量', fmtQty(dec.buyOrderQty)),
      ('卖出委托量', fmtQty(dec.sellOrderQty)),
      ('需调整', dec.adjustFlag ? '是' : '否'),
      (
        '对比基准',
        baseline == null
            ? '尚未采纳任何历史网格'
            : (dec.adjustFlag
                ? (_gridDiffText(dec, baseline, prevItem) ?? '—')
                : '与历史网格 v${baseline.id}（${baseline.effectiveDate}）一致'),
      ),
      ('建底仓', dec.buildBaseFlag ? '是' : '否'),
      ('建底仓 · 低档（下浮）', tier(_d(dp['downBasePositionPrice']), _d(dp['downBuildQty']))),
      ('建底仓 · 中档（基准）', tier(basePrice, dec.buildBaseQty)),
      ('建底仓 · 高档（上浮）', tier(_d(dp['upBasePositionPrice']), _d(dp['upBuildQty']))),
      ('建底仓金额合计', dec.buildBaseAmount == null ? '—' : fmtMoney(dec.buildBaseAmount)),
      ('— 阈值 —', ''),
      ('最新计算股指低估比例 V', fmtPct(thr?.undervalueRatio)),
      ('含价格低估比例 U', fmtPct(thr?.priceAdjUndervalue)),
      ('止损阈值', fmtPct(thr?.stopLossThreshold)),
      ('止盈阈值', fmtPct(thr?.takeProfitThreshold)),
      ('基本止盈收益率差', fmtPct(thr?.baseProfitDiffThreshold)),
      ('止盈收益率差阈值', fmtPct(tp['takeProfitRateDiff'] ?? thr?.takeProfitProfitDiffThreshold)),
      ('减仓阈值', fmtPct(thr?.reduceThreshold)),
      ('建底仓价格阈值', fmtPct(thr?.buildBasePriceThreshold)),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final tt = Theme.of(ctx).textTheme;
        return AlertDialog(
          title: Text('${d.code} ${d.name} · ${dec.date}'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(cIcon, size: 20, color: cs.onSecondaryContainer),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('今日结论', style: tt.labelLarge?.copyWith(color: cs.onSecondaryContainer)),
                              const SizedBox(height: 2),
                              Text(conclusion, style: tt.bodyMedium?.copyWith(color: cs.onSecondaryContainer)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (orderLine != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: SelectableText(orderLine, style: tt.bodyMedium)),
                        IconButton(
                          tooltip: '复制这一笔委托',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.copy_all_outlined, size: 18),
                          onPressed: () => _copyOrder(orderLine),
                        ),
                      ],
                    ),
                    Text('参考价 = 收盘价 ×（1 ± 每涨/每跌），建底仓用决策基准价；只作挂单参考，不会自动下单。', style: tt.bodySmall),
                  ],
                  const SizedBox(height: 6),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    title: Text('数字明细（阈值与中间值）', style: tt.bodyMedium),
                    subtitle: Text('一般不需要看；对账或排错时展开。', style: tt.bodySmall),
                    children: [
                      for (final r in detailRows)
                        if (r.$2.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 4),
                            child: Text(r.$1, style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(width: 170, child: Text(r.$1, style: tt.bodySmall)),
                                Expanded(child: Text(r.$2)),
                              ],
                            ),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (sum.kind != ActionKind.none)
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _recordFromDecision(sum);
                },
                icon: const Icon(Icons.edit_note, size: 18),
                label: const Text('已按此单成交'),
              ),
            if (orderLine != null)
              TextButton.icon(
                onPressed: () => _copyOrder(orderLine),
                icon: const Icon(Icons.copy_all_outlined, size: 16),
                label: const Text('复制委托'),
              ),
            TextButton(
              onPressed: sum.csv == null ? null : () => _copyOrder(sum.csv!),
              child: const Text('复制为 CSV'),
            ),
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('关闭')),
          ],
        );
      },
    );
  }

  /// 「已按此单成交」：把决策卡的 方向 / 数量 / 参考价 / 代码 / 名称 带入「记一笔」弹窗，保存后自动重算。
  /// 若成交价与参考价不同，在弹窗里改成交价即可；金额留空会按 数量 × 成交价 ± 费用 自动算。
  Future<void> _recordFromDecision(DecisionSummary sum) async {
    if (!mounted || widget.controller.busy) return;
    final res = await showDialog<ManualTradeResult>(
      context: context,
      builder: (_) => ManualTradeDialog(controller: widget.controller, preset: sum),
    );
    if (!mounted || res == null) return;
    showTopToast(context, res.message, isError: widget.controller.messageIsError);
    if (res.recorded && !res.tracked && !widget.controller.messageIsError) {
      final add = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${res.code} 不在追踪范围'),
          content: SizedBox(
            width: 400,
            child: Text('这笔${res.name.isEmpty ? '' : ' ${res.name}'}的流水已记入账本，但该标的不在追踪范围，不会出现在决策台。\n\n是否把它加入追踪并重算？'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('暂不')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('加入追踪')),
          ],
        ),
      );
      if (add == true && mounted) {
        await widget.controller.trackCode(res.code);
        if (mounted) showTopToast(context, widget.controller.message ?? '', isError: widget.controller.messageIsError);
      }
    }
  }

  Future<void> _copyOrder(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showTopToast(context, '已复制，可直接粘到券商 App');
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.title, required this.value, required this.sub, this.termId});
  final String title;
  final String value;
  final String sub;

  /// 有术语 id 时在标题旁给一个就地解释入口。
  final String? termId;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SizedBox(
      width: 240,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(title, style: tt.bodySmall),
                  if (termId != null) InfoTip(termId: termId!, label: title),
                ],
              ),
              const SizedBox(height: 6),
              Text(value, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(sub, style: tt.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

Map<String, dynamic> _payload(String? s) {
  if (s == null || s.isEmpty) return const {};
  try {
    final v = jsonDecode(s);
    return v is Map<String, dynamic> ? v : const {};
  } catch (_) {
    return const {};
  }
}

double? _d(Object? o) => o is num ? o.toDouble() : null;
