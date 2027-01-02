// 数据体检卡：六项只读判定 + 一键修复入口。
//
// 用法：挂在「数据管理」页顶部（折叠卡）与「盘后简报」页（黄条引用结论）。
// 自身负责取数与刷新；[busy] 由父级传入，同步/重算结束后自动复检。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../trade_colors.dart';
import 'stat_pill.dart';
import 'top_toast.dart';
import 'loading/track_loading.dart';

class HealthCard extends StatefulWidget {
  const HealthCard({
    super.key,
    required this.queries,
    this.busy = false,
    this.revision = 0,
    this.onFix,
    this.onFixAsync,
    this.initiallyExpanded = false,
    this.title = '数据体检',
  });

  final HealthQueries queries;
  final bool busy;

  /// `AppController.revision`：修复动作（同步/重算/导入）完成后自动复检，不需要手动刷新。
  final int revision;

  /// 修复入口：父级把对应的同步/重算/补日历动作接上；为 null 时只显示按钮文案提示。
  final ValueChanged<HealthFix>? onFix;

  /// 可 await 的修复入口：供「一键修复」按顺序执行并在每步后复检。
  final Future<void> Function(HealthFix fix)? onFixAsync;
  final bool initiallyExpanded;
  final String title;

  @override
  State<HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends State<HealthCard> {
  HealthReport? _report;
  List<({String kind, String? target, String startedAt, bool ok, String? message})> _logs = const [];
  String? _error;
  bool _loading = false;

  /// 「一键修复」执行中：禁用按钮，避免重复触发。
  bool _fixingAll = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant HealthCard old) {
    super.didUpdateWidget(old);
    // 同步/重算结束（busy true → false）或 revision 变化后自动复检，避免看到过期结论。
    if ((old.busy && !widget.busy) || old.revision != widget.revision) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.queries.check();
      final logs = await widget.queries.recentSyncLogs();
      if (mounted) {
        setState(() {
          _report = r;
          _logs = logs;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = fmtError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fix(HealthFix fix) async {
    final cb = widget.onFix;
    if (cb == null) {
      showTopToast(context, '请在「数据管理」页操作：${fix.label}');
      return;
    }
    cb(fix);
  }

  /// 一键修复：补日历 → 同步并计算 → 重新计算；每步前重检，只做需要的步骤，出错即停。
  Future<void> _fixAll(HealthReport r) async {
    final run = widget.onFixAsync;
    if (run == null) {
      showTopToast(context, '请在「数据管理」页操作修复');
      return;
    }
    final steps = r.repairSteps;
    if (steps.isEmpty) {
      showTopToast(context, '当前没有可自动修复的问题');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('一键修复'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('将按顺序执行：${steps.map((s) => s.label).join(' → ')}。', style: Theme.of(ctx).textTheme.bodyMedium),
            const SizedBox(height: 8),
            Text('影响面（只补充/重算本地数据，不改参数、不改已采纳的历史网格）：', style: Theme.of(ctx).textTheme.bodySmall),
            for (final i in r.issues)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('· ${i.title}：${i.message}', style: Theme.of(ctx).textTheme.bodySmall),
              ),
            const SizedBox(height: 8),
            Text('每步完成后会自动复检；一旦出现「需处理」级别的错误就停下，不会继续往下跑。', style: Theme.of(ctx).textTheme.bodySmall),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('开始修复')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _fixingAll = true);
    try {
      for (final step in steps) {
        final now = await widget.queries.check();
        final needs = now.issues.any((i) => i.fix == step);
        if (!needs) continue;
        await run(step);
        final after = await widget.queries.check();
        if (mounted) setState(() => _report = after);
        if (after.hasError) {
          if (mounted) showTopToast(context, '「${step.label}」后仍有需处理项，已停止后续步骤', isError: true);
          return;
        }
      }
      await _load();
      if (mounted) showTopToast(context, '修复完成，已重新体检');
    } catch (e) {
      if (mounted) showTopToast(context, '修复失败：${fmtError(e)}', isError: true);
    } finally {
      if (mounted) setState(() => _fixingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sc = context.statusColors;
    final r = _report;
    final level = r?.worst ?? HealthLevel.ok;
    final (Color bg, Color fg, IconData icon) = switch (level) {
      HealthLevel.ok => (cs.secondaryContainer, cs.onSecondaryContainer, Icons.verified_outlined),
      HealthLevel.warn => (sc.watchBg, sc.watchFg, Icons.warning_amber_rounded),
      HealthLevel.error => (cs.errorContainer, cs.onErrorContainer, Icons.error_outline),
    };
    final summary = _error != null
        ? '体检失败：$_error'
        : r == null
            ? '正在体检…'
            : r.issues.isEmpty
                ? '${r.conclusion}（${_time(r.checkedAt)} 检查）'
                : '${r.conclusion}：${r.issues.map((i) => i.title).join('、')}';

    return Card(
      child: ExpansionTile(
        initiallyExpanded: widget.initiallyExpanded,
        leading: Icon(icon, color: fg),
        title: Row(
          children: [
            Flexible(child: Text(widget.title, style: tt.titleSmall, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            StatPill(
              label: _error != null ? '失败' : (r == null ? '检查中' : level.label),
              tone: _error != null
                  ? StatTone.warn
                  : r == null
                      ? StatTone.neutral
                      : switch (level) {
                          HealthLevel.ok => StatTone.good,
                          HealthLevel.warn => StatTone.watch,
                          HealthLevel.error => StatTone.warn,
                        },
            ),
          ],
        ),
        subtitle: Text(summary, style: tt.bodySmall),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '重新体检',
              visualDensity: VisualDensity.compact,
              onPressed: widget.busy || _loading ? null : _load,
              icon: _loading
                  ? const TrackSpinner(size: TrackSpinnerSize.inline)
                  : const Icon(Icons.refresh, size: 18),
            ),
            const Icon(Icons.expand_more),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (_error != null)
            Text('点右上角刷新重试；若持续失败请到「参数/关于」查看日志。', style: tt.bodySmall)
          else if (r == null)
            const Padding(padding: EdgeInsets.all(8), child: TrackProgress())
          else ...[
            if (r.issues.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    FilledButton.icon(
                      onPressed: widget.busy || _fixingAll ? null : () => _fixAll(r),
                      icon: _fixingAll
                          ? const TrackSpinner(size: TrackSpinnerSize.inline)
                          : const Icon(Icons.build_circle_outlined, size: 18),
                      label: Text(_fixingAll ? '修复中…' : '一键修复（${r.issues.length} 项）'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('按体检建议顺序执行，只补充/重算本地数据，不改参数与已采纳建议。', style: tt.bodySmall),
                    ),
                  ],
                ),
              ),
            for (final i in r.items) _itemRow(context, i),
          ],
          if (r != null) ...[
            const Divider(height: 18),
            _syncLogs(context),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('体检只读，不会修改任何数据；判定口径见 docs/08 与 v0.4 需求 2.1。', style: tt.bodySmall),
            ),
          ],
        ],
      ),
    );
  }

  Widget _syncLogs(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('最近 5 条同步日志（message 已脱敏）', style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        if (_logs.isEmpty)
          Text('暂无同步日志（首次同步后出现）', style: tt.bodySmall)
        else
          for (final l in _logs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Row(
                children: [
                  Icon(
                    l.ok ? Icons.check_circle_outline : Icons.error_outline,
                    size: 14,
                    color: l.ok ? context.statusColors.goodFg : cs.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${l.startedAt} · ${l.kind}${l.target == null ? '' : ' · ${l.target}'}'
                      '${l.message == null || l.message!.isEmpty ? '' : ' · ${l.message}'}',
                      style: tt.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _itemRow(BuildContext context, HealthItem i) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sc = context.statusColors;
    final (IconData icon, Color color) = switch (i.level) {
      HealthLevel.ok => (Icons.check_circle_outline, sc.goodFg),
      HealthLevel.warn => (Icons.warning_amber_rounded, sc.watchFg),
      HealthLevel.error => (Icons.error_outline, cs.error),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(width: 108, child: Text(i.title, style: tt.bodyMedium)),
                    Expanded(child: Text(i.message, style: tt.bodySmall)),
                  ],
                ),
                if (i.detail != null && i.detail!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 0, top: 2),
                    child: Text(i.detail!, style: tt.bodySmall?.copyWith(color: cs.outline)),
                  ),
                if (_impact(i) != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('影响面：${_impact(i)}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ),
              ],
            ),
          ),
          if (i.level != HealthLevel.ok && i.fix != HealthFix.none)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: TextButton(
                onPressed: widget.busy ? null : () => _fix(i.fix),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: Text(i.fix.label),
              ),
            ),
        ],
      ),
    );
  }

  /// 影响面：这项没解决会导致哪些结论缺失（文案由现有判定 key 派生，不改判定逻辑）。
  static String? _impact(HealthItem i) => switch (i.key) {
        'quote_missing' => '相关标的当日算不出每涨/每跌与买卖量，决策台会显示「尚未更新」。',
        'valuation_stale' => '低估比例用的是旧估值，会影响加仓力度与建底仓判断。',
        'qfq_alert' => '复权口径变了，历史中间值可能和新数据对不上，需要重算。',
        'calc_stale' => '指标/阈值/决策落后于行情，决策台看到的是旧结论。',
        'sync_failures' => '失败标的可能缺最新交易日，当日建议会缺失或滞后。',
        'calendar_incomplete' => '交易日窗口不完整，窗口类指标（均线/分位）会偏。',
        _ => null,
      };

  static String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
