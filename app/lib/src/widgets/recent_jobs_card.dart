// 最近动作（v1.0 需求 2.3）：数据管理页读 `ops.recent`（最近 10 条任务收据）列出时间 / 动作 / 结果 / 耗时 / 新增笔数。

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../job_receipt.dart';
import '../trade_colors.dart';

class RecentJobsCard extends StatelessWidget {
  const RecentJobsCard({super.key, required this.controller});
  final AppController controller;

  static String _fmtTime(String iso) {
    final t = DateTime.tryParse(iso)?.toLocal();
    if (t == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final list = controller.recentJobs;
        return Card(
          key: const Key('recent-jobs-card'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history, size: 18),
                    const SizedBox(width: 6),
                    Text('最近动作', style: tt.titleSmall),
                    const SizedBox(width: 8),
                    // 窄窗（<520）下这行说明会顶出右边，交给 Expanded 折行。
                    Expanded(
                      child: Text(
                        '最近 10 次同步 / 计算（点底部状态条可展开收据）',
                        style: tt.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (list.isEmpty)
                  Text('还没有运行记录。点上方「同步」跑一次后，这里会列出每次动作的结果与耗时。', style: tt.bodySmall)
                else
                  Column(
                    children: [
                      for (var i = 0; i < list.length; i++) _row(context, tt, list[i], i),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, TextTheme tt, JobReceipt r, int i) {
    final cs = Theme.of(context).colorScheme;
    final ok = r.ok && !r.cancelled;
    final icon = r.cancelled
        ? Icons.cancel_outlined
        : (ok ? Icons.check_circle_outline : Icons.error_outline);
    final color = r.cancelled
        ? cs.outline
        : (ok ? context.statusColors.goodFg : context.statusColors.warnFg);
    final added = r.tradesInserted > 0 ? ' · 新增流水 ${r.tradesInserted} 笔' : '';
    final status = r.cancelled ? '已取消' : (ok ? '成功' : '失败');
    // 窄窗（<520）一行放不下五个定宽格子：拆成两行 —— 时间 / 动作 / 结果，再用一行放耗时与摘要。
    final narrow = MediaQuery.sizeOf(context).width < 520;
    if (narrow) {
      return Padding(
        key: Key('recent-job-$i'),
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_fmtTime(r.finishedAt)} · ${r.label} · $status · 用时 ${r.durationText}',
                    style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${r.summary}$added',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      key: Key('recent-job-$i'),
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          SizedBox(width: 92, child: Text(_fmtTime(r.finishedAt), style: tt.bodySmall)),
          SizedBox(
            width: 116,
            child: Text(r.label, style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
          ),
          SizedBox(
            width: 76,
            child: Text(
              status,
              style: tt.bodySmall?.copyWith(color: color),
            ),
          ),
          SizedBox(width: 64, child: Text('用时 ${r.durationText}', style: tt.bodySmall)),
          Expanded(
            child: Text(
              '${r.summary}$added',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
