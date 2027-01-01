// 「记一笔」弹窗（v0.7 记录成交一笔）。
//
// 两个入口共用本组件：
//  - 决策明细 →「已按此单成交」：通过 [preset] 带入方向 / 数量 / 参考价 / 代码 / 名称；
//  - 数据管理 →「记一笔」：空表单进入。
//
// 职责：表单字段 + 校验 + 三步确认（语义查重 / 金额为 0 / 手工金额与 数量×价格 差异过大）→
// 调 [AppController.addManualTrade]（写库 + 失效 + 重算），成功后把 [ManualTradeResult]
// 通过 Navigator.pop 返回给调用方发顶部提示；失败时留在弹窗里显示原因。

import 'dart:async';

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../decision_summary.dart';
import '../format.dart';

/// 方向选项（常用五类 + 其他；配股 / 折算不在手工记账里单独列出）。
const List<TradeClass> kManualTradeClassOptions = [
  TradeClass.buy,
  TradeClass.sell,
  TradeClass.cashDividend,
  TradeClass.dividendTax,
  TradeClass.shareBonus,
  TradeClass.other,
];

/// 方向在记账表单里的中文名。
String manualClassLabel(TradeClass c) => switch (c) {
      TradeClass.buy => '买入',
      TradeClass.sell => '卖出',
      TradeClass.cashDividend => '股息入账',
      TradeClass.dividendTax => '红利税',
      TradeClass.shareBonus => '送转股',
      TradeClass.rightsIssue => '配股',
      TradeClass.shareConvert => '折算',
      TradeClass.other => '其他',
    };

class ManualTradeDialog extends StatefulWidget {
  const ManualTradeDialog({
    super.key,
    required this.controller,
    this.preset,
    this.initialCode,
    this.initialName,
    this.initial,
  });

  final AppController controller;

  /// 决策明细「已按此单成交」带入的内容。
  final DecisionSummary? preset;

  /// 从数据管理带代码进入（可选）。
  final String? initialCode;
  final String? initialName;

  /// 编辑态（v1.0 需求 7.4）：预填这条手工记录；非空时保存走 [AppController.updateManualTrade]。
  final FactTrade? initial;

  @override
  State<ManualTradeDialog> createState() => _ManualTradeDialogState();
}

class _ManualTradeDialogState extends State<ManualTradeDialog> {
  final _dateCtl = TextEditingController();
  final _codeCtl = TextEditingController();
  final _qtyCtl = TextEditingController();
  final _priceCtl = TextEditingController();
  final _amountCtl = TextEditingController();
  final _feeCtl = TextEditingController();
  final _stampCtl = TextEditingController();
  final _transferCtl = TextEditingController();
  final _holderCtl = TextEditingController();
  final _channelCtl = TextEditingController();
  final _remarkCtl = TextEditingController();

  TradeClass _cls = TradeClass.buy;
  String _name = '';
  String _nameCode = '';
  bool _dateEdited = false;
  bool _holderTouched = false;
  bool _channelTouched = false;
  bool _saving = false;
  String? _formError;
  Map<String, String> _fieldErrors = {};

  // 代码在线搜索
  Timer? _debounce;
  int _seq = 0;
  bool _searchLoading = false;
  String? _searchError;
  List<SymbolSuggestion> _results = [];

  /// 行情窗口起点（早于此日期只提示不阻断）。
  static const String _historyWindowStart = '2019-05-01';

