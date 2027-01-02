// 盘后简报：一页看完「下一个交易日该做什么」。
//
// 内容 = 决策日 + 四个数字（可用金额/需投入/资金缺口/动作数）+ 动作清单表 + 资金缺口与覆盖提示。
// 只读：数据来自 fact_decision_daily 与当日收盘价，口径与决策台一致（同一批行、同一套追踪范围）。

import 'package:core_calc/core_calc.dart' show ActionKind;
import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import '../trade_colors.dart';
import '../ui_settings.dart';
import '../widgets/empty_state.dart';
import '../widgets/portfolio_snapshot_bar.dart';
import '../widgets/top_toast.dart';
import '../ui_error.dart';
import '../widgets/loading/track_loading.dart';

class BriefPage extends StatefulWidget {
  const BriefPage({
    super.key,
    required this.controller,
    this.onOpenPage,
    this.embedded = false,
  });

  final AppController controller;

  /// 跳转其他页面（0 组合 / 3 数据管理）。
  final ValueChanged<int>? onOpenPage;

  /// v1.0 Wave 5：作为「决策」页的 Tab 内嵌时不再自建 `Scaffold`/`AppBar`，
  /// 也不再重复画顶部快照条（由 `DecisionPage` 统一提供）。
  final bool embedded;

  @override
  State<BriefPage> createState() => _BriefPageState();
}

class _BriefPageData {
  _BriefPageData({
    required this.dates,
    required this.summary,
    required this.health,
    required this.loadedAt,
  });
  final List<String> dates;
  final BriefSummary summary;
  final HealthReport? health;
  final DateTime loadedAt;
}

