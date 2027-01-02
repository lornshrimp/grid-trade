// 批量补齐指数关联弹窗（v0.9.1）：为追踪标的一键推荐 / 批量绑定对应指数与参考比例。
// 纯本地名称/代码匹配（不联网）；推荐仅供参考，可逐行改选；整批一次保存，只重算一次。
// v1.1：新增「在线自动评估」（基金 F10 跟踪标的 / 个股行业映射 / 东财板块 / 相关性兜底），
// 默认只在用户点按钮或 [runOnlineOnOpen] 时触发；未触发前渲染与 v0.9.1 一致。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import 'top_toast.dart';

class IndexLinkBatchDialog extends StatefulWidget {
  const IndexLinkBatchDialog({super.key, required this.controller, this.runOnlineOnOpen = false});

  final AppController controller;

  /// 打开后自动开始一次在线自动评估（数据管理「自动关联指数」入口传 true）。
  final bool runOnlineOnOpen;

  @override
  State<IndexLinkBatchDialog> createState() => _IndexLinkBatchDialogState();
}

class _IndexLinkBatchDialogState extends State<IndexLinkBatchDialog> {
  List<IndexLinkSuggestion>? _sugs;
  List<IndexCandidate> _cands = const [];
  bool _loading = true;
  String? _error;
  bool _onlyUnbound = true;
  final Map<String, bool> _checked = {};
  final Map<String, String?> _picked = {};
  final Map<String, TextEditingController> _ratio = {};
  String? _note;
  bool _noteIsError = false;

