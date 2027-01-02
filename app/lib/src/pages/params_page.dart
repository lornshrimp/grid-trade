// 参数配置（v0.6 UX2-11 / UX2-12）：
//  - 简单模式：只给 5 项真正影响结果的参数，业务名字 + 单位说明，保存时只提交这 5 项（patch 语义，不会把其它字段重置为默认值）；
//  - 高级模式：展示全部参数分组，代码名降级为可关闭的弱化小字；
//  - 保存后按新参数自动重算，状态条显示进度；参数未变化时不会重算。

import 'package:core_models/core_models.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../param_spec.dart';
import '../theme/tokens.dart';
import '../widgets/info_tip.dart';
import '../ui_error.dart';
import '../widgets/loading/track_loading.dart';

class ParamsPage extends StatefulWidget {
  const ParamsPage({super.key, required this.controller});
  final AppController controller;

  @override
  State<ParamsPage> createState() => _ParamsPageState();
}

class _ParamsPageState extends State<ParamsPage> {
  final Map<String, TextEditingController> _ctrls = {};
  Future<void>? _init;
  String? _error;
  String? _loadedInfo;
  int _rev = -1;

  /// false = 简单模式（默认）；true = 高级模式。
  bool _advanced = false;

  /// 高级模式下显示代码名（默认隐藏）。
  bool _showCodeName = false;

