// 「对应指数 / 参考比例」维护弹窗：为追踪标的绑定指数（估值修正项所需）与参考比例。
// 保存后自动重算受影响的指标/阈值/决策；新绑定/缺少行情的指数会先同步指数行情。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';

class _LinkData {
  const _LinkData(this.links, this.candidates);
  final List<InstrumentLinkView> links;
  final List<IndexCandidate> candidates;
}

class _LinkEditResult {
  const _LinkEditResult({this.indexCode, this.indexName, this.refRatio});
  final String? indexCode;
  final String? indexName;
  final double? refRatio;
}

class IndexLinkDialog extends StatefulWidget {
  const IndexLinkDialog({super.key, required this.controller});

  final AppController controller;

  @override
  State<IndexLinkDialog> createState() => _IndexLinkDialogState();
}

class _IndexLinkDialogState extends State<IndexLinkDialog> {
  late Future<_LinkData> _future;
  String _filter = '';
  String? _note;
  bool _noteIsError = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_LinkData> _load() async {
    final links = await widget.controller.catalog.instrumentLinks();
    final cands = await widget.controller.catalog.indexCandidates();
    return _LinkData(links, cands);
  }

  /// 解除手工锁定并恢复自动关联（保留当前绑定与参考比例）。
  Future<void> _unlock(InstrumentLinkView v) async {
    if (widget.controller.busy) return;
    await widget.controller.unlockIndexLinks([v.code]);
    if (!mounted) return;
    setState(() {
      _note = widget.controller.message;
      _noteIsError = widget.controller.messageIsError;
      _future = _load();
    });
  }

