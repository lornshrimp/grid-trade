// 回测页（v0.2）：配置（区间/标的/资金/成交价/锚点）→ 后台计算 → KPI/权益曲线/回撤/成交明细分页 → 历史打开/删除/导出。

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:async';
import 'dart:convert';

import '../app_controller.dart';
import '../format.dart';
import '../widgets/line_chart.dart';
import '../widgets/top_toast.dart';

class BacktestPage extends StatefulWidget {
  const BacktestPage({super.key, required this.controller});
  final AppController controller;

  @override
  State<BacktestPage> createState() => _BacktestPageState();
}

/// 结果与当前数据的指纹核对状态（UX-05）。
enum _FpState { unknown, checking, fresh, stale, noSaved, unavailable }

class _BacktestPageState extends State<BacktestPage> {
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();
  final _capitalCtrl = TextEditingController(text: '200000');
  final _buyFeeCtrl = TextEditingController(text: '0.03');
  final _sellFeeCtrl = TextEditingController(text: '0.13');
  final _nameCtrl = TextEditingController();
  final _codeQueryCtrl = TextEditingController();
  bool _codesExpanded = false;
  int _narrowTab = 0;

  List<String> _codes = const [];
  Map<String, String> _names = const {};
  final Set<String> _selected = {};
  CalcParams _params = const CalcParams();
  String _paramName = '默认参数';
  int _paramVersion = 1;
  BacktestFillPrice _fillPrice = BacktestFillPrice.nextOpen;
  BacktestAnchor _anchor = BacktestAnchor.lastFill;
  bool _ready = false;
  String? _loadError;
  int _lastRevision = -1;
  int _requestSeq = 0;

  BacktestRunDetail? _detail;
  List<BacktestRunSummary> _runs = const [];
  int _page = 0;
  static const int _pageSize = 20;
  bool _exporting = false;

  /// 字段级校验结果（key：start/end/capital/buy/sell），显示在对应输入框下方（UX-04）。
  final Map<String, String> _formErrors = {};

  /// 非字段级错误（如区间内交易日不足），显示在固定操作栏（UX-04）。
  String? _runError;

