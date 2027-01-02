// 列映射向导（v0.6-import-mapping）：任意券商 xlsx 不改文件导入交易流水。
//
// 独立页面（不用对话框）：第 1 步选工作表与表头行 → 第 2 步列对应与口径 → 第 3 步确认导入。
// 只在内存解析、不改源文件；只有「确认导入」才调 ImportService.importTrades 写库。
// 三处静默错误显式化：方向来源（有方向列 / 数量带符号）、数量全为正时按方向补符号、
// 金额口径（资金视角 / 交易视角）。表头指纹命中已保存的映射时，数据管理页直接套用不再进向导。

import 'dart:io';
import 'dart:typed_data';

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../trade_colors.dart';
import '../widgets/top_toast.dart';
import '../widgets/loading/track_loading.dart';

/// 向导完成后返回给数据管理页的结果。
class ImportMappingResult {
  const ImportMappingResult({required this.message, this.appliedNote});
  final String message;
  final String? appliedNote;
}

class ImportMappingPage extends StatefulWidget {
  const ImportMappingPage({
    super.key,
    required this.controller,
    required this.path,
    this.initialMapping,
  });

  final AppController controller;
  final String path;

  /// 从「已保存的对应关系」或「修改列对应」进入时预填的映射。
  final TradeMapping? initialMapping;

  @override
  State<ImportMappingPage> createState() => _ImportMappingPageState();
}

class _ImportMappingPageState extends State<ImportMappingPage> {
  static const int _warnSizeBytes = 20 * 1024 * 1024;
  static const int _warnDataRows = 20000;
  static const int _warnHeaderRow = 50;

  String _fileName = '';
  Uint8List? _bytes;
  XlsxWorkbook? _wb;
  String? _loadError;

  List<String> _sheets = [];
  Map<String, int> _rowCounts = {};
  String? _sheetName;
  int _headerRow = 1;
  final _headerCtl = TextEditingController(text: '1');

  Map<TradeField, int?> _columns = {for (final f in TradeField.values) f: null};
  Set<TradeField> _autoMatched = {};
  MappingSuggestion? _suggestion;
  DirectionSource _directionSource = DirectionSource.directionColumn;
  AmountConvention _amountConvention = AmountConvention.fundsView;
  bool _remember = true;

  int _step = 0;
  bool _importing = false;
  String? _importError;
  MappedTradePreview? _preview;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _headerCtl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // 数据装载与解析
  // ---------------------------------------------------------------------------

  void _load() {
    final path = widget.path.trim();
    final f = File(path);
    _fileName = f.uri.pathSegments.isEmpty ? path : f.uri.pathSegments.last;
    if (path.isEmpty || !f.existsSync()) {
      _loadError = '文件不存在：$path';
      return;
    }
    if (!_fileName.toLowerCase().endsWith('.xlsx')) {
      _loadError = '当前列映射只支持 .xlsx：请在 Excel / WPS 里另存为 .xlsx 后重试（csv / xls 暂不支持）。';
      return;
    }
    final Uint8List bytes;
    try {
      bytes = f.readAsBytesSync();
    } catch (e) {
      _loadError = '文件读取失败：${fmtError(e)}';
      return;
    }
    if (bytes.isEmpty) {
      _loadError = '文件是空的（0 字节），请确认导出是否完整。';
      return;
    }
    final XlsxWorkbook wb;
    try {
      wb = XlsxWorkbook.decode(bytes);
    } catch (_) {
      _loadError = '这个文件无法按 .xlsx 解析（可能已加密、损坏，或只是改了扩展名，不是真正的 xlsx）。'
          '请在 Excel / WPS 中重新另存为 .xlsx 后重试。';
      return;
    }
    _bytes = bytes;
    _wb = wb;
    _sheets = [for (final n in wb.sheetNames) if (wb.sheet(n) != null) n];
    _rowCounts = {for (final n in _sheets) n: wb.sheet(n)?.length ?? 0};
    if (_sheets.isEmpty) {
      _loadError = '工作簿里没有可读取的工作表。';
      return;
    }
    final init = widget.initialMapping;
    if (init != null && _sheets.contains(init.sheetName)) {
      _sheetName = init.sheetName;
      _headerRow = init.headerRowIndex < 1 ? 1 : init.headerRowIndex;
    } else {
      final auto = ExcelImporters.findTradesSheet(wb);
      _sheetName = auto ?? _sheets.firstWhere((n) => (_rowCounts[n] ?? 0) > 0, orElse: () => _sheets.first);
      _headerRow = 1;
    }
    _headerCtl.text = '$_headerRow';
    _applyHeader(resetColumns: init == null);
    if (init != null) _applyInitialMapping(init);
  }

