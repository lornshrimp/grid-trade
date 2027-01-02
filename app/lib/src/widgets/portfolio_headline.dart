// 组合页首屏（v1.0 任务 3.2 / 3.3）：一句结论 + 4 个主数字 + 下一步。
//
// - [portfolioHeadlineText]：四种句式（正常 / 无持仓 / 计算中 / 行情未同步）由同一函数给出，不猜缺失数据。
// - [PortfolioHeadline]：结论句 + 数据口径行 + 4 张主数字卡（各带较上一交易日比较，缺失时省略）。
// - [NextActionTile]：下一步——有需处理项先去处理，否则引导看体检 / 看分布。
//
// 颜色只从主题与 [StatusColors] / context.trade 取，不写色值字面量。

import 'dart:ui' as ui;

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../ui_settings.dart';

/// 首屏结论句（一句话）。
String portfolioHeadlineText({
  required PortfolioSnapshot s,
  required PortfolioHealth h,
  required bool busy,
}) {
  if (s.isEmpty) return '还没有持仓数据：导入交易流水并同步行情后，这里会给出结论。';
  if (busy) return '正在同步行情并计算…下面先显示上一次的结果。';
  if (s.unpricedCount > 0 && s.unpricedCount >= s.holdingsCount) {
    return '${s.holdingsCount} 只持仓都还没有行情：点右上角「同步行情并计算」后才有总市值与盈亏。';
  }
  final health = _healthPhrase(h);
  return [
    '浮动盈亏 ${fmtMoneySigned(s.pnl)}（${fmtPct(s.pnlRate, signed: true)}）',
    if (s.todayPnl != null) '今日 ${fmtMoneySigned(s.todayPnl)}',
    health,
  ].join(' · ');
}

String _healthPhrase(PortfolioHealth h) {
  final parts = <String>[
    '${h.goodCount} 良好',
    '${h.watchCount} 留意',
    '${h.alertCount} 预警',
    if (h.missingCount > 0) '${h.missingCount} 待补数据',
  ];
  return '体检 ${parts.join(' / ')}';
}

/// 组合页口径声明（v0.10 需求 2.3）：未配置现金沿用原文；配置现金后说明现金是手工快照、
/// 只用于仓位比例，不参与收益与决策。绝不把含现金总资产称为「家庭总资产」。
String portfolioCaliberSuffix(PortfolioSnapshot s) {
  if (!s.hasCash) return '未纳入现金与场外资产';
  final head = '场内持仓 + 手工录入现金（截至 ${fmtDate(s.cashAsOf)}，合计 ${fmtMoney(s.cashBalance)}）';
  // 过期的现金快照在口径行也给出提示（AC 3.3：只提示不阻断，仍按当前快照计算）。
  final stale = s.cashAsOf != null && s.asOf != null && s.asOf!.isNotEmpty && s.cashAsOf!.compareTo(s.asOf!) < 0
      ? '；现金数据截至 ${fmtDate(s.cashAsOf)}，早于持仓日 ${fmtDate(s.asOf)}（仅提示，仍按当前快照计算）'
      : '';
  return '$head$stale；未含其他场外资产；现金只用于计算仓位比例，不参与收益与决策';
}

/// 首屏：结论句 + 口径行 + 4 个主数字（总市值 / 今日盈亏 / 浮动盈亏 / 累计总收益）。
class PortfolioHeadline extends StatelessWidget {
  const PortfolioHeadline({
    super.key,
    required this.snapshot,
    required this.health,
    required this.changes,
    required this.busy,
    this.trailing,
  });

  final PortfolioSnapshot snapshot;
  final PortfolioHealth health;
  final PortfolioChanges changes;
  final bool busy;

  /// 口径条右侧的可选小入口（如组合页的「录入现金与仓位」）；为空时布局与既有版本一致。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final trade = context.trade;
    final s = snapshot;
    final ch = changes;