  @override
  void initState() {
    super.initState();
    for (final g in kParamGroups) {
      for (final s in g.$2) {
        _ctrls[s.key] = TextEditingController();
      }
    }
    _rev = widget.controller.revision;
    widget.controller.addListener(_onController);
    _init = _load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onController() {
    if (!mounted || widget.controller.busy) return;
    if (widget.controller.revision == _rev) return;
    _rev = widget.controller.revision;
    _reloadFromDb();
  }

  Future<void> _reloadFromDb() async {
    final p = await widget.controller.paramSets.loadDefault();
    final info = await _info();
    if (!mounted) return;
    _fill(p);
    setState(() => _loadedInfo = info);
  }

  Future<void> _load() async {
    final p = await widget.controller.paramSets.loadDefault();
    _fill(p);
    final info = await _info();
    if (mounted) {
      setState(() => _loadedInfo = info);
    }
  }

  Future<String> _info() async {
    final t = await widget.controller.paramSets.defaultUpdatedAt();
    if (t == null) return '当前使用出厂默认参数（尚未保存过自定义参数集）';
    final l = t.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '当前默认参数集保存于 ${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
  }

  void _fill(CalcParams p) {
    final json = p.toJson();
    for (final e in _ctrls.entries) {
      final v = json[e.key];
      e.value.text = v is num ? _plain(v) : '';
    }
  }

  static String _plain(num v) {
    if (v is int) return v.toString();
    return v.toString();
  }

  /// 保存：简单模式只提交白名单字段；高级模式提交全部分组字段。
  Future<void> _save() async {
    final specs = _advanced
        ? [for (final g in kParamGroups) ...g.$2]
        : kSimpleParams;
    final patch = <String, dynamic>{};
    for (final s in specs) {
      final t = _ctrls[s.key]!.text.trim();
      if (s.isInt) {
        final v = int.tryParse(t);
        if (v == null) {
          setState(() => _error = '「${s.label}」需要整数');
          return;
        }
        patch[s.key] = v;
      } else {
        final v = double.tryParse(t);
        if (v == null) {
          setState(() => _error = '「${s.label}」需要数字（小数用 . 分隔）');
          return;
        }
        patch[s.key] = v;
      }
    }
    setState(() => _error = null);
    // patch 语义：以库里的当前值为底，只覆盖本次展示并提交的字段。
    final base = await widget.controller.paramSets.loadDefault();
    await widget.controller.saveParams(paramPatch(base, patch));
    final info = await _info();
    final now = await widget.controller.paramSets.loadDefault();
    if (!mounted) return;
    _fill(now);
    setState(() => _loadedInfo = info);
  }

  Future<void> _reset() async {
    await widget.controller.resetParams();
    _fill(const CalcParams());
    final info = await _info();
    if (mounted) {
      setState(() {
        _loadedInfo = info;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('参数'), centerTitle: false, toolbarHeight: 56, titleTextStyle: Theme.of(context).textTheme.headlineSmall),
      body: FutureBuilder<void>(
        future: _init,
        builder: (context, snap) {
          if (snap.hasError) {
            return CenteredErrorPanel(error: snap.error, retry: _load);
          }
          if (snap.connectionState != ConnectionState.done) return const TrackLoading();
          return ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final busy = widget.controller.busy;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 窄窗时两行动作行折行，不挤压标题（v1.2：一屏一个主 CTA = 保存）。
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(_loadedInfo ?? '', style: tt.titleSmall),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('简单'), icon: Icon(Icons.speed, size: 16)),
                            ButtonSegment(value: true, label: Text('高级'), icon: Icon(Icons.tune, size: 16)),
                          ],
                          selected: {_advanced},
                          onSelectionChanged: busy ? null : (s) => setState(() => _advanced = s.first),
                          showSelectedIcon: false,
                          style: const ButtonStyle(visualDensity: VisualDensity.compact),
                        ),
                        FilledButton.icon(
                          onPressed: busy ? null : _save,
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: const Text('保存'),
                        ),
                        OutlinedButton.icon(
                          onPressed: busy ? null : _reset,
                          icon: const Icon(Icons.restore, size: 18),
                          label: const Text('恢复默认值'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _advanced
                          ? '高级模式：全部参数都在这里。改之前先看一眼单位；保存后按新参数自动重算，已采纳的历史网格仍保留用于「需调整」对比。'
                          : '简单模式：只列最影响结果的 5 项，其余保持系统默认（保存不会动到高级参数）。不知道选什么就用默认值。',
                      style: tt.bodySmall,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!, style: tt.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
                    ],
                    const SizedBox(height: 12),
                    if (!_advanced) _simpleEditor(tt) else _advancedEditor(tt),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _simpleEditor(TextTheme tt) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in kSimpleParams)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SizedBox(
              width: 380,
              child: TextField(
                controller: _ctrls[s.key],
                decoration: InputDecoration(
                  labelText: s.label,
                  helperText: s.hint,
                  helperMaxLines: 2,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border.all(color: cs.outlineVariant),
            borderRadius: BorderRadius.circular(V2Radius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: cs.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '这几项分别决定：底仓买多少（底仓比例）、跌多少加仓、涨多少减仓、网格疏密（留出空间系数）、单只最少投多少钱。'
                  '需要调窗口、成本补偿之类的细项，切到「高级」。',
                  style: tt.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const InfoTip(termId: 'basePositionRatio'),
            const SizedBox(width: 4),
            Expanded(child: Text('这些名字的含义可以在「帮助 → 术语表」里查。', style: tt.bodySmall)),
          ],
        ),
      ],
    );
  }

  Widget _advancedEditor(TextTheme tt) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Switch(
              value: _showCodeName,
              onChanged: (v) => setState(() => _showCodeName = v),
            ),
            const SizedBox(width: 4),
            Text('显示代码名（排错/对照文档时用）', style: tt.bodySmall),
          ],
        ),
        const SizedBox(height: 4),
        for (final g in kParamGroups) ...[
          Text(g.$1, style: tt.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final s in g.$2)
                SizedBox(
                  width: 260,
                  child: TextField(
                    controller: _ctrls[s.key],
                    decoration: InputDecoration(
                      labelText: s.label,
                      helperText: _showCodeName ? '${s.hint}${s.hint.isEmpty ? '' : ' · '}${s.key}' : (s.hint.isEmpty ? null : s.hint),
                      helperMaxLines: 2,
                      helperStyle: Theme.of(context).textTheme.bodySmall?.copyWith(color: _showCodeName ? cs.outline : cs.onSurfaceVariant),
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
