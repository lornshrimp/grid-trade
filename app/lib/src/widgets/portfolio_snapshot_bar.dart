// 组合快照条（v0.9）：决策台 / 盘后简报顶部的一行「我现在有多少」。
//
// 只查总览（不拉明细），随 controller.revision 自动刷新；点「看组合」跳到投资组合页。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../ui_settings.dart';

class PortfolioSnapshotBar extends StatefulWidget {
  const PortfolioSnapshotBar({super.key, required this.controller, this.onOpenPortfolio});

  final AppController controller;
  final VoidCallback? onOpenPortfolio;

  @override
  State<PortfolioSnapshotBar> createState() => _PortfolioSnapshotBarState();
}

class _PortfolioSnapshotBarState extends State<PortfolioSnapshotBar> {
  PortfolioSnapshot? _snapshot;
  String? _error;
  int _lastRevision = -1;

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
      final s = await c.portfolio.snapshot();
      if (!mounted) return;
      setState(() {
        _snapshot = s;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = fmtError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final s = _snapshot;
    if (_error != null) {
      return Container(
        width: double.infinity,
        color: cs.surfaceContainerHighest,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text('组合快照读取失败：$_error', style: tt.bodySmall),
      );
    }
    if (s == null) {
      return Container(
        width: double.infinity,
        color: cs.surfaceContainerHighest,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text('组合快照加载中…', style: tt.bodySmall),
      );
    }
    if (s.isEmpty) {
      return Container(
        width: double.infinity,
        color: cs.surfaceContainerHighest,
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Icon(Icons.pie_chart_outline, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text('还没有持仓数据：导入交易流水并同步行情后，这里会显示组合总览',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ),
            if (widget.onOpenPortfolio != null)
              TextButton(onPressed: widget.onOpenPortfolio, child: const Text('看组合')),
          ],
        ),
      );
    }

    final pnl = s.pnl;
    final trade = context.trade;
    final pnlColor = trade.forValue(pnl);
    final today = s.todayPnl;
    final todayColor = trade.forValue(today);

    Widget item(String label, String value, {Color? color, String? note}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              Text(value, style: tt.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
              if (note != null) Text(note, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        );

    return Material(
      color: cs.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 4, 2),
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    item('持仓总市值（场内）', fmtMoney(s.marketValue),
                        note: s.stale ? '数据 ${fmtDate(s.asOf)} · 落后 ${s.staleTradingDays} 个交易日' : '数据 ${fmtDate(s.asOf)}'),
                    item('浮动盈亏', fmtMoney(pnl), color: pnlColor, note: fmtPct(s.pnlRate, signed: true)),
                    item('今日盈亏', fmtMoney(today), color: todayColor, note: fmtPct(s.todayPct, signed: true)),
                    item('持仓只数', '${s.holdingsCount}', note: '等效等权 ${s.effectiveHoldings} 只'),
                  ],
                ),
              ),
            ),
            if (widget.onOpenPortfolio != null)
              TextButton(onPressed: widget.onOpenPortfolio, child: const Text('看组合')),
          ],
        ),
      ),
    );
  }
}