  List<List<String>> get _rows => (_sheetName == null ? null : _wb?.sheet(_sheetName!)) ?? const [];

  List<String> get _headers {
    final rows = _rows;
    final hi = _headerRow - 1;
    if (hi < 0 || hi >= rows.length) return const [];
    return [for (final h in rows[hi]) h.trim()];
  }

  bool get _headerRowValid {
    final rows = _rows;
    return _headerRow >= 1 && _headerRow <= rows.length;
  }

  /// 表头行 / 工作表变化后：重新按别名预选列（[resetColumns] 为假时保留当前列对应）。
  void _applyHeader({bool resetColumns = true}) {
    final headers = _headers;
    final rows = _rows;
    final hi = _headerRow - 1;
    final dataRows = (hi >= 0 && hi + 1 < rows.length) ? rows.sublist(hi + 1) : const <List<String>>[];
    final sug = suggestMapping(
      headers,
      sheetName: _sheetName ?? '',
      headerRowIndex: _headerRow,
      dataRows: dataRows,
    );
    _suggestion = sug;
    _autoMatched = sug.autoMatched;
    if (resetColumns) {
      _columns = {for (final f in TradeField.values) f: _indexOfHeader(headers, sug.mapping.columns[f])};
      _directionSource = _columns[TradeField.direction] != null ? DirectionSource.directionColumn : DirectionSource.signedQty;
      // 金额口径按「方向 vs 金额符号」自动判定（有的表买入为负、有的表买入为正），用户仍可在第 2 步改。
      _amountConvention = sug.mapping.amountConvention;
    }
    _preview = null;
    _importError = null;
  }

  void _applyInitialMapping(TradeMapping init) {
    final headers = _headers;
    _columns = {for (final f in TradeField.values) f: _indexOfHeader(headers, init.columns[f])};
    _directionSource = _columns[TradeField.direction] == null ? DirectionSource.signedQty : init.directionSource;
    _amountConvention = init.amountConvention;
  }

  static int? _indexOfHeader(List<String> headers, String? name) {
    final n = name == null ? '' : normHeader(name);
    if (n.isEmpty) return null;
    for (var i = 0; i < headers.length; i++) {
      if (normHeader(headers[i]) == n) return i;
    }
    return null;
  }

  TradeMapping _buildMapping() {
    final headers = _headers;
    String? nameAt(int? idx) {
      if (idx == null || idx < 0 || idx >= headers.length) return null;
      final t = headers[idx].trim();
      return t.isEmpty ? null : t;
    }

    return TradeMapping(
      sheetName: _sheetName ?? '',
      headerRowIndex: _headerRow,
      columns: {for (final f in TradeField.values) f: nameAt(_columns[f])},
      directionSource: _directionSource,
      amountConvention: _amountConvention,
      label: TradeMapping.labelOf(headers),
    );
  }

  /// 重新在内存里解析一遍（不写库、不改文件）。
  void _recompute() {
    if (_bytes == null || _sheetName == null || !_headerRowValid) {
      _preview = null;
      return;
    }
    _preview = ExcelImporters.parseTradesMapped(_bytes!, _buildMapping());
  }

  void _goToStep(int step) {
    setState(() {
      _importError = null;
      if (step >= 1) _recompute();
      _step = step;
    });
  }

  // ---------------------------------------------------------------------------
  // 导入
  // ---------------------------------------------------------------------------

  Future<void> _doImport() async {
    if (_importing) return;
    final mapping = _buildMapping();
    setState(() {
      _importing = true;
      _importError = null;
    });
    await widget.controller.importTradesWithMapping(widget.path, mapping, remember: _remember);
    if (!mounted) return;
    final msg = widget.controller.message ?? '';
    if (widget.controller.messageIsError) {
      setState(() {
        _importing = false;
        _importError = msg;
      });
      return;
    }
    Navigator.of(context).pop(ImportMappingResult(message: msg, appliedNote: widget.controller.lastImportMappingNote));
  }

