// v1.0 需求 3.2：数据新鲜度条 FreshnessBar（流水 / 行情 / 决策三级 + 紧凑同步入口）。
//
// - 首帧先渲染内存或 `app_meta['ops.freshness_cache']` 的上次结果（不闪空白），随后后台实时校验原地更新；
// - fresh 用良好色、stale 用留意色（标黄并可直接点同步）、missing 用灰色（引导去数据管理）；
// - 颜色用 StatusColors（状态色），不随涨跌配色方案变化；
// - 刷新时机：挂载时一次 + `AppController.revision` 变化（任何导入 / 同步 / 计算完成）+ 右上角手动刷新。
//   不做定时轮询（DEC-007）。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../trade_colors.dart';
import 'sync_menu_button.dart';

class FreshnessBar extends StatefulWidget {
  const FreshnessBar({
    super.key,
    required this.controller,
    required this.scope,
    this.onRefreshPage,
    this.compact = false,
  });

  final AppController controller;

  /// 当前页面名（供 SyncMenuButton 的「只刷新本页」文案）。
  final String scope;

  final VoidCallback? onRefreshPage;

  /// 紧凑形态：不显示同步按钮（外层 AppBar 已有 SyncMenuButton 时用）。
  final bool compact;

  @override
  State<FreshnessBar> createState() => _FreshnessBarState();
}

class _FreshnessBarState extends State<FreshnessBar> {
  int _seenRevision = -1;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _seenRevision = widget.controller.revision;
    widget.controller.addListener(_onController);
    _kick();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    super.dispose();
  }

  void _onController() {
    if (widget.controller.revision != _seenRevision) {
      _seenRevision = widget.controller.revision;
      _kick();
    }
  }

  /// 先用缓存渲染首帧，再实时校验。
  Future<void> _kick() async {
    if (widget.controller.freshness == null) {
      await widget.controller.loadCachedFreshness();
      if (mounted) setState(() {});
    }
    await _check();
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      await widget.controller.refreshFreshness();
    } finally {
      _checking = false;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final f = widget.controller.freshness;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(10),
          ),
          child: f == null
              ? Row(
                  children: [
                    const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 8),
                    Expanded(child: Text('正在读取数据新鲜度…', style: Theme.of(context).textTheme.bodySmall)),
                  ],
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _cell(context, f.trades),
                    _cell(context, f.quotes),
                    _cell(context, f.decisions),
                    if (!widget.compact)
                      SyncMenuButton(
                        controller: widget.controller,
                        scope: widget.scope,
                        onRefreshPage: widget.onRefreshPage,
                        compact: true,
                      ),
                    IconButton(
                      key: const Key('freshness-recheck'),
                      tooltip: '重新检查数据新鲜度',
                      visualDensity: VisualDensity.compact,
                      onPressed: _checking ? null : _check,
                      icon: _checking
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.refresh, size: 16),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _cell(BuildContext context, FreshnessItem item) {
    final tt = Theme.of(context).textTheme;
    final (Color bg, Color fg, IconData icon) = switch (item.status) {
      FreshnessStatus.fresh => (StatusColors.goodBg, StatusColors.goodFg, Icons.check_circle_outline),
      FreshnessStatus.stale => (StatusColors.watchBg, StatusColors.watchFg, Icons.warning_amber_rounded),
      FreshnessStatus.missing => (
          Theme.of(context).colorScheme.surfaceContainerHigh,
          Theme.of(context).colorScheme.onSurfaceVariant,
          Icons.help_outline,
        ),
    };
    final tip = switch (item.status) {
      FreshnessStatus.fresh => '${item.label}已是最新',
      FreshnessStatus.stale => '${item.label}落后 ${item.staleTradingDays} 个交易日，可点右侧同步',
      FreshnessStatus.missing => '尚无${item.label}数据，去「数据管理」导入或同步',
    };
    return Tooltip(
      message: tip,
      child: Container(
        key: Key('freshness-${item.key}'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                item.summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.bodySmall?.copyWith(color: fg, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