class _BriefPageState extends State<BriefPage> {
  String? _date;
  bool _showAll = false;
  Future<_BriefPageData>? _future;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    _reload();
  }

  @override
  void dispose() {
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

  Future<_BriefPageData> _load() async {
    final c = widget.controller;
    final dates = await c.brief.decisionDates();
    final date = (_date != null && dates.contains(_date)) ? _date : (dates.isEmpty ? null : dates.first);
    final summary = await c.brief.build(date: date, includeNoAction: _showAll);
    HealthReport? health;
    try {
      health = await c.health.check();
    } catch (_) {
      health = null; // 体检失败不影响简报主体（黄条只是提示）
    }
    return _BriefPageData(dates: dates, summary: summary, health: health, loadedAt: DateTime.now());
  }

  Future<void> _export(BriefSummary s) async {
    if (!s.hasRealActions) return;
    try {
      final meta = ExportMeta(
        title: '盘后简报 · ${s.date}',
        exportedAt: DateTime.now().toIso8601String(),
        dataDate: s.date,
        mode: 'v2（按当前默认参数；参考价=收盘价×(1±每涨跌)，建底仓用决策基准价；'
            '资金缺口=Σ买入+Σ建底仓−Σ可用金额）',
        instrument: '动作 ${s.actionCount} 条（买入 ${s.buyCount} / 卖出 ${s.sellCount} / 建底仓 ${s.buildCount}）'
            '${s.fundGap > 0 ? '；缺口 ${s.fundGap.toStringAsFixed(0)} 元，金额倒序可覆盖前 ${s.coverFirstN} 只' : '；可用资金充足'}',
      );
      final table = ExportTable(
        sheetName: '明日动作清单',
        headers: const ['代码', '名称', '动作', '数量', '参考价', '预计金额', '当前持仓', '可用金额', '备注', '价格口径'],
        rows: [
          for (final a in s.actions)
            [
              a.code, a.name, a.kind.label, a.qty, a.refPrice, a.amount,
              a.holdingQty, a.availableFunds, a.note, a.priceNote,
            ],
        ],
      );
      final res = await widget.controller.exporter
          .export(format: ExportFormat.xlsx, baseName: '盘后简报_${s.date}', meta: meta, table: table);
      await ExportService.revealInExplorer(res.path);
      if (mounted) {
        showTopToast(context, '已导出 ${res.rows} 行：${res.path}');
      }
    } catch (e) {
      if (mounted) {
        showTopToast(context, '导出失败：${fmtError(e)}', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        if (!widget.embedded)
          PortfolioSnapshotBar(
            controller: widget.controller,
            onOpenPortfolio:
                widget.onOpenPage == null ? null : () => widget.onOpenPage!(NavPage.portfolio),
          ),
        Expanded(
          child: FutureBuilder<_BriefPageData>(
              future: _future,
              builder: (context, snap) {
          if (snap.hasError) {
            return CenteredErrorPanel(error: snap.error, retry: _reload);
          }
          if (!snap.hasData) return const TrackLoading();
          final d = snap.data!;
          final s = d.summary;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (d.health != null && d.health!.issues.isNotEmpty) _healthBanner(context, d.health!),
                _header(context, d),
                const SizedBox(height: 12),
                if (s.date == null || (!s.hasRealActions && !_showAll))
                  _empty(context, s)
                else ...[
                  _conclusion(context, s),
                  const SizedBox(height: 10),
                  _stats(context, s),
                  if (s.fundGap > 0) ...[
                    const SizedBox(height: 10),
                    _gapBanner(context, s),
                  ],
                  const SizedBox(height: 16),
                  _actionTable(context, s),
                  const SizedBox(height: 10),
                  _footer(context, s),
                ],
              ],
            ),
          );
              },
            ),
        ),
      ],
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(
        title: const Text('盘后简报'),
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        actions: [
          IconButton(tooltip: '刷新', onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: content,
    );
  }

  Widget _healthBanner(BuildContext context, HealthReport r) {
    final cs = Theme.of(context).colorScheme;
    final sc = context.statusColors;
    final err = r.hasError;
    final bg = err ? cs.errorContainer : sc.watchBg;
    final fg = err ? cs.onErrorContainer : sc.watchFg;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: widget.onOpenPage == null ? null : () => widget.onOpenPage!(NavPage.data),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(err ? Icons.error_outline : Icons.warning_amber_rounded, size: 18, color: fg),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '数据体检：${r.issues.map((i) => i.title).join('、')} 有问题，简报可能不完整',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg),
                  ),
                ),
                if (widget.onOpenPage != null)
                  Text('去数据管理查看 ›', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, _BriefPageData d) {
    final tt = Theme.of(context).textTheme;
    final s = d.summary;
    final coverage = s.date == null ? '—' : '决策覆盖 ${s.coveredDecisions}/${s.totalTracked}';
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 260,
          child: d.dates.isEmpty
              ? Text('决策日：—', style: tt.titleSmall)
              : DropdownButtonFormField<String>(
                  key: ValueKey('brief-date-${s.date}'),
                  initialValue: s.date,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '决策日（盘后决策）', isDense: true, border: OutlineInputBorder()),
                  items: [
                    for (final x in d.dates) DropdownMenuItem(value: x, child: Text(x)),
                  ],
                  onChanged: (v) {
                    setState(() => _date = v);
                    _reload();
                  },
                ),
        ),
        Text('$coverage · 追踪 ${s.totalTracked} 只', style: tt.bodySmall),
        Text(
          '数据日期 ${s.date ?? '—'} · 生成于 ${_fmtTime(d.loadedAt)}',
          style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        FilterChip(
          label: const Text('显示全部（含无需动作）'),
          selected: _showAll,
          onSelected: (v) {
            setState(() => _showAll = v);
            _reload();
          },
        ),
        if (s.date != null && s.coveredDecisions < s.totalTracked)
          Text(
            '⚠ 部分标的当日无决策，清单可能不全',
            style: tt.bodySmall?.copyWith(color: context.statusColors.watchFg),
          ),
        Tooltip(
          message: '导出当前简报的动作清单（与界面一致）',
          child: TextButton.icon(
            onPressed: widget.controller.busy || !s.hasRealActions ? null : () => _export(s),
            icon: const Icon(Icons.file_download_outlined, size: 18),
            label: const Text('导出'),
          ),
        ),
      ],
    );
  }

  static String _fmtTime(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')} '
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// 一句结论：明日几只可动、合计需多少、钱够不够（与下方清单同一份数据）。
  Widget _conclusion(BuildContext context, BriefSummary s) {
    final tt = Theme.of(context).textTheme;
    final enough = s.fundGap <= 0;
    final left = s.remainingAfterOrders;
    final text = '数据日 ${s.date}：${s.actionCount} 只可动（${s.buyCount} 买 ${s.sellCount} 卖 ${s.buildCount} 建底仓），'
        '合计需 ${fmtMoney(s.orderTotal)}，'
        '${enough ? '可用资金充足${left == null ? '' : '（剩余 ${fmtMoney(left)}）'}' : '缺资金 ${fmtMoney(s.fundGap)}'}。';
    return Text(text, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600));
  }

  Widget _gapBanner(BuildContext context, BriefSummary s) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.errorContainer,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.account_balance_wallet_outlined, size: 18, color: cs.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '按参考价计缺口 ${fmtMoney(s.fundGap)}'
                '${s.coverFirstN > 0 ? '；若只执行金额倒序前 ${s.coverFirstN} 只可覆盖' : '；当前可用金额连第一只都覆盖不了'}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stats(BuildContext context, BriefSummary s) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _StatCard(
          title: '动作清单',
          value: '${s.actionCount} 条',
          sub: '买入 ${s.buyCount} · 卖出 ${s.sellCount} · 建底仓 ${s.buildCount}',
        ),
        _StatCard(
          title: '可用投资金额',
          value: fmtMoney(s.availableFunds),
          sub: 'Σ 决策行可用金额（追踪 ${s.totalTracked} 只）',
        ),
        _StatCard(
          title: '合计买入金额',
          value: fmtMoney(s.buyAmountTotal),
          sub: '建底仓另计 ${fmtMoney(s.buildAmountTotal)}（卖出不占资金）',
        ),
        _StatCard(
          title: s.fundGap > 0 ? '资金缺口' : '资金状态',
          value: s.fundGap > 0 ? fmtMoney(s.fundGap) : '资金充足',
          sub: s.fundGap > 0 ? '金额倒序可覆盖前 ${s.coverFirstN} 只' : '可用金额可覆盖全部买入/建底仓',
        ),
      ],
    );
  }

  Widget _actionTable(BuildContext context, BriefSummary s) {
    final tt = Theme.of(context).textTheme;
    return Card(
      child: SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowHeight: 40,
            dataRowMinHeight: 38,
            dataRowMaxHeight: 44,
            columnSpacing: 18,
            columns: const [
              DataColumn(label: Text('代码')),
              DataColumn(label: Text('名称')),
              DataColumn(label: Text('动作')),
              DataColumn(label: Text('委托数量'), numeric: true),
              DataColumn(label: Text('参考委托价'), numeric: true),
              DataColumn(label: Text('委托金额'), numeric: true),
              DataColumn(label: Text('当前持仓'), numeric: true),
              DataColumn(label: Text('可用资金'), numeric: true),
              DataColumn(label: Text('备注 / 价格口径')),
            ],
            rows: [
              for (final a in s.actions)
                DataRow(cells: [
                  DataCell(Text(a.code)),
                  DataCell(Text(a.name)),
                  DataCell(_kindChip(context, a.kind)),
                  DataCell(Text(fmtQty(a.qty))),
                  DataCell(Text(fmtPrice(a.refPrice))),
                  DataCell(Text(fmtMoney(a.amount))),
                  DataCell(Text(fmtQty(a.holdingQty))),
                  DataCell(Text(fmtMoney(a.availableFunds))),
                  DataCell(ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: Text(
                      [if (a.note != null) a.note!, a.priceNote].join(' · '),
                      style: tt.bodySmall?.copyWith(
                        color: a.note == null ? null : Theme.of(context).colorScheme.error,
                      ),
                    ),
                  )),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kindChip(BuildContext context, ActionKind k) {
    // 买卖方向跟随涨跌配色（红涨绿跌时：买 = 红、卖 = 绿）；建底仓 / 无需动作是中性信息色。
    final trade = context.trade;
    final cs = Theme.of(context).colorScheme;
    final (Color bg, Color fg) = switch (k) {
      ActionKind.buy => (trade.upBg, trade.upOnSoft),
      ActionKind.sell => (trade.downBg, trade.downOnSoft),
      ActionKind.buildBase => (context.statusColors.infoBg, context.statusColors.infoFg),
      ActionKind.none => (cs.surfaceContainerHighest, cs.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(V2Radius.pill)),
      child: Text(k.label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg)),
    );
  }

  Widget _footer(BuildContext context, BriefSummary s) {
    final tt = Theme.of(context).textTheme;
    return Text(
      '参考价口径：卖出 = 收盘价 ×（1+每涨），买入 = 收盘价 ×（1−每跌），建底仓优先用决策基准价；'
      '价格缺失时显示「—」并在备注列说明原因，不做估算。'
      '${s.fundGap > 0 ? '当前资金缺口 ${fmtMoney(s.fundGap)}，建议按金额倒序执行前 ${s.coverFirstN} 只。' : ''}'
      '导出内容与表格一致；隐藏「无需动作」的行不影响数字。'
      '（数据日 ${s.date} · 只读，不会自动下单）',
      style: tt.bodySmall,
    );
  }

  Widget _empty(BuildContext context, BriefSummary s) {
    // 空态：沿用统一 EmptyState 的视觉（icon 32 + titleMedium + bodySmall），
    // 但这里需要两个并列按钮（去同步 / 查看体检、显示全部），所以按钮区在 EmptyState 下方自建。
    Widget? secondary;
    if (s.date == null && widget.onOpenPage != null) {
      secondary = Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: () => widget.onOpenPage!(NavPage.data),
            icon: const Icon(Icons.cloud_download_outlined, size: 18),
            label: const Text('去数据管理（同步并计算）'),
          ),
          OutlinedButton.icon(
            onPressed: () => widget.onOpenPage!(NavPage.data),
            icon: const Icon(Icons.health_and_safety_outlined, size: 18),
            label: const Text('查看数据体检'),
          ),
        ],
      );
    } else if (s.date != null && !s.hasRealActions && !_showAll) {
      secondary = OutlinedButton.icon(
        onPressed: () {
          setState(() => _showAll = true);
          _reload();
        },
        icon: const Icon(Icons.visibility_outlined, size: 18),
        label: const Text('显示全部（含无需动作）'),
      );
    }
    final action = secondary;
    if (action == null) {
      return EmptyState(
        icon: Icons.article_outlined,
        title: s.date == null ? '还没有决策数据，无法生成盘后简报' : '${s.date} 没有需要执行的动作',
        message: s.date == null
            ? '盘后简报依赖已计算好的决策：先到「数据管理」导入交易流水 → 同步行情并计算，再回到这里查看明日动作。'
            : '当日 ${s.totalTracked} 只追踪标的都不需要调整（没有买卖委托量，也没有建底仓）。',
      );
    }
    return EmptyState(
      icon: Icons.article_outlined,
      title: s.date == null ? '还没有决策数据，无法生成盘后简报' : '${s.date} 没有需要执行的动作',
      message: s.date == null
          ? '盘后简报依赖已计算好的决策：先到「数据管理」导入交易流水 → 同步行情并计算，再回到这里查看明日动作。'
          : '当日 ${s.totalTracked} 只追踪标的都不需要调整（没有买卖委托量，也没有建底仓）。',
      action: action,
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.title, required this.value, required this.sub});
  final String title;
  final String value;
  final String sub;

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
              Text(title, style: tt.bodySmall),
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