    final todayCompare = ch.todayPnl == null
        ? null
        : '较上一交易日 ${fmtMoneySigned(ch.todayPnl)}（${fmtPct(ch.todayPct, signed: true)}）';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('portfolio-headline'),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.insights_outlined, size: 18, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      portfolioHeadlineText(s: s, h: health, busy: busy),
                      style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '数据到 ${fmtDate(s.asOf)}（上一持仓日 ${fmtDate(s.prevDate)}）'
                      '${s.staleTradingDays > 0 ? ' · 落后 ${s.staleTradingDays} 个交易日' : ''}'
                      ' · ${portfolioCaliberSuffix(s)}',
                      style: tt.bodySmall,
                      maxLines: s.hasCash ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 4), trailing!],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _MainKpi(
              key: const Key('headline-kpi-marketValue'),
              title: '持仓总市值（场内）',
              value: fmtMoney(s.marketValue),
              sub: todayCompare ?? '${s.holdingsCount} 只 · 股票 ${s.stockCount} · 基金 ${s.fundCount}',
              tooltip: '最新持仓日各代码市值（账户层 balance 跨账户求和），不含现金与场外资产。',
            ),
            _MainKpi(
              key: const Key('headline-kpi-todayPnl'),
              title: '今日盈亏',
              value: fmtMoney(s.todayPnl),
              sub: fmtPct(s.todayPct, signed: true),
              valueColor: trade.forValue(s.todayPnl),
              tooltip: '今日盈亏 = 今日市值 − 上一持仓日市值 + 今日资金流；当日无成交时即纯价格波动。',
            ),
            _MainKpi(
              key: const Key('headline-kpi-pnl'),
              title: '浮动盈亏',
              value: fmtMoney(s.pnl),
              sub: '收益率 ${fmtPct(s.pnlRate, signed: true)}',
              valueColor: trade.forValue(s.pnl),
              tooltip: '浮动盈亏 = 市值 − 投入成本；收益率 = 浮动盈亏 ÷ 投入成本。',
            ),
            _MainKpi(
              key: const Key('headline-kpi-cumulative'),
              title: '累计总收益',
              value: fmtMoney(s.cumulativeTotalPnl),
              sub: '自 ${fmtDate(s.firstTradeDate)}',
              valueColor: trade.forValue(s.cumulativeTotalPnl),
              tooltip: '累计总收益 = 持仓总市值 + Σ发生金额（会计恒等式，含已实现、分红与费用）。',
            ),
          ],
        ),
      ],
    );
  }
}

class _MainKpi extends StatelessWidget {
  const _MainKpi({
    super.key,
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
      width: 214,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(8),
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
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.displayLarge?.copyWith(
              color: valueColor ?? cs.onSurface,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          if (sub != null)
            Text(sub!, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
    // v1.0 Wave 5（需求 9.3）：主数字卡给读屏一句话 —— 「标题 值 副标题」，
    // 否则读屏只会把三行文字拆成三段读，听不出哪个数配哪个标签。
    final semantic = [title, value, ?sub].join('，');
    final labelled = Semantics(
      container: true,
      label: semantic,
      child: tooltip == null ? card : Tooltip(message: tooltip!, child: card),
    );
    return labelled;
  }
}

/// 下一步：有需处理项 → 直达处理（优先决策清单）；否则引导看体检 / 看分布。
class NextActionTile extends StatelessWidget {
  const NextActionTile({
    super.key,
    required this.health,
    required this.onTarget,
    required this.onJump,
  });

  final PortfolioHealth health;

  /// 处理动作（跳页 / 打开弹窗 / 应用筛选）。
  final ValueChanged<PortfolioTarget> onTarget;

  /// 页内滚动（'health' / 'allocation'）。
  final ValueChanged<String> onJump;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    PortfolioSuggestion? primary;
    for (final s in health.suggestions) {
      if (s.target == PortfolioTarget.decisionPage) {
        primary = s;
        break;
      }
    }
    primary ??= health.suggestions.isEmpty ? null : health.suggestions.first;

    final actionCheck = health.checks.where((c) => c.key == 'actionSignal').toList();
    final signalText = actionCheck.isEmpty ? null : actionCheck.first.valueText;

    Widget body;
    if (primary != null) {
      final isDecision = primary.target == PortfolioTarget.decisionPage;
      body = Row(
        children: [
          Expanded(
            child: Text(
              '先看这一项：${primary.text}',
              style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: const Key('next-action-primary'),
            onPressed: () => onTarget(primary!.target),
            child: Text(isDecision ? '去决策清单' : '去处理'),
          ),
        ],
      );
    } else {
      body = Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('体检没有需要处理的项，可以先看看细节：', style: tt.bodySmall?.copyWith(color: cs.onSurface)),
          OutlinedButton(
            key: const Key('next-action-health'),
            onPressed: () => onJump('health'),
            child: const Text('看体检'),
          ),
          OutlinedButton(
            key: const Key('next-action-allocation'),
            onPressed: () => onJump('allocation'),
            child: const Text('看分布'),
          ),
        ],
      );
    }

    return Container(
      key: const Key('next-action-tile'),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.flag_outlined, size: 16, color: cs.primary),
          const SizedBox(width: 6),
          Text('下一步', style: tt.labelSmall?.copyWith(color: cs.primary, fontWeight: FontWeight.w600)),
          if (signalText != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: Text(signalText, style: tt.bodySmall, overflow: TextOverflow.ellipsis),
            ),
          ],
          const SizedBox(width: 8),
          Flexible(child: body),
        ],
      ),
    );
  }
}

/// 供测试与调用方复用的状态短语（避免拼错文案）。
const String kHeadlineBusyText = '正在同步行情并计算…下面先显示上一次的结果。';
