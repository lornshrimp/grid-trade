// 单只持仓详情抽屉（v1.0 需求 7.1–7.2）。
//
// 宽屏（≥720）：右侧 420 宽抽屉（showGeneralDialog + 右对齐）；窄屏：底部 sheet（88% 高）。
// 五块内容：① 概览 ② 最近 10 笔流水 ③ 现价与成本线迷你图 ④ 今日网格区间 ⑤ 动作；
// Esc 或点遮罩关闭。数据来自 PortfolioQueries.holdingDetail(code) 一次查询。

import 'package:data/data.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../ui_settings.dart';
import 'line_chart.dart';
import 'top_toast.dart';
import 'loading/track_loading.dart';

/// 打开持仓详情抽屉（宽屏右抽屉 / 窄屏 sheet）。
Future<void> showHoldingDetailDrawer(
  BuildContext context, {
  required PortfolioQueries queries,
  required HoldingRow row,
  String? asOf,
  VoidCallback? onOpenData,
  VoidCallback? onOpenDecision,
}) {
  final narrow = MediaQuery.sizeOf(context).width < 720;
  final content = HoldingDetailDrawer(
    queries: queries,
    row: row,
    asOf: asOf,
    narrow: narrow,
    onOpenData: onOpenData,
    onOpenDecision: onOpenDecision,
  );
  if (narrow) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.88,
        child: content,
      ),
    );
  }
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭持仓详情',
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (ctx, _, _) => Align(
      alignment: Alignment.centerRight,
      child: Material(
        key: const Key('holding-drawer'),
        color: Theme.of(ctx).colorScheme.surface,
        child: SizedBox(
          width: 420,
          height: MediaQuery.sizeOf(ctx).height,
          child: content,
        ),
      ),
    ),
    transitionBuilder: (ctx, anim, _, child) => SlideTransition(
      position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
          .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

/// 流水方向的中文名（与数据管理流水表一致）。
String _classLabel(String cls) => switch (cls) {
      'buy' => '买入',
      'sell' => '卖出',
      'cashDividend' => '股息入账',
      'dividendTax' => '红利税',
      'shareBonus' => '送转股',
      'rightsIssue' => '配股',
      'shareConvert' => '折算',
      _ => '其他',
    };

class HoldingDetailDrawer extends StatefulWidget {
  const HoldingDetailDrawer({
    super.key,
    required this.queries,
    required this.row,
    this.asOf,
    this.narrow = false,
    this.onOpenData,
    this.onOpenDecision,
  });

  final PortfolioQueries queries;
  final HoldingRow row;
  final String? asOf;
  final bool narrow;
  final VoidCallback? onOpenData;
  final VoidCallback? onOpenDecision;

  @override
  State<HoldingDetailDrawer> createState() => _HoldingDetailDrawerState();
}

class _HoldingDetailDrawerState extends State<HoldingDetailDrawer> {
  late Future<HoldingDetail?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.queries.holdingDetail(widget.row.code, asOf: widget.asOf);
  }

  void _close() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final h = widget.row;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, e) {
        if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
          _close();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 标题栏
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${h.code} ${h.name}', style: tt.titleMedium, overflow: TextOverflow.ellipsis),
                      Text(
                        '${h.typeLabel}${h.indexName.isEmpty ? '（未绑定指数）' : '（指数 ${h.indexName}）'}',
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('drawer-close'),
                  tooltip: '关闭（Esc）',
                  icon: const Icon(Icons.close),
                  onPressed: _close,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<HoldingDetail?>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(24), child: TrackLoading());
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('加载详情失败：${fmtError(snap.error)}', style: tt.bodySmall?.copyWith(color: cs.error)),
                  );
                }
                final d = snap.data;
                if (d == null) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('${h.code} 当前没有持仓记录（可能已清仓）。', style: tt.bodySmall),
                  );
                }
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _overview(context, d),
                      const SizedBox(height: 16),
                      _trades(context, d),
                      const SizedBox(height: 16),
                      _chart(context, d),
                      const SizedBox(height: 16),
                      _gridRange(context, d),
                      const SizedBox(height: 16),
                      _actions(context, d),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _blockTitle(BuildContext context, String title, {String? trailing}) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(title, style: tt.titleSmall)),
          if (trailing != null) Text(trailing, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v, {Color? valueColor}) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 92, child: Text(k, style: tt.bodySmall)),
          Expanded(
            child: Text(
              v,
              style: tt.bodySmall?.copyWith(color: valueColor, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ① 概览
  Widget _overview(BuildContext context, HoldingDetail d) {
    final h = d.row;
    final trade = context.trade;
    return Column(
      key: const Key('drawer-overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _blockTitle(context, '概览', trailing: '持仓日 ${d.asOf}'),
        _kv(context, '持仓数量', fmtQty(h.qty)),
        _kv(context, '成本价', fmtPrice(h.avgCost)),
        _kv(context, '现价', h.unpriced ? '—（缺行情）' : fmtPrice(h.price)),
        _kv(context, '持仓市值', h.unpriced ? '—（缺行情）' : fmtMoney(h.marketValue)),
        _kv(context, '组合权重', fmtPct(h.weight)),
        _kv(context, '浮动盈亏', '${fmtMoney(h.pnl)}（${fmtPct(h.pnlRate, signed: true)}）', valueColor: trade.forValue(h.pnl)),
        _kv(context, '今日涨跌', fmtPct(h.todayPct, signed: true), valueColor: trade.forValue(h.todayPct)),
        _kv(context, '涉及账户', '${h.accountCount} 个'),
        // v0.9.2 任务 2.4：赛道只读展示（未分类 / 标签名）；不在抽屉内提供编辑入口（归类在「赛道与目标」弹窗）。
        KeyedSubtree(
          key: const Key('drawer-tag'),
          child: _kv(context, '赛道', h.tagId != null ? (h.tagName ?? kUnclassifiedTagName) : kUnclassifiedTagName),
        ),
      ],
    );
  }

  // ② 最近 10 笔流水
  Widget _trades(BuildContext context, HoldingDetail d) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(
      key: const Key('drawer-trades'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _blockTitle(context, '最近 ${d.recentTrades.length} 笔流水', trailing: '最多显示 10 笔'),
        if (d.recentTrades.isEmpty)
          Text('暂无流水记录。', style: tt.bodySmall)
        else
          for (final t in d.recentTrades)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(width: 78, child: Text(t.trade.date, style: tt.bodySmall)),
                  SizedBox(width: 48, child: Text(_classLabel(t.trade.tradeClass), style: tt.bodySmall)),
                  Expanded(
                    child: Text(
                      t.trade.qty == 0 ? '—' : fmtQty(t.trade.qty.abs()),
                      style: tt.bodySmall,
                      textAlign: TextAlign.right,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 84,
                    child: Text(
                      fmtMoneySigned(t.trade.amount),
                      style: tt.bodySmall,
                      textAlign: TextAlign.right,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 56,
                    child: Text(t.sourceLabel, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('drawer-open-data'),
            onPressed: () {
              Navigator.of(context).pop();
              widget.onOpenData?.call();
            },
            icon: const Icon(Icons.table_rows_outlined, size: 16),
            label: const Text('在数据管理查看'),
          ),
        ),
      ],
    );
  }

  // ③ 现价与成本线迷你图
  Widget _chart(BuildContext context, HoldingDetail d) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final pts = d.costLine;
    final hasPrice = pts.any((p) => p.price != null);
    final hasCost = pts.any((p) => p.cost != null);
    return Column(
      key: const Key('drawer-price-chart'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _blockTitle(context, '近 ${pts.length} 个持仓日：现价与成本线', trailing: '原始收盘价 vs 单位成本'),
        if (pts.length < 2 || (!hasPrice && !hasCost))
          Text('持仓日不足 2 天，暂不画图。', style: tt.bodySmall)
        else ...[
          if (!hasPrice) Text('缺行情：只画成本线。', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          LineChart(
            height: 130,
            labels: [for (final p in pts) p.date],
            series: [
              if (hasPrice)
                ChartSeries('现价', [for (final p in pts) p.price], cs.primary),
              if (hasCost)
                ChartSeries('成本价', [for (final p in pts) p.cost], cs.onSurfaceVariant, dashed: true),
            ],
          ),
        ],
      ],
    );
  }

  // ④ 今日网格区间
  Widget _gridRange(BuildContext context, HoldingDetail d) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final g = d.gridRange;
    return Column(
      key: const Key('drawer-grid-range'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _blockTitle(context, '今日网格区间', trailing: g.date == null ? null : '决策日 ${g.date}'),
        if (g.hasData) ...[
          _kv(context, '参考买入价', g.buyPrice == null ? '—' : fmtPrice(g.buyPrice)),
          _kv(context, '参考卖出价', g.sellPrice == null ? '—' : fmtPrice(g.sellPrice)),
          _kv(context, '建底仓基准价', g.buildBasePrice == null ? '—' : fmtPrice(g.buildBasePrice)),
          if (g.close != null || g.downStep != null || g.upStep != null)
            Text(
              '收盘 ${fmtPrice(g.close)} · 每跌 ${fmtPct(g.downStep)} · 每涨 ${fmtPct(g.upStep)}（参考价 = 收盘价 ×（1 ± 每涨/每跌））',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
        ],
        if (g.missingReason != null)
          Padding(
            padding: EdgeInsets.only(top: g.hasData ? 6 : 0),
            child: Text(g.missingReason!, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ),
      ],
    );
  }

  // ⑤ 动作
  Widget _actions(BuildContext context, HoldingDetail d) {
    final h = widget.row;
    return Wrap(
      key: const Key('drawer-actions'),
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          key: const Key('drawer-copy-code'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: h.code));
            showTopToast(context, '已复制代码 ${h.code}');
          },
          icon: const Icon(Icons.copy_outlined, size: 16),
          label: const Text('复制代码'),
        ),
        FilledButton.icon(
          key: const Key('drawer-open-decision'),
          onPressed: () {
            Navigator.of(context).pop();
            widget.onOpenDecision?.call();
          },
          icon: const Icon(Icons.fact_check_outlined, size: 16),
          label: const Text('去决策台看这只'),
        ),
        TextButton(
          key: const Key('drawer-close-bottom'),
          onPressed: _close,
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
