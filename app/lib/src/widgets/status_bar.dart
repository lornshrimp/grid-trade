// 底部状态条（v1.0 需求 2.2–2.3）：执行中显示分段进度 / 段内进度 / 约剩 N 秒 / 取消；
// 结束后显示结果消息，有收据时可展开看分段耗时。

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../job_receipt.dart';
import '../trade_colors.dart';
/// 底部状态条：执行中显示「分段进度 + 段内进度 + 约剩 N 秒 + 取消」（v1.0 需求 2.2），
/// 结束后显示结果消息；有收据时可展开看分段耗时（需求 2.3）。
class AppStatusBar extends StatefulWidget {
  const AppStatusBar({super.key, required this.controller});
  final AppController controller;

  @override
  State<AppStatusBar> createState() => _AppStatusBarState();
}

class _AppStatusBarState extends State<AppStatusBar> {
  bool _expanded = false;
  String? _messageShown;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.busy && controller.message == null) return const SizedBox.shrink();
        if (controller.busy) return _busyView(context, cs, tt, controller);
        // 消息变了就收起收据明细
        if (_messageShown != controller.message) {
          _messageShown = controller.message;
          _expanded = false;
        }
        final err = controller.messageIsError;
        final bg = err ? cs.errorContainer : cs.secondaryContainer;
        final fg = err ? cs.onErrorContainer : cs.onSecondaryContainer;
        final receipt = controller.lastReceipt;
        return Material(
          color: bg,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12, right: 4),
                child: Row(
                  children: [
                    Icon(err ? Icons.error_outline : Icons.check_circle_outline, size: 18, color: fg),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: SelectableText(controller.message ?? '', style: tt.bodySmall?.copyWith(color: fg)),
                      ),
                    ),
                    if (receipt != null)
                      IconButton(
                        key: const Key('receipt-toggle'),
                        tooltip: _expanded ? '收起收据' : '查看收据（分段耗时）',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _expanded = !_expanded),
                        icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more, size: 18, color: fg),
                      ),
                    IconButton(
                      tooltip: '关闭',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.clearMessage,
                      icon: Icon(Icons.close, size: 18, color: fg),
                    ),
                  ],
                ),
              ),
              if (_expanded && receipt != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(38, 0, 12, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _receiptText(receipt),
                      key: const Key('receipt-detail'),
                      style: tt.bodySmall?.copyWith(color: fg),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _receiptText(JobReceipt r) {
    final stages = r.stages.where((s) => s.ms > 0).map((s) => '${s.name} ${(s.ms / 1000).toStringAsFixed(s.ms < 10000 ? 1 : 0)} 秒').join(' · ');
    return [
      '${r.label}：${r.summary}',
      if (stages.isNotEmpty) '分段：$stages',
    ].join('\n');
  }

  Widget _busyView(BuildContext context, ColorScheme cs, TextTheme tt, AppController c) {
    final stages = c.busyStages;
    final eta = c.busyEtaSeconds;
    return Material(
      color: cs.surfaceContainerHighest,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 有进度（0..1）时显示确定进度条；未知阶段（null）保持滚动动画。
          LinearProgressIndicator(minHeight: 3, value: c.busyProgress?.clamp(0.0, 1.0)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
                Expanded(child: Text(c.busyLabel ?? '', style: tt.bodySmall, overflow: TextOverflow.ellipsis)),
                if (eta != null && eta > 0) ...[
                  const SizedBox(width: 8),
                  Text(
                    '约剩 $eta 秒',
                    key: const Key('busy-eta'),
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
                if (c.busyCancelable) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    key: const Key('busy-cancel'),
                    onPressed: c.cancelBusy,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('取消'),
                  ),
                ] else
                  const SizedBox(width: 8),
              ],
            ),
          ),
          if (stages.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  for (var i = 0; i < stages.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Icon(Icons.chevron_right, size: 14, color: cs.outline),
                      ),
                    Flexible(child: _stageChip(cs, tt, c, stages[i], i)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _stageChip(ColorScheme cs, TextTheme tt, AppController c, JobStage s, int i) {
    final cur = c.busyStageIndex == i;
    final done = i < c.busyStageIndex;
    String text;
    Color color;
    if (done) {
      text = '✓ ${s.name}';
      color = StatusColors.goodFg;
    } else if (cur) {
      final frac = c.busyStageTotal > 0 ? ' ${c.busyStageDone}/${c.busyStageTotal}' : '';
      text = '${s.name}$frac';
      color = cs.primary;
    } else {
      text = s.name;
      color = cs.onSurfaceVariant;
    }
    return Text(
      text,
      key: Key('busy-stage-${s.id}'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: tt.bodySmall?.copyWith(
        color: color,
        fontWeight: cur ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }
}
