// v0.9.2-classification-targets 任务 2.2：赛道与目标弹窗（`TaxonomyDialog` / `showTaxonomyDialog`）。
//
// 需求 4.1–4.4（.kiro/specs/v0.9.2-classification-targets）：
// - 标签表：名称 / 目标%（留空 = 未设） / 容差（留空 = 用默认） / 实际% / 删除；「+ 新增标签」；
// - 「从已绑定指数生成候选」（Key('taxonomy-suggest')）：按持仓已绑定的对应指数名合并候选标签与归属，
//   只改草稿、不写库，直到点「保存」才落库；
// - 持仓归类表：搜索（代码 / 名称）、批量设为（勾选多选；未勾选时作用于当前筛选出的全部行）、逐行下拉；
// - 底部目标合计与余量：合计 > 100（+ 容差 eps）时文字变错误色并禁用保存；
// - 实时校验（单一事实源 = `TaxonomySettings.validate()`）行内与全局错误框展示；有错时保存禁用；
// - 取消 / 关闭不写入任何改动；保存调用 `AppController.saveTaxonomy`，成功关闭并返回 toast 文案给宿主。
//
// 约定：`app/lib` 内用 `package:material_ui/material_ui.dart`；禁止 SnackBar（宿主用 showTopToast）；
// 所有输入 / 下拉都有界宽（Wrap 内不溢出）；不新增依赖；不改 schema。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';

/// 目标合计的浮点容差（百分点）：合计 ≤ 100.01 视为合法（与 `TaxonomySettings.validate` 同口径）。
const double _kEps = 0.01;

/// 打开赛道与目标弹窗。返回保存成功后给界面用的顶部提示文案（取消 / 关闭返回 null）；
/// 调用方拿到后用 `showTopToast(context, msg)` 显示（同 `showCashDialog`）。
///
/// [holdings] 可选：宿主已持有持仓列表时直接传入（省一次查询）；否则弹窗自行读取最新持仓。
Future<String?> showTaxonomyDialog(
  BuildContext context,
  AppController controller, {
  List<HoldingRow>? holdings,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => TaxonomyDialog(controller: controller, holdings: holdings),
  );
}

/// 草稿态的一个标签行（`key` 稳定：已有标签 = tagId，新行 = `new-<seq>`）。
class _TagRow {
  _TagRow({
    required this.key,
    required this.id,
    required this.name,
    required this.target,
    required this.tol,
  }) {
    nameCtrl = TextEditingController(text: name);
    targetCtrl = TextEditingController(text: target);
    tolCtrl = TextEditingController(text: tol);
  }

  final String key;

  /// 已有标签的 id；新行 / 候选新行为 null（保存时按名称 slugify）。
  final String? id;

  /// 最近一次写入输入框的文本（用于判断「名称是否被改过」）。
  final String name;
  final String target;
  final String tol;

  late final TextEditingController nameCtrl;
  late final TextEditingController targetCtrl;
  late final TextEditingController tolCtrl;

  void dispose() {
    nameCtrl.dispose();
    targetCtrl.dispose();
    tolCtrl.dispose();
  }
}

class TaxonomyDialog extends StatefulWidget {
  const TaxonomyDialog({super.key, required this.controller, this.holdings});

  final AppController controller;

  /// 可选的持仓列表（未给时弹窗自行读取）。
  final List<HoldingRow>? holdings;

  @override
  State<TaxonomyDialog> createState() => _TaxonomyDialogState();
}

class _TaxonomyDialogState extends State<TaxonomyDialog> {
  bool _loading = true;
  bool _saving = false;

  /// 最近一次从库里读到的设置（保留设置级 `tolerancePp` / `version`）。
  TaxonomySettings _loaded = TaxonomySettings.empty;

  List<HoldingRow> _holdings = const [];
  double _total = 0;

  final List<_TagRow> _tags = [];

  /// 代码（大写）→ 标签行 key（`_TagRow.key`）；不存未分类。
  final Map<String, String> _assignments = {};

