// 投资组合看板（v0.9）：默认首页，回答「我现在有什么、赚了多少、今天变了什么」。
//
// 设计取舍（docs/12）：现状先于建议、事实先于判断、规则可解释、默认即最优。
// 页面只读，不改任何表；数据全部来自 PortfolioQueries（代码维度跨账户聚合）。

import 'dart:ui' as ui;

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../nav.dart';
import '../trade_colors.dart';
import '../ui_settings.dart';
import '../widgets/freshness_bar.dart';
import '../widgets/index_link_batch_dialog.dart';
import '../widgets/index_link_dialog.dart';
import '../widgets/line_chart.dart';
import '../widgets/sync_menu_button.dart';

/// 持仓明细的筛选口径。
enum _HoldingFilter {
  all('全部'),
  loss('浮亏'),
  deepLoss('深亏 >20%'),
  profit('盈利');

  const _HoldingFilter(this.label);
  final String label;

  bool match(HoldingRow h) => switch (this) {
        _HoldingFilter.all => true,
        _HoldingFilter.loss => (h.pnlRate ?? 0) < 0,
        _HoldingFilter.deepLoss => (h.pnlRate ?? 0) < -0.20,
        _HoldingFilter.profit => (h.pnlRate ?? 0) > 0,
      };
}

/// 明细排序口径。
enum _HoldingSort {
  value('市值'),
  pnlRate('收益率'),
  today('今日涨跌');

  const _HoldingSort(this.label);
  final String label;

  int compare(HoldingRow a, HoldingRow b) => switch (this) {
        _HoldingSort.value => b.marketValue.compareTo(a.marketValue),
        _HoldingSort.pnlRate => (a.pnlRate ?? 0).compareTo(b.pnlRate ?? 0),
        _HoldingSort.today => (a.todayPct ?? 0).compareTo(b.todayPct ?? 0),
      };
}

