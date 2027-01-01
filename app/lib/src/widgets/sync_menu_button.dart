// v1.0 需求 2.1：单一同步入口 SyncMenuButton。
//
// [ 同步行情并计算 ](FilledButton → syncAndCalc)  [▾] 四档菜单：
//   ① 只刷新本页（onRefreshPage，不重算）
//   ② 只检查交易流水（syncTradesOnly，有新流水才增量重算）
//   ③ 同步行情并计算（syncAndCalc）
//   ④ 全量重算（syncAndCalc(full: true)，清 L2/L3 重建，二次确认）
//
// 每档菜单都标「影响 + 耗时档位」：耗时取 `app_meta['ops.timing']` 的实测总秒数，没有历史时给固定档位文案。

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';

class SyncMenuButton extends StatelessWidget {
  const SyncMenuButton({
    super.key,
    required this.controller,
    required this.scope,
    this.onRefreshPage,
    this.compact = false,
  });

  final AppController controller;

  /// 当前页面名（「投资组合」「决策台」「数据管理」），用于「只刷新本页」的提示。
  final String scope;

  /// 「只刷新本页」要做的事（通常是重新加载页面数据）；为 null 时菜单不出现该项。
  final VoidCallback? onRefreshPage;

  /// 小号形态（FreshnessBar 内使用）：图标按钮 + 菜单箭头，没有文字按钮。
  final bool compact;

  Future<void> _confirmFull(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('全量重算？'),
        content: const Text('会清空并重建账本 / 指标 / 阈值 / 决策（L2–L6），约 1–2 分钟。\n交易流水、行情与参数不受影响。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('开始全量重算')),
        ],
      ),
    );
    if (ok == true) await controller.syncAndCalc(full: true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final busy = controller.busy;
        final trades = controller.timingLabel('tradesOnly', fallback: '数秒');
        final sync = controller.timingLabel('syncAndCalc', fallback: '数十秒');
        final full = controller.timingLabel('full', fallback: '分钟级');

        final menu = PopupMenuButton<String>(
          key: Key('sync-menu-${compact ? 'compact' : 'full'}'),
          tooltip: '更多同步方式',
          enabled: !busy,
          padding: compact ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 4),
          icon: compact ? const Icon(Icons.arrow_drop_down, size: 22) : null,
          onSelected: (v) async {
            switch (v) {
              case 'page':
                onRefreshPage?.call();
              case 'trades':
                await controller.syncTradesOnly();
              case 'sync':
                await controller.syncAndCalc();
              case 'full':
                if (context.mounted) await _confirmFull(context);
            }
          },
          itemBuilder: (_) => [
            if (onRefreshPage != null) PopupMenuItem(value: 'page', child: Text('只刷新「$scope」页面（约 1 秒，不重算）')),
            PopupMenuItem(value: 'trades', child: Text('只检查交易流水（不碰行情，$trades）')),
            PopupMenuItem(value: 'sync', child: Text('同步行情并计算（$sync）')),
            PopupMenuItem(value: 'full', child: Text('全量重算（清空账本与决策后重建，$full）')),
          ],
        );

        if (compact) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const Key('sync-main-compact'),
                tooltip: '同步行情并计算（先刷交易流水，再同步行情并重算）',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : () => controller.syncAndCalc(),
                icon: const Icon(Icons.sync, size: 20),
              ),
              menu,
            ],
          );
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.icon(
              key: const Key('sync-main'),
              onPressed: busy ? null : () => controller.syncAndCalc(),
              icon: const Icon(Icons.sync, size: 18),
              label: const Text('同步行情并计算'),
            ),
            menu,
          ],
        );
      },
    );
  }
}