  /// 结果指纹核对（UX-05）：记录当前核对的运行 id、状态与提示。
  int? _fpRunId;
  _FpState _fpState = _FpState.unknown;
  String? _fpMessage;

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastRevision = c.revision;
    c.addListener(_onController);
    _init();
  }

  @override
  void dispose() {
    c.removeListener(_onController);
    _startCtrl.dispose();
    _endCtrl.dispose();
    _capitalCtrl.dispose();
    _buyFeeCtrl.dispose();
    _sellFeeCtrl.dispose();
    _nameCtrl.dispose();
    _codeQueryCtrl.dispose();
    super.dispose();
  }

  void _onController() {
    if (!mounted) return;
    if (c.revision != _lastRevision && !c.busy) {
      _lastRevision = c.revision;
      _init(keepForm: true);
    }
  }

  Future<void> _init({bool keepForm = false}) async {
    final seq = ++_requestSeq;
    try {
      final codes = (await c.backtest.availableCodes()).toList()..sort();
      final names = await c.backtest.codeNames();
      final snap = await c.backtestDefaultParams();
      final dates = await c.db.customSelect('SELECT DISTINCT date FROM fact_quote_adj ORDER BY date DESC LIMIT 800').get();
      final allDates = [for (final r in dates) r.read<String>('date')]..sort();
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _codes = codes;
        _names = names;
        _params = snap.params;
        _paramName = snap.name;
        _paramVersion = snap.version;
        if (!keepForm) {
          _selected
            ..clear()
            ..addAll(codes);
          if (allDates.isNotEmpty) {
            _endCtrl.text = allDates.last;
            final startIdx = allDates.length > 500 ? allDates.length - 500 : 0;
            _startCtrl.text = allDates[startIdx];
          }
        }
        _selected.removeWhere((e) => !codes.contains(e));
        _ready = true;
        _loadError = null;
      });
      await _loadRuns();
      if (c.lastBacktestRunId != null && _detail == null) {
        final d = await c.backtestRepo.loadRun(c.lastBacktestRunId!);
        if (mounted && seq == _requestSeq && d != null) {
          setState(() => _detail = d);
          unawaited(_checkFingerprint(d));
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = fmtError(e));
    }
  }

  Future<void> _loadRuns() async {
    final runs = await c.backtestRepo.listRuns();
    if (!mounted) return;
    setState(() => _runs = runs);
  }

  Future<void> _openRun(int id) async {
    try {
      final d = await c.backtestRepo.loadRun(id);
      if (!mounted) return;
      setState(() {
        _detail = d;
        _page = 0;
      });
      if (d != null) unawaited(_checkFingerprint(d));
    } catch (e) {
      if (!mounted) return;
      showTopToast(context, '打开回测记录失败：${fmtError(e)}', isError: true);
    }
  }

  /// 真实比对「当前行情+参数」指纹与该结果保存的指纹，给出是否过期的结论（UX-05）。
  Future<void> _checkFingerprint(BacktestRunDetail d) async {
    final s = d.summary;
    if (s.dataFingerprint == null || s.dataFingerprint!.isEmpty) {
      if (!mounted) return;
      setState(() {
        _fpRunId = s.id;
        _fpState = _FpState.noSaved;
        _fpMessage = '该记录未保存数据指纹，无法判断是否过期';
      });
      return;
    }
    setState(() {
      _fpRunId = s.id;
      _fpState = _FpState.checking;
      _fpMessage = '正在核对当前行情与参数…';
    });
    try {
      final cfg = BacktestConfig.fromJson(Map<String, dynamic>.from(jsonDecode(s.configJson) as Map));
      final fp = await c.backtest.currentFingerprint(cfg);
      if (!mounted || _fpRunId != s.id) return;
      final fresh = fp == s.dataFingerprint;
      setState(() {
        _fpState = fresh ? _FpState.fresh : _FpState.stale;
        _fpMessage = fresh
            ? '结果与当前行情/参数一致（指纹 ${fp.substring(0, fp.length < 12 ? fp.length : 12)}）'
            : '行情或参数已变化：该结果按旧快照保存，可能已过期，建议重新运行回测';
      });
    } catch (e) {
      if (!mounted || _fpRunId != s.id) return;
      setState(() {
        _fpState = _FpState.unavailable;
        _fpMessage = '无法核对是否过期：${fmtError(e)}';
      });
    }
  }

  Future<void> _deleteRun(int id) async {
    await c.deleteBacktest(id);
    if (!mounted) return;
    if (_detail?.summary.id == id) setState(() => _detail = null);
    await _loadRuns();
  }

  /// 删除前二次确认：明确记录名称/区间/收益，取消不产生任何变化（UX-01）。
  Future<void> _confirmDelete(BacktestRunSummary r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('删除回测记录'),
          content: Text(
            '确认删除「${r.name}」（${r.startDate} ~ ${r.endDate}，收益 ${fmtPct(r.totalReturn)}，成交 ${r.tradeCount} 笔）？\n\n'
            '删除后不可恢复，需要时可重新运行回测。',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (ok != true) return;
    await _deleteRun(r.id);
    if (mounted) _toast('已删除回测记录「${r.name}」');
  }

  static final RegExp _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// 字段级校验：返回 字段 key → 错误文案（UX-04）。非法值同时阻止提交。
  Map<String, String> _validateForm() {
    final errs = <String, String>{};
    final start = _startCtrl.text.trim();
    final end = _endCtrl.text.trim();
    if (start.isEmpty) {
      errs['start'] = '请填写开始日期，格式 YYYY-MM-DD';
    } else if (!_dateRe.hasMatch(start) || DateTime.tryParse(start) == null) {
      errs['start'] = '开始日期格式不正确，应为 YYYY-MM-DD（如 2024-01-31）';
    }
    if (end.isEmpty) {
      errs['end'] = '请填写结束日期，格式 YYYY-MM-DD';
    } else if (!_dateRe.hasMatch(end) || DateTime.tryParse(end) == null) {
      errs['end'] = '结束日期格式不正确，应为 YYYY-MM-DD（如 2024-12-31）';
    }
    if (!errs.containsKey('start') && !errs.containsKey('end') && end.compareTo(start) < 0) {
      errs['end'] = '结束日期不能早于开始日期（$start ~ $end）';
    }
    final cap = double.tryParse(_capitalCtrl.text.trim());
    if (cap == null) {
      errs['capital'] = '初始资金需为数字（如 200000）';
    } else if (cap <= 0) {
      errs['capital'] = '初始资金需大于 0';
    }
    for (final e in {'buy': _buyFeeCtrl.text.trim(), 'sell': _sellFeeCtrl.text.trim()}.entries) {
      final v = double.tryParse(e.value);
      final label = e.key == 'buy' ? '买入费率' : '卖出费率';
      if (v == null) {
        errs[e.key] = '$label 需为数字（单位：%，如 0.03）';
      } else if (v < 0 || v > 5) {
        errs[e.key] = '$label 需在 0–5% 之间';
      }
    }
    return errs;
  }

  /// 修改输入时即时清掉该字段的红字，避免用户改完还看到旧错误。
  void _clearFieldError(String key) {
    if (_formErrors.containsKey(key)) setState(() => _formErrors.remove(key));
  }

  BacktestConfig? _buildConfig() {
    final errs = _validateForm();
    setState(() {
      _formErrors
        ..clear()
        ..addAll(errs);
      if (errs.isEmpty) _runError = null;
    });
    if (errs.isNotEmpty) return null;
    return BacktestConfig(
      startDate: _startCtrl.text.trim(),
      endDate: _endCtrl.text.trim(),
      codes: _selected.toList()..sort(),
      params: _params,
      mode: CalcMode.v2,
      fillPrice: _fillPrice,
      anchor: _anchor,
      initialCapital: double.parse(_capitalCtrl.text.trim()),
      buyFeeRate: double.parse(_buyFeeCtrl.text.trim()) / 100,
      sellFeeRate: double.parse(_sellFeeCtrl.text.trim()) / 100,
      paramSetName: _paramName,
      paramSetVersion: _paramVersion,
    );
  }

  /// 就近反馈：顶部提示条，避免用户去窗口最底部找结果（UX-13）。
  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    showTopToast(context, msg, isError: isError);
  }

  Future<void> _run() async {
    final cfg = _buildConfig();
    if (cfg == null) return; // 字段红字已显示，非法值不提交
    String? err;
    try {
      cfg.validate(availableCodes: _codes.toSet());
    } catch (e) {
      err = fmtError(e);
    }
    if (err != null) {
      setState(() => _runError = err);
      return;
    }
    if (_selected.isEmpty) {
      setState(() => _runError = '未选择标的：请至少勾选一只');
      return;
    }
    setState(() => _runError = null);
    await c.runBacktest(cfg, name: _nameCtrl.text);
    if (!mounted) return;
    if (c.messageIsError) {
      setState(() => _runError = c.message ?? '回测失败');
      return;
    }
    final cancelled = (c.message ?? '').contains('已取消');
    final id = c.lastBacktestRunId;
    if (!cancelled && id != null) {
      await _openRun(id);
      // 窄屏跑完直接切到「结果」段，避免用户以为没反应。
      if (mounted) setState(() => _narrowTab = 1);
    }
    await _loadRuns();
    if (mounted) _toast(c.message ?? (cancelled ? '已取消回测，未保存结果' : '回测完成'));
  }

  Future<void> _export(ExportFormat format) async {
    final d = _detail;
    if (d == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final s = d.summary;
      final meta = ExportMeta(
        title: '回测结果 · ${s.name}',
        exportedAt: DateTime.now().toIso8601String(),
        dataDate: s.endDate,
        paramName: s.paramName,
        paramVersion: s.paramVersion,
        mode: 'v2',
        instrument: s.codes.join('、'),
        range: '${s.startDate} ~ ${s.endDate}',
      );
      final summaryTable = ExportTable(
        sheetName: '汇总',
        headers: ['指标', '数值'],
        rows: [
          ['名称', s.name],
          ['回测区间', '${s.startDate} ~ ${s.endDate}'],
          ['标的数', s.codes.length],
          ['初始资金', s.initialCapital],
          ['期末权益', s.endEquity],
          ['总收益率', s.totalReturn],
          ['年化收益率', s.annualizedReturn],
          ['最大回撤', s.maxDrawdown],
          ['胜率', s.winRate],
          ['换手率', s.turnoverRate],
          ['成交笔数', s.tradeCount],
          ['总费用', s.totalFee],
          ['已实现盈亏', s.realizedPnl],
          ['未实现盈亏', s.unrealizedPnl],
          ['等权基准收益率', s.benchmarkAvailable ? s.benchmarkReturn : null],
        ],
      );
      final equityTable = ExportTable(
        sheetName: '权益曲线',
        headers: ['日期', '策略权益', '现金', '持仓市值', '等权基准', '回撤'],
        rows: [
          for (final e in d.equity) [e.date, e.equity, e.cash, e.marketValue, e.benchmark, e.drawdown],
        ],
      );
      final tradeTable = ExportTable(
        sheetName: '成交明细',
        headers: ['日期', '代码', '方向', '原因', '价格', '数量', '金额', '费用', '已实现盈亏', '成交后现金', '成交后持仓'],
        rows: [
          for (final t in d.trades)
            [t.date, t.code, t.side, t.reason, t.price, t.qty, t.amount, t.fee, t.realizedPnl, t.cashAfter, t.positionAfter],
        ],
      );
      final res = await c.exporter.export(
        format: format,
        baseName: '回测_${s.name}',
        meta: meta,
        tables: [summaryTable, equityTable, tradeTable],
      );
      await ExportService.revealInExplorer(res.path);
      _toast('已导出：${res.path}');
    } catch (e) {
      _toast('导出失败：${fmtError(e)}');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final canPop = Navigator.of(context).canPop();
    // v1.0.2：回测页原来直接返回内容、没有 Scaffold —— 从「更多」推进来时没有返回按钮，
    // 拿不到主题的 surface 底色（看起来像另一套配色）。现在补上 Scaffold + AppBar：
    // 左上角是系统返回箭头，右上角再给一个写明「返回主界面」的按钮，两个入口都能回主界面。
    final Widget body;
    if (_loadError != null) {
      body = Center(child: Text('加载失败：$_loadError'));
    } else if (!_ready) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = LayoutBuilder(
        builder: (context, cons) {
          // 宽屏：左配置 + 右结果；窄屏（<700）：配置/结果两段切换，配置底部固定「开始回测」。
          if (cons.maxWidth >= 700) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 330, child: _configPane(tt)),
                const VerticalDivider(width: 1),
                Expanded(child: _buildResult(tt)),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('配置'), icon: Icon(Icons.tune, size: 16)),
                    ButtonSegment(value: 1, label: Text('结果'), icon: Icon(Icons.insights, size: 16)),
                  ],
                  selected: {_narrowTab},
                  onSelectionChanged: (s) => setState(() => _narrowTab = s.first),
                ),
              ),
              Expanded(child: _narrowTab == 0 ? _configPane(tt) : _buildResult(tt)),
            ],
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('回测'),
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        actions: [
          if (canPop)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                key: const Key('backtest-back'),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('返回主界面'),
              ),
            ),
        ],
      ),
      body: body,
    );
  }

  /// 配置区容器：可滚动内容 + 底部固定的「开始回测」操作栏。
  Widget _configPane(TextTheme tt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Text('回测配置', style: tt.titleMedium),
              ..._configFields(tt),
              ..._historySection(tt),
            ],
          ),
        ),
        _pinnedActionBar(tt),
      ],
    );
  }

  /// 字段装饰：带字段级错误红字（UX-04）。
  InputDecoration _fieldDec(String label, String key) => InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
        errorText: _formErrors[key],
        errorMaxLines: 2,
      );

  List<Widget> _configFields(TextTheme tt) {
    final q = _codeQueryCtrl.text.trim().toLowerCase();
    final visibleCodes = q.isEmpty
        ? _codes
        : [
            for (final code in _codes)
              if (code.toLowerCase().contains(q) || (_names[code] ?? '').toLowerCase().contains(q)) code,
          ];
    final showChips = _codesExpanded || q.isNotEmpty;
    final preview = _codes.where(_selected.contains).take(6).toList();
    return [
      const SizedBox(height: 10),
      TextField(
        controller: _startCtrl,
        onChanged: (_) => _clearFieldError('start'),
        decoration: _fieldDec('开始日期（YYYY-MM-DD）', 'start'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _endCtrl,
        onChanged: (_) => _clearFieldError('end'),
        decoration: _fieldDec('结束日期（YYYY-MM-DD）', 'end'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _nameCtrl,
        decoration: const InputDecoration(labelText: '回测名称（可选）', border: OutlineInputBorder(), isDense: true),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _capitalCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => _clearFieldError('capital'),
              decoration: _fieldDec('初始资金', 'capital'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _buyFeeCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => _clearFieldError('buy'),
              decoration: _fieldDec('买入费率%', 'buy'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _sellFeeCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => _clearFieldError('sell'),
              decoration: _fieldDec('卖出费率%', 'sell'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<BacktestFillPrice>(
        initialValue: _fillPrice,
        decoration: const InputDecoration(labelText: '成交价', border: OutlineInputBorder(), isDense: true),
        items: const [
          DropdownMenuItem(value: BacktestFillPrice.nextOpen, child: Text('信号次日开盘价')),
          DropdownMenuItem(value: BacktestFillPrice.close, child: Text('信号当日收盘价')),
        ],
        onChanged: (v) => setState(() => _fillPrice = v ?? BacktestFillPrice.nextOpen),
      ),
      const SizedBox(height: 10),
      DropdownButtonFormField<BacktestAnchor>(
        initialValue: _anchor,
        decoration: const InputDecoration(labelText: '网格锚点', border: OutlineInputBorder(), isDense: true),
        items: const [
          DropdownMenuItem(value: BacktestAnchor.lastFill, child: Text('上次成交价')),
          DropdownMenuItem(value: BacktestAnchor.lastAdviceClose, child: Text('上次建议收盘价')),
        ],
        onChanged: (v) => setState(() => _anchor = v ?? BacktestAnchor.lastFill),
      ),
      const SizedBox(height: 10),
      Text('参数：$_paramName（v$_paramVersion，v2 口径）', style: tt.bodySmall),
      const SizedBox(height: 10),
      Row(
        children: [
          Text('标的（已选 ${_selected.length}/${_codes.length}）', style: tt.titleSmall),
          const Spacer(),
          TextButton(
            onPressed: _codes.isEmpty
                ? null
                : () => setState(() {
                      if (_selected.length == _codes.length) {
                        _selected.clear();
                      } else {
                        _selected.addAll(_codes);
                      }
                    }),
            child: Text(_selected.length == _codes.length ? '清空' : '全选'),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _codesExpanded = !_codesExpanded),
            icon: Icon(_codesExpanded ? Icons.expand_less : Icons.expand_more, size: 18),
            label: Text(_codesExpanded ? '收起' : '展开'),
          ),
        ],
      ),
      if (_codes.isEmpty)
        const Padding(padding: EdgeInsets.all(8), child: Text('暂无可用标的，请先同步行情并维护追踪标的'))
      else ...[
        TextField(
          controller: _codeQueryCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: '搜索代码 / 名称',
            isDense: true,
            prefixIcon: const Icon(Icons.search, size: 18),
            suffixIcon: _codeQueryCtrl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: '清空搜索',
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(_codeQueryCtrl.clear),
                  ),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        if (showChips)
          Container(
            constraints: const BoxConstraints(maxHeight: 200),
            child: visibleCodes.isEmpty
                ? const Padding(padding: EdgeInsets.all(8), child: Text('没有匹配的标的'))
                : SingleChildScrollView(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final code in visibleCodes)
                          FilterChip(
                            label: Text('$code ${_names[code] ?? ''}', style: Theme.of(context).textTheme.labelSmall),
                            selected: _selected.contains(code),
                            visualDensity: VisualDensity.compact,
                            onSelected: (on) => setState(() {
                              if (on) {
                                _selected.add(code);
                              } else {
                                _selected.remove(code);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
          )
        else if (preview.isEmpty)
          Text('未选择标的：点「展开」逐只勾选，或点「全选」', style: tt.bodySmall)
        else ...[
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final code in preview)
                Chip(
                  label: Text('$code ${_names[code] ?? ''}', style: Theme.of(context).textTheme.labelSmall),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (_selected.length > preview.length)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('等共 ${_selected.length} 只；点「展开」可搜索并逐只调整', style: tt.bodySmall),
            ),
        ],
      ],
    ];
  }

  /// 固定操作栏：任何标的数量、任何窗口高度下「开始回测」都在首屏可见。
  Widget _pinnedActionBar(TextTheme tt) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      elevation: 3,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) => Column(
              key: const Key('backtest-pinned-bar'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: c.busy ? null : _run,
                  icon: c.busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_arrow),
                  label: Text(c.busy ? (c.busyLabel ?? '计算中…') : '开始回测'),
                ),
                if (!c.busy && _runError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_runError!, style: tt.bodySmall?.copyWith(color: cs.error)),
                  )
                else if (!c.busy && _formErrors.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '有 ${_formErrors.length} 项配置不合法：请按字段下方红字修正后再开始回测',
                      style: tt.bodySmall?.copyWith(color: cs.error),
                    ),
                  )
                else if (!c.busy && _selected.isEmpty && _codes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('未选择标的，无法开始回测', style: tt.bodySmall?.copyWith(color: cs.error)),
                  ),
                if (c.backtestRunning) Padding(padding: const EdgeInsets.only(top: 10), child: _buildProgressPanel(tt)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _historySection(TextTheme tt) {
    return [
      const SizedBox(height: 18),
      Row(
        children: [
          Text('运行历史', style: tt.titleSmall),
          const Spacer(),
          IconButton(onPressed: _loadRuns, tooltip: '刷新历史', icon: const Icon(Icons.refresh, size: 18)),
        ],
      ),
      if (_runs.isEmpty)
        const Padding(padding: EdgeInsets.all(8), child: Text('暂无回测记录'))
      else
        for (final r in _runs)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            selected: _detail?.summary.id == r.id,
            title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${r.startDate} ~ ${r.endDate} · 收益 ${fmtPct(r.totalReturn)} · 成交 ${r.tradeCount} 笔'),
            onTap: () => _openRun(r.id),
            trailing: IconButton(
              tooltip: '删除回测记录',
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: c.busy ? null : () => _confirmDelete(r),
            ),
          ),
    ];
  }

  /// 回测阶段进度：阶段文案（加载数据→计算指标→逐日模拟 x/y→保存结果）+ 进度条 + 取消。
  Widget _buildProgressPanel(TextTheme tt) {
    final cs = Theme.of(context).colorScheme;
    final p = c.busyProgress;
    return Card(
      margin: EdgeInsets.zero,
      color: cs.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.busyLabel ?? '回测计算中…', style: tt.bodySmall),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: p, minHeight: 4),
            Row(
              children: [
                Text(p == null ? '准备中…' : '${(p * 100).toStringAsFixed(0)}%', style: tt.bodySmall),
                const Spacer(),
                TextButton.icon(
                  onPressed: c.busy ? () => c.cancelBacktest() : null,
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: const Text('取消回测'),
                ),
              ],
            ),
            Text(
              '取消后立即停止计算，当前结果不会保存。',
              style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpi(String label, String value) {
    // 颜色一律取主题（与主界面同源）：标签用 onSurfaceVariant，数值用 onSurface。
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(value, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurface)),
          ],
        ),
      ),
    );
  }

  /// 指纹核对状态条：一致 / 已过期 / 无法核对，替代原来「请重新运行」的静态提示（UX-05）。
  Widget _fingerprintBanner(BacktestRunSummary s, TextTheme tt, ColorScheme cs) {
    final st = _fpRunId == s.id ? _fpState : _FpState.unknown;
    final (IconData icon, Color color, String text) = switch (st) {
      _FpState.fresh => (Icons.verified_outlined, cs.primary, _fpMessage ?? '结果与当前数据一致'),
      _FpState.stale => (Icons.warning_amber_rounded, cs.error, _fpMessage ?? '行情或参数已变化，结果可能过期'),
      _FpState.checking => (Icons.sync, cs.onSurfaceVariant, _fpMessage ?? '正在核对是否过期…'),
      _FpState.noSaved => (Icons.help_outline, cs.onSurfaceVariant, _fpMessage ?? '该记录未保存数据指纹'),
      _FpState.unavailable => (Icons.link_off, cs.onSurfaceVariant, _fpMessage ?? '无法核对是否过期'),
      _FpState.unknown => (Icons.info_outline, cs.onSurfaceVariant, '打开记录时会核对行情/参数是否变化'),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: tt.bodySmall?.copyWith(color: color))),
      ],
    );
  }

  Widget _buildResult(TextTheme tt) {
    final d = _detail;
    if (d == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.query_stats, size: 48, color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
            const SizedBox(height: 8),
            Text('在配置区设置区间与标的后点「开始回测」，或从运行历史打开一条记录', style: tt.bodyMedium),
          ],
        ),
      );
    }
    final s = d.summary;
    final cs = Theme.of(context).colorScheme;
    final totalPages = d.trades.isEmpty ? 1 : (d.trades.length + _pageSize - 1) ~/ _pageSize;
    if (_page >= totalPages) _page = totalPages - 1;
    if (_page < 0) _page = 0;
    final pageTrades = d.trades.skip(_page * _pageSize).take(_pageSize).toList();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(child: Text(s.name, style: tt.titleMedium, overflow: TextOverflow.ellipsis)),
            OutlinedButton.icon(
              onPressed: _exporting ? null : () => _export(ExportFormat.xlsx),
              icon: const Icon(Icons.file_download_outlined, size: 18),
              label: const Text('导出 XLSX'),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _exporting ? null : () => _export(ExportFormat.csv),
              icon: const Icon(Icons.table_view_outlined, size: 18),
              label: const Text('导出 CSV'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${s.startDate} ~ ${s.endDate} · ${s.codes.length} 只标的 · ${_paramNameLabel(s)} · 数据指纹 ${(s.dataFingerprint ?? '—').substring(0, s.dataFingerprint != null && s.dataFingerprint!.length > 12 ? 12 : (s.dataFingerprint?.length ?? 1))}',
          style: tt.bodySmall,
        ),
        if (s.dataFingerprint != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _fingerprintBanner(s, tt, cs),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _kpi('总收益率', fmtPct(s.totalReturn)),
            _kpi('年化收益率', fmtPct(s.annualizedReturn)),
            _kpi('最大回撤', fmtPct(s.maxDrawdown)),
            _kpi('胜率', fmtPct(s.winRate)),
            _kpi('换手率', fmtPct(s.turnoverRate)),
            _kpi('期末权益', fmtMoney(s.endEquity)),
            _kpi('总费用', fmtMoney(s.totalFee)),
            _kpi('已实现盈亏', fmtMoney(s.realizedPnl)),
            _kpi('未实现盈亏', fmtMoney(s.unrealizedPnl)),
            _kpi('成交笔数', '${s.tradeCount}'),
            _kpi('等权基准收益', s.benchmarkAvailable ? fmtPct(s.benchmarkReturn) : '—'),
          ],
        ),
        const SizedBox(height: 16),
        Text('权益曲线 vs 等权基准', style: tt.titleSmall),
        const SizedBox(height: 6),
        if (d.equity.isEmpty)
          const Text('无权益曲线数据')
        else
          LineChart(
            labels: [for (final e in d.equity) e.date],
            series: [
              ChartSeries('策略权益', [for (final e in d.equity) e.equity], cs.primary),
              ChartSeries('等权基准', [for (final e in d.equity) s.benchmarkAvailable ? e.benchmark : null], cs.tertiary, dashed: true),
            ],
            height: 260,
          ),
        const SizedBox(height: 16),
        Text('回撤曲线', style: tt.titleSmall),
        const SizedBox(height: 6),
        LineChart(
          labels: [for (final e in d.equity) e.date],
          series: [ChartSeries('回撤', [for (final e in d.equity) -e.drawdown], cs.error)],
          height: 160,
        ),
        const SizedBox(height: 16),
        Text('成交明细（第 ${_page + 1}/$totalPages 页，共 ${d.trades.length} 笔）', style: tt.titleSmall),
        if (d.trades.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Text('区间内没有触发成交（可能未满足建底仓或网格条件）'))
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 32,
              dataRowMaxHeight: 38,
              columns: const [
                DataColumn(label: Text('日期')),
                DataColumn(label: Text('代码')),
                DataColumn(label: Text('方向')),
                DataColumn(label: Text('原因')),
                DataColumn(label: Text('价格'), numeric: true),
                DataColumn(label: Text('数量'), numeric: true),
                DataColumn(label: Text('金额'), numeric: true),
                DataColumn(label: Text('费用'), numeric: true),
                DataColumn(label: Text('已实现盈亏'), numeric: true),
                DataColumn(label: Text('成交后持仓'), numeric: true),
              ],
              rows: [
                for (final t in pageTrades)
                  DataRow(cells: [
                    DataCell(Text(t.date)),
                    DataCell(Text(t.code)),
                    DataCell(Text(t.side == 'buy' ? '买入' : '卖出')),
                    DataCell(Text(_reasonLabel(t.reason))),
                    DataCell(Text(fmtNum(t.price, digits: 3))),
                    DataCell(Text(fmtQty(t.qty))),
                    DataCell(Text(fmtMoney(t.amount))),
                    DataCell(Text(fmtMoney(t.fee))),
                    DataCell(Text(t.realizedPnl == null ? '—' : fmtMoney(t.realizedPnl))),
                    DataCell(Text(fmtQty(t.positionAfter))),
                  ]),
              ],
            ),
          ),
          Row(
            children: [
              OutlinedButton(onPressed: _page <= 0 ? null : () => setState(() => _page--), child: const Text('上一页')),
              const SizedBox(width: 8),
              Text('$_page / ${totalPages - 1 + 1}（共 $totalPages 页）', style: tt.bodySmall),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _page >= totalPages - 1 ? null : () => setState(() => _page++), child: const Text('下一页')),
            ],
          ),
        ],
      ],
    );
  }

  String _paramNameLabel(BacktestRunSummary s) {
    if (s.paramName == null) return '默认参数';
    return s.paramVersion == null ? s.paramName! : '${s.paramName} v${s.paramVersion}';
  }

  String _reasonLabel(String reason) => switch (reason) {
        'buildBase' => '建底仓',
        'gridBuy' => '跌买加仓',
        'gridSell' => '涨卖减仓',
        _ => reason,
      };
}