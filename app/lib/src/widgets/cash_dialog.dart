// v0.10-cash-position 任务 2.2：现金余额手工快照弹窗（`CashDialog` / `showCashDialog`）。
//
// 需求 3.4 / 3.5（.kiro/specs/v0.10-cash-position）：
// - 顶部「数据截至」日期输入（Key('cash-asof')，默认今天 + 「今天」快捷），格式 YYYY-MM-DD；
// - 明细行 = 名称 / 类型下拉（4 个 CashKind 中文标签）/ 金额 / 备注（可选）/ 删除；宽窗单行，
//   窄窗分行且每项有界宽（不溢出）；
// - 「加一条」（Key('cash-add-item')）、「清空现金设置」（Key('cash-clear')，二次确认后清空并关闭）；
// - 底部实时「现金合计 ¥X」与错误列表；有错误时保存（Key('cash-save')）禁用；
// - 保存调用 AppController.saveCashSettings：成功关闭弹窗并用返回文案 showTopToast；失败保留弹窗
//   与输入并显示中文错误；取消不写入任何改动；不触发同步 / 计算 / 备份（控制器保证）。
//
// 口径：现金是手工快照，只用于组合页的「含现金总资产 / 仓位比例」，不参与收益、回测与决策。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';

/// 打开现金余额弹窗。返回保存 / 清空成功后给界面用的顶部提示文案（取消返回 null）；
/// 调用方拿到后用 `showTopToast(context, msg)` 显示。
///
/// 不在弹窗内部直接弹 toast 的原因：弹窗关闭时它所在的路由树随卸载，
/// 紧跟着插入的提示会在同一帧被带走或被关闭动画遮住；由宿主在弹窗 Future 完成后显示最稳妥。
Future<String?> showCashDialog(BuildContext context, AppController controller, {DateTime? today}) {
  return showDialog<String>(
    context: context,
    builder: (_) => CashDialog(controller: controller, today: today),
  );
}

class CashDialog extends StatefulWidget {
  const CashDialog({super.key, required this.controller, this.today});

  final AppController controller;

  /// 覆盖「今天」（仅测试用：固定校验日期与默认日期）。
  final DateTime? today;

  @override
  State<CashDialog> createState() => _CashDialogState();
}

class _CashDialogState extends State<CashDialog> {
  final TextEditingController _asOf = TextEditingController();
  final List<_CashRow> _rows = [];

  /// 最近一次从库里读到的整份设置（保留 note / updatedAt；未改动时保存沿用）。
  CashSettings _loaded = CashSettings.empty;

  bool _loading = true;
  bool _saving = false;
  /// 用户改过金额 / 点过保存 / 删过行后，金额留空才在错误区亮红。
  bool _missingAmountEdited = false;

  /// 用户改过名称后，「名称为空」才在错误区亮红（新建空行时不提前报错）。
  bool _nameEdited = false;
  String? _saveError;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  /// 「今天」：优先用宿主传入的 [today]（测试可固定），否则取本地日期。
  String get _today {
    final n = widget.today ?? DateTime.now();
    String p(int v) => v.toString().padLeft(2, '0');
    return '${n.year}-${p(n.month)}-${p(n.day)}';
  }

  Future<void> _prefill() async {
    CashSettings loaded;
    try {
      loaded = await widget.controller.loadCashSettings();
    } catch (_) {
      loaded = CashSettings.empty;
    }
    if (!mounted) return;
    _loaded = loaded;
    if (loaded.items.isNotEmpty) {
      _asOf.text = loaded.asOf ?? '';
      for (final it in loaded.items) {
        _rows.add(_CashRow.fromItem(it, _nextSeq()));
      }
    } else {
      _asOf.text = _today;
      // 新建且无配置：默认给一条空行，省一步「加一条」。
      _rows.add(_CashRow.blank(_nextSeq()));
    }
    setState(() => _loading = false);
  }

  int _nextSeq() => ++_seq;