  String _query = '';
  final Set<String> _picked = {};
  String? _bulkKey; // '' = 未分类，其余 = 标签行 key
  bool _touched = false; // 点过保存 / 删过标签后，空名错误亮红
  final Set<String> _nameTouched = {};
  String? _saveError;
  String? _suggestNote;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    TaxonomySettings loaded;
    try {
      loaded = await widget.controller.loadTaxonomy();
    } catch (_) {
      loaded = TaxonomySettings.empty;
    }
    List<HoldingRow> holdings = widget.holdings ?? const <HoldingRow>[];
    if (widget.holdings == null) {
      try {
        holdings = await widget.controller.portfolio.holdings();
      } catch (_) {
        holdings = const <HoldingRow>[];
      }
    }
    if (!mounted) return;
    _loaded = loaded;
    _holdings = holdings;
    _total = holdings.fold<double>(0, (s, h) => s + h.marketValue);
    final keyById = <String, String>{};
    for (final t in loaded.tags) {
      final row = _TagRow(
        key: t.id,
        id: t.id,
        name: t.name,
        target: _fmtNumText(t.targetPct),
        tol: _fmtNumText(t.tolerancePp),
      );
      _tags.add(row);
      keyById[t.id] = t.id;
    }
    for (final e in loaded.assignments.entries) {
      final k = keyById[e.value];
      if (k != null) _assignments[e.key] = k;
    }
    setState(() => _loading = false);
  }

  static String _fmtNumText(double? v) {
    if (v == null || !v.isFinite) return '';
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toString();
  }

  @override
  void dispose() {
    for (final r in _tags) {
      r.dispose();
    }
    super.dispose();
  }

  /// 解析数字输入：去空格 / 千分位逗号 / 百分号；空 → null（未设）；无法解析 → NaN（交模型报错）。
  static double? _parseNum(String raw) {
    final t = raw.trim().replaceAll(',', '').replaceAll('，', '').replaceAll(' ', '').replaceAll('%', '');
    if (t.isEmpty) return null;
    return double.tryParse(t) ?? double.nan;
  }

  /// 由草稿构造待保存设置（未 slugify 新 id；`validate` 前先做 id 生成）。
  TaxonomySettings _buildSettings() {
    final usedIds = <String>{};
    for (final r in _tags) {
      final explicit = r.id;
      if (explicit != null) usedIds.add(explicit);
    }
    final tags = <TaxonomyTag>[];
    final keyToId = <String, String>{};
    for (final r in _tags) {
      String id;
      if (r.id != null) {
        id = r.id!;
      } else {
        final base = taxonomySlugify(r.nameCtrl.text);
        id = base;
        var n = 1;
        while (usedIds.contains(id)) {
          id = '$base-$n';
          n++;
        }
        usedIds.add(id);
      }
      keyToId[r.key] = id;
      tags.add(TaxonomyTag(
        id: id,
        name: r.nameCtrl.text,
        targetPct: _parseNum(r.targetCtrl.text),
        tolerancePp: _parseNum(r.tolCtrl.text),
      ));
    }
    final asg = <String, String>{};
    for (final e in _assignments.entries) {
      final id = keyToId[e.value];
      if (id != null) asg[e.key] = id;
    }
    return TaxonomySettings(
      version: kTaxonomyVersion,
      tolerancePp: _loaded.tolerancePp,
      tags: tags,
      assignments: asg,
    ).normalized();
  }

  List<String> _errors() => _buildSettings().validate();

  bool get _canSave => _errors().isEmpty;

  /// 第 i 行是否显示「名称为空」：未编辑过的新空行不提前亮红（但保存仍禁用）。
  bool _showEmptyNameError(int i, String message, List<String> all) {
    if (!message.contains('的名称不能为空')) return true;
    final r = _tags[i];
    if (_touched) return true;
    if (_nameTouched.contains(r.key)) return true;
    return r.nameCtrl.text.trim().isNotEmpty;
  }

  /// 把 `validate()` 的文案归到各行（`第 N 个标签…` / `标签「名」…` / `标签名称重复：名`）；
  /// 返回 `(rowErrors: index → 消息列表, global: 其余)`。
  (Map<int, List<String>>, List<String>) _splitErrors(List<String> errors) {
    final rowErrors = <int, List<String>>{};
    final global = <String>[];
    final nameIndex = <String, List<int>>{};
    for (var i = 0; i < _tags.length; i++) {
      final n = _tags[i].nameCtrl.text.trim().toLowerCase();
      if (n.isNotEmpty) nameIndex.putIfAbsent(n, () => []).add(i);
    }
    final posRe = RegExp(r'^第 (\d+) 个标签');
    final nameRe = RegExp(r'^(?:标签「(.+?)」|标签名称重复：(.+?)(?:$|（))');
    for (final e in errors) {
      final pm = posRe.firstMatch(e);
      if (pm != null) {
        final i = int.parse(pm.group(1)!) - 1;
        if (i >= 0 && i < _tags.length) {
          if (_showEmptyNameError(i, e, errors)) {
            rowErrors.putIfAbsent(i, () => []).add(e);
          }
          continue;
        }
      }
      final nm = nameRe.firstMatch(e);
      if (nm != null) {
        final name = (nm.group(1) ?? nm.group(2) ?? '').trim().toLowerCase();
        final idx = nameIndex[name];
        if (idx != null && idx.isNotEmpty) {
          for (final i in idx) {
            rowErrors.putIfAbsent(i, () => []).add(e);
          }
          continue;
        }
      }
      global.add(e);
    }
    return (rowErrors, global);
  }

  /// 合计（只累加可解析且 0–100 的目标）。
  double _targetSum() {
    var sum = 0.0;
    for (final r in _tags) {
      final v = _parseNum(r.targetCtrl.text);
      if (v != null && v.isFinite && v >= 0 && v <= 100) sum += v;
    }
    return sum;
  }

  void _addTag() {
    setState(() {
      _tags.add(_TagRow(
        key: 'new-${++_seq}',
        id: null,
        name: '',
        target: '',
        tol: '',
      ));
      _saveError = null;
      _suggestNote = null;
    });
  }

  void _removeTag(int index) {
    setState(() {
      final r = _tags.removeAt(index);
      _assignments.removeWhere((_, v) => v == r.key);
      if (_bulkKey == r.key) _bulkKey = null;
      r.dispose();
      _touched = true;
      _saveError = null;
      _suggestNote = null;
    });
  }

  void _suggest() {
    final current = _buildSettings();
    final suggested = suggestTaxonomyFromIndexes(_holdings, current, slugify: taxonomySlugify);
    final knownIds = <String>{for (final t in _tags) if (t.id != null) t.id!};
    var addedTags = 0;
    var addedAsg = 0;
    setState(() {
      for (final t in suggested.tags) {
        if (knownIds.contains(t.id)) continue;
        // 候选新标签：key 用其 id（与已有 id 不冲突）。
        if (_tags.any((r) => r.key == t.id)) continue;
        _tags.add(_TagRow(
          key: '${t.id}-${++_seq}',
          id: t.id,
          name: t.name,
          target: _fmtNumText(t.targetPct),
          tol: _fmtNumText(t.tolerancePp),
        ));
        knownIds.add(t.id);
        addedTags++;
      }
      // 标签行 key → 候选 tagId（已有行 key 即 id；新候选行 id 字段即候选 id）。
      final keyOfId = <String, String>{};
      for (final r in _tags) {
        final id = r.id;
        if (id != null) keyOfId[id] = r.key;
      }
      for (final e in suggested.assignments.entries) {
        if (_assignments.containsKey(e.key)) continue;
        final k = keyOfId[e.value];
        if (k == null) continue;
        _assignments[e.key] = k;
        addedAsg++;
      }
      _suggestNote = (addedTags == 0 && addedAsg == 0)
          ? '没有可补充的候选（持仓已绑定指数或已归类）。'
          : '已补充 $addedTags 个标签、$addedAsg 只归属（点「保存」后生效）。';
      _saveError = null;
    });
  }

  List<HoldingRow> get _visibleHoldings {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _holdings;
    return [
      for (final h in _holdings)
        if (h.code.toLowerCase().contains(q) || h.name.toLowerCase().contains(q)) h,
    ];
  }

  void _applyBulk() {
    final key = _bulkKey;
    if (key == null || _saving) return;
    final targets = _picked.isNotEmpty
        ? [
            for (final h in _holdings)
              if (_picked.contains(h.code)) h,
          ]
        : _visibleHoldings;
    setState(() {
      for (final h in targets) {
        if (key.isEmpty) {
          _assignments.remove(h.code);
        } else {
          _assignments[h.code] = key;
        }
      }
      _saveError = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final settings = _buildSettings();
    final errs = settings.validate();
    if (errs.isNotEmpty) {
      setState(() {
        _touched = true;
        _saveError = null;
      });
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final msg = await widget.controller.saveTaxonomy(settings);
      if (!mounted) return;
      Navigator.of(context).pop(msg);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = e is ArgumentError ? '${e.message}' : '保存失败：${fmtError(e)}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 860;
    if (_loading) {
      return AlertDialog(
        key: const Key('taxonomy-dialog'),
        title: const Text('赛道与目标'),
        content: const SizedBox(height: 120, child: Center(child: Text('加载中…'))),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(null), child: const Text('取消')),
        ],
      );
    }
    final settings = _buildSettings();
    final errors = settings.validate();
    final (rowErrors, globalErrors) = _splitErrors(errors);
    final allocation = buildTagAllocations(_holdings, totalMarketValue: _total, settings: settings);
    final actualById = {for (final a in allocation) a.tagId: a};
    final sum = _targetSum();
    final over = sum > 100 + _kEps;
    final visible = _visibleHoldings;
    // 批量下拉的当前值必须仍存在于条目中（标签被删 / 改名后 key 变化 → 回落未选）。
    final bulkValue = (_bulkKey != null && _tags.any((r) => r.key == _bulkKey)) ? _bulkKey : null;

    return Dialog(
      key: const Key('taxonomy-dialog'),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '赛道与目标',
                      key: const Key('taxonomy-title'),
                      style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: _saving ? null : () => Navigator.of(context).pop(null),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                '给持仓按赛道（标签）归类并设定目标占比，超出 / 低于目标的偏离会显示在组合页健康度里；'
                '仅用于展示与提示，不构成买卖指令。',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                key: const Key('taxonomy-scroll'),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      key: const Key('taxonomy-toolbar'),
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('taxonomy-add-tag'),
                          onPressed: _saving ? null : _addTag,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('新增标签'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('taxonomy-suggest'),
                          onPressed: (_saving || _holdings.isEmpty) ? null : _suggest,
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: const Text('从已绑定指数生成候选'),
                        ),
                      ],
                    ),
                    if (_suggestNote != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _suggestNote!,
                          key: const Key('taxonomy-suggest-note'),
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (_tags.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          '还没有标签：点「新增标签」或「从已绑定指数生成候选」。',
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    for (var i = 0; i < _tags.length; i++)
                      _TagRowEditor(
                        key: ObjectKey(_tags[i]),
                        row: _tags[i],
                        index: i,
                        defaultTolerance: _loaded.tolerancePp,
                        actual: () {
                          final id = settings.tags.length > i ? settings.tags[i].id : '';
                          final a = actualById[id];
                          if (a == null) return '实际 —';
                          return '实际 ${(a.actualPct).toStringAsFixed(1)}%';
                        }(),
                        narrow: narrow,
                        enabled: !_saving,
                        rowErrors: rowErrors[i] ?? const [],
                        onChanged: () => setState(() {
                          _saveError = null;
                          _suggestNote = null;
                        }),
                        onNameChanged: () => setState(() {
                          _nameTouched.add(_tags[i].key);
                          _saveError = null;
                        }),
                        onRemove: () => _removeTag(i),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '持仓归类',
                            style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SizedBox(
                          width: 220,
                          child: TextField(
                            key: const Key('taxonomy-search'),
                            enabled: !_saving,
                            decoration: const InputDecoration(
                              labelText: '搜索代码 / 名称',
                              isDense: true,
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.search, size: 18),
                            ),
                            onChanged: (v) => setState(() => _query = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (_holdings.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '当前无持仓，无需归类。',
                          key: const Key('taxonomy-no-holdings'),
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      )
                    else ...[
                      Wrap(
                        key: const Key('taxonomy-bulk-bar'),
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 170,
                            child: DropdownButtonFormField<String>(
                              key: const Key('taxonomy-bulk-tag'),
                              initialValue: bulkValue,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '批量设为',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (final r in _tags) _dropItem(r.key, _labelOf(r)),
                                const DropdownMenuItem<String>(
                                  value: '',
                                  child: Text(kUnclassifiedTagName, overflow: TextOverflow.ellipsis),
                                ),
                              ],
                              onChanged: _saving
                                  ? null
                                  : (v) => setState(() {
                                        _bulkKey = v;
                                        _saveError = null;
                                      }),
                            ),
                          ),
                          OutlinedButton(
                            key: const Key('taxonomy-bulk-apply'),
                            onPressed: (_saving || bulkValue == null || visible.isEmpty) ? null : _applyBulk,
                            child: Text(_picked.isEmpty ? '应用到当前列表' : '应用到选中（${_picked.length}）'),
                          ),
                          Text(
                            _picked.isEmpty ? '未勾选时作用于筛选出的全部行' : '只作用于勾选的行',
                            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: visible.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                child: Text(
                                  '没有匹配「${_query.trim()}」的持仓。',
                                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              )
                            : ListView.builder(
                                key: const Key('taxonomy-holdings'),
                                shrinkWrap: true,
                                itemCount: visible.length,
                                itemBuilder: (_, i) {
                                  final h = visible[i];
                                  return _HoldingAssignRow(
                                    key: ValueKey('taxonomy-row-${h.code}'),
                                    holding: h,
                                    tags: _tags,
                                    selectedKey: _assignments[h.code],
                                    picked: _picked.contains(h.code),
                                    enabled: !_saving,
                                    onPick: (v) => setState(() {
                                      if (v) {
                                        _picked.add(h.code);
                                      } else {
                                        _picked.remove(h.code);
                                      }
                                    }),
                                    onAssign: (k) => setState(() {
                                      if (k.isEmpty) {
                                        _assignments.remove(h.code);
                                      } else {
                                        _assignments[h.code] = k;
                                      }
                                      _saveError = null;
                                    }),
                                  );
                                },
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    over
                        ? '目标合计 ${sum.toStringAsFixed(1)}% · 超出 ${(sum - 100).toStringAsFixed(1)} 个百分点'
                        : '目标合计 ${sum.toStringAsFixed(1)}% · 余量 ${(100 - sum).clamp(0, 100).toStringAsFixed(1)}%',
                    key: const Key('taxonomy-total'),
                    style: tt.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: over ? cs.error : null,
                    ),
                  ),
                  Text(
                    '默认容差 ${_loaded.tolerancePp.toStringAsFixed(1)} 个百分点',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (globalErrors.isNotEmpty || _saveError != null)
              _buildErrorBox(tt, cs, [
                ?_saveError,
                ...globalErrors,
              ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: const Key('taxonomy-cancel'),
                    onPressed: _saving ? null : () => Navigator.of(context).pop(null),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('taxonomy-save'),
                    onPressed: (_saving || !_canSave) ? null : _save,
                    child: Text(_saving ? '保存中…' : '保存'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _labelOf(_TagRow r) {
    final n = r.nameCtrl.text.trim();
    return n.isEmpty ? '（未命名）' : n;
  }

  static DropdownMenuItem<String> _dropItem(String value, String label) => DropdownMenuItem<String>(
        value: value,
        child: Text(label, overflow: TextOverflow.ellipsis),
      );

  Widget _buildErrorBox(TextTheme tt, ColorScheme cs, List<String> lines) {
    return Container(
      key: const Key('taxonomy-errors'),
      margin: const EdgeInsets.fromLTRB(20, 2, 20, 0),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final e in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, size: 14, color: cs.onErrorContainer),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      e,
                      style: tt.bodySmall?.copyWith(color: cs.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 标签行编辑器：名称 / 目标% / 容差 / 实际% / 删除 + 行内错误。
class _TagRowEditor extends StatelessWidget {
  const _TagRowEditor({
    super.key,
    required this.row,
    required this.index,
    required this.defaultTolerance,
    required this.actual,
    required this.narrow,
    required this.enabled,
    required this.rowErrors,
    required this.onChanged,
    required this.onNameChanged,
    required this.onRemove,
  });

  final _TagRow row;
  final int index;
  final double defaultTolerance;
  final String actual;
  final bool narrow;
  final bool enabled;
  final List<String> rowErrors;
  final VoidCallback onChanged;
  final VoidCallback onNameChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    final nameField = SizedBox(
      width: narrow ? 320 : 190,
      child: TextField(
        key: Key('taxonomy-tag-name-$index'),
        controller: row.nameCtrl,
        enabled: enabled,
        decoration: const InputDecoration(
          labelText: '标签名称',
          hintText: '如：宽基 / 医药 / 消费',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        onChanged: (_) {
          onNameChanged();
          onChanged();
        },
      ),
    );
    final targetField = SizedBox(
      width: 110,
      child: TextField(
        key: Key('taxonomy-tag-target-$index'),
        controller: row.targetCtrl,
        enabled: enabled,
        decoration: const InputDecoration(
          labelText: '目标%',
          hintText: '留空=未设',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => onChanged(),
      ),
    );
    final tolField = SizedBox(
      width: 120,
      child: TextField(
        key: Key('taxonomy-tag-tol-$index'),
        controller: row.tolCtrl,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: '容差pp',
          hintText: '默认 ${defaultTolerance.toStringAsFixed(1)}',
          isDense: true,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => onChanged(),
      ),
    );
    final actualText = Text(
      actual,
      key: Key('taxonomy-tag-actual-$index'),
      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
    );
    final deleteBtn = IconButton(
      key: Key('taxonomy-tag-delete-$index'),
      tooltip: '删除标签',
      onPressed: enabled ? onRemove : null,
      icon: const Icon(Icons.delete_outline, size: 18),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (narrow)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    nameField,
                    const Spacer(),
                    deleteBtn,
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [targetField, tolField, actualText],
                ),
              ],
            )
          else
            Row(
              children: [
                nameField,
                const SizedBox(width: 8),
                targetField,
                const SizedBox(width: 8),
                tolField,
                const SizedBox(width: 10),
                actualText,
                const Spacer(),
                deleteBtn,
              ],
            ),
          for (final e in rowErrors)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                e,
                key: Key('taxonomy-tag-error-$index'),
                style: tt.bodySmall?.copyWith(color: cs.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// 持仓归类行：勾选 / 代码 名称 / 市值 / 下拉（未分类 + 各标签）。
class _HoldingAssignRow extends StatelessWidget {
  const _HoldingAssignRow({
    super.key,
    required this.holding,
    required this.tags,
    required this.selectedKey,
    required this.picked,
    required this.enabled,
    required this.onPick,
    required this.onAssign,
  });

  final HoldingRow holding;
  final List<_TagRow> tags;
  final String? selectedKey;
  final bool picked;
  final bool enabled;
  final ValueChanged<bool> onPick;
  final ValueChanged<String> onAssign;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    // 下拉的 value 必须存在于 items：未分类用 ''。
    String normKey(String? k) {
      if (k == null) return '';
      for (final r in tags) {
        if (r.key == k) return k;
      }
      return '';
    }

    final labels = <MapEntry<String, String>>[
      const MapEntry('', kUnclassifiedTagName),
      for (final r in tags)
        MapEntry(r.key, r.nameCtrl.text.trim().isEmpty ? '（未命名）' : r.nameCtrl.text.trim()),
    ];
    final val = normKey(selectedKey);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Checkbox(
            key: Key('taxonomy-pick-${holding.code}'),
            value: picked,
            onChanged: enabled ? (v) => onPick(v ?? false) : null,
          ),
          Expanded(
            child: Text(
              '${holding.code} ${holding.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.bodyMedium,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            fmtMoney(holding.marketValue),
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 150,
            child: DropdownButtonFormField<String>(
              key: Key('taxonomy-assign-${holding.code}'),
              initialValue: val,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
              items: [
                for (final e in labels)
                  DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: enabled ? (v) => onAssign(v ?? '') : null,
            ),
          ),
        ],
      ),
    );
  }
}