  Future<void> _edit(InstrumentLinkView v, List<IndexCandidate> cands) async {
    if (widget.controller.busy) return;
    final res = await showDialog<_LinkEditResult>(
      context: context,
      builder: (_) => _LinkEditDialog(view: v, candidates: cands),
    );
    if (res == null || !mounted) return;
    await widget.controller.saveInstrumentLink(
      v.code,
      indexCode: res.indexCode,
      indexName: res.indexName,
      refRatio: res.refRatio,
    );
    if (!mounted) return;
    setState(() {
      _note = widget.controller.message;
      _noteIsError = widget.controller.messageIsError;
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Dialog(
      child: SizedBox(
        width: 960,
        height: 660,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final c = widget.controller;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.link),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('对应指数 / 参考比例', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(context).pop(),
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
                        '每个追踪标的可绑定一个对应指数与参考比例：参考比例决定这只标的的估值有多贴近指数（0 = 完全不参考指数，越大越贴近）。\n'
                        '保存后会自动重算受影响的指标、阈值与决策；若绑定了新指数或该指数尚无行情，会先同步指数行情（后台执行，界面仍可操作）。',
                        style: tt.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: 320,
                        child: TextField(
                          decoration: const InputDecoration(
                            labelText: '筛选（代码 / 名称 / 当前指数）',
                            isDense: true,
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.search, size: 18),
                          ),
                          onChanged: (v) => setState(() => _filter = v.trim().toLowerCase()),
                        ),
                      ),
                      const SizedBox(height: 8),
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
                    width: double.infinity,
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
                Expanded(
                  child: FutureBuilder<_LinkData>(
                    future: _future,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return Center(child: Text('加载失败：${fmtError(snap.error)}'));
                      }
                      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                      final data = snap.data!;
                      final candByCode = {for (final x in data.candidates) x.code: x};
                      final f = _filter;
                      final links = f.isEmpty
                          ? data.links
                          : data.links.where((v) {
                              final idxText = '${v.indexCode ?? ''} ${v.indexName ?? ''} ${v.effectiveIndexCode ?? ''}'.toLowerCase();
                              return v.code.toLowerCase().contains(f) ||
                                  (v.name ?? '').toLowerCase().contains(f) ||
                                  idxText.contains(f);
                            }).toList();
                      if (links.isEmpty) {
                        return Center(
                          child: Text(
                            data.links.isEmpty ? '暂无追踪标的：请先导入交易流水或添加标的' : '没有匹配的标的',
                            style: tt.bodySmall,
                          ),
                        );
                      }
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowHeight: 36,
                            dataRowMinHeight: 36,
                            dataRowMaxHeight: 44,
                            columnSpacing: 16,
                            columns: const [
                              DataColumn(label: Text('代码')),
                              DataColumn(label: Text('名称')),
                              DataColumn(label: Text('类型')),
                              DataColumn(label: Text('对应指数')),
                              DataColumn(label: Text('参考比例'), numeric: true),
                              DataColumn(label: Text('来源')),
                              DataColumn(label: Text('操作')),
                            ],
                            rows: [
                              for (final v in links)
                                DataRow(cells: [
                                  DataCell(Text(v.code)),
                                  DataCell(Text(v.name ?? '—')),
                                  DataCell(Text(v.investType ?? '—')),
                                  DataCell(Text(_indexText(v, candByCode), overflow: TextOverflow.ellipsis)),
                                  DataCell(Text(v.refRatio == null ? '—' : v.refRatio!.toStringAsFixed(4))),
                                  DataCell(Text(_sourceText(v))),
                                  DataCell(Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: c.busy ? null : () => _edit(v, data.candidates),
                                        icon: const Icon(Icons.edit_outlined, size: 16),
                                        label: const Text('设置'),
                                      ),
                                      if (v.linkLocked) ...[
                                        const SizedBox(width: 4),
                                        TextButton(
                                          key: ValueKey('unlock-link-${v.code}'),
                                          onPressed: c.busy ? null : () => _unlock(v),
                                          child: const Text('解除锁定'),
                                        ),
                                      ],
                                    ],
                                  )),
                                ]),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _sourceText(InstrumentLinkView v) {
    final label = autoLinkSourceLabel(v.linkSource);
    if (label.isEmpty) return v.linkLocked ? '已锁定' : '—';
    return v.linkLocked ? '$label · 已锁定' : label;
  }

  static String _indexText(InstrumentLinkView v, Map<String, IndexCandidate> candByCode) {
    if (v.byNameOnly && v.effectiveIndexCode != null) {
      final nm = candByCode[v.effectiveIndexCode]?.name ?? v.indexName ?? '';
      return '${v.effectiveIndexCode} $nm（旧版按名称匹配，请点设置确认）';
    }
    final code = v.indexCode;
    if (code == null || code.isEmpty) {
      return v.indexName == null || v.indexName!.isEmpty ? '未绑定' : '${v.indexName}（未匹配到指数代码，请点设置）';
    }
    final nm = candByCode[code]?.name ?? v.indexName ?? '';
    return nm.isEmpty || nm == code ? code : '$code $nm';
  }
}

class _LinkEditDialog extends StatefulWidget {
  const _LinkEditDialog({required this.view, required this.candidates});

  final InstrumentLinkView view;
  final List<IndexCandidate> candidates;

  @override
  State<_LinkEditDialog> createState() => _LinkEditDialogState();
}

class _LinkEditDialogState extends State<_LinkEditDialog> {
  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _ratio;
  String? _picked;
  String? _error;

  @override
  void initState() {
    super.initState();
    final eff = widget.view.effectiveIndexCode;
    _code = TextEditingController(text: eff ?? '');
    IndexCandidate? cand;
    for (final x in widget.candidates) {
      if (x.code == eff) {
        cand = x;
        break;
      }
    }
    _picked = eff;
    _name = TextEditingController(text: cand != null ? (cand.name == cand.code ? '' : cand.name) : (widget.view.indexName ?? ''));
    _ratio = TextEditingController(text: widget.view.refRatio?.toString() ?? '');
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _ratio.dispose();
    super.dispose();
  }

  List<IndexCandidate> _options() {
    final out = [...widget.candidates];
    final cur = _code.text.trim().toUpperCase();
    if (cur.isNotEmpty && !out.any((x) => x.code == cur)) {
      final nm = _name.text.trim();
      out.insert(0, IndexCandidate(code: cur, name: nm.isEmpty ? cur : nm, valuationName: nm.isEmpty ? cur : nm, source: 'manual'));
    }
    return out;
  }

  void _save() {
    final code = _code.text.trim().toUpperCase();
    if (code.isNotEmpty && !RegExp(r'^[0-9A-Z.]{4,12}$').hasMatch(code)) {
      setState(() => _error = '指数代码格式不正确（如 000300 / 399006）');
      return;
    }
    final rt = _ratio.text.trim().replaceAll(',', '');
    double? ratio;
    if (rt.isNotEmpty) {
      ratio = double.tryParse(rt);
      if (ratio == null || !ratio.isFinite || ratio < 0 || ratio > 10) {
        setState(() => _error = '参考比例需为 0–10 的数字（如 0.8）');
        return;
      }
    }
    final nm = _name.text.trim();
    Navigator.of(context).pop(_LinkEditResult(
      indexCode: code.isEmpty ? null : code,
      indexName: code.isEmpty || nm.isEmpty ? null : nm,
      refRatio: ratio,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final options = _options();
    final tt = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text('设置 ${widget.view.code} ${widget.view.name ?? ''} 的指数关联'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String?>(
              key: ValueKey('idx-opt-${_picked ?? ''}-${options.length}'),
              initialValue: _picked != null && options.any((x) => x.code == _picked) ? _picked : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '从已有指数选择', isDense: true, border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('（不绑定对应指数）')),
                for (final c in options)
                  DropdownMenuItem<String?>(value: c.code, child: Text(c.label, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                setState(() {
                  _picked = v;
                  _error = null;
                  if (v == null) {
                    _code.clear();
                    _name.clear();
                  } else {
                    _code.text = v;
                    IndexCandidate? c;
                    for (final x in options) {
                      if (x.code == v) c = x;
                    }
                    _name.text = (c != null && c.name != c.code) ? c.name : '';
                  }
                });
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _code,
              decoration: const InputDecoration(
                labelText: '对应指数代码（可手动输入；留空=不绑定）',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (txt) {
                final up = txt.trim().toUpperCase();
                if (_picked != (up.isEmpty ? null : up)) {
                  setState(() {
                    _picked = null;
                    _name.clear();
                    _error = null;
                  });
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: '指数名称（可选，用于估值匹配）',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _ratio,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '参考比例（0–10，如 0.8）',
                helperText: '留空表示未设置（计算时按 0 处理）',
                helperStyle: Theme.of(context).textTheme.bodySmall,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: tt.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
        FilledButton(onPressed: _save, child: const Text('保存并重算')),
      ],
    );
  }
}