  @override
  void dispose() {
    _asOf.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  CashSettings _buildSettings() {
    final items = <CashItem>[];
    for (final r in _rows) {
      final amount = _parseAmount(r.amount.text);
      items.add(CashItem(
        id: r.id,
        label: r.label.text,
        kind: r.kind,
        // 无法解析的金额用 NaN 交给模型校验报错（不允许悄悄按 0 保存）。
        amount: amount ?? double.nan,
        note: r.note.text,
      ));
    }
    return CashSettings(
      version: kCashSettingsVersion,
      asOf: _asOf.text,
      items: items,
      note: _loaded.note,
      updatedAt: _loaded.updatedAt,
    ).normalized();
  }

  /// 解析金额输入：允许千分位逗号与空格；空串按空行处理（由 [_displayErrors] 拦下）。
  static double? _parseAmount(String raw) {
    final t = raw.trim().replaceAll(',', '').replaceAll('，', '').replaceAll(' ', '');
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  /// 实时校验：返回展示给用户的错误列表。
  ///
  /// 金额留空 / 非数字在模型里用 NaN 表示，模型校验会报「金额必须是不小于 0 的数字」；
  /// 但用户在填名称 / 改日期（尚未填金额）时不应立刻亮红，因此这类错误只在用户动过金额、
  /// 删过行或点过保存后才展示；保存按钮在金额留空时**始终禁用**（见 [_canSave]）。
  List<String> _displayErrors(CashSettings s) {
    final errs = <String>[];
    final amountErrs = <String>[];
    for (final e in _modelErrors(s)) {
      (e.contains('金额必须是不小于 0 的数字') ? amountErrs : errs).add(e);
    }
    if (_missingAmountEdited) {
      final blanks = <String>[
        for (var i = 0; i < _rows.length; i++)
          if (_isBlankAmount(i)) '第 ${i + 1} 条现金明细的金额必须是不小于 0 的数字',
      ];
      errs.addAll(blanks);
    }
    if (!_nameEdited) {
      errs.removeWhere((e) => e.contains('的名称不能为空'));
    }
    // 非空但非数字 / 负数的输入：立即展示（这是用户明确输入的内容）。
    return <String>[...errs, ...amountErrs];
  }

  /// 模型校验（留空金额替换为 0 的探针执行；金额类错误由调用方按需补充）。
  List<String> _modelErrors(CashSettings s) {
    final probe = CashSettings(
      version: s.version,
      asOf: s.asOf,
      items: [
        for (var i = 0; i < s.items.length; i++)
          CashItem(
            id: s.items[i].id,
            label: s.items[i].label,
            kind: s.items[i].kind,
            amount: _isBlankAmount(i) ? 0 : s.items[i].amount,
            note: s.items[i].note,
          ),
      ],
      note: s.note,
      updatedAt: s.updatedAt,
    );
    return probe.validate(today: _today);
  }

  bool _isBlankAmount(int i) => _parseAmount(_rows[i].amount.text) == null;

  bool get _hasAnyConfig => _loaded.hasCash || _rows.any((r) => r.hasContent);
  bool get _canSave => _buildSettings().validate(today: _today).isEmpty;

  void _addRow() {
    setState(() {
      _rows.add(_CashRow.blank(_nextSeq()));
    });
  }

  void _removeRow(int index) {
    setState(() {
      final r = _rows.removeAt(index);
      r.dispose();
      _saveError = null;
      _missingAmountEdited = false;
    });
  }

  Future<void> _save(List<String> errors) async {
    if (_saving) return;
    if (errors.isNotEmpty) {
      setState(() => _missingAmountEdited = true);
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final settings = _buildSettings();
    try {
      final msg = await widget.controller.saveCashSettings(settings);
      if (!mounted) return;
      _closeWithToast(msg);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = e is ArgumentError ? '${e.message}' : '保存失败：${fmtError(e)}';
      });
    }
  }

  /// 成功保存 / 清空后：关闭弹窗并用控制器返回的文案显示顶部 toast。
  ///
  /// 做法与 `data_page.dart::_confirmRestore` 等既有弹窗一致：把文案交给宿主（经
  /// [showCashDialog] 的 Future 返回值）在弹窗关闭后显示，避免「刚插入的 toast 被弹窗路由
  /// 卸载一起带走」。返回值为 toast 文案（已清空 / 保存失败返回 null）。
  void _closeWithToast(String msg) {
    if (!mounted) return;
    Navigator.of(context).pop(msg);
  }

  Future<void> _clear() async {
    if (_saving) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空现金设置？'),
        content: const Text(
          '清空后组合页将回到「场内持仓」口径：不再显示含现金总资产与仓位比例卡片。\n'
          '已录入的现金明细会被删除，可再次录入恢复；此操作不影响交易流水与其他设置。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(
            key: const ValueKey('cash-clear-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final msg = await widget.controller.saveCashSettings(CashSettings.empty);
      if (!mounted) return;
      _closeWithToast(msg);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = e is ArgumentError ? '${e.message}' : '清空失败：${fmtError(e)}';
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
        key: const Key('cash-dialog'),
        title: const Text('现金余额与仓位比例'),
        content: const SizedBox(
          height: 120,
          child: Center(child: Text('加载中…')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(null), child: const Text('取消')),
        ],
      );
    }
    final settings = _buildSettings();
    final errors = _displayErrors(settings);
    // 展示错误列表（模型校验 + 金额留空仅在动过金额 / 点保存后亮红）；
    // 保存按钮另用 _canSave（模型校验含留空金额，始终禁用）。
    final showErrors = errors.isNotEmpty;
    final total = _rows.fold<double>(0, (s, r) => s + (_parseAmount(r.amount.text) ?? 0));

    return Dialog(
      key: const Key('cash-dialog'),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 760,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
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
                      '现金余额与仓位比例',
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
                '现金余额是你手工录入的快照，只用于计算含现金总资产与仓位比例；'
                '不参与收益、回测和决策，也不会自动随交易变化。',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      key: const Key('cash-asof'),
                      controller: _asOf,
                      enabled: !_saving,
                      decoration: const InputDecoration(
                        labelText: '数据截至（YYYY-MM-DD）',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {
                                          _missingAmountEdited = false;
                        _saveError = null;
                      }),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('cash-asof-today'),
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                                                      _asOf.text = _today;
                              _saveError = null;
                            }),
                    child: const Text('今天'),
                  ),
                  Text(
                    '今天 $_today',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          '暂无现金明细：点「加一条」录入活期、货币基金或手头现金。',
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    for (var i = 0; i < _rows.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _CashRowEditor(
                          key: ObjectKey(_rows[i]),
                          row: _rows[i],
                          index: i,
                          narrow: narrow,
                          enabled: !_saving,
                          onChanged: () => setState(() {
                            _saveError = null;
                          }),
                          onAmountEdited: () => setState(() {
                            _missingAmountEdited = true;
                            _saveError = null;
                          }),
                          onNameEdited: () => setState(() {
                            _nameEdited = true;
                            _missingAmountEdited = false;
                            _saveError = null;
                          }),
                          onRemove: () => _removeRow(i),
                        ),
                      ),
                    if (_rows.length >= kCashMaxItems)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '已达上限 $kCashMaxItems 条',
                          style: tt.bodySmall?.copyWith(color: cs.error),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    key: const Key('cash-add-item'),
                    onPressed: _saving ? null : _addRow,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('加一条'),
                  ),
                  TextButton.icon(
                    key: const Key('cash-clear'),
                    onPressed: (_saving || !_hasAnyConfig) ? null : _clear,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('清空现金设置'),
                  ),
                  Text(
                    '现金合计 ${fmtMoney(total)}',
                    key: const Key('cash-total'),
                    style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (showErrors || _saveError != null) _buildErrorBox(tt, cs, errors),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(null),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('cash-save'),
                    onPressed: (_saving || !_canSave) ? null : () => _save(errors),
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

  Widget _buildErrorBox(TextTheme tt, ColorScheme cs, List<String> errors) {
    final lines = <String>[
      ?_saveError,
      ...errors,
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const Key('cash-errors'),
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

/// 弹窗内一行的可变状态（文本控制器 + 类型 + 稳定 id）。
class _CashRow {
  _CashRow({
    required this.id,
    required this.label,
    required this.amount,
    required this.note,
    required this.kind,
  });

  factory _CashRow.blank(int seq) => _CashRow(
        id: 'cash-new-$seq',
        label: TextEditingController(),
        amount: TextEditingController(),
        note: TextEditingController(),
        kind: CashKind.bank,
      );

  factory _CashRow.fromItem(CashItem it, int seq) => _CashRow(
        id: it.id,
        label: TextEditingController(text: it.label),
        amount: TextEditingController(text: _fmtAmountInput(it.amount)),
        note: TextEditingController(text: it.note ?? ''),
        kind: it.kind,
      );

  final String id;
  final TextEditingController label;
  final TextEditingController amount;
  final TextEditingController note;
  CashKind kind;

  bool get hasContent =>
      label.text.trim().isNotEmpty || amount.text.trim().isNotEmpty || note.text.trim().isNotEmpty;

  void dispose() {
    label.dispose();
    amount.dispose();
    note.dispose();
  }

  /// 金额回填：整数不带 `.0`，小数保留原值（去掉多余尾零）。
  static String _fmtAmountInput(double v) {
    if (!v.isFinite) return '';
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toString();
  }
}

class _CashRowEditor extends StatelessWidget {
  const _CashRowEditor({
    super.key,
    required this.row,
    required this.index,
    required this.narrow,
    required this.enabled,
    required this.onChanged,
    required this.onNameEdited,
    required this.onAmountEdited,
    required this.onRemove,
  });

  final _CashRow row;
  final int index;
  final bool narrow;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onNameEdited;
  final VoidCallback onAmountEdited;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final labelField = SizedBox(
      width: narrow ? 150 : 150,
      child: TextField(
        key: Key('cash-label-$index'),
        controller: row.label,
        enabled: enabled,
        decoration: const InputDecoration(
          labelText: '名称',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => onNameEdited(),
      ),
    );
    final kindField = SizedBox(
      width: 140,
      child: DropdownButtonFormField<CashKind>(
        key: Key('cash-kind-$index'),
        initialValue: row.kind,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: '类型',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        items: [
          for (final k in CashKind.values)
            DropdownMenuItem<CashKind>(
              value: k,
              child: Text(k.label, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: enabled
            ? (v) {
                if (v == null) return;
                row.kind = v;
                onChanged();
              }
            : null,
      ),
    );
    final amountField = SizedBox(
      width: 130,
      child: TextField(
        key: Key('cash-amount-$index'),
        controller: row.amount,
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: '金额（元）',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        // 改过金额后，留空 / 非法金额才在错误区亮红。
        onChanged: (_) => onAmountEdited(),
      ),
    );
    final noteField = SizedBox(
      width: narrow ? double.infinity : 150,
      child: TextField(
        key: Key('cash-note-$index'),
        controller: row.note,
        enabled: enabled,
        decoration: const InputDecoration(
          labelText: '备注（可选）',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => onChanged(),
      ),
    );
    final removeBtn = IconButton(
      key: Key('cash-remove-$index'),
      tooltip: '删除这一条',
      onPressed: enabled ? onRemove : null,
      icon: const Icon(Icons.delete_outline, size: 20),
    );

    if (narrow) {
      // 窄屏：两行有界宽，第二行「备注 + 删除」；备注用 Expanded 不超宽。
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [labelField, kindField, amountField, removeBtn],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: noteField),
            ],
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        labelField,
        const SizedBox(width: 6),
        kindField,
        const SizedBox(width: 6),
        amountField,
        const SizedBox(width: 6),
        Expanded(child: noteField),
        const SizedBox(width: 2),
        removeBtn,
      ],
    );
  }
}