  // 在线自动评估（v1.1）
  bool _onlineRunning = false;
  bool _onlineEvaluated = false;
  bool _onlineCancelFlag = false;
  bool _reeval = false;
  int _onlineDone = 0;
  int _onlineTotal = 0;
  final Map<String, AutoLinkEvaluation> _onlineEval = {};

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _load();
    if (!mounted) return;
    if (widget.runOnlineOnOpen) await _runOnline();
  }

  @override
  void dispose() {
    for (final c in _ratio.values) {
      c.dispose();
    }
    super.dispose();
  }

  static String _numText(double? v) {
    if (v == null) return '';
    if (v == v.roundToDouble()) return v.toStringAsFixed(1);
    return v.toString();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([
        widget.controller.catalog.suggestIndexLinks(),
        widget.controller.catalog.indexCandidates(),
      ]);
      if (!mounted) return;
      final sugs = res[0] as List<IndexLinkSuggestion>;
      final cands = res[1] as List<IndexCandidate>;
      for (final c in _ratio.values) {
        c.dispose();
      }
      _ratio.clear();
      _checked.clear();
      _picked.clear();
      for (final s in sugs) {
        _checked[s.code] = false;
        // 已绑定 → 回显当前绑定；未绑定/仅按名称 → 预填推荐候选（none 时为空）
        _picked[s.code] = s.bound ? s.indexCode : s.suggestedIndexCode;
        _ratio[s.code] = TextEditingController(text: _numText(s.refRatio));
      }
      setState(() {
        _sugs = sugs;
        _cands = cands;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = fmtError(e);
      });
    }
  }

  int get _checkedCount => _checked.values.where((v) => v).length;

  void _selectHigh() {
    final sugs = _sugs;
    if (sugs == null) return;
    setState(() {
      _note = null;
      for (final s in sugs) {
        if (s.bound) continue;
        if (s.confidence == IndexLinkConfidence.high && s.suggestedIndexCode != null) {
          _checked[s.code] = true;
          _picked[s.code] = s.suggestedIndexCode;
        }
      }
    });
  }

  void _clearAll() {
    setState(() {
      _note = null;
      for (final k in _checked.keys.toList()) {
        _checked[k] = false;
      }
    });
  }

  /// 在线自动评估（串行限速 ≥300ms，可取消；取消后已返回结果保留可查看，不写库）。
  Future<void> _runOnline() async {
    if (_onlineRunning) return;
    final sugs = _sugs;
    if (sugs == null) return;
    final targets = <String>[
      for (final s in sugs)
        if (!s.bound || (_reeval && !s.linkLocked && (s.linkSource ?? '') != 'manual')) s.code,
    ];
    setState(() {
      _note = null;
      _noteIsError = false;
      _onlineRunning = true;
      _onlineEvaluated = true;
      _onlineCancelFlag = false;
      _onlineDone = 0;
      _onlineTotal = targets.length;
    });
    if (targets.isEmpty) {
      setState(() {
        _onlineRunning = false;
        _note = '没有需要在线评估的标的（已绑定的不在默认范围，可开启「重新评估未锁定自动关联」）';
      });
      return;
    }
    List<AutoLinkEvaluation> out;
    try {
      out = await widget.controller.evaluateAutoLinks(
        targets,
        includeAutoReevaluate: _reeval,
        onProgress: (done, total, code) {
          if (!mounted) return;
          setState(() {
            _onlineDone = done;
            _onlineTotal = total;
          });
        },
        isCancelled: () => _onlineCancelFlag,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _onlineRunning = false;
        _note = '在线评估失败：${fmtError(e)}';
        _noteIsError = true;
      });
      return;
    }
    if (!mounted) return;
    final cancelled = _onlineCancelFlag;
    setState(() {
      _onlineRunning = false;
      final byCode = {for (final s in sugs) s.code: s};
      final extra = <IndexCandidate>[];
      for (final ev in out) {
        _onlineEval[ev.code] = ev;
        final code = ev.indexCode;
        if (code != null && code.isNotEmpty && !_cands.any((x) => x.code == code) && !extra.any((x) => x.code == code)) {
          final nm = (ev.indexName ?? '').trim();
          extra.add(IndexCandidate(
            code: code,
            name: nm.isEmpty ? code : nm,
            valuationName: nm.isEmpty ? null : nm,
            source: ev.source?.storage ?? 'auto',
          ));
        }
        final s = byCode[ev.code];
        if (s == null) continue;
        if (s.bound && !(_reeval && !s.linkLocked && (s.linkSource ?? '') != 'manual')) continue;
        _picked[ev.code] = ev.indexCode;
        // 默认只勾 high（medium/low 可手勾或下拉改选）
        _checked[ev.code] = ev.confidence == IndexLinkConfidence.high && ev.indexCode != null && (!s.bound || _reeval);
      }
      if (extra.isNotEmpty) _cands = [...extra, ..._cands];
      if (cancelled) {
        _note = '已取消在线评估：保留已返回的 ${out.length} 只结果可查看，未写入数据库';
        _noteIsError = false;
      } else if (out.isEmpty) {
        _note = '在线评估未返回结果';
        _noteIsError = false;
      }
    });
  }

  Future<void> _save() async {
    final sugs = _sugs;
    if (sugs == null) return;
    final online = _onlineEvaluated;
    final edits = <IndexLinkBatchEdit>[];
    for (final s in sugs) {
      if (_checked[s.code] != true) continue;
      final rt = (_ratio[s.code]?.text ?? '').trim().replaceAll(',', '');
      double? ratio;
      if (!online && rt.isNotEmpty) {
        ratio = double.tryParse(rt);
        if (ratio == null || !ratio.isFinite || ratio < 0 || ratio > 10) {
          setState(() {
            _note = '${s.code} 的参考比例需为 0–10 的数字（如 0.8）';
            _noteIsError = true;
          });
          return;
        }
      }
      if (online) {
        final ev = _onlineEval[s.code];
        final src = ev?.source?.storage ?? 'auto';
        final idx = _picked[s.code];
        if (idx == null || idx.isEmpty) continue;
        edits.add(IndexLinkBatchEdit(code: s.code, indexCode: idx, source: src));
      } else {
        edits.add(IndexLinkBatchEdit(code: s.code, indexCode: _picked[s.code], refRatio: ratio));
      }
    }
    if (edits.isEmpty) {
      setState(() {
        _note = online ? '请先勾选要保存的标的（在线评估后默认勾选高置信项）' : '请先勾选要保存的标的（可点「全选高置信建议」）';
        _noteIsError = true;
      });
      return;
    }
    final c = widget.controller;
    if (c.busy) return;
    if (online) {
      await c.applyAutoIndexLinks(edits, includeUnlockedReevaluate: _reeval);
    } else {
      await c.batchIndexLinks(edits);
    }
    if (!mounted) return;
    if (c.messageIsError) {
      setState(() {
        _note = c.message ?? '保存失败';
        _noteIsError = true;
      });
      return;
    }
    final msg = c.message ?? '已保存';
    // 顶部提示插在 root overlay 上，弹窗 pop 后仍然保留；先提示再关闭弹窗。
    showTopToast(context, msg);
    Navigator.of(context).pop();
  }

  static String _bindText(IndexLinkSuggestion s) {
    if (s.bound) {
      final nm = (s.indexName ?? '').trim();
      return nm.isEmpty || nm == s.indexCode ? '已绑定 ${s.indexCode}' : '已绑定 ${s.indexCode} $nm';
    }
    if (s.byNameOnly) {
      final nm = (s.indexName ?? '').trim();
      return nm.isEmpty ? '仅按名称' : '仅按名称（$nm）';
    }
    return '未绑定';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Dialog(
      key: const Key('index-link-batch-dialog'),
      child: SizedBox(
        width: 720,
        height: 640,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final c = widget.controller;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_fix_high_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '批量补齐指数关联',
                          style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: c.busy ? null : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '按名称推荐对应指数，只在本机匹配，不联网；推荐仅供参考，可逐行改选。\n'
                        '勾选后一次保存：整批只失效并重算一次；新绑定的指数会先同步行情（后台执行）。',
                        style: tt.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                key: const Key('batch-only-unbound'),
                                value: _onlyUnbound,
                                onChanged: c.busy
                                    ? null
                                    : (v) => setState(() {
                                          _onlyUnbound = v;
                                          _note = null;
                                        }),
                              ),
                              const Text('只显示未绑定'),
                            ],
                          ),
                          OutlinedButton.icon(
                            onPressed: c.busy || _sugs == null ? null : _selectHigh,
                            icon: const Icon(Icons.done_all, size: 16),
                            label: const Text('全选高置信建议'),
                          ),
                          TextButton(
                            onPressed: c.busy || _sugs == null ? null : _clearAll,
                            child: const Text('清空勾选'),
                          ),
                          OutlinedButton.icon(
                            key: const Key('autolink-run-online'),
                            onPressed: c.busy || _onlineRunning || _sugs == null ? null : _runOnline,
                            icon: _onlineRunning
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.travel_explore, size: 16),
                            label: Text(_onlineRunning ? '在线评估中 $_onlineDone/$_onlineTotal…' : '在线自动评估'),
                          ),
                          if (_onlineRunning)
                            TextButton(
                              key: const Key('autolink-cancel'),
                              onPressed: c.busy ? null : () => setState(() => _onlineCancelFlag = true),
                              child: const Text('取消评估'),
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                key: const Key('autolink-reeval-toggle'),
                                value: _reeval,
                                onChanged: c.busy || _onlineRunning
                                    ? null
                                    : (v) => setState(() {
                                          _reeval = v;
                                          _note = null;
                                        }),
                              ),
                              const Text('重新评估未锁定自动绑定'),
                            ],
                          ),
                          Text('已勾选 $_checkedCount 只', style: tt.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),
                if (c.busy)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Row(
                      children: [
                        const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c.busyLabel ?? '', style: tt.bodySmall, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  ),
                if (c.busy) LinearProgressIndicator(minHeight: 2, value: c.busyProgress?.clamp(0.0, 1.0)),
                if (_note != null && !c.busy)
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _noteIsError ? cs.errorContainer : cs.secondaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _note!,
                      style: tt.bodySmall?.copyWith(color: _noteIsError ? cs.onErrorContainer : cs.onSecondaryContainer),
                    ),
                  ),
                const Divider(height: 1),
                Expanded(child: _body(context)),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '参考比例 0–10（越大越贴近指数），留空按未设置处理',
                          style: tt.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: c.busy ? null : () => Navigator.of(context).pop(),
                        child: const Text('取消'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const Key('batch-index-link-save'),
                        onPressed: c.busy ? null : _save,
                        child: Text('保存并重算（计算 $_checkedCount 只）'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('加载失败：$_error'),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _load, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    if (_loading || _sugs == null) return const Center(child: CircularProgressIndicator());
    final all = _sugs!;
    if (all.isEmpty) {
      return Center(child: Text('暂无追踪标的：请先导入交易流水或添加标的', style: tt.bodySmall));
    }
    final rows = _onlyUnbound ? all.where((s) => !s.bound).toList() : all;
    if (rows.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('全部追踪标的都已绑定对应指数', style: tt.bodySmall),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => setState(() => _onlyUnbound = false),
              child: const Text('显示全部（可改绑或清除）'),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      itemCount: rows.length,
      itemBuilder: (context, i) => _row(context, rows[i]),
    );
  }

  Widget _row(BuildContext context, IndexLinkSuggestion s) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final checked = _checked[s.code] == true;
    final picked = _picked[s.code];
    final options = <IndexCandidate>[..._cands];
    if (picked != null && !options.any((x) => x.code == picked)) {
      final nm = (s.indexName ?? '').trim();
      options.insert(
        0,
        IndexCandidate(
          code: picked,
          name: nm.isEmpty ? picked : nm,
          valuationName: nm.isEmpty ? null : nm,
          source: 'manual',
        ),
      );
    }
    final ev = _onlineEvaluated ? _onlineEval[s.code] : null;
    final conf = ev != null ? ev.confidence : s.confidence;
    final reasonText = ev != null ? ev.reason : s.reason;
    final srcLabel = autoLinkSourceLabel(ev != null ? ev.source?.storage : s.linkSource);
    final showBoundChip = s.bound && !(ev != null && _reeval);
    final confLabel = showBoundChip
        ? '已绑定'
        : switch (conf) {
            IndexLinkConfidence.high => '高',
            IndexLinkConfidence.medium => '中',
            IndexLinkConfidence.low => '低',
            IndexLinkConfidence.none => '无',
          };
    final Color bg;
    final Color fg;
    if (showBoundChip || conf == IndexLinkConfidence.medium) {
      bg = cs.primaryContainer;
      fg = cs.onPrimaryContainer;
    } else if (conf == IndexLinkConfidence.high) {
      bg = cs.primary;
      fg = cs.onPrimary;
    } else if (conf == IndexLinkConfidence.low) {
      bg = cs.tertiaryContainer;
      fg = cs.onTertiaryContainer;
    } else {
      bg = cs.surfaceContainerHighest;
      fg = cs.onSurfaceVariant;
    }
    return Container(
      key: ValueKey('batch-row-${s.code}'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: checked ? cs.primaryContainer.withValues(alpha: 0.25) : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: checked ? cs.primary : cs.outlineVariant),
      ),
      child: Row(
        children: [
          Checkbox(
            key: ValueKey('batch-check-${s.code}'),
            value: checked,
            onChanged: widget.controller.busy
                ? null
                : (v) => setState(() {
                      _checked[s.code] = v ?? false;
                      _note = null;
                    }),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(s.code, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text(s.name ?? '—', style: tt.bodyMedium, overflow: TextOverflow.ellipsis),
                    if (s.isHeld)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(8)),
                        child: Text('持仓', style: tt.labelSmall?.copyWith(color: cs.onSecondaryContainer)),
                      ),
                    if (s.heldWeight != null)
                      Text('${(s.heldWeight! * 100).toStringAsFixed(1)}%', style: tt.labelSmall),
                    if (srcLabel.isNotEmpty)
                      Container(
                        key: ValueKey('batch-source-${s.code}'),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: cs.tertiaryContainer, borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          s.linkLocked ? '$srcLabel · 已锁定' : srcLabel,
                          style: tt.labelSmall?.copyWith(color: cs.onTertiaryContainer),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text('当前：${_bindText(s)}', style: tt.bodySmall, overflow: TextOverflow.ellipsis),
                if (ev != null && ev.confidence != IndexLinkConfidence.none && ev.indexCode != null && !s.bound)
                  Text(
                    '建议：${ev.indexCode} ${(ev.indexName ?? '').trim()}'.trim(),
                    style: tt.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text('依据：$reasonText', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 190,
            child: DropdownButton<String?>(
              key: ValueKey('batch-pick-${s.code}'),
              value: picked,
              isExpanded: true,
              isDense: true,
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('不绑定')),
                for (final o in options)
                  DropdownMenuItem<String?>(
                    value: o.code,
                    child: Text(o.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: widget.controller.busy
                  ? null
                  : (v) => setState(() {
                        _picked[s.code] = v;
                        _note = null;
                      }),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: s.reason,
            child: Container(
              key: ValueKey('batch-conf-${s.code}'),
              constraints: const BoxConstraints(minWidth: 40),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Text(confLabel, style: tt.labelSmall?.copyWith(color: fg)),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: TextField(
              key: ValueKey('batch-ratio-${s.code}'),
              controller: _ratio[s.code],
              enabled: !widget.controller.busy,
              readOnly: _onlineEvaluated,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: '参考比例',
                hintText: '0–10',
                isDense: true,
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