class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key, required this.controller, this.onOpenPage});

  final AppController controller;
  final ValueChanged<int>? onOpenPage;

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> {
  static const _ranges = <int>[60, 120, 250, 0];
  static const _rangeLabels = <String>['近 60 日', '近 120 日', '近 250 日', '全部'];

  PortfolioView? _view;
  List<AccountSlice> _accounts = const [];
  String? _error;
  int _lastRevision = -1;
  int _rangeDays = 250;
  _HoldingFilter _filter = _HoldingFilter.all;
  _HoldingSort _sort = _HoldingSort.value;
  bool _showAll = false;
  bool _showRestSlices = false;
  String _keyword = '';

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastRevision = c.revision;
    c.addListener(_onController);
    _load();
  }

  @override
  void dispose() {
    c.removeListener(_onController);
    super.dispose();
  }

  void _onController() {
    if (c.revision == _lastRevision) return;
    _lastRevision = c.revision;
    _load();
  }

  Future<void> _load() async {
    try {
      final map = await Future.wait([
        c.portfolio.load(),
        c.portfolio.accountAllocation(),
      ]);
      final view = map[0] as PortfolioView;
      final accounts = map[1] as List<AccountSlice>;
      if (!mounted) return;
      setState(() {
        _view = view;
        _accounts = accounts;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = fmtError(e);
      });
    }
  }

  void _go(int page) => widget.onOpenPage?.call(page);

  /// 指数关联目标：有未绑定持仓 → 批量补齐弹窗；否则回落到单条维护弹窗。
  void _openIndexLink() {
    if (c.busy) return;
    final hasUnlinked = _view?.holdings.any((h) => h.indexName.trim().isEmpty) ?? false;
    showDialog<void>(
      context: context,
      builder: (_) => hasUnlinked
          ? IndexLinkBatchDialog(controller: c)
          : IndexLinkDialog(controller: c),
    );
  }

  void _handleTarget(PortfolioTarget target) {
    switch (target) {
      case PortfolioTarget.none:
        break;
      case PortfolioTarget.sync:
        c.syncAndCalc();
      case PortfolioTarget.indexLink:
        if (mounted) _openIndexLink();
      case PortfolioTarget.holdingsAll:
        setState(() {
          _filter = _HoldingFilter.all;
          _showAll = true;
        });
      case PortfolioTarget.holdingsLoss:
        setState(() {
          _filter = _HoldingFilter.deepLoss;
          _showAll = true;
        });
      case PortfolioTarget.holdingsWatch:
        setState(() {
          _filter = _HoldingFilter.loss;
          _showAll = true;
        });
      case PortfolioTarget.dataPage:
        _go(NavPage.data);
      case PortfolioTarget.decisionPage:
        _go(NavPage.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 720;
    return Scaffold(
      appBar: AppBar(
        title: const Text('投资组合'),
        actions: [
          // v1.0 单一同步入口：主按钮「同步行情并计算」+ 四档菜单（只刷新本页 / 只检查交易流水 / 全量重算）。
          SyncMenuButton(controller: c, scope: '投资组合', onRefreshPage: _load, compact: narrow),
          const SizedBox(width: 8),
        ],
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('组合数据读取失败', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    final view = _view;
    if (view == null) return const Center(child: CircularProgressIndicator());
    if (view.snapshot.isEmpty) return _empty(context);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          FreshnessBar(controller: c, scope: '投资组合', onRefreshPage: _load, compact: true),
          const SizedBox(height: 8),
          _introLine(context, view.snapshot),
          const SizedBox(height: 12),
          _kpiSection(context, view.snapshot),
          const SizedBox(height: 16),
          _healthSection(context, view.health),
          const SizedBox(height: 16),
          _allocationSection(context, view.allocation),
          const SizedBox(height: 16),
          _historySection(context, view.history),
          const SizedBox(height: 16),
          _changesSection(context, view.changes),
          const SizedBox(height: 16),
          _holdingsSection(context, view.holdings),
        ],
      ),
    );
  }

  // ────────── 空态 ──────────

  Widget _empty(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.pie_chart_outline, size: 48, color: cs.primary),
            const SizedBox(height: 12),
            Text('这里会显示你的持仓总市值、成本与分布', style: tt.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              '还没有持仓数据：先在「数据管理」导入交易流水（或一键体验），再同步行情并计算；'
              '之后每次打开软件会自动检查一次交易流水，也可随时点本页右上角「同步并计算」。',
              style: tt.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () => _go(NavPage.data),
                  icon: const Icon(Icons.storage_outlined),
                  label: const Text('去数据管理'),
                ),
                OutlinedButton.icon(
                  onPressed: c.busy ? null : () => c.syncAndCalc(),
                  icon: const Icon(Icons.sync),
                  label: const Text('同步行情并计算'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ────────── 顶部说明 ──────────

  Widget _introLine(BuildContext context, PortfolioSnapshot s) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 18, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('这里回答：我现在有什么、赚了多少、今天变了什么。',
                    style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  '数据到 ${fmtDate(s.asOf)}（上一持仓日 ${fmtDate(s.prevDate)}）'
                  '${s.staleTradingDays > 0 ? ' · 落后 ${s.staleTradingDays} 个交易日' : ''}'
                  ' · 未纳入现金与场外资产',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ────────── 总览 KPI ──────────

  /// 口径自检（v0.9.1）：弹窗打开时单独查询，不拖慢首屏加载。
  Future<void> _showPnlAudit() async {
    PnlAudit? audit;
    String? err;
    try {
      audit = await c.portfolio.pnlAudit();
    } catch (e) {
      err = fmtError(e);
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: SingleChildScrollView(
              child: err != null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('口径自检失败', style: Theme.of(ctx).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(err),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('关闭'),
                          ),
                        ),
                      ],
                    )
                  : _PnlAuditDialog(audit: audit!),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kpiSection(BuildContext context, PortfolioSnapshot s) {
    final trade = context.trade;
    Widget card({
      required String title,
      required String value,
      String? sub,
      Color? color,
      String? tooltip,
    }) =>
        _KpiCard(title: title, value: value, sub: sub, valueColor: color, tooltip: tooltip);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('pnl-audit-entry'),
            onPressed: _showPnlAudit,
            icon: const Icon(Icons.fact_check_outlined, size: 16),
            label: const Text('口径自检'),
          ),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
        card(
          title: '持仓总市值（场内）',
          value: fmtMoney(s.marketValue),
          sub: '${s.holdingsCount} 只 · 股票 ${s.stockCount} · 基金 ${s.fundCount}'
              '${s.unpricedCount > 0 ? ' · ${s.unpricedCount} 只缺行情' : ''}',
          tooltip: '最新持仓日各代码市值（账户层 balance 跨账户求和），不含现金与场外资产。',
        ),
        card(
          title: '投入成本',
          value: fmtMoney(s.investCost),
          sub: '成本价口径：投入成本 ÷ 持仓数量（投入成本按流水「发生金额」累计，含税费）',
          tooltip: '持仓的投入成本合计：买入取交割单「发生金额」（结算金额，含手续费 / 印花税 / 过户费），'
              '卖出按均价结转并扣掉费用，所以成本价高于买入成交价、卖出净额低于卖出成交价；'
              '清仓会重置投入成本，因此它不等于累计净投入。',
        ),
        card(
          title: '浮动盈亏',
          value: fmtMoney(s.pnl),
          sub: fmtPct(s.pnlRate, signed: true),
          color: trade.forValue(s.pnl),
          tooltip: '浮动盈亏 = 市值 − 投入成本；收益率 = 浮动盈亏 ÷ 投入成本。',
        ),
        card(
          title: '今日盈亏',
          value: fmtMoney(s.todayPnl),
          sub: fmtPct(s.todayPct, signed: true),
          color: trade.forValue(s.todayPnl),
          tooltip: '今日盈亏 = 今日市值 − 上一持仓日市值 + 今日资金流；当日无成交时即纯价格波动。',
        ),
        card(
          title: '累计总收益',
          value: fmtMoney(s.cumulativeTotalPnl),
          sub: '自 ${fmtDate(s.firstTradeDate)}',
          color: trade.forValue(s.cumulativeTotalPnl),
          tooltip: '累计总收益 = 持仓总市值 + Σ发生金额（会计恒等式，含已实现、分红与费用）。'
              '只看浮亏会低估历史成绩，因为卖出后的收益不再体现为浮盈。',
        ),
        card(
          title: '已实现 + 分红',
          value: fmtMoney(s.realizedAndDividend),
          sub: '投入成本 + Σ发生金额',
          tooltip: '= 投入成本 + Σ发生金额（现金流恒等式）；点开右上角『口径自检』看与账本清仓收益的交叉核对。',
        ),
        card(
          title: '累计净投入',
          value: fmtMoney(s.cumulativeNetInvest),
          sub: 'Σ买入 − Σ卖出（现金口径）',
          tooltip: '累计净投入 = −Σ发生金额；是历史投入的本金口径，与当前持仓成本不是同一个数。',
        ),
        card(
          title: '等效等权只数',
          value: '${s.effectiveHoldings}',
          sub: '最大单一 ${fmtPct(s.top1Weight, digits: 1)} · 前五 ${fmtPct(s.top5Weight, digits: 1)}',
          tooltip: '由赫芬达尔指数换算（1 / Σ权重²）：越接近持仓只数说明越分散。',
        ),
          ],
        ),
      ],
    );
  }

  // ────────── 健康度 ──────────

  Widget _healthSection(BuildContext context, PortfolioHealth h) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return _Card(
      title: '健康度体检',
      subtitle: '分项红黄绿 + 计数概览，不给综合分；阈值可按自己的习惯调整。',
      trailing: Text(h.summary, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (h.suggestions.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in h.suggestions)
                  ActionChip(
                    avatar: const Icon(Icons.arrow_forward, size: 16),
                    label: Text(s.text),
                    onPressed: () => _handleTarget(s.target),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          for (final check in h.checks) _checkRow(context, check),
        ],
      ),
    );
  }

  Widget _checkRow(BuildContext context, PortfolioCheck check) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final (Color bg, Color fg) = switch (check.level) {
      PortfolioLevel.good => (StatusColors.goodBg, StatusColors.goodFg),
      PortfolioLevel.watch => (StatusColors.watchBg, StatusColors.watchFg),
      PortfolioLevel.alert => (cs.errorContainer, cs.onErrorContainer),
      PortfolioLevel.missing => (cs.surfaceContainerHighest, cs.onSurfaceVariant),
      PortfolioLevel.info => (cs.secondaryContainer, cs.onSecondaryContainer),
    };
    return InkWell(
      onTap: check.target == PortfolioTarget.none ? null : () => _handleTarget(check.target),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Text(check.level.icon, style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(check.title, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Text(check.valueText, style: tt.bodyMedium),
                    ],
                  ),
                  Text(check.ruleText, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  if (check.detail != null)
                    Text(check.detail!, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(check.level.label, style: tt.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w700)),
            if (check.target != PortfolioTarget.none)
              Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  // ────────── 资产分布 ──────────

  Widget _allocationSection(BuildContext context, PortfolioAllocation a) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final trade = context.trade;
    Widget bar(double weight, Color color) => ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: weight.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: cs.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        );

    Widget row(String label, String value, double weight, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              SizedBox(width: 150, child: Text(label, style: tt.bodySmall, overflow: TextOverflow.ellipsis)),
              Expanded(child: bar(weight, color ?? cs.primary)),
              SizedBox(
                width: 150,
                child: Text(value, style: tt.bodySmall, textAlign: TextAlign.right),
              ),
            ],
          ),
        );

    return _Card(
      title: '资产分布',
      subtitle: '按类型、按证券、按盈亏、按指数看同一笔钱的分法。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('按类型', style: tt.titleSmall),
          for (final t in a.types)
            row(
              t.label,
              '${t.count} 只 · ${fmtMoney(t.marketValue)} · ${fmtPct(t.weight, digits: 1)}',
              t.weight,
            ),
          const SizedBox(height: 10),
          Text('Top ${a.topLimit} 与其余', style: tt.titleSmall),
          for (final s in a.topSlices)
            row(
              '${s.code} ${s.name}',
              '${fmtMoney(s.marketValue)} · ${fmtPct(s.weight, digits: 1)}',
              s.weight,
            ),
          if (a.restCount > 0) ...[
            InkWell(
              key: const Key('allocation-rest-toggle'),
              borderRadius: BorderRadius.circular(4),
              onTap: () => setState(() => _showRestSlices = !_showRestSlices),
              child: row(
                '${_showRestSlices ? '▾' : '▸'} 其余 ${a.restCount} 只',
                '${fmtMoney(a.restValue)} · ${fmtPct(a.total == 0 ? 0 : a.restValue / a.total, digits: 1)}',
                a.total == 0 ? 0 : a.restValue / a.total,
                color: cs.outline,
              ),
            ),
            if (_showRestSlices)
              for (final s in a.restSlices)
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: row(
                    '${s.code} ${s.name}',
                    '${fmtMoney(s.marketValue)} · ${fmtPct(s.weight, digits: 1)}',
                    s.weight,
                    color: cs.outline,
                  ),
                ),
          ],
          const SizedBox(height: 10),
          Text('按盈亏分桶', style: tt.titleSmall),
          for (final b in a.buckets)
            row(
              b.label,
              '${b.count} 只 · ${fmtMoney(b.marketValue)} · ${fmtPct(b.weight, digits: 1)}',
              b.weight,
              color: switch (b.key) {
                // 盈亏分桶用涨跌色：盈利 = 涨色，亏损 = 跌色（亏得越深越实）。
                'profit' => trade.up,
                'loss0to10' => trade.down.withValues(alpha: 0.45),
                'loss10to20' => trade.down.withValues(alpha: 0.7),
                'lossOver20' => trade.down,
                _ => cs.primary,
              },
            ),
          const SizedBox(height: 10),
          Text('按指数归属', style: tt.titleSmall),
          if (a.indexes.isEmpty && a.unclassifiedCount > 0)
            Text(
              '${a.unclassifiedCount} 只持仓（${fmtMoney(a.unclassifiedValue)}）还没有绑定对应指数。'
              '绑定后可以按指数看分布，并用估值分位修正决策。',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            )
          else ...[
            for (final i in a.indexes)
              row(i.indexName, '${i.count} 只 · ${fmtMoney(i.marketValue)} · ${fmtPct(i.weight, digits: 1)}', i.weight),
            if (a.unclassifiedCount > 0)
              row(
                '未绑定指数',
                '${a.unclassifiedCount} 只 · ${fmtMoney(a.unclassifiedValue)}',
                a.total == 0 ? 0 : a.unclassifiedValue / a.total,
                color: cs.outline,
              ),
          ],
          if (_accounts.length > 1) ...[
            const SizedBox(height: 10),
            Text('按账户', style: tt.titleSmall),
            for (final acc in _accounts)
              row(acc.label, '${acc.count} 只 · ${fmtMoney(acc.marketValue)} · ${fmtPct(acc.weight, digits: 1)}', acc.weight),
          ],
        ],
      ),
    );
  }

  // ────────── 走势与回撤 ──────────

  Widget _historySection(BuildContext context, PortfolioHistory full) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = full.window(_rangeDays);
    final points = h.points;
    final labels = [for (final p in points) p.date];
    // 指数换算成百分比（0 表示区间起点），避免纵轴出现 1.0x 这种不好读的刻度。
    final values = [for (final p in points) (p.index - 1) * 100];
    final color = context.trade.forValue(h.periodReturn);

    Widget stat(String label, String value, {Color? c}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            Text(value, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: c)),
          ],
        );

    return _Card(
      title: '组合走势与回撤',
      subtitle: '按资金流调整（TWR）后的收益指数，剔除买卖资金进出，因此能反映真实投资表现。',
      trailing: Wrap(
        spacing: 6,
        children: [
          for (var i = 0; i < _ranges.length; i++)
            ChoiceChip(
              label: Text(_rangeLabels[i]),
              selected: _rangeDays == _ranges[i],
              onSelected: (_) => setState(() => _rangeDays = _ranges[i]),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (points.length < 2)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('历史数据不足：至少需要两个有效交易日才能画走势。', style: tt.bodySmall),
            )
          else
            LineChart(
              labels: labels,
              height: 220,
              tooltipLabel: '日期',
              series: [
                ChartSeries('资金流调整收益指数', values, color),
              ],
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              stat('区间收益', fmtPct(h.periodReturn, signed: true), c: color),
              stat('当前回撤', fmtPct(h.currentDrawdown)),
              stat('区间最大回撤', fmtPct(full.maxDrawdown)),
              stat('近 20 日', fmtPct(h.near20, signed: true)),
              stat('近 60 日', fmtPct(h.near60, signed: true)),
              stat('近 250 日', fmtPct(h.near250, signed: true)),
              stat('起点', fmtDate(h.from)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '区间从 ${fmtDate(h.from)} 起：更早的历史清仓标的没有行情，硬算会得到假回撤。'
            '${full.maxDrawdownDate != null ? '最大回撤发生在 ${full.maxDrawdownDate}。' : ''}'
            '${full.skippedDays > 0 ? '有 ${full.skippedDays} 个交易日因账户缺市值被跳过。' : ''}',
            style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  // ────────── 今日变化与关注 ──────────

  Widget _changesSection(BuildContext context, PortfolioChanges ch) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final trade = context.trade;
    Widget contrib(ChangeContribution c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              SizedBox(width: 64, child: Text(c.code, style: tt.bodySmall)),
              Expanded(child: Text(c.name, style: tt.bodySmall, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Text(
                '${fmtMoney(c.delta)} (${fmtPct(c.changePct, signed: true)})',
                style: tt.labelSmall?.copyWith(color: trade.forValue(c.delta)),
              ),
            ],
          ),
        );

    return _Card(
      title: '今日变化与关注',
      subtitle: '今天变在哪、成交了什么、有没有需要看一眼的（不是买卖信号）。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('今日盈亏', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  Text(
                    '${fmtMoney(ch.todayPnl)} · ${fmtPct(ch.todayPct, signed: true)}',
                    style: tt.titleSmall?.copyWith(
                      color: trade.forValue(ch.todayPnl),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text('不含资金流影响', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('今日成交', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  Text(
                    ch.hasTrades
                        ? '${ch.tradeCount} 笔 · ${fmtMoney(ch.tradeAmount)}'
                        : '无成交（当天没有交易）',
                    style: tt.titleSmall,
                  ),
                  Text(
                    ch.tradeSources.isEmpty ? '—' : '来源：${ch.tradeSources.join(' / ')}',
                    style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('持仓变动', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  Text(
                    '新增 ${ch.addedCodes.length} 只 · 清仓 ${ch.removedCodes.length} 只',
                    style: tt.titleSmall,
                  ),
                  Text(
                    [
                      if (ch.addedCodes.isNotEmpty) '新增：${ch.addedCodes.take(4).join('、')}',
                      if (ch.removedCodes.isNotEmpty) '清仓：${ch.removedCodes.take(4).join('、')}',
                    ].join(' · '),
                    style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('今日涨得最多', style: tt.titleSmall),
                    if (ch.gainers.isEmpty) Text('—', style: tt.bodySmall),
                    for (final g in ch.gainers) contrib(g),
                  ],
                ),
              ),
              SizedBox(
                width: 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('今日跌得最多', style: tt.titleSmall),
                    if (ch.losers.isEmpty) Text('—', style: tt.bodySmall),
                    for (final l in ch.losers) contrib(l),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('今日关注', style: tt.titleSmall),
          if (ch.watchItems.isEmpty)
            Text('今天没有需要特别看一眼的：没有临近阈值、没有单日异动、没有浮亏加深。', style: tt.bodySmall)
          else
            for (final w in ch.watchItems)
              InkWell(
                onTap: () => _handleTarget(w.target),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(w.kind, style: tt.labelSmall),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(w.text, style: tt.bodySmall)),
                      Icon(Icons.chevron_right, size: 16, color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  // ────────── 持仓明细 ──────────

  Widget _holdingsSection(BuildContext context, List<HoldingRow> holdings) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final filtered = holdings.where(_filter.match).toList()..sort(_sort.compare);
    final kw = _keyword.trim().toLowerCase();
    final matched = kw.isEmpty
        ? filtered
        : filtered.where((h) => h.code.toLowerCase().contains(kw) || h.name.toLowerCase().contains(kw)).toList();
    final visible = _showAll ? matched : matched.take(30).toList();
    final trade = context.trade;
    Color? pnlColor(double? v) => trade.forValue(v);

    return _Card(
      title: '持仓明细',
      subtitle: '按代码聚合（跨账户合并）；成本价 = 投入成本 ÷ 数量。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _holdingsControls(context, holdings),
          const SizedBox(height: 8),
          if (matched.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('当前筛选下没有持仓。', style: tt.bodySmall),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                headingRowHeight: 36,
                dataRowMinHeight: 32,
                dataRowMaxHeight: 40,
                columns: const [
                  DataColumn(label: Text('代码')),
                  DataColumn(label: Text('名称')),
                  DataColumn(label: Text('类型')),
                  DataColumn(label: Text('数量'), numeric: true),
                  DataColumn(label: Text('成本价'), numeric: true),
                  DataColumn(label: Text('现价'), numeric: true),
                  DataColumn(label: Text('市值'), numeric: true),
                  DataColumn(label: Text('权重'), numeric: true),
                  DataColumn(label: Text('浮动盈亏'), numeric: true),
                  DataColumn(label: Text('收益率'), numeric: true),
                  DataColumn(label: Text('今日'), numeric: true),
                  DataColumn(label: Text('最近成交')),
                ],
                rows: [
                  for (final h in visible)
                    DataRow(
                      onSelectChanged: (_) => _showHolding(context, h),
                      cells: [
                        DataCell(Text(h.code, style: tt.bodySmall)),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Text(h.name, style: tt.bodySmall, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                        DataCell(Text(h.typeLabel, style: tt.bodySmall)),
                        DataCell(_numCell(fmtQty(h.qty), tt)),
                        DataCell(_numCell(fmtPrice(h.avgCost), tt)),
                        DataCell(_numCell(fmtPrice(h.price), tt)),
                        DataCell(_numCell(fmtMoney(h.marketValue), tt)),
                        DataCell(_numCell(fmtPct(h.weight, digits: 1), tt)),
                        DataCell(_numCell(fmtMoney(h.pnl), tt, color: pnlColor(h.pnlRate))),
                        DataCell(_numCell(fmtPct(h.pnlRate, signed: true), tt, color: pnlColor(h.pnlRate))),
                        DataCell(_numCell(fmtPct(h.todayPct, signed: true), tt, color: pnlColor(h.todayPct))),
                        DataCell(Text(fmtDate(h.lastTradeDate), style: tt.bodySmall)),
                      ],
                    ),
                ],
              ),
            ),
          if (!_showAll && matched.length > visible.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _showAll = true),
                child: Text('显示全部 ${matched.length} 只'),
              ),
            )
          else if (_showAll && matched.length > 30)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _showAll = false),
                child: const Text('收起，只看前 30 只'),
              ),
            ),
          if (matched.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '共 ${matched.length} 只，合计市值 ${fmtMoney(matched.fold<double>(0, (s, h) => s + h.marketValue))}'
                '（全组合 ${fmtMoney(holdings.fold<double>(0, (s, h) => s + h.marketValue))}）'
                '${_showAll ? '' : ' · 当前显示前 ${visible.length} 只'}',
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }

  /// 明细上方的控件行：搜索 + 快捷筛选 + 排序（放在卡片内，避免右上角被挤扁）。
  Widget _holdingsControls(BuildContext context, List<HoldingRow> holdings) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 180,
          height: 40,
          child: TextField(
            decoration: const InputDecoration(
              hintText: '搜索代码 / 名称',
              prefixIcon: Icon(Icons.search, size: 18),
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            style: tt.bodySmall,
            onChanged: (v) => setState(() => _keyword = v),
          ),
        ),
        for (final f in _HoldingFilter.values)
          ChoiceChip(
            label: Text('${f.label}（${holdings.where(f.match).length}）'),
            selected: _filter == f,
            onSelected: (_) => setState(() => _filter = f),
          ),
        SizedBox(
          width: 130,
          height: 40,
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: '排序',
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<_HoldingSort>(
                value: _sort,
                isDense: true,
                isExpanded: true,
                style: tt.bodySmall?.copyWith(color: cs.onSurface),
                items: [
                  for (final s in _HoldingSort.values)
                    DropdownMenuItem<_HoldingSort>(value: s, child: Text(s.label)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _sort = v);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 单只持仓详情：把这只的账算清楚，走势与流水去复盘看板看。
  Future<void> _showHolding(BuildContext context, HoldingRow h) async {
    final tt = Theme.of(context).textTheme;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${h.code} ${h.name}'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in [
                ('类型', '${h.typeLabel}${h.indexName.isEmpty ? '（未绑定指数）' : '（指数 ${h.indexName}）'}'),
                ('持仓数量', fmtQty(h.qty)),
                ('成本价', fmtPrice(h.avgCost)),
                ('现价', fmtPrice(h.price)),
                ('投入成本', fmtMoney(h.investCost)),
                ('持仓市值', fmtMoney(h.marketValue)),
                ('组合权重', fmtPct(h.weight)),
                ('浮动盈亏', '${fmtMoney(h.pnl)}（${fmtPct(h.pnlRate, signed: true)}）'),
                ('今日涨跌', fmtPct(h.todayPct, signed: true)),
                ('最近成交', fmtDate(h.lastTradeDate)),
                ('涉及账户', '${h.accountCount} 个'),
              ])
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 84, child: Text(line.$1, style: tt.bodySmall)),
                    Expanded(child: Text(line.$2, style: tt.bodySmall)),
                  ],
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('关闭')),
        ],
      ),
    );
  }

  Widget _numCell(String text, TextTheme tt, {Color? color}) => Text(
        text,
        textAlign: TextAlign.right,
        style: tt.bodySmall?.copyWith(
          color: color,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      );
}

// ────────────────────────── 口径自检弹窗 ──────────────────────────

/// 口径自检弹窗内容（v0.9.1 需求 1.3）：A 现金流恒等式 vs B 账本路径两列并列，附差额、结论与原因。
class _PnlAuditDialog extends StatelessWidget {
  const _PnlAuditDialog({required this.audit});

  final PnlAudit audit;

  static String _m(double? v) => v == null ? '—' : formatPnlAuditMoney(v);

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final a = audit;
    final (Color statusColor, String conclusion) = switch (a.conclusion) {
      PnlAuditConclusion.consistent => (StatusColors.goodFg, '两条路径差额 ≤ ¥1，口径一致'),
      PnlAuditConclusion.differs => (
          const Color(0xFFE65100),
          '两条路径相差 ${formatPnlAuditMoney(a.diff ?? 0)}，原因见下',
        ),
      PnlAuditConclusion.insufficient => (cs.onSurfaceVariant, '数据不足，无法交叉核对'),
    };
    final gray = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant);

    Widget cell(String text, {bool alignRight = false, bool bold = false, Color? color, bool header = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          child: Text(
            text,
            textAlign: alignRight ? TextAlign.right : TextAlign.left,
            style: (header ? tt.labelMedium : tt.bodyMedium)?.copyWith(
              fontWeight: bold || header ? FontWeight.w700 : null,
              color: color ?? (header ? cs.onSurfaceVariant : null),
            ),
          ),
        );

    Widget labelCell(String title, {String? note}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: tt.bodyMedium),
              if (note != null)
                Text(note, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        );

    final sellRange = a.sellProfitFirstDate == null ? '无非零记录' : '${a.sellProfitFirstDate} ~ ${a.sellProfitLastDate}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '口径自检（${a.asOf.isEmpty ? '—' : a.asOf}）',
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: '关闭',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: cs.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(2.3),
              1: FlexColumnWidth(1.7),
              2: FlexColumnWidth(1.7),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(color: cs.surfaceContainerHighest),
                children: [
                  cell('项目', header: true),
                  cell('显示口径 A（现金流恒等式）', alignRight: true, header: true),
                  cell('账本路径 B', alignRight: true, header: true),
                ],
              ),
              TableRow(children: [
                labelCell('累计总收益', note: '持仓总市值 + Σ发生金额'),
                cell(_m(a.totalPnlIdentity), alignRight: true),
                cell('—', alignRight: true),
              ]),
              TableRow(
                decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.4)),
                children: [
                  labelCell('已实现 + 分红', note: 'A：投入成本 + Σ发生金额 · B：B1 + B2'),
                  cell(_m(a.realizedIdentity), alignRight: true, bold: true),
                  cell(_m(a.realizedLedger), alignRight: true, bold: true),
                ],
              ),
              TableRow(children: [
                labelCell('　· 清仓/售出收益 B1', note: '${a.sellProfitRows} 行 · $sellRange'),
                cell('—', alignRight: true),
                cell(_m(a.sellProfitSum), alignRight: true),
              ]),
              TableRow(children: [
                labelCell('　· 股息净额 B2', note: '现金股息 + 红利税'),
                cell('—', alignRight: true),
                cell(_m(a.dividendNet), alignRight: true),
              ]),
              TableRow(
                decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.4)),
                children: [
                  labelCell('差额（A2 − B）'),
                  cell(_m(a.diff), alignRight: true, bold: true, color: statusColor),
                  cell('', alignRight: true),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.circle, size: 10, color: statusColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '结论：${a.conclusion.label} —— $conclusion',
                style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: statusColor),
              ),
            ),
          ],
        ),
        if (a.reasons.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('原因（按数据事实列出，只列命中的项）：', style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          for (final r in a.reasons)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('· $r', style: tt.bodySmall),
            ),
        ],
        const SizedBox(height: 12),
        Text('只展示不自改数；组合页显示口径始终为现金流恒等式（A），账本路径（B）仅作交叉核对。', style: gray),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ),
      ],
    );
  }
}

// ────────────────────────── 基础组件 ──────────────────────────

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    this.sub,
    this.valueColor,
    this.tooltip,
  });

  final String title;
  final String value;
  final String? sub;
  final Color? valueColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final card = Container(
      width: 210,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              ),
              if (tooltip != null) Icon(Icons.info_outline, size: 12, color: cs.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          if (sub != null)
            Text(sub!, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant), maxLines: 2),
        ],
      ),
    );
    return tooltip == null ? card : Tooltip(message: tooltip!, child: card);
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, this.subtitle, this.trailing, required this.child});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (subtitle != null)
                      Text(subtitle!, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              if (trailing != null) Flexible(child: trailing!),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