  bool get _qtyLocked => _cls == TradeClass.cashDividend || _cls == TradeClass.dividendTax;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final p = widget.preset;
    final init = widget.initial;
    if (init != null) {
      // 编辑态：按原记录预填（不覆盖用户改过的字段）。
      _cls = TradeClass.values.firstWhere((c) => c.name == init.tradeClass, orElse: () => TradeClass.other);
      _dateCtl.text = init.date;
      _codeCtl.text = init.code;
      _name = init.name ?? '';
      _nameCode = init.code;
      _dateEdited = true;
      _holderTouched = true;
      _channelTouched = true;
      if (_qtyLocked) {
        _qtyCtl.text = '0';
      } else if (_cls == TradeClass.buy || _cls == TradeClass.sell) {
        _qtyCtl.text = _numText(init.qty.abs());
      } else {
        _qtyCtl.text = _numText(init.qty);
      }
      if (init.price != null && init.price != 0) _priceCtl.text = _numText(init.price!);
      if (init.amount != 0) {
        _amountCtl.text = _numText(_cls == TradeClass.other ? init.amount : init.amount.abs());
      }
      if ((init.fee ?? 0) != 0) _feeCtl.text = _numText(init.fee!);
      if ((init.stampTax ?? 0) != 0) _stampCtl.text = _numText(init.stampTax!);
      if ((init.transferFee ?? 0) != 0) _transferCtl.text = _numText(init.transferFee!);
      _holderCtl.text = init.holder ?? '';
      _channelCtl.text = init.channel ?? '';
      _remarkCtl.text = init.remark ?? '';
    } else if (p != null) {
      _cls = p.kind == ActionKind.sell ? TradeClass.sell : TradeClass.buy;
      if (p.qty != null && p.qty! > 0) _qtyCtl.text = _numText(p.qty!);
      if (p.refPrice != null) _priceCtl.text = p.refPrice!.toStringAsFixed(3);
      _codeCtl.text = p.code;
      _name = p.name;
      _nameCode = p.code.trim().toUpperCase();
    } else {
      final code = (widget.initialCode ?? '').trim().toUpperCase();
      if (code.isNotEmpty) {
        _codeCtl.text = code;
        _name = widget.initialName ?? '';
        _nameCode = code;
      }
    }
    _dateCtl.text = _editing ? _dateCtl.text : _today();
    if (!_editing) _initDefaults();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [
      _dateCtl,
      _codeCtl,
      _qtyCtl,
      _priceCtl,
      _amountCtl,
      _feeCtl,
      _stampCtl,
      _transferCtl,
      _holderCtl,
      _channelCtl,
      _remarkCtl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _today() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}-${two(n.month)}-${two(n.day)}';
  }

  static String _numText(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  /// 初始默认值：日期 = 最近交易日；持有人 / 渠道沿用该代码最近一条流水。
  Future<void> _initDefaults() async {
    try {
      final d = await widget.controller.defaultTradeDate();
      if (mounted && !_dateEdited) _dateCtl.text = d;
    } catch (_) {}
    final code = _codeCtl.text.trim();
    if (code.isNotEmpty) await _fillHolderChannel(code);
  }

  Future<void> _fillHolderChannel(String code) async {
    try {
      final hc = await widget.controller.lastHolderChannel(code);
      if (!mounted) return;
      if (!_holderTouched && _holderCtl.text.trim().isEmpty) _holderCtl.text = hc.holder;
      if (!_channelTouched && _channelCtl.text.trim().isEmpty) _channelCtl.text = hc.channel;
    } catch (_) {
      // 默认值读取失败不阻断记账
    }
  }

  double? _parseNum(TextEditingController c) {
    final t = c.text.trim().replaceAll(',', '').replaceAll('¥', '').replaceAll('￥', '');
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  String get _currentName {
    final code = _codeCtl.text.trim().toUpperCase();
    return code == _nameCode ? _name : '';
  }

  // ---------------------------------------------------------------------------
  // 代码在线搜索
  // ---------------------------------------------------------------------------

  void _onCodeChanged(String v) {
    final q = v.trim();
    _debounce?.cancel();
    if (q.isEmpty) {
      _seq++;
      setState(() {
        _results = [];
        _searchError = null;
        _searchLoading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () => _search(q));
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    setState(() {
      _searchLoading = true;
      _searchError = null;
    });
    try {
      final list = await widget.controller.searchSymbols(q);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = list.take(6).toList();
        _searchLoading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = [];
        _searchLoading = false;
        _searchError = '在线搜索不可用（${fmtError(e)}），可直接输入代码后继续';
      });
    }
  }

  void _pickSuggestion(SymbolSuggestion s) {
    setState(() {
      _codeCtl.text = s.code;
      _name = s.name;
      _nameCode = s.code;
      _results = [];
      _searchError = null;
    });
    _fillHolderChannel(s.code);
  }

  // ---------------------------------------------------------------------------
  // 校验与保存
  // ---------------------------------------------------------------------------

  Map<String, String> _validate() {
    final errs = <String, String>{};
    final date = _dateCtl.text.trim();
    final dt = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ? DateTime.tryParse(date) : null;
    if (dt == null) {
      errs['date'] = '日期格式应为 YYYY-MM-DD';
    } else {
      final n = DateTime.now();
      if (dt.isAfter(DateTime(n.year, n.month, n.day))) {
        errs['date'] = '日期不能晚于今天';
      }
    }
    if (_codeCtl.text.trim().isEmpty) errs['code'] = '请填写代码（可输入代码 / 名称在线搜索）';

    if (!_qtyLocked) {
      final qty = _parseNum(_qtyCtl);
      if (qty == null) {
        errs['qty'] = _cls == TradeClass.other ? '数量请填数字（可填 0）' : '请填写数量';
      } else if (_cls == TradeClass.buy || _cls == TradeClass.sell) {
        if (qty <= 0) {
          errs['qty'] = '${manualClassLabel(_cls)}数量必须大于 0';
        } else if (qty != qty.roundToDouble()) {
          errs['qty'] = '${manualClassLabel(_cls)}数量必须是整数股';
        }
      } else if (_cls == TradeClass.shareBonus && qty <= 0) {
        errs['qty'] = '送转股数量必须大于 0';
      } else if (_cls == TradeClass.other && qty == 0 && (_parseNum(_amountCtl) ?? 0) == 0) {
        // 其他方向：数量与金额都为 0 没有意义，但允许保存（仅提醒）
      }
    }
    final price = _parseNum(_priceCtl);
    if ((_cls == TradeClass.buy || _cls == TradeClass.sell) && price == null) {
      errs['price'] = '请填写成交价';
    } else if (price != null && price < 0) {
      errs['price'] = '成交价不能为负数';
    }
    final amt = _parseNum(_amountCtl);
    if (amt != null) {
      if (_cls == TradeClass.other) {
        // 其他：带符号原值（正 = 收到、负 = 付出）
      } else if (amt < 0) {
        errs['amount'] = '金额请填正数（正负号由方向自动套用）';
      }
    }
    if ((_parseNum(_feeCtl) ?? 0) < 0 || (_parseNum(_stampCtl) ?? 0) < 0 || (_parseNum(_transferCtl) ?? 0) < 0) {
      errs['fee'] = '费用不能为负数';
    }
    return errs;
  }

  Future<bool?> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String okLabel,
    required String cancelLabel,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 420, child: Text(body)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(cancelLabel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(okLabel)),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final errs = _validate();
    if (errs.isNotEmpty) {
      setState(() {
        _fieldErrors = errs;
        _formError = errs.values.first;
      });
      return;
    }
    setState(() {
      _fieldErrors = {};
      _formError = null;
      _saving = true;
    });
    try {
      final date = _dateCtl.text.trim();
      final code = _codeCtl.text.trim().toUpperCase();
      final name = _currentName;
      final price = _parseNum(_priceCtl) ?? 0;
      final fee = _parseNum(_feeCtl) ?? 0;
      final stamp = _parseNum(_stampCtl) ?? 0;
      final transfer = _parseNum(_transferCtl) ?? 0;
      final amtIn = _parseNum(_amountCtl);
      final qtyIn = _qtyLocked ? 0.0 : (_parseNum(_qtyCtl) ?? 0.0);
      final signedQty = manualTradeQty(_cls, qtyIn);
      final signedAmount = manualTradeAmount(
        tradeClass: _cls,
        qty: qtyIn,
        price: price,
        amount: amtIn,
        fee: fee,
        stampTax: stamp,
        transferFee: transfer,
      );
      final isTrade = _cls == TradeClass.buy || _cls == TradeClass.sell;

      // ① 语义查重：看起来已有一笔相同记录 → 可选「仍要新增」（编辑态排除被编辑的这一条自身）
      final allDuplicates = await widget.controller.findDuplicateTrades(
        date: date,
        code: code,
        tradeClass: _cls,
        qty: signedQty,
        amount: signedAmount,
      );
      final dups = widget.initial == null
          ? allDuplicates
          : allDuplicates.where((d) => d.trade.id != widget.initial!.id).toList();
      if (!mounted) return;
      if (dups.isNotEmpty) {
        final desc = dups.take(3).map((d) => d.describe).join('；');
        final go = await _confirm(
          context,
          title: '看起来已有一笔相同记录',
          body: '来源：$desc\n（同日期、同代码、同方向，数量与金额一致）\n\n确定还要再记一笔吗？',
          okLabel: '仍要新增',
          cancelLabel: '取消',
        );
        if (go != true) {
          if (mounted) setState(() => _saving = false);
          return;
        }
      }

      // ② 买 / 卖金额为 0 → 提示确认一次
      if (!mounted) return;
      if (isTrade && signedAmount == 0) {
        final go = await _confirm(
          context,
          title: '金额为 0',
          body: '这笔${manualClassLabel(_cls)}的金额是 ¥0，将不会影响现金。确定继续保存吗？',
          okLabel: '仍然保存',
          cancelLabel: '返回修改',
        );
        if (go != true) {
          if (mounted) setState(() => _saving = false);
          return;
        }
      }

      // ③ 手工填写金额与「数量 × 成交价 ± 费用」差异 > 5% 且 > 1 元 → 确认一次
      if (!mounted) return;
      if (isTrade && amtIn != null && amtIn.abs() > 0) {
        final auto = manualTradeAmount(
          tradeClass: _cls,
          qty: qtyIn,
          price: price,
          fee: fee,
          stampTax: stamp,
          transferFee: transfer,
        );
        final typed = amtIn.abs();
        final diff = (typed - auto.abs()).abs();
        final base = typed > auto.abs() ? typed : auto.abs();
        if (base > 0 && diff > 1.0 && diff / base > 0.05) {
          final go = await _confirm(
            context,
            title: '金额与「数量 × 成交价」差得较多',
            body: '你填写的金额是 ${fmtMoney(typed)}，按 数量 × 成交价 ± 费用 算是 ${fmtMoney(auto.abs())}'
                '（相差 ${fmtMoney(diff)}）。\n确定按填写的金额保存吗？',
            okLabel: '按填写金额保存',
            cancelLabel: '返回修改',
          );
          if (go != true) {
            if (mounted) setState(() => _saving = false);
            return;
          }
        }
      }

      if (!mounted) return;
      final input = ManualTradeInput(
        date: date,
        code: code,
        name: name,
        tradeClass: _cls,
        qty: qtyIn,
        price: price,
        amount: amtIn,
        fee: fee,
        stampTax: stamp,
        transferFee: transfer,
        holder: _holderCtl.text.trim(),
        channel: _channelCtl.text.trim(),
        remark: _remarkCtl.text.trim(),
      );
      final result = widget.initial == null
          ? await widget.controller.addManualTrade(input)
          : await widget.controller.updateManualTrade(widget.initial!.id, input);
      if (!mounted) return;
      if (result.recorded) {
        Navigator.of(context).pop(result);
      } else {
        setState(() {
          _saving = false;
          _formError = result.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = '保存失败：${fmtError(e)}';
      });
    }
  }

  // ---------------------------------------------------------------------------
  // 界面
  // ---------------------------------------------------------------------------

  Widget _field(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    String? hint,
    String? helper,
    String? error,
    bool enabled = true,
    ValueChanged<String>? onChanged,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        errorText: error,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final date = _dateCtl.text.trim();
    final beforeWindow = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) && date.compareTo(_historyWindowStart) < 0;

    final qtyIn = _qtyLocked ? 0.0 : (_parseNum(_qtyCtl) ?? 0.0);
    final price = _parseNum(_priceCtl) ?? 0.0;
    final fee = _parseNum(_feeCtl) ?? 0.0;
    final stamp = _parseNum(_stampCtl) ?? 0.0;
    final transfer = _parseNum(_transferCtl) ?? 0.0;
    final amtIn = _parseNum(_amountCtl);
    final signedAmount = manualTradeAmount(
      tradeClass: _cls,
      qty: qtyIn,
      price: price,
      amount: amtIn,
      fee: fee,
      stampTax: stamp,
      transferFee: transfer,
    );
    final String cashHint;
    if (_cls == TradeClass.shareBonus || _cls == TradeClass.shareConvert) {
      cashHint = '不影响现金（送转股 / 折算不产生现金流）';
    } else if (signedAmount == 0) {
      cashHint = '不影响现金（金额为 0）';
    } else if (signedAmount > 0) {
      cashHint = '你收到 ${fmtMoney(signedAmount)}';
    } else {
      cashHint = '你付出 ${fmtMoney(-signedAmount)}';
    }
    final name = _currentName;

    return AlertDialog(
      title: Text(_editing ? '编辑手工记录' : (widget.preset != null ? '记一笔：已按此单成交' : '记一笔')),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _editing
                    ? '修改的是这条手工录入的流水（来源不变）；保存后自动重算账本与决策。'
                    : (widget.preset != null
                        ? '已带入决策的方向、数量与参考价；按实际成交修改后保存，保存后自动重算。'
                        : '记一笔真实成交（或股息、红利税、送转股）；保存后自动重算。只记真实发生的流水，不会自动下单。'),
                style: tt.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      context,
                      label: '日期 *（默认最近交易日）',
                      controller: _dateCtl,
                      hint: 'YYYY-MM-DD',
                      error: _fieldErrors['date'],
                      onChanged: (v) {
                        _dateEdited = true;
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<TradeClass>(
                      initialValue: _cls,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: '方向 *',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final c in [...kManualTradeClassOptions, if (!kManualTradeClassOptions.contains(_cls)) _cls])
                          DropdownMenuItem(value: c, child: Text(manualClassLabel(c))),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _cls = v;
                          if (_qtyLocked) _qtyCtl.text = '0';
                        });
                      },
                    ),
                  ),
                ],
              ),
              if (beforeWindow)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '提示：该日期早于行情窗口起点（2019-05），可以保存，但复盘 / 指标可能不完整。',
                    style: tt.bodySmall?.copyWith(color: cs.tertiary),
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _codeCtl,
                decoration: InputDecoration(
                  labelText: '代码 *（可输入代码 / 名称在线搜索）',
                  isDense: true,
                  border: const OutlineInputBorder(),
                  errorText: _fieldErrors['code'],
                  suffixIcon: _searchLoading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : null,
                ),
                onChanged: (v) {
                  setState(() {});
                  _onCodeChanged(v);
                },
              ),
              if (_searchError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(_searchError!, style: tt.bodySmall?.copyWith(color: cs.error)),
                ),
              if (_results.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  constraints: const BoxConstraints(maxHeight: 180),
                  decoration: BoxDecoration(
                    border: Border.all(color: cs.outlineVariant),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _results.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (ctx, i) {
                      final s = _results[i];
                      return ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        title: Text('${s.code}  ${s.name}', style: tt.bodyMedium),
                        subtitle: Text(s.typeLabel, style: tt.bodySmall),
                        onTap: () => _pickSuggestion(s),
                      );
                    },
                  ),
                ),
              if (name.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('名称：$name（自动补全）', style: tt.bodySmall),
                ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      context,
                      label: _qtyLocked ? '数量（股息 / 红利税固定为 0）' : '数量 *',
                      controller: _qtyCtl,
                      enabled: !_qtyLocked,
                      error: _fieldErrors['qty'],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      context,
                      label: '成交价',
                      controller: _priceCtl,
                      hint: _cls == TradeClass.buy || _cls == TradeClass.sell ? '' : '可留空 / 0',
                      error: _fieldErrors['price'],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      helper: _cls == TradeClass.shareBonus ? '送转股价可为 0' : null,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      context,
                      label: _cls == TradeClass.other ? '金额（正=收到，负=付出）' : '金额（选填）',
                      controller: _amountCtl,
                      hint: _cls == TradeClass.other ? '可留空' : '留空自动算',
                      error: _fieldErrors['amount'],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$cashHint'
                '${amtIn == null && _cls != TradeClass.other && _cls != TradeClass.cashDividend && _cls != TradeClass.dividendTax ? '（按 数量 × 成交价 ± 费用 自动计算，可在上方直接改金额）' : ''}',
                style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      context,
                      label: '手续费（选填）',
                      controller: _feeCtl,
                      error: _fieldErrors['fee'],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      context,
                      label: '印花税（选填）',
                      controller: _stampCtl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      context,
                      label: '过户费（选填）',
                      controller: _transferCtl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      context,
                      label: '持有人（选填，默认沿用该代码最近一条）',
                      controller: _holderCtl,
                      onChanged: (_) => _holderTouched = true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      context,
                      label: '渠道（选填，默认沿用该代码最近一条）',
                      controller: _channelCtl,
                      onChanged: (_) => _channelTouched = true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _field(context, label: '备注（选填）', controller: _remarkCtl),
              if (_formError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_formError!, style: tt.bodySmall?.copyWith(color: cs.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.check, size: 18),
          label: Text(_saving ? '保存并重算中…' : '保存并重算'),
        ),
      ],
    );
  }
}