  // ---------------------------------------------------------------------------
  // 界面
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_fileName.isEmpty ? '列映射导入' : '列映射导入：$_fileName'),
        actions: [
          IconButton(
            tooltip: '关闭',
            onPressed: _importing ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: _loadError != null ? _errorView(context, _loadError!) : _body(context),
    );
  }

  Widget _errorView(BuildContext context, String message) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 40, color: cs.error),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: tt.bodyLarge),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _exportTemplate(context),
                    icon: const Icon(Icons.download, size: 18),
                    label: const Text('下载模板'),
                  ),
                  FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('返回')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportTemplate(BuildContext context) async {
    await widget.controller.exportTradeTemplate();
    if (!context.mounted) return;
    showTopToast(context, '模板已生成并打开所在文件夹');
  }

  Widget _body(BuildContext context) {
    return Column(
      children: [
        _stepBar(context),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              if (_step == 0) ..._step1(context),
              if (_step == 1) ..._step2(context),
              if (_step == 2) ..._step3(context),
            ],
          ),
        ),
        const Divider(height: 1),
        _footer(context),
      ],
    );
  }

  Widget _stepBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    const labels = ['① 选工作表与表头行', '② 列对应与口径', '③ 确认导入'];
    final children = <Widget>[];
    for (var i = 0; i < labels.length; i++) {
      final active = i == _step;
      final done = i < _step;
      final color = active || done ? cs.primary : cs.outline;
      children.add(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: active ? cs.primary : (done ? cs.primaryContainer : cs.surfaceContainerHighest),
            child: done
                ? Icon(Icons.check, size: 14, color: cs.onPrimaryContainer)
                : Text('${i + 1}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: active ? cs.onPrimary : cs.outline)),
          ),
          const SizedBox(width: 6),
          Text(labels[i], style: tt.bodyMedium?.copyWith(color: color, fontWeight: active ? FontWeight.w600 : FontWeight.normal)),
        ],
      ));
      if (i < labels.length - 1) {
        children.add(Container(
          width: 36,
          height: 2,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          color: i < _step ? cs.primary : cs.outlineVariant,
        ));
      }
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(children: children),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final preview = _preview;
    final canNext = _step == 0
        ? (_sheetName != null && _headerRowValid)
        : _step == 1
            ? _buildMapping().isValid && preview != null && preview.errors.isEmpty
            : false;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          if (_step == 1 && _buildMapping().validationErrors.isNotEmpty)
            Expanded(
              child: Text(
                _buildMapping().validationErrors.first,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.error),
              ),
            )
          else if (_step == 2 && preview != null && preview.rows.isNotEmpty)
            Expanded(
              child: Text('将导入 ${preview.rows.length} 行，跳过 ${preview.errors.length} 行', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            )
          else
            const Spacer(),
          TextButton(onPressed: _importing ? null : () => Navigator.of(context).pop(), child: const Text('取消')),
          const SizedBox(width: 8),
          if (_step > 0)
            OutlinedButton(onPressed: _importing ? null : () => _goToStep(_step - 1), child: const Text('上一步')),
          const SizedBox(width: 8),
          if (_step < 2)
            FilledButton(
              onPressed: canNext && !_importing ? () => _goToStep(_step + 1) : null,
              child: const Text('下一步'),
            )
          else
            FilledButton.icon(
              onPressed: _importing || preview == null || preview.rows.isEmpty ? null : _doImport,
              icon: _importing
                  ? const TrackSpinner(size: TrackSpinnerSize.inline)
                  : const Icon(Icons.check, size: 18),
              label: Text(_importing ? '导入并重算中…' : '确认导入${preview == null || preview.rows.isEmpty ? '' : ' ${preview.rows.length} 行'}'),
            ),
        ],
      ),
    );
  }

  // ── 第 1 步：选工作表与表头行 ────────────────────────────────────────────

  List<Widget> _step1(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final rows = _rows;
    final sizeMB = (_bytes?.length ?? 0) / (1024 * 1024);
    final dataRows = _headerRowValid ? rows.length - _headerRow : 0;
    return [
      Text('选工作表与表头行', style: tt.titleMedium),
      const SizedBox(height: 4),
      Text('只读取文件、不修改源文件。大多数券商导出前几行是账户 / 日期范围标题，表头不一定在第 1 行。', style: tt.bodySmall),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<String>(
              initialValue: _sheetName,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '工作表', isDense: true, border: OutlineInputBorder()),
              items: [
                for (final n in _sheets)
                  DropdownMenuItem(value: n, child: Text('$n（${_rowCounts[n] ?? 0} 行）', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                if (v == null || v == _sheetName) return;
                setState(() {
                  _sheetName = v;
                  _headerRow = 1;
                  _headerCtl.text = '1';
                  _applyHeader(resetColumns: true);
                });
              },
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 180,
            child: TextField(
              controller: _headerCtl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '表头在第几行 *',
                isDense: true,
                border: const OutlineInputBorder(),
                errorText: _headerRowValid ? null : '超出范围（共 ${rows.length} 行）',
              ),
              onChanged: (v) {
                final n = int.tryParse(v.trim()) ?? 0;
                setState(() {
                  _headerRow = n;
                  _applyHeader(resetColumns: true);
                });
              },
            ),
          ),
        ],
      ),
      if (_headerRow > _warnHeaderRow && _headerRowValid)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('表头行位置看起来不对：第 $_headerRow 行。确认第 $_headerRow 行确实是列名行后再继续。',
              style: tt.bodySmall?.copyWith(color: cs.error)),
        ),
      if ((_bytes?.length ?? 0) > _warnSizeBytes)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('文件较大（${sizeMB.toStringAsFixed(1)} MB）：解析和导入可能需要几十秒，请耐心等待。',
              style: tt.bodySmall?.copyWith(color: cs.tertiary)),
        ),
      const SizedBox(height: 14),
      Text('表头行下方的前 5 行数据预览（表头行高亮）', style: tt.bodySmall),
      const SizedBox(height: 6),
      if (rows.isEmpty)
        Text('这张工作表是空的。', style: tt.bodySmall?.copyWith(color: cs.error))
      else if (!_headerRowValid)
        Text('表头行（第 $_headerRow 行）超出工作表范围：这张表共 ${rows.length} 行。', style: tt.bodySmall?.copyWith(color: cs.error))
      else ...[
        _sheetPreviewTable(context, rows),
        if (dataRows == 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('这张表有表头但没有数据行——请确认工作表选对了，或换一个文件。',
                style: tt.bodySmall?.copyWith(color: cs.error)),
          )
        else if (dataRows > _warnDataRows)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('数据行较多（$dataRows 行）：导入可能较慢，请耐心等待。', style: tt.bodySmall?.copyWith(color: cs.tertiary)),
          ),
      ],
    ];
  }

  static String _colLetter(int i) {
    var n = i;
    final buf = StringBuffer();
    while (true) {
      buf.write(String.fromCharCode(65 + n % 26));
      n = n ~/ 26 - 1;
      if (n < 0) break;
    }
    return buf.toString().split('').reversed.join();
  }

  Widget _sheetPreviewTable(BuildContext context, List<List<String>> rows) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final hi = _headerRow - 1;
    final width = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m).clamp(1, 40);
    final dataEnd = (hi + 1 + 5) <= rows.length ? hi + 1 + 5 : rows.length;
    Widget cell(String text, {bool header = false, bool bold = false}) => Container(
          width: 128,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          color: header ? cs.primaryContainer : null,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.bodySmall?.copyWith(
              fontWeight: header || bold ? FontWeight.w600 : FontWeight.normal,
              color: header ? cs.onPrimaryContainer : null,
            ),
          ),
        );
    String at(List<String> r, int c) => c < r.length ? r[c].trim() : '';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(6)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 列字母行
            Container(
              color: cs.surfaceContainerHighest,
              child: Row(children: [
                Container(width: 44, padding: const EdgeInsets.symmetric(vertical: 4), alignment: Alignment.center, child: Text('行', style: tt.labelSmall)),
                for (var c = 0; c < width; c++)
                  Container(width: 128, padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8), child: Text(_colLetter(c), style: tt.labelSmall)),
              ]),
            ),
            // 表头行
            Row(children: [
              Container(width: 44, padding: const EdgeInsets.symmetric(vertical: 5), alignment: Alignment.center, child: Text('${hi + 1}', style: tt.labelSmall)),
              for (var c = 0; c < width; c++) cell(at(rows[hi], c), header: true),
            ]),
            for (var i = hi + 1; i < dataEnd; i++)
              Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant, width: 0.5))),
                child: Row(children: [
                  Container(width: 44, padding: const EdgeInsets.symmetric(vertical: 5), alignment: Alignment.center, child: Text('${i + 1}', style: tt.labelSmall)),
                  for (var c = 0; c < width; c++) cell(at(rows[i], c)),
                ]),
              ),
          ],
        ),
      ),
    );
  }

  // ── 第 2 步：列对应与口径 ────────────────────────────────────────────────

  List<Widget> _step2(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final headers = _headers;
    final preview = _preview;
    final mapping = _buildMapping();
    final errs = mapping.validationErrors;

    // 哪些列被多个字段共用
    final usedBy = <int, List<TradeField>>{};
    _columns.forEach((f, idx) {
      if (idx != null) usedBy.putIfAbsent(idx, () => []).add(f);
    });
    final shared = <String>[
      for (final e in usedBy.entries)
        if (e.value.length > 1) '「${headers[e.key]}」被多个字段共用（${e.value.map((f) => f.label).join('、')}）——确认无误可继续',
    ];

    final directionMapped = _columns[TradeField.direction] != null;

    return [
      Text('列对应：告诉软件哪一列是什么', style: tt.titleMedium),
      const SizedBox(height: 4),
      Text('可选列 = 当前表头（第 $_headerRow 行）的全部列；「日期」「代码」必需，「数量」与「金额」至少一个。', style: tt.bodySmall),
      const SizedBox(height: 12),
      Wrap(
        spacing: 16,
        runSpacing: 10,
        children: [
          for (final f in TradeField.values) _fieldSelector(context, f, headers),
        ],
      ),
      if (errs.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(errs.join('；'), style: tt.bodySmall?.copyWith(color: cs.error)),
        ),
      for (final s in shared)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(s, style: tt.bodySmall?.copyWith(color: context.statusColors.watchFg)),
        ),
      const SizedBox(height: 18),
      Text('方向来源', style: tt.titleSmall),
      RadioGroup<DirectionSource>(
        groupValue: _directionSource,
        onChanged: (v) => setState(() {
          if (v != null) _directionSource = v;
          _recompute();
        }),
        child: Column(
          children: [
            RadioListTile<DirectionSource>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: DirectionSource.directionColumn,
              enabled: directionMapped,
              title: const Text('A. 有方向列（读「方向」列的文本：买入 / 卖出 / 股息入账 / 红利税 / 送转股…）'),
              subtitle: directionMapped ? null : const Text('还没把「方向」映射到任何一列——请在上方选择，或改选 B'),
            ),
            RadioListTile<DirectionSource>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: DirectionSource.signedQty,
              title: const Text('B. 数量带符号（不读方向列：正数 = 买入、负数 = 卖出；数量 0 按金额正负判股息 / 红利税）'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text('金额口径', style: tt.titleSmall),
      RadioGroup<AmountConvention>(
        groupValue: _amountConvention,
        onChanged: (v) => setState(() {
          if (v != null) _amountConvention = v;
          _recompute();
        }),
        child: Column(
          children: [
            const RadioListTile<AmountConvention>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: AmountConvention.fundsView,
              title: Text('A. 资金视角（推荐默认）：买入为负、卖出为正；股息为正、红利税为负'),
            ),
            const RadioListTile<AmountConvention>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: AmountConvention.tradeView,
              title: Text('B. 交易视角：买入为正、卖出为负（导入时自动把买卖行翻成资金视角，股息 / 红利税不翻）'),
            ),
          ],
        ),
      ),
      if (preview != null) ...[
        const SizedBox(height: 14),
        if (preview.qtySignFilled)
          _note(context, '数量列全为正：已按方向补符号（买入为正、卖出为负）入库。', context.statusColors.infoFg),
        if (preview.amountFlipped)
          _note(context, '金额口径是交易视角：买卖行金额已翻转（买入为负、卖出为正），股息 / 红利税不翻转。', context.statusColors.infoFg),
        for (final w in preview.consistencyWarnings) _note(context, w, context.statusColors.watchFg),
        const SizedBox(height: 6),
        _samplesCard(context, preview),
        if (preview.totalRows > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '按当前对应可解析 ${preview.rows.length} 行，跳过 ${preview.errors.length} 行'
              '${preview.otherCount > 0 ? '，其中 ${preview.otherCount} 行分类为「其他」' : ''}'
              '${preview.errors.isEmpty ? '' : '（首条：${preview.errors.first}）'}',
              style: tt.bodySmall,
            ),
          ),
      ],
    ];
  }

  Widget _note(BuildContext context, String text, Color color) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: tt.bodySmall?.copyWith(color: color))),
        ],
      ),
    );
  }

  Widget _fieldSelector(BuildContext context, TradeField f, List<String> headers) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final selectedIdx = _columns[f];
    final selectedName = selectedIdx != null && selectedIdx < headers.length ? headers[selectedIdx].trim() : null;
    // 候选列（非空表头，按首次出现去重）
    final options = <String>[];
    for (final h in headers) {
      final t = h.trim();
      if (t.isNotEmpty && !options.contains(t)) options.add(t);
    }
    if (selectedName != null && selectedName.isNotEmpty && !options.contains(selectedName)) options.add(selectedName);
    final autoName = _suggestion?.mapping.columns[f];
    final isAuto = _autoMatched.contains(f) && autoName != null && selectedName != null && normHeader(autoName) == normHeader(selectedName);
    // 该列已被别的字段占用
    final usedElsewhere = <String>[];
    _columns.forEach((other, idx) {
      if (other != f && idx != null && idx < headers.length && headers[idx].trim() == selectedName && selectedName != null) {
        usedElsewhere.add(other.label);
      }
    });

    return SizedBox(
      width: 400,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                '${f.label}${f.required ? ' *' : ''}',
                style: tt.bodyMedium?.copyWith(fontWeight: f.required ? FontWeight.w600 : FontWeight.normal),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<int?>(
                  initialValue: selectedName == null ? null : _columns[f],
                  isExpanded: true,
                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('不导入')),
                    for (var i = 0; i < headers.length; i++)
                      if (headers[i].trim().isNotEmpty)
                        DropdownMenuItem<int?>(
                          value: i,
                          child: Text('${_colLetter(i)} 列 · ${headers[i].trim()}', overflow: TextOverflow.ellipsis),
                        ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _columns[f] = v;
                      if (f == TradeField.direction) {
                        _directionSource = v == null ? DirectionSource.signedQty : DirectionSource.directionColumn;
                      }
                      _recompute();
                    });
                  },
                ),
                if (isAuto || usedElsewhere.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      [
                        if (isAuto) '按别名自动匹配',
                        if (usedElsewhere.isNotEmpty) '该列已用于：${usedElsewhere.join('、')}',
                      ].join(' · '),
                      style: tt.labelSmall?.copyWith(
                          color: usedElsewhere.isNotEmpty ? context.statusColors.watchFg : cs.primary),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _v(double v) {
    if (v == 0) return '0';
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    final s = v.toStringAsFixed(4);
    return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }

  static String _signed(double v) => v > 0 ? '+${_v(v)}' : _v(v);

  Widget _samplesCard(BuildContext context, MappedTradePreview preview) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    if (preview.samples.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(8),
        color: cs.surfaceContainerLowest,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('口径确认卡：样例「原文 → 入库值」', style: tt.titleSmall),
          const SizedBox(height: 6),
          for (final s in preview.samples) ...[
            Text(
              '第 ${s.rowNo} 行 原文：${s.rawDir.isEmpty ? '（无方向列）' : '方向=${s.rawDir}'} · 数量=${_v(s.rawQty)} · 价格=${_v(s.rawPrice)} · 金额=${_v(s.rawAmount)}',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Text(
              '→ 入库：${manualClassLabelSimple(s.tradeClass)}（${s.tradeClass.name}） · 数量 ${_signed(s.qty)} · 金额 ${_signed(s.amount)}',
              style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
          ],
          Text('约定：数量 买入为正 / 卖出为负；金额 买入为负（付出）/ 卖出为正（收到）→ 资金视角。', style: tt.labelSmall),
        ],
      ),
    );
  }

  // ── 第 3 步：确认导入 ────────────────────────────────────────────────────

  List<Widget> _step3(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final preview = _preview;
    final mapping = _buildMapping();
    if (preview == null) {
      return [
        Text('确认导入', style: tt.titleMedium),
        const SizedBox(height: 8),
        Text('还没有可解析的结果，请返回上一步检查列对应。', style: tt.bodySmall?.copyWith(color: cs.error)),
      ];
    }
    final rows = preview.rows;
    final errors = preview.errors;
    final shown = rows.take(10).toList();
    return [
      Text('确认导入', style: tt.titleMedium),
      const SizedBox(height: 8),
      Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          Text('将导入 ${rows.length} 行', style: tt.titleMedium?.copyWith(color: cs.primary)),
          Text('跳过 ${errors.length} 行', style: tt.titleMedium?.copyWith(color: errors.isEmpty ? cs.onSurfaceVariant : cs.error)),
          if (preview.otherCount > 0)
            Text('其中「其他」${preview.otherCount} 行（不计入持仓，请确认方向列）', style: tt.bodyMedium?.copyWith(color: context.statusColors.watchFg)),
        ],
      ),
      if (errors.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('跳过原因（前 5 条）：', style: tt.bodySmall),
        for (final e in errors.take(5))
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('· ${e.toString()}', style: tt.bodySmall?.copyWith(color: cs.error)),
          ),
      ],
      for (final w in preview.consistencyWarnings)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('· $w', style: tt.bodySmall?.copyWith(color: context.statusColors.watchFg)),
        ),
      const SizedBox(height: 12),
      Text('前 10 行解析结果（工作表「${mapping.sheetName}」· 表头第 ${mapping.headerRowIndex} 行）', style: tt.bodySmall),
      const SizedBox(height: 6),
      if (shown.isEmpty)
        Text('没有可导入的行——请返回上一步调整列对应。', style: tt.bodySmall?.copyWith(color: cs.error))
      else
        _parsedTable(context, shown),
      if (rows.length > shown.length)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('…… 仅预览前 10 行，确认后将导入全部 ${rows.length} 行', style: tt.labelSmall),
        ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: cs.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: _remember,
          onChanged: (v) => setState(() => _remember = v ?? false),
          title: const Text('记住这套对应关系（同格式文件下次自动套用）'),
          subtitle: Text('存本机 app_meta，最多 5 套，按最后使用时间淘汰；可在数据管理「管理已保存的对应关系」里删除。', style: tt.bodySmall),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        '确认导入 = 写入交易流水（与自动识别导入同一套写库逻辑）→ 自动重算；已在库里的同一笔不会重复入库，'
        '与手工记录同一笔的行会被识别并跳过。',
        style: tt.bodySmall,
      ),
      if (_importError != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_importError!, style: tt.bodyMedium?.copyWith(color: cs.error)),
        ),
    ];
  }

  Widget _parsedTable(BuildContext context, List<TradeDraft> rows) {
    final tt = Theme.of(context).textTheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 30,
        dataRowMaxHeight: 34,
        columnSpacing: 20,
        columns: const [
          DataColumn(label: Text('日期')),
          DataColumn(label: Text('代码')),
          DataColumn(label: Text('方向')),
          DataColumn(label: Text('数量'), numeric: true),
          DataColumn(label: Text('金额'), numeric: true),
          DataColumn(label: Text('分类')),
          DataColumn(label: Text('价格'), numeric: true),
        ],
        rows: [
          for (final r in rows)
            DataRow(cells: [
              DataCell(Text(r.date, style: tt.bodySmall)),
              DataCell(Text(r.code, style: tt.bodySmall)),
              DataCell(Text(manualClassLabelSimple(r.tradeClass), style: tt.bodySmall)),
              DataCell(Text(_signed(r.qty), style: tt.bodySmall)),
              DataCell(Text(_signed(r.amount), style: tt.bodySmall)),
              DataCell(Text(r.tradeClass.name, style: tt.bodySmall)),
              DataCell(Text(_v(r.price), style: tt.bodySmall)),
            ]),
        ],
      ),
    );
  }
}

/// 解析结果表里的方向中文名（与记账表单同一套）。
String manualClassLabelSimple(TradeClass c) => switch (c) {
      TradeClass.buy => '买入',
      TradeClass.sell => '卖出',
      TradeClass.cashDividend => '股息入账',
      TradeClass.dividendTax => '红利税',
      TradeClass.shareBonus => '送转股',
      TradeClass.rightsIssue => '配股',
      TradeClass.shareConvert => '折算',
      TradeClass.other => '其他',
    };