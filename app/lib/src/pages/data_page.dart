// 数据管理：导入交易流水（唯一必须的导入）→ 同步行情并计算 → 手工录入股指估值；
// PBIX 历史数据迁移与旧 Excel 估值导入降级为「高级 / 可选」，不作为前置步骤。

import 'package:core_calc/core_calc.dart' show computeUndervalueRatio, TradeClass, ValuationAlgo;
import 'package:data/data.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../app_info.dart';
import '../format.dart';
import '../nav.dart';
import '../widgets/freshness_bar.dart';
import '../widgets/sync_menu_button.dart';
import '../paths.dart';
import '../widgets/health_card.dart';
import '../widgets/index_link_batch_dialog.dart';
import '../widgets/index_link_dialog.dart';
import '../widgets/info_tip.dart';
import '../widgets/manual_trade_dialog.dart';
import '../widgets/recent_jobs_card.dart';
import '../widgets/top_toast.dart';
import '../ui_error.dart';
import 'import_mapping_page.dart';

class _DataPageData {
  _DataPageData({
    required this.states,
    required this.counts,
    required this.batches,
    required this.recentVals,
    required this.indexNames,
    required this.backups,
    required this.trades,
    required this.tradeCounts,
    required this.savedMappings,
    required this.autoSettings,
    required this.autoState,
    required this.valAlgo,
    required this.valIndexTotal,
    required this.valCoveredCodes,
    required this.valProxyCount,
    required this.valUncoveredCodes,
    required this.valLastDate,
  });
  final List<CalcState> states;
  final Map<String, int> counts;
  final List<ImportBatche> batches;
  final List<FactValuation> recentVals;
  final List<String> indexNames;
  final List<BackupInfo> backups;

  /// 交易流水（最近 200 条，含派生来源；按 [_tradeFilter] 过滤）。
  final List<TradeRowView> trades;
  final Map<TradeSource, int> tradeCounts;
  final List<SavedTradeMapping> savedMappings;

  /// 自动同步（v0.8）：当前设置与上次运行状态。
  final TradeAutoSyncSettings autoSettings;
  final TradeAutoSyncState autoState;

  /// 自动估值摘要（v1.1）：当前算法 / 覆盖 X/Y / 代理数 / 未覆盖代码 / 最近估值日期。
  final ValuationAlgo valAlgo;
  final int valIndexTotal;
  final List<String> valCoveredCodes;
  final int valProxyCount;
  final List<String> valUncoveredCodes;
  final String? valLastDate;
}

class DataPage extends StatefulWidget {
  const DataPage({super.key, required this.controller, this.onOpenPage});
  final AppController controller;

  /// 跳转其他一级页（目前只用于「说明」旁的「帮助页：数据从哪来」）。
  final ValueChanged<int>? onOpenPage;

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  final _excelDir = TextEditingController();
  final _migDir = TextEditingController();
  final _valFile = TextEditingController();
  final _assetsFile = TextEditingController();
  final _valIndexText = TextEditingController();
  final _valDate = TextEditingController();
  final _valLow = TextEditingController();
  final _valPe = TextEditingController();
  final _valRoe = TextEditingController();
  final _valProsperity = TextEditingController();
  final _valApiEndpoint = TextEditingController();
  final _valApiToken = TextEditingController();
  final _valApiStart = TextEditingController();
  final _valApiEnd = TextEditingController();
  bool _valOverwriteManual = false;
  bool _valTokenVisible = false;
  bool _valTesting = false;
  String? _valTestResult;
  List<ValuationSyncResult> _valSyncResults = const [];
  bool _valSyncing = false;
  final _backupPwd = TextEditingController();
  bool _backupPwdVisible = false;
  // 自动同步交易流水（v0.8）：监视 家庭资产数据.xlsx 与 交割单 文件夹
  final _autoExcel = TextEditingController();
  final _autoBroker = TextEditingController();
  final _autoExcluded = TextEditingController();
  bool _autoEnabled = true;
  bool _autoInited = false;

  /// v1.0 Wave 5（需求 8.1）：同步卡片默认只留「一行状态 + 动作」，
  /// 路径设置与 500 字说明折起来 —— 首屏不再被一段长文顶走三屏。
  bool _syncSetupOpen = false;
  bool _syncHelpOpen = false;
  String _autoHolder = TradeAutoSyncSettings().holder;
  String _autoChannel = TradeAutoSyncSettings().channel;
  String? _valIndex;
  bool _valShowErrors = false;
  String? _valSaved;
  Future<_DataPageData>? _future;
  TradeSource? _tradeFilter;
  int _tradeTotal = 0;

  /// 组合页「今日成交 / 在数据管理查看」带过来的预置过滤（v1.0 需求 7.3；一次性）。
  String? _tradeDate;
  String? _tradeCode;
  bool get _hasTradeFocus => _tradeDate != null || _tradeCode != null;

  @override
  void initState() {
    super.initState();
    _excelDir.text = defaultFinanceDir();
    _migDir.text = defaultMigrationDir();
    if (_excelDir.text.isNotEmpty) {
      _valFile.text = '${_excelDir.text}\\家庭投资数据.xlsx';
    }
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    _valDate.text = '${now.year}-${two(now.month)}-${two(now.day)}';
    _valApiEnd.text = '${now.year}-${two(now.month)}-${two(now.day)}';
    final start = DateTime(now.year - 1, now.month, now.day);
    _valApiStart.text = '${start.year}-${two(start.month)}-${two(start.day)}';
    widget.controller.valuationSync.readEndpoint().then((v) {
      if (v != null && v.isNotEmpty && _valApiEndpoint.text.isEmpty) _valApiEndpoint.text = v;
    }).catchError((_) {});
    widget.controller.valuationSync.readToken().then((v) {
      if (v != null && v.isNotEmpty && _valApiToken.text.isEmpty && mounted) _valApiToken.text = v;
    }).catchError((_) {});
    widget.controller.addListener(_onController);
    _applyPendingFocus();
    _reload();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    for (final c in [
      _excelDir,
      _migDir,
      _valFile,
      _assetsFile,
      _valIndexText,
      _valDate,
      _valLow,
      _valPe,
      _valRoe,
      _valProsperity,
      _valApiEndpoint,
      _valApiToken,
      _valApiStart,
      _valApiEnd,
      _backupPwd,
      _autoExcel,
      _autoBroker,
      _autoExcluded,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onController() {
    if (!mounted || widget.controller.busy) return;
    _applyPendingFocus();
    _reload();
  }

  /// 取走组合页留下的一次性过滤（日期 + 来源 + 代码）。
  void _applyPendingFocus() {
    final f = widget.controller.takeTradeFocus();
    if (f == null) return;
    _tradeFilter = f.source;
    _tradeDate = f.date;
    _tradeCode = f.code;
  }

  /// 清掉「来自组合页」的日期 / 代码预置过滤（来源 chip 回到「全部」）。
  void _clearTradeFocus() {
    setState(() {
      _tradeFilter = null;
      _tradeDate = null;
      _tradeCode = null;
    });
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _openIndexLink() async {
    if (widget.controller.busy) return;
    await showDialog<void>(
      context: context,
      builder: (_) => IndexLinkDialog(controller: widget.controller),
    );
    if (mounted) _reload();
  }

  Future<void> _openIndexLinkBatch() async {
    if (widget.controller.busy) return;
    await showDialog<void>(
      context: context,
      builder: (_) => IndexLinkBatchDialog(controller: widget.controller),
    );
    if (mounted) _reload();
  }

  /// 自动关联指数（v1.1）：打开批量弹窗并自动开始在线评估（基金 F10 / 行业映射 / 东财板块 / 相关性）。
  Future<void> _openIndexLinkAuto() async {
    if (widget.controller.busy) return;
    await showDialog<void>(
      context: context,
      builder: (_) => IndexLinkBatchDialog(controller: widget.controller, runOnlineOnOpen: true),
    );
    if (mounted) _reload();
  }

  Future<_DataPageData> _load() async {
    final q = widget.controller.queries;
    final states = await q.calcStates();
    final counts = await q.factRowCounts();
    final batches = await q.recentBatches(limit: 10);
    final recentVals = await q.recentValuations(limit: 12);
    final names = await q.valuationIndexNames();
    final backups = await widget.controller.listBackups();
    // v0.7：交易流水列表（来源派生 / 筛选计数）与已保存的列映射（「管理已保存的对应关系」）
    final trades = await widget.controller.ledger.recent(
      source: _tradeFilter,
      date: _tradeDate,
      code: _tradeCode,
      limit: 200,
    );
    final tradeCounts = await widget.controller.ledger.sourceCounts();
    final savedMappings = await widget.controller.listSavedMappings();
    _tradeTotal = tradeCounts.values.fold<int>(0, (a, b) => a + b);
    // v0.8：自动同步设置与上次运行状态（输入框只在首次加载时回填，避免刷新覆盖用户正在编辑的内容）
    final autoSettings = await widget.controller.loadAutoSyncSettings();
    final autoState = await widget.controller.autoSyncState();
    if (!_autoInited) {
      _autoExcel.text = autoSettings.excelPath;
      _autoBroker.text = autoSettings.brokerDir;
      _autoExcluded.text = (autoSettings.excludedCodes.toList()..sort()).join(', ');
      _autoEnabled = autoSettings.enabled;
      _autoHolder = autoSettings.holder;
      _autoChannel = autoSettings.channel;
      _autoInited = true;
    }
    // 补充：尚未有估值记录的指数类标的名称（方便录入）
    final ins = await q.instruments();
    for (final r in ins) {
      if (((r.investType ?? '') == '指数' || (r.investWay ?? '') == '指数') && r.name != null && r.name!.isNotEmpty && !names.contains(r.name)) {
        names.add(r.name!);
      }
    }
    names.sort();
    // v1.1：自动估值摘要（与计算管线同一估值键解析：代理估值键 + 是否已有估值行）
    final valAlgo = await widget.controller.loadValuationAlgo();
    final localIdxRows = await widget.controller.db.customSelect('''
      SELECT DISTINCT i.index_code AS idx_code, COALESCE(j.name, i.index_code) AS idx_name,
             j.valuation_name AS vname
      FROM dim_instruments i
      LEFT JOIN dim_indices j ON j.code = i.index_code
      WHERE i.index_code IS NOT NULL AND i.index_code <> ''
        AND UPPER(i.index_code) NOT LIKE 'BK%'
        AND (i.code IN (SELECT code FROM tracked_instruments)
             OR i.code IN (SELECT a.code FROM fact_position_daily p
                           JOIN dim_accounts a ON a.id = p.account_id
                           WHERE p.holding_qty > 0))
      ORDER BY 1
    ''').get();
    final valKeys = await loadValuationKeyResolution(widget.controller.db);
    final valDateRows = await widget.controller.db.customSelect(
      'SELECT index_name AS name, MAX(date) AS d FROM fact_valuations GROUP BY index_name',
    ).get();
    final lastDateByKey = <String, String>{
      for (final r in valDateRows)
        if ((r.data['name'] as String? ?? '').trim().isNotEmpty) (r.data['name'] as String).trim(): (r.data['d'] as String? ?? ''),
    };
    final covered = <String>[];
    final uncovered = <String>[];
    var proxyCount = 0;
    String? lastDate;
    for (final r in localIdxRows) {
      final code = (r.data['idx_code'] as String? ?? '').trim().toUpperCase();
      final name = (r.data['idx_name'] as String? ?? '').trim();
      if (code.isEmpty) continue;
      final rawKey = ((r.data['vname'] as String? ?? '').trim().isEmpty ? name : (r.data['vname'] as String).trim());
      final effKey = valKeys.resolution.effectiveKeyByLocalCode[code] ?? rawKey;
      final d = lastDateByKey[effKey];
      if (d != null && d.isNotEmpty) {
        covered.add(code);
        if (effKey != rawKey) proxyCount++;
        if (lastDate == null || d.compareTo(lastDate) > 0) lastDate = d;
      } else {
        uncovered.add(code);
      }
    }
    return _DataPageData(
      states: states,
      counts: counts,
      batches: batches,
      recentVals: recentVals,
      indexNames: names,
      backups: backups,
      trades: trades,
      tradeCounts: tradeCounts,
      savedMappings: savedMappings,
      autoSettings: autoSettings,
      autoState: autoState,
      valAlgo: valAlgo,
      valIndexTotal: covered.length + uncovered.length,
      valCoveredCodes: covered,
      valProxyCount: proxyCount,
      valUncoveredCodes: uncovered,
      valLastDate: lastDate,
    );
  }

  // ---------------------------------------------------------------------------
  // 自动同步交易流水（v0.8：监视 Excel 与 交割单 文件夹）
  // ---------------------------------------------------------------------------

  Set<String> _parseExcludedCodes() {
    final parts = _autoExcluded.text.split(RegExp(r'[,，;；\s]+')).map((e) => e.trim().toUpperCase()).where((e) => e.isNotEmpty);
    final set = parts.toSet();
    return set.isEmpty ? const {'949999'} : set;
  }

  /// 保存同步设置。忽略的证券代码变了 → 由控制器把这些标的已入库的交易流水、账户、账本、
  /// 指标/决策与行情从库里清掉（v1.0.6：忽略 = 导入交易流水时整行忽略、库里不留它的流水）。
  Future<void> _saveAutoSync() async {
    if (widget.controller.busy) return;
    final s = TradeAutoSyncSettings(
      enabled: _autoEnabled,
      excelPath: _autoExcel.text.trim(),
      brokerDir: _autoBroker.text.trim(),
      excludedCodes: _parseExcludedCodes(),
      holder: _autoHolder,
      channel: _autoChannel,
    );
    await widget.controller.saveAutoSyncSettings(s);
    if (!mounted) return;
    setState(() {
      _autoExcluded.text = (s.excludedCodes.toList()..sort()).join(', ');
    });
    final purged = widget.controller.lastIgnoredPurge;
    final extra = purged == null || !purged.changed ? '' : '；${purged.summary}（组合市值与成本已随之更新）';
    _toast('同步设置已保存$extra${s.enabled ? '，之后打开软件会自动检查一次' : '（启动时不再自动检查）'}');
  }

  Future<void> _toggleAutoSync(bool v) async {
    setState(() => _autoEnabled = v);
    final s = TradeAutoSyncSettings(
      enabled: v,
      excelPath: _autoExcel.text.trim(),
      brokerDir: _autoBroker.text.trim(),
      excludedCodes: _parseExcludedCodes(),
      holder: _autoHolder,
      channel: _autoChannel,
    );
    await widget.controller.saveAutoSyncSettings(s);
    if (mounted) {
      _toast(v ? '已开启：打开软件时自动检查一次交易流水（不再定时轮询）' : '已关闭启动检查（仍可点「同步行情并计算」或「只检查交易流水」）');
    }
  }


  static String _fmtRunAt(String? iso) {
    if (iso == null || iso.isEmpty) return '尚未检查';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  /// 交易流水来源筛选（全部 / 手工录入 / Excel 导入 / 交割单 / 历史迁移）。
  void _setTradeFilter(TradeSource? source) {
    if (_tradeFilter == source) return;
    setState(() => _tradeFilter = source);
    _reload();
  }

  // ---------------------------------------------------------------------------
  // 手工记账（v0.7）与列映射向导（v0.6）
  // ---------------------------------------------------------------------------

  /// 「记一笔」：打开与决策明细共用的 ManualTradeDialog；保存成功后顶部提示并刷新列表。
  /// 保存成功且知道写入行 id 时，顶部提示带 8 秒「撤销」（v1.0 需求 7.5）。
  Future<void> _recordManual({String? code, String? name}) async {
    if (widget.controller.busy) return;
    final res = await showDialog<ManualTradeResult>(
      context: context,
      builder: (_) => ManualTradeDialog(controller: widget.controller, initialCode: code, initialName: name),
    );
    if (!mounted || res == null) return;
    final isErr = widget.controller.messageIsError;
    if (res.recorded && !isErr && res.tradeId != null) {
      final id = res.tradeId!;
      showTopToast(context, res.message, actionLabel: '撤销', onAction: () => _undoManual(id));
    } else {
      _toast(res.message, isError: isErr);
    }
    _reload();
    if (res.recorded && !res.tracked && !isErr) {
      await _offerTrack(res);
    }
  }

  /// 「记一笔」保存后 8 秒内「撤销」：删掉这一条并重算。
  Future<void> _undoManual(int id) async {
    if (!mounted || widget.controller.busy) return;
    await widget.controller.deleteManualTrade(id);
    if (!mounted) return;
    _toast(widget.controller.message ?? '', isError: widget.controller.messageIsError);
    _reload();
  }

  /// 编辑一条手工录入的流水（v1.0 需求 7.4）：同一弹窗的编辑态；非手工来源只读。
  Future<void> _editManual(TradeRowView row) async {
    if (widget.controller.busy) return;
    if (!row.deletable) {
      _toast('只增不删：来源行请改源文件后重新同步', isError: true);
      return;
    }
    final res = await showDialog<ManualTradeResult>(
      context: context,
      builder: (_) => ManualTradeDialog(controller: widget.controller, initial: row.trade),
    );
    if (!mounted || res == null) return;
    _toast(res.message, isError: widget.controller.messageIsError);
    _reload();
  }

  /// 非持仓类流水（股息 / 卖空等）记到了不在追踪范围的标的：提供「加入追踪」后续入口。
  Future<void> _offerTrack(ManualTradeResult res) async {
    if (!mounted || widget.controller.busy) return;
    final add = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${res.code} 不在追踪范围'),
        content: SizedBox(
          width: 400,
          child: Text(
            '这笔${res.name.isEmpty ? '' : ' ${res.name}'}的流水已记入账本，但该标的不在追踪范围，不会出现在决策台。\n\n是否把它加入追踪并重算？',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('暂不')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('加入追踪')),
        ],
      ),
    );
    if (add != true || !mounted) return;
    await widget.controller.trackCode(res.code);
    if (!mounted) return;
    _toast(widget.controller.message ?? '', isError: widget.controller.messageIsError);
    _reload();
  }

  /// 删除一条手工录入的流水（二次确认写明对复盘的影响）；Excel / 历史迁移的记录不提供删除。
  Future<void> _deleteManual(TradeRowView row) async {
    if (widget.controller.busy) return;
    final t = row.trade;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这条手工记录？'),
        content: SizedBox(
          width: 440,
          child: Text(
            '将删除：${t.date}  ${t.code}  ${_classLabelOf(t.tradeClass)}  数量 ${fmtQty(t.qty)}  金额 ${fmtMoney(t.amount)}。\n\n'
            '删除后会重算账本：持仓数量、持仓收益率与后续的加仓 / 减仓决策都可能随之改变；已采纳的历史网格不会自动改写（如需更新请到「决策 → 明细」点「采纳当前网格」）。\n'
            '删除后无法恢复（除非恢复之前的数据库备份）。',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('确认删除并重算'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.controller.deleteManualTrade(t.id);
    if (!mounted) return;
    _toast(widget.controller.message ?? '', isError: widget.controller.messageIsError);
    _reload();
  }

  Future<void> _pickTradesFile() async {
    if (widget.controller.busy) return;
    const group = XTypeGroup(label: 'Excel 工作簿', extensions: ['xlsx']);
    final picked = await openFile(acceptedTypeGroups: const [group]);
    if (picked == null || !mounted) return;
    _assetsFile.text = picked.path;
    await widget.controller.importTradesExcel(picked.path);
    if (!mounted) return;
    final m = widget.controller.message;
    if (m != null) _toast(m, isError: widget.controller.messageIsError);
  }

  Future<void> _importTradesFromPath() async {
    if (widget.controller.busy) return;
    await widget.controller.importTradesExcel(_assetsFile.text);
    if (!mounted) return;
    final m = widget.controller.message;
    if (m != null) _toast(m, isError: widget.controller.messageIsError);
  }

  /// 「我的表列名不一样…（自定义对应）」：选文件 → 打开列映射向导（三步）。
  Future<void> _pickAndMapFile() async {
    if (widget.controller.busy) return;
    const group = XTypeGroup(label: 'Excel 工作簿', extensions: ['xlsx']);
    final picked = await openFile(acceptedTypeGroups: const [group]);
    if (picked == null || !mounted) return;
    _assetsFile.text = picked.path;
    await _openMappingWizard(picked.path);
  }

  /// 打开列映射向导（独立页面）；导入完成后回到本页顶部提示 + 保留「本次使用映射：…」。
  Future<void> _openMappingWizard(String path, {TradeMapping? initial}) async {
    if (widget.controller.busy) return;
    final p = path.trim();
    if (p.isEmpty) {
      _toast('请先在上方选择文件或粘贴 .xlsx 路径', isError: true);
      return;
    }
    final res = await Navigator.of(context).push<ImportMappingResult>(
      MaterialPageRoute(
        builder: (_) => ImportMappingPage(controller: widget.controller, path: p, initialMapping: initial),
      ),
    );
    if (!mounted) return;
    if (res != null) _toast(res.message);
    _reload();
  }

  /// 「管理已保存的对应关系」：列表 + 删除（只删记忆，不动已导入的流水）。
  Future<void> _openSavedMappings() async {
    if (widget.controller.busy) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _SavedMappingsDialog(controller: widget.controller),
    );
    if (mounted) _reload();
  }

  static String _classLabelOf(String name) {
    for (final c in TradeClass.values) {
      if (c.name == name) return manualClassLabel(c);
    }
    return name;
  }

  /// 就近反馈：顶部提示条，避免用户去窗口最底部找结果（UX-13）。
  void _toast(String text, {bool isError = false}) {
    if (!mounted) return;
    showTopToast(context, text, isError: isError);
  }

  Future<void> _createBackup() async {
    final pwd = _backupPwd.text;
    if (pwd.length < BackupService.minPasswordLength) {
      _toast('备份口令至少 ${BackupService.minPasswordLength} 位（口令不保存，忘记将无法恢复备份）');
      return;
    }
    await widget.controller.createBackup(pwd);
  }

  Future<void> _restoreBackup(BackupInfo b) async {
    final pwd = _backupPwd.text;
    if (pwd.isEmpty) {
      _toast('请先在上方输入这份备份的口令，再点「恢复」');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认恢复备份'),
        content: Text(
          '将用备份「${b.name}」（${_fmtTime(b.modifiedAt)}，${_fmtBytes(b.sizeBytes)}）覆盖当前数据库的全部内容。\n\n'
          '此操作不可撤销；恢复前建议先点「立即备份」保存当前数据。恢复成功后界面会自动重新加载。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('确认恢复')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.controller.restoreBackup(b.path, pwd);
  }

  static String _fmtTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  static String _fmtBytes(int n) {
    if (n < 1024) return '$n B';
    if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
    if (n < 1024 * 1024 * 1024) return '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(n / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  static double? _num(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  /// 数据体检的修复入口：按体检给的建议直接触发对应动作。
  void _handleHealthFix(HealthFix fix) {
    _applyHealthFix(fix);
  }

  /// 供「一键修复」按顺序 await 的版本（补日历 → 同步并计算 → 重新计算）。
  Future<void> _applyHealthFix(HealthFix fix) async {
    final c = widget.controller;
    switch (fix) {
      case HealthFix.sync:
        await c.syncAndCalc();
      case HealthFix.recalc:
        await c.runCalc();
      case HealthFix.calendar:
        await c.syncCalendar();
      case HealthFix.valuation:
        _toast('请在下方「股指估值」区填写或点「高级：在线估值同步」拉取');
      case HealthFix.none:
        break;
    }
  }

  /// 按「家庭投资数据.xlsx → 股指估值数据」原表公式，由 PE/PB百分位、ROE、景气度自动算低估比例。
  void _syncLow() {    final v = computeUndervalueRatio(
      pePbPct: _num(_valPe.text),
      roe: _num(_valRoe.text),
      prosperity: _num(_valProsperity.text),
    );
    final t = v == null ? '' : v.toStringAsFixed(4);
    if (_valLow.text != t) _valLow.text = t;
  }

  /// 估值表单的字段级校验（UX-11）：非法值不落库，并在字段下方给出原因与正确格式。
  Map<String, String?> _valFieldErrors() {
    String? ratioError(String raw, double max, String rangeHint) {
      final t = raw.trim();
      if (t.isEmpty) return null; // 允许留空，空项分子分母都不计
      final v = double.tryParse(t);
      if (v == null) return '请填数字（$rangeHint）';
      if (v < 0 || v > max) return '超出范围，$rangeHint';
      return null;
    }

    String? dateError;
    final date = _valDate.text.trim();
    if (date.isEmpty) {
      dateError = '请填写日期';
    } else {
      final shapeOk = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date);
      if (!shapeOk || DateTime.tryParse(date) == null) dateError = '格式 YYYY-MM-DD，如 2026-12-25';
    }
    return {
      'date': dateError,
      'pe': ratioError(_valPe.text, 1, '填小数 0–1，如 0.35'),
      'roe': ratioError(_valRoe.text, 1, '填小数 0–1，如 0.15'),
      'prosperity': ratioError(_valProsperity.text, 100, '范围 0–100'),
    };
  }

  Future<void> _saveValuation(_DataPageData data) async {
    setState(() => _valShowErrors = true);
    final errs = _valFieldErrors();
    String? firstError;
    for (final e in errs.values) {
      if (e != null) {
        firstError = e;
        break;
      }
    }
    if (firstError != null) {
      _toast('估值未保存：$firstError', isError: true);
      return;
    }
    final idx = data.indexNames.isNotEmpty
        ? ((_valIndex != null && data.indexNames.contains(_valIndex)) ? _valIndex! : data.indexNames.first)
        : _valIndexText.text.trim();
    if (idx.isEmpty) {
      _toast('估值未保存：请填写或选择指数名称', isError: true);
      return;
    }
    final pe = _num(_valPe.text);
    final roe = _num(_valRoe.text);
    final prosperity = _num(_valProsperity.text);
    await widget.controller.saveValuation(
      indexName: idx,
      date: _valDate.text.trim(),
      undervalueRatio: computeUndervalueRatio(pePbPct: pe, roe: roe, prosperity: prosperity),
      pePbPct: pe,
      roe: roe,
      prosperity: prosperity,
    );
    if (!mounted) return;
    setState(() {
      _valSaved = widget.controller.messageIsError ? null : (widget.controller.message ?? '估值已保存');
    });
    if (widget.controller.messageIsError) _toast(widget.controller.message ?? '估值保存失败', isError: true);
    _reload();
  }

  /// 测试估值接口连通性：用第一个关联指数试拉一小段，结果就地显示（UX-12）。
  Future<void> _testValuationEndpoint() async {
    final ep = _valApiEndpoint.text.trim();
    if (ep.isEmpty) {
      _toast('请先填写估值接口地址', isError: true);
      return;
    }
    setState(() {
      _valTesting = true;
      _valTestResult = null;
    });
    try {
      final msg = await widget.controller.testValuationEndpoint(
        endpoint: ep,
        token: _valApiToken.text,
        startDate: _valApiStart.text.trim(),
        endDate: _valApiEnd.text.trim(),
      );
      if (!mounted) return;
      setState(() => _valTestResult = '✓ $msg');
      _toast(msg);
    } catch (e) {
      if (!mounted) return;
      setState(() => _valTestResult = '✗ 连接失败：${fmtError(e)}');
      _toast('连接失败：${fmtError(e)}', isError: true);
    } finally {
      if (mounted) setState(() => _valTesting = false);
    }
  }

  /// 逐指数同步并保留每只指数的结果行（UX-12）。
  Future<void> _syncValuations() async {
    final ep = _valApiEndpoint.text.trim();
    if (ep.isEmpty) {
      _toast('请先填写估值接口地址', isError: true);
      return;
    }
    try {
      Uri.parse(ep);
    } catch (_) {
      _toast('接口地址格式不正确', isError: true);
      return;
    }
    setState(() {
      _valSyncing = true;
      _valSyncResults = const [];
    });
    try {
      await widget.controller.valuationSync.saveEndpoint(ep, token: _valApiToken.text.trim());
      final results = await widget.controller.syncValuations(
        startDate: _valApiStart.text.trim(),
        endDate: _valApiEnd.text.trim(),
        overwriteManual: _valOverwriteManual,
      );
      if (!mounted) return;
      setState(() => _valSyncResults = results);
      final ok = results.where((r) => r.ok).length;
      _toast('估值同步完成：成功 $ok/${results.length} 个指数', isError: ok == 0);
    } catch (e) {
      if (!mounted) return;
      _toast('估值同步失败：${fmtError(e)}', isError: true);
    } finally {
      if (mounted) setState(() => _valSyncing = false);
    }
  }

  /// 逐指数同步结果表：指数 / 抓取 / 写入 / 跳过手工 / 状态 / 说明。
  Widget _valSyncTable(BuildContext context, List<ValuationSyncResult> rows) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('本次同步结果（${rows.where((r) => r.ok).length}/${rows.length} 个指数成功）', style: tt.titleSmall),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowHeight: 34,
            dataRowMinHeight: 30,
            dataRowMaxHeight: 42,
            columns: const [
              DataColumn(label: Text('指数')),
              DataColumn(label: Text('抓取'), numeric: true),
              DataColumn(label: Text('写入'), numeric: true),
              DataColumn(label: Text('跳过手工'), numeric: true),
              DataColumn(label: Text('状态')),
              DataColumn(label: Text('说明')),
            ],
            rows: [
              for (final r in rows)
                DataRow(cells: [
                  DataCell(Text(r.indexName)),
                  DataCell(Text('${r.fetched}')),
                  DataCell(Text('${r.written}')),
                  DataCell(Text('${r.skippedManual}')),
                  DataCell(Text(
                    r.ok ? '成功' : '失败',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: r.ok ? cs.primary : cs.error, fontWeight: FontWeight.w600),
                  )),
                  DataCell(ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      r.message ?? (r.ok ? '抓取 ${r.fetched} 条，写入 ${r.written} 条，跳过非接口记录 ${r.skippedManual} 条' : '—'),
                      style: tt.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )),
                ]),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      appBar: AppBar(
        title: const Text('数据管理'),
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        actions: [IconButton(tooltip: '刷新', onPressed: _reload, icon: const Icon(Icons.refresh))],
      ),
      body: FutureBuilder<_DataPageData>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return CenteredErrorPanel(error: snap.error, retry: _reload);
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final data = snap.data!;
          return ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final busy = c.busy;
              final valErrs = _valFieldErrors();
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // v1.0：数据新鲜度（流水 / 行情 / 决策三级）
                    FreshnessBar(controller: c, scope: '数据管理', onRefreshPage: _reload),
                    const SizedBox(height: 12),
                    // v1.x 体验优化：最常用的动作放到第一屏（原先藏在「交易流水」卡片标题行，
                    // 要滚约 4 屏才看到）。保存后只按受影响范围重算，不再等全库重建。
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.icon(
                          key: const Key('record-manual-top'),
                          onPressed: busy ? null : () => _recordManual(),
                          icon: const Icon(Icons.edit_note),
                          label: const Text('记一笔'),
                        ),
                        Text(
                          '手工记一笔买入 / 卖出 / 股息 / 送转股，保存后只重算这笔流水影响的部分',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    HealthCard(
                      queries: c.health,
                      busy: busy,
                      revision: c.revision,
                      onFix: (fix) => _handleHealthFix(fix),
                      onFixAsync: _applyHealthFix,
                    ),
                    const SizedBox(height: 12),
                    // v1.0：最近动作（ops.recent 收据列表）
                    RecentJobsCard(controller: c),
                    const SizedBox(height: 12),
                    _section(context, '同步交易流水（监视「家庭资产数据.xlsx」与「交割单」文件夹）', [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Switch(value: _autoEnabled, onChanged: busy ? null : _toggleAutoSync),
                          Text(
                            _autoEnabled ? '打开软件时自动检查一次' : '启动时不自动检查',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          // v1.0：统一同步入口（主按钮 = 同步行情并计算；菜单可「只检查交易流水」）。
                          SyncMenuButton(controller: c, scope: '数据管理', onRefreshPage: _reload),
                          Text(
                            '上次检查：${_fmtRunAt(data.autoState.lastRunAt)} · ${data.autoState.lastResult ?? '尚未检查'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TextButton.icon(
                            key: const Key('sync-setup-toggle'),
                            onPressed: () => setState(() => _syncSetupOpen = !_syncSetupOpen),
                            icon: Icon(
                              _syncSetupOpen ? Icons.expand_less : Icons.expand_more,
                              size: 18,
                            ),
                            label: Text(_syncSetupOpen ? '收起路径设置' : '路径与忽略代码'),
                          ),
                          TextButton.icon(
                            key: const Key('sync-help-toggle'),
                            onPressed: () => setState(() => _syncHelpOpen = !_syncHelpOpen),
                            icon: Icon(
                              _syncHelpOpen ? Icons.expand_less : Icons.expand_more,
                              size: 18,
                            ),
                            label: Text(_syncHelpOpen ? '收起说明' : '说明'),
                          ),
                          if (widget.onOpenPage != null)
                            TextButton(
                              onPressed: () => widget.onOpenPage!(NavPage.more),
                              child: const Text('帮助页：数据从哪来 ›'),
                            ),
                        ],
                      ),
                      if (_syncSetupOpen) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              width: 560,
                              child: _pathField(_autoExcel, '家庭资产数据.xlsx 路径（只读其中的交易流水工作表）'),
                            ),
                            SizedBox(
                              width: 560,
                              child: _pathField(_autoBroker, '交割单文件夹路径（只读其中的 .xls / .csv 文本交割单）'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: 560,
                          child: _pathField(
                            _autoExcluded,
                            '忽略的证券代码（逗号分隔；导入交易流水时整行忽略、不入库，如 940018 场外货币基金）',
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: busy ? null : _saveAutoSync,
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('保存设置'),
                        ),
                      ],
                      if (_syncHelpOpen) ...[
                        const SizedBox(height: 6),
                        Text(
                          '怎么工作：打开软件时（或点上方「同步」→「只检查交易流水」/ 组合页「同步行情并计算」）才检查一次，只看两个来源的大小与修改时间（不读内容），有变化才导入 —— '
                          '不做定时轮询：交割单一天只更新一次，没必要每 15 秒扫一遍。'
                          '① 家庭资产数据.xlsx：只取交易流水表里还没入库的行；② 交割单文件夹：多个文件可重叠（后导出的文件常带前一日的尾部行），按内容与成交编号跨文件去重，'
                          '再与 Excel / 库里已有流水按「同日期 + 同代码 + 同方向 + 数量 + 金额（±1 元）」做语义去重，同一笔交易只留一条（Excel 已在库里的优先保留），'
                          '并行的来源列会标明「交割单」；命中忽略代码的行整行忽略、不入库（默认 949999，Excel 与交割单都生效）。有新流水才触发增量重算，计算失败时流水不丢、可到数据体检重算。\n'
                          '忽略代码 = 导入交易流水时整行忽略：Excel 与交割单里命中这些代码的行一律不导入（不写流水、不建账户）；'
                          '把已经入库的代码加进忽略清单并保存，会把它从库里清掉——交易流水、账户、账本、指标/决策与行情一并移除（组合市值与成本随之更新），'
                          '之后每次打开软件也会自动清一次残留。被忽略的标的自然不取行情、不算指标与决策；'
                          '想让它照常取行情，可在追踪页手动添加（手动添加优先，但它的交易流水仍按忽略清单不入库）。\n'
                          '金额口径：买入成本、卖出净额一律取交割单的「发生金额」（最终结算金额，已含手续费 / 印花税 / 过户费），'
                          '不用「成交单价 × 数量」反推 —— 买价会偏低、卖价会偏高，收益就虚了；该列为空时才按「数量 × 价格 ± 三费」补齐并给出提示。\n'
                          '取舍：只增不删 —— 从 Excel 删掉某行或移走交割单文件不会删除库里已有流水（流水是事实记录，避免误删）；文件正被其它程序占用时本轮跳过并提示，关掉 Excel 后再点一次即可；'
                          '交割单目前支持常见券商文本 .xls（GBK / UTF-8，制表符分隔，表头自动识别）；其它券商的表可用下方「① 导入交易记录 → 自定义列对应」导入。',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ]),
                    const SizedBox(height: 12),
                    _section(context, '① 导入交易记录（可选：有交易记录时可贴合真实仓位）', [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: busy ? null : _pickTradesFile,
                            icon: const Icon(Icons.folder_open),
                            label: const Text('选择 Excel 文件…'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : _pickAndMapFile,
                            icon: const Icon(Icons.view_column_outlined),
                            label: const Text('我的表列名不一样…（自定义对应）'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => c.exportTradeTemplate(),
                            icon: const Icon(Icons.description_outlined),
                            label: const Text('下载模板'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => c.loadDemoWatchlist(),
                            icon: const Icon(Icons.play_circle_outline),
                            label: const Text('一键体验（3 只常见 ETF）'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : _openSavedMappings,
                            icon: const Icon(Icons.bookmarks_outlined),
                            label: Text('管理已保存的对应关系${data.savedMappings.isEmpty ? '' : '（${data.savedMappings.length}）'}'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _pathField(_assetsFile, '也可以直接粘贴 Excel 路径'),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: busy ? null : _importTradesFromPath,
                        icon: const Icon(Icons.swap_vert),
                        label: const Text('导入这个文件'),
                      ),
                      // v0.6：自动识别失败的错误块（不重选文件，直接对该文件手动指定列对应）
                      if (c.lastTradesImportAutoFailed && (c.lastImportAutoFailMessage ?? '').isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '自动识别失败：${c.lastImportAutoFailMessage}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '不用改文件：可以直接给这份文件手动指定哪一列是日期 / 代码 / 数量 / 金额等，也可以先下载模板照格式整理。',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  FilledButton.icon(
                                    onPressed: busy ? null : () => _openMappingWizard(_assetsFile.text),
                                    icon: const Icon(Icons.view_column_outlined, size: 18),
                                    label: const Text('手动指定列对应'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: busy ? null : () => c.exportTradeTemplate(),
                                    icon: const Icon(Icons.description_outlined, size: 18),
                                    label: const Text('下载模板'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      // v0.6：本次套用了已保存的列映射（命中表头指纹）
                      if (c.lastImportAppliedMapping != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '已套用上次的列对应：工作表「${c.lastImportAppliedMapping!.sheetName}」· 表头第 ${c.lastImportAppliedMapping!.headerRowIndex} 行 · ${c.lastImportAppliedMapping!.label}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary),
                            ),
                            TextButton(
                              onPressed: busy ? null : () => _openMappingWizard(_assetsFile.text, initial: c.lastImportAppliedMapping),
                              child: const Text('修改列对应'),
                            ),
                          ],
                        ),
                      ],
                      if ((c.lastImportMappingNote ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '本次使用映射：${c.lastImportMappingNote}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        '没有交易记录也能用：先「一键体验」或到「决策台 → 添加标的」挑几只票，同样能出决策；以后有流水再导入即可，重复导入按流水去重。\n'
                        '导入时自动建立账户与品种维度、在线补全品种类型（股票 / 基金），当前持仓自动纳入追踪；工作表名与列名支持常见券商写法，识别不到会告诉你缺哪一列。\n'
                        '列名不一样（如「成交数量」「发生金额」等不常见写法）：点「我的表列名不一样…」进入列映射向导，不改原文件就能导入；向导里勾选「记住」后，同格式文件下次自动套用。\n'
                        '行情与交易日历由公开行情接口自动获取（腾讯优先、东财备用），无需导入；只同步完整交易日数据（15:30 前不含当日盘中数据）。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ]),
                    _section(context, '交易流水（最近 ${data.trades.length} / 共 $_tradeTotal 条）', [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final opt in <(TradeSource?, String)>[
                            (null, '全部 $_tradeTotal'),
                            (TradeSource.manual, '手工录入 ${data.tradeCounts[TradeSource.manual] ?? 0}'),
                            (TradeSource.excel, 'Excel 导入 ${data.tradeCounts[TradeSource.excel] ?? 0}'),
                            (TradeSource.broker, '交割单 ${data.tradeCounts[TradeSource.broker] ?? 0}'),
                            (TradeSource.migrated, '历史迁移 ${data.tradeCounts[TradeSource.migrated] ?? 0}'),
                          ])
                            FilterChip(
                              label: Text(opt.$2, style: Theme.of(context).textTheme.bodySmall),
                              selected: _tradeFilter == opt.$1,
                              onSelected: busy ? null : (_) => _setTradeFilter(opt.$1),
                            ),
                          if (_hasTradeFocus)
                            InputChip(
                              key: const Key('trade-focus-chip'),
                              avatar: const Icon(Icons.filter_alt_outlined, size: 16),
                              label: Text(
                                '筛选：${[?_tradeDate, ?_tradeCode].join(' · ')}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              onDeleted: busy ? null : _clearTradeFocus,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '「记一笔」= 在应用里手工记一笔买入 / 卖出 / 股息 / 送转股等，保存后自动重算并用顶部提示结果；手工录入的行可以编辑或删除纠错（保存后 8 秒内顶部提示还能「撤销」，都会重算）。'
                        'Excel 导入 / 交割单 / 历史迁移的流水不在这里改：请修改源文件后重新同步，或用备份恢复。金额为资金视角（买入为负 = 付出，卖出为正 = 收到）。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      if (data.trades.isEmpty)
                        Text(
                          _hasTradeFocus
                              ? '当前筛选（日期 / 代码）下暂无交易流水'
                              : (_tradeFilter == null ? '暂无交易流水（可导入 Excel 或点「记一笔」）' : '该来源下暂无交易流水'),
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      else
                        _tradesTable(context, data.trades, busy: busy),
                    ]),
                    _section(context, '② 同步行情并计算', [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton.icon(
                            onPressed: busy ? null : () => c.syncAndCalc(),
                            icon: const Icon(Icons.cloud_download_outlined),
                            label: const Text('同步行情并计算（推荐）'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => c.syncMarket(),
                            icon: const Icon(Icons.sync),
                            label: const Text('仅同步行情'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => c.syncCalendar(),
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: const Text('仅同步交易日历'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => c.runCalc(),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('增量计算'),
                          ),
                          OutlinedButton.icon(
                            onPressed: busy ? null : () => c.runCalc(full: true),
                            icon: const Icon(Icons.restart_alt),
                            label: const Text('全量重算'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '「同步行情并计算」= 先检查并同步交易流水（家庭资产数据.xlsx 的交易流水工作表 + 交割单文件夹，有新增才入库；来源没变直接跳过）→ 交易日历（2019-05 起）→ 追踪标的及其对应指数的前复权行情（腾讯优先、东财备用；首次下载约 7 年窗口，之后只增量抓尾段；只同步完整交易日，15:30 前不含当日盘中数据，15:30 后首次同步会先清除旧版盘中残留再重拉最终值；带指纹对账：复权变化时自动全量替换）→ 计算指标/阈值/决策。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text('计算水位', style: Theme.of(context).textTheme.titleSmall),
                          InfoTip(termId: 'waterline'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _statesTable(context, data.states),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e in data.counts.entries)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text('${_tableLabel(e.key)}  ${_thousand(e.value)}', style: Theme.of(context).textTheme.bodySmall),
                            ),
                        ],
                      ),
                    ]),
                    _optionalSection(context, '维护与配置（按需）：对应指数 · 备份与恢复', [
                      Text('日常同步与录入不需要展开本区；只有新加标的要绑定指数、或要备份/恢复数据库时才用。', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text('对应指数 / 参考比例', style: Theme.of(context).textTheme.titleSmall),
                          InfoTip(termId: 'refRatio', label: '参考比例'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: busy ? null : _openIndexLink,
                            icon: const Icon(Icons.link, size: 18),
                            label: const Text('维护指数关联'),
                          ),
                          FilledButton.tonalIcon(
                            key: const Key('index-link-batch-entry'),
                            onPressed: busy ? null : _openIndexLinkBatch,
                            icon: const Icon(Icons.auto_fix_high_outlined, size: 18),
                            label: const Text('批量补齐'),
                          ),
                          FilledButton.icon(
                            key: const Key('index-link-autolink-entry'),
                            onPressed: busy ? null : _openIndexLinkAuto,
                            icon: const Icon(Icons.travel_explore, size: 18),
                            label: const Text('自动关联指数'),
                          ),
                          Text('共维护追踪标的的对应指数与参考比例', style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '新添加的品种默认没有对应指数与参考比例，估值修正项不会生效。为每个追踪标的绑定其在「股指估值」中的对应指数（如 沪深300 → 000300）并填写参考比例（小数，如 0.8）后，点「保存并重算」即可自动重算受影响的指标、阈值与决策；若该指数尚未下载行情会先自动同步。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Divider(height: 28),
                      Text('数据备份与恢复（加密 .gtbackup）', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 280,
                            child: TextField(
                              controller: _backupPwd,
                              obscureText: !_backupPwdVisible,
                              decoration: InputDecoration(
                                labelText: '备份口令（至少 6 位）',
                                helperText: '只用于加密/解密，不保存；忘记口令将无法恢复',
                                helperStyle: Theme.of(context).textTheme.bodySmall,
                                isDense: true,
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  tooltip: _backupPwdVisible ? '隐藏口令' : '显示口令',
                                  icon: Icon(_backupPwdVisible ? Icons.visibility_off : Icons.visibility),
                                  onPressed: () => setState(() => _backupPwdVisible = !_backupPwdVisible),
                                ),
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: busy || c.backupDir == null ? null : _createBackup,
                            icon: const Icon(Icons.backup_outlined),
                            label: const Text('立即备份'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '备份格式：.gtbackup（zip 内含 manifest + 数据库快照，使用 AES-256-GCM 加密，口令经 PBKDF2-HMAC-SHA256 派生密钥）。\n'
                        '保存目录：${c.backupDir ?? '（当前为内存库，不支持备份）'}\n'
                        '备份文件仍包含家庭财务数据（即使已加密），请妥善保管，不要提交到代码仓库或发给他人。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      if (data.backups.isEmpty)
                        Text('暂无备份文件', style: Theme.of(context).textTheme.bodySmall)
                      else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowHeight: 34,
                            dataRowMinHeight: 30,
                            dataRowMaxHeight: 34,
                            columnSpacing: 16,
                            columns: const [
                              DataColumn(label: Text('备份文件')),
                              DataColumn(label: Text('备份时间')),
                              DataColumn(label: Text('大小'), numeric: true),
                              DataColumn(label: Text('操作')),
                            ],
                            rows: [
                              for (final b in data.backups)
                                DataRow(cells: [
                                  DataCell(Text(b.name)),
                                  DataCell(Text(_fmtTime(b.modifiedAt))),
                                  DataCell(Text(_fmtBytes(b.sizeBytes))),
                                  DataCell(OutlinedButton.icon(
                                    onPressed: busy ? null : () => _restoreBackup(b),
                                    icon: const Icon(Icons.restore, size: 16),
                                    label: const Text('恢复'),
                                  )),
                                ]),
                            ],
                          ),
                        ),
                    ]),
                    _section(context, '③ 股指估值（自动同步为主 · 手工兜底）', [
                      Text('自动估值（蛋卷公开指数估值：PE/PB 历史分位 + 股息率分位）', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _ValPill(label: '当前口径', value: AppController.valuationAlgoLabel(data.valAlgo)),
                          _ValPill(label: '估值覆盖', value: '${data.valCoveredCodes.length}/${data.valIndexTotal}'),
                          if (data.valProxyCount > 0) _ValPill(label: '代理估值', value: '${data.valProxyCount} 只'),
                          _ValPill(label: '最近估值日期', value: data.valLastDate ?? '—'),
                        ],
                      ),
                      if (data.valIndexTotal == 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('还没有已绑定对应指数的追踪标的：为追踪标的绑定指数后会自动抓取估值。', style: Theme.of(context).textTheme.bodySmall),
                        ),
                      if (data.valUncoveredCodes.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '未覆盖 ${data.valUncoveredCodes.length} 只：${data.valUncoveredCodes.take(6).join('、')}'
                            '${data.valUncoveredCodes.length > 6 ? ' 等 ${data.valUncoveredCodes.length} 个' : ''}'
                            '（未覆盖按价格位置计算，无需手工补录）',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton.icon(
                            key: const Key('valuation-sync-now'),
                            onPressed: busy
                                ? null
                                : () async {
                                    final msg = await c.syncAutoValuations(force: true);
                                    if (!mounted) return;
                                    _toast(msg, isError: msg.contains('失败指数') && !msg.contains('失败指数 0 个'));
                                    if (mounted) _reload();
                                  },
                            icon: const Icon(Icons.cloud_download_outlined),
                            label: const Text('立即同步估值'),
                          ),
                          SizedBox(
                            width: 260,
                            child: KeyedSubtree(
                              key: const Key('valuation-algo-selector'),
                              child: DropdownButtonFormField<ValuationAlgo>(
                                key: ValueKey(data.valAlgo),
                                initialValue: data.valAlgo,
                                isExpanded: true,
                                decoration: const InputDecoration(labelText: '低估比例算法', isDense: true, border: OutlineInputBorder()),
                                items: [
                                  for (final a in ValuationAlgo.values)
                                    DropdownMenuItem(value: a, child: Text(AppController.valuationAlgoLabel(a), overflow: TextOverflow.ellipsis)),
                                ],
                                onChanged: busy
                                    ? null
                                    : (v) async {
                                        if (v == null || v == data.valAlgo) return;
                                        await c.setValuationAlgoVersion(v);
                                        if (mounted) _reload();
                                      },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '自动分位估值：非金融周期 = 0.45×(1−PE分位) + 0.35×(1−PB分位) + 0.20×股息率分位；'
                        '金融/周期（PB 主导）= 0.15/0.65/0.20。分位取近 10 年滚动（至少 3 年）；缺项分子分母同剔；'
                        '无估值指数按价格位置计算。每日自动同步一次，也可点「立即同步估值」。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Divider(height: 24),
                      ExpansionTile(
                        key: const Key('valuation-manual-advanced'),
                        tilePadding: EdgeInsets.zero,
                        title: Text('高级：手工估值与自定义接口', style: Theme.of(context).textTheme.titleSmall),
                        subtitle: const Text('自动估值已覆盖主流宽基与行业指数；未覆盖或需手工补录/接入自有接口时展开。'),
                        childrenPadding: const EdgeInsets.only(bottom: 10),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('手工录入', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.start,
                        children: [
                          if (data.indexNames.isNotEmpty)
                            SizedBox(
                              width: 220,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('idx-${_valIndex ?? ''}-${data.indexNames.length}'),
                                initialValue: _valIndex != null && data.indexNames.contains(_valIndex) ? _valIndex : data.indexNames.first,
                                isExpanded: true,
                                decoration: const InputDecoration(labelText: '指数名称', isDense: true, border: OutlineInputBorder()),
                                items: [for (final n in data.indexNames) DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis))],
                                onChanged: (v) => setState(() => _valIndex = v),
                              ),
                            )
                          else
                            SizedBox(width: 220, child: _numField(_valIndexText, '指数名称（如 沪深300）')),
                          SizedBox(width: 160, child: _numField(_valDate, '日期 YYYY-MM-DD', errorText: _valShowErrors ? valErrs['date'] : null)),
                          SizedBox(width: 150, child: _numField(_valLow, '低估比例（自动）', readOnly: true)),
                          SizedBox(width: 150, child: _numField(
                            _valPe,
                            'PE/PB百分位',
                            hintText: '0.35',
                            onChanged: (_) => setState(_syncLow),
                            errorText: _valShowErrors ? valErrs['pe'] : null,
                          )),
                          SizedBox(width: 140, child: _numField(
                            _valRoe,
                            'ROE',
                            hintText: '0.15',
                            onChanged: (_) => setState(_syncLow),
                            errorText: _valShowErrors ? valErrs['roe'] : null,
                          )),
                          SizedBox(width: 140, child: _numField(
                            _valProsperity,
                            '景气度',
                            hintText: '0–100',
                            onChanged: (_) => setState(_syncLow),
                            errorText: _valShowErrors ? valErrs['prosperity'] : null,
                          )),
                          FilledButton.icon(
                            onPressed: busy ? null : () => _saveValuation(data),
                            icon: const Icon(Icons.save_outlined),
                            label: const Text('保存估值'),
                          ),
                        ],
                      ),
                      if (_valShowErrors && valErrs.values.any((e) => e != null))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '有输入不合法：请按字段下方红字修正后再保存（非法值不会写入数据库）',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
                          ),
                        ),
                      if (_valSaved != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('✓ $_valSaved', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                        ),
                      const SizedBox(height: 6),
                      Text(
                          '不定期录入即可（如每月调网格时填一次）。低估比例不用手填，按原 Excel 公式自动合成：'
                          '((1 − PE/PB百分位) + ROE/30% + 景气度/100) ÷ (1 + ROE有值 + 景气度有值)，空项分子分母都不计。'
                          '比例类填小数（0.35 = 35%），景气度填 0–100。同 指数+日期 以最新一次为准（覆盖）；估值保存后，到「同步行情并计算 / 增量计算」生效。',
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 10),
                      _valuationsTable(context, data.recentVals),
                      const Divider(height: 28),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text('高级：在线估值同步（HTTP JSON 接口）', style: Theme.of(context).textTheme.titleSmall),
                        subtitle: const Text('可选。没有接口时上面的手工录入完全够用。'),
                        childrenPadding: const EdgeInsets.only(bottom: 10),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('① 接口配置（地址 + 令牌，令牌只保存在本机数据库）', style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _valApiEndpoint,
                            decoration: const InputDecoration(
                              labelText: '接口地址（GET，自动附加 indexCode/indexName/start/end 参数）',
                              hintText: 'https://example.com/api/valuation',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _valApiToken,
                            obscureText: !_valTokenVisible,
                            decoration: InputDecoration(
                              labelText: '访问令牌（可选，Bearer 方式发送）',
                              isDense: true,
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                tooltip: _valTokenVisible ? '隐藏令牌' : '显示令牌',
                                icon: Icon(_valTokenVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                                onPressed: () => setState(() => _valTokenVisible = !_valTokenVisible),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: busy
                                    ? null
                                    : () async {
                                        final ep = _valApiEndpoint.text.trim();
                                        if (ep.isEmpty) {
                                          _toast('请先填写估值接口地址', isError: true);
                                          return;
                                        }
                                        try {
                                          Uri.parse(ep);
                                        } catch (_) {
                                          _toast('接口地址格式不正确', isError: true);
                                          return;
                                        }
                                        await c.valuationSync.saveEndpoint(ep, token: _valApiToken.text.trim());
                                        if (!mounted) return;
                                        _toast('接口配置已保存（令牌以密文保存，不回显）');
                                      },
                                icon: const Icon(Icons.save_outlined, size: 18),
                                label: const Text('保存配置'),
                              ),
                              OutlinedButton.icon(
                                onPressed: busy || _valTesting ? null : _testValuationEndpoint,
                                icon: _valTesting
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.wifi_tethering, size: 18),
                                label: Text(_valTesting ? '测试中…' : '测试连接'),
                              ),
                            ],
                          ),
                          if (_valTestResult != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(_valTestResult!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                            ),
                          const Divider(height: 26),
                          Text('② 选择区间并同步（逐指数写入，失败不影响其他指数）', style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(width: 150, child: TextField(controller: _valApiStart, decoration: const InputDecoration(labelText: '开始日期', isDense: true, border: OutlineInputBorder()))),
                              SizedBox(width: 150, child: TextField(controller: _valApiEnd, decoration: const InputDecoration(labelText: '结束日期', isDense: true, border: OutlineInputBorder()))),
                              FilterChip(
                                label: const Text('覆盖手工/旧来源记录'),
                                selected: _valOverwriteManual,
                                onSelected: (v) => setState(() => _valOverwriteManual = v),
                              ),
                              FilledButton.icon(
                                onPressed: busy || _valSyncing ? null : _syncValuations,
                                icon: _valSyncing
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.cloud_sync_outlined),
                                label: Text(_valSyncing ? '同步中…' : '同步估值'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_valSyncResults.isNotEmpty) _valSyncTable(context, _valSyncResults),
                          const SizedBox(height: 6),
                          Text(
                            '默认只写入/更新 source=api 的记录，跳过手工录入与旧 Excel/迁移记录；接口返回 data 数组（date、pePbPct、roe、prosperity，可选 lowRate），由内核合成低估比例。'
                            '每个指数的抓取/写入/跳过/失败原因见上表，失败信息同时脱敏写入同步日志。',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                        ],
                      ),
                    ]),
                    _optionalSection(context, '高级 / 可选：旧数据迁移', [
                      Text('以下为一次性迁移入口，正常使用完全不需要（只有把旧版 Power BI 报表的历史数据搬过来时才用）。', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      Text('从旧版报表迁移历史数据（品种对应指数、账户、事件、历史估值、历史网格版本）', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 6),
                      _pathField(_excelDir, '「家庭财务」目录（只读）'),
                      const SizedBox(height: 8),
                      _pathField(_migDir, 'tools/migration_data 目录（dim_*.csv）'),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: busy ? null : () => c.migrate(_excelDir.text, _migDir.text),
                        icon: const Icon(Icons.drive_folder_upload_outlined),
                        label: const Text('执行旧版历史数据迁移'),
                      ),
                      const Divider(height: 28),
                      Text('从旧 Excel 导入历史股指估值（可选）', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 6),
                      _pathField(_valFile, '家庭投资数据.xlsx 路径'),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: busy ? null : () => c.importValuationsExcel(_valFile.text),
                        icon: const Icon(Icons.table_chart_outlined),
                        label: const Text('导入历史股指估值'),
                      ),
                    ]),
                    if (data.batches.isNotEmpty)
                      _section(context, '最近导入批次', [
                        _batchesTable(context, data.batches),
                      ]),
                    Text('应用版本 $kVersionLine · 数据仅保存在本机加密数据库', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  static String _tableLabel(String t) => switch (t) {
        'fact_quote_raw' => '未复权行情',
        'fact_quote_adj' => '前复权行情',
        'fact_trades' => '交易流水',
        'fact_valuations' => '股指估值',
        'fact_position_daily' => 'L2 持仓日志',
        'fact_account_daily' => 'L3 账户日级',
        'fact_indicator_daily' => 'L4 指标',
        'fact_threshold_daily' => 'L5 阈值',
        'fact_decision_daily' => 'L6 决策',
        'dim_instruments' => '品种维度',
        'dim_calendar' => '交易日历',
        'suggestion_versions' => '历史网格',
        'suggestion_items' => '建议明细',
        _ => t,
      };

  static String _thousand(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  Widget _section(BuildContext context, String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _optionalSection(BuildContext context, String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _pathField(TextEditingController c, String label) {
    return TextField(
      controller: c,
      decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
    );
  }

  Widget _numField(TextEditingController c, String label, {ValueChanged<String>? onChanged, bool readOnly = false, String? errorText, String? hintText}) {
    return TextField(
      controller: c,
      readOnly: readOnly,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        errorText: errorText,
        errorMaxLines: 2,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _statesTable(BuildContext context, List<CalcState> states) {
    if (states.isEmpty) return Text('尚无水位记录（运行一次计算后生成）', style: Theme.of(context).textTheme.bodySmall);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 34,
        dataRowMinHeight: 30,
        dataRowMaxHeight: 34,
        columnSpacing: 16,
        columns: const [
          DataColumn(label: Text('层')),
          DataColumn(label: Text('最后日期')),
          DataColumn(label: Text('最后运行时间')),
          DataColumn(label: Text('状态')),
          DataColumn(label: Text('备注')),
        ],
        rows: [
          for (final s in states)
            DataRow(cells: [
              DataCell(Text(s.layer)),
              DataCell(Text(fmtDate(s.lastDate))),
              DataCell(Text(fmtLocalTime(s.lastRunAt))),
              DataCell(Text(s.status)),
              DataCell(Text(s.note ?? '')),
            ]),
        ],
      ),
    );
  }

  Widget _valuationsTable(BuildContext context, List<FactValuation> rows) {
    if (rows.isEmpty) return Text('暂无估值记录', style: Theme.of(context).textTheme.bodySmall);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 34,
        dataRowMinHeight: 30,
        dataRowMaxHeight: 34,
        columnSpacing: 16,
        columns: const [
          DataColumn(label: Text('日期')),
          DataColumn(label: Text('指数名称')),
          DataColumn(label: LabelWithTip(text: '低估比例', termId: 'undervalue'), numeric: true),
          DataColumn(label: Text('PE/PB百分位'), numeric: true),
          DataColumn(label: Text('ROE'), numeric: true),
          DataColumn(label: Text('景气度'), numeric: true),
          DataColumn(label: Text('来源')),
        ],
        rows: [
          for (final r in rows)
            DataRow(cells: [
              DataCell(Text(r.date)),
              DataCell(Text(r.indexName)),
              DataCell(Text(fmtPct(r.undervalueRatio))),
              DataCell(Text(fmtPct(r.pePbPct))),
              DataCell(Text(fmtPct(r.roe))),
              DataCell(Text(fmtNum(r.prosperity, digits: 1))),
              DataCell(Text(r.source)),
            ]),
        ],
      ),
    );
  }

  Widget _batchesTable(BuildContext context, List<ImportBatche> rows) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 34,
        dataRowMinHeight: 30,
        dataRowMaxHeight: 34,
        columnSpacing: 16,
        columns: const [
          DataColumn(label: Text('开始时间')),
          DataColumn(label: Text('类型')),
          DataColumn(label: Text('文件')),
          DataColumn(label: Text('总行数'), numeric: true),
          DataColumn(label: Text('新增'), numeric: true),
          DataColumn(label: Text('更新'), numeric: true),
        ],
        rows: [
          for (final b in rows)
            DataRow(cells: [
              DataCell(Text(fmtLocalTime(b.startedAt))),
              DataCell(Text(b.kind)),
              DataCell(Text(b.sourceFile ?? '')),
              DataCell(Text('${b.totalRows ?? 0}')),
              DataCell(Text('${b.insertedRows ?? 0}')),
              DataCell(Text('${b.updatedRows ?? 0}')),
            ]),
        ],
      ),
    );
  }

  /// 交易流水表：手工录入的行高亮并带「删除」按钮；来源列直接可读（手工录入 / Excel 导入 / 历史迁移）。
  Widget _tradesTable(BuildContext context, List<TradeRowView> rows, {required bool busy}) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 34,
        dataRowMinHeight: 30,
        dataRowMaxHeight: 36,
        columnSpacing: 16,
        columns: const [
          DataColumn(label: Text('日期')),
          DataColumn(label: Text('代码')),
          DataColumn(label: Text('名称')),
          DataColumn(label: Text('方向')),
          DataColumn(label: Text('数量'), numeric: true),
          DataColumn(label: Text('成交价'), numeric: true),
          DataColumn(label: Text('金额'), numeric: true),
          DataColumn(label: Text('来源')),
          DataColumn(label: Text('操作')),
        ],
        rows: [
          for (final r in rows)
            DataRow(
              color: r.deletable ? WidgetStateProperty.all<Color?>(cs.primaryContainer.withValues(alpha: 0.25)) : null,
              cells: [
                DataCell(Text(r.trade.date)),
                DataCell(Text(r.trade.code)),
                DataCell(ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(r.trade.name ?? '', overflow: TextOverflow.ellipsis),
                )),
                DataCell(Text(_classLabelOf(r.trade.tradeClass))),
                DataCell(Text(fmtQty(r.trade.qty))),
                DataCell(Text(r.trade.price == 0 ? '—' : fmtPrice(r.trade.price))),
                DataCell(Text('${r.trade.amount > 0 ? '+' : ''}${fmtNum(r.trade.amount)}')),
                DataCell(Text(
                  r.sourceLabel,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: r.deletable ? cs.primary : null, fontWeight: r.deletable ? FontWeight.w600 : null),
                )),
                DataCell(r.deletable
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            key: Key('trade-edit-${r.trade.id}'),
                            onPressed: busy ? null : () => _editManual(r),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('编辑'),
                          ),
                          TextButton.icon(
                            key: Key('trade-delete-${r.trade.id}'),
                            onPressed: busy ? null : () => _deleteManual(r),
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: const Text('删除'),
                          ),
                        ],
                      )
                    : Tooltip(
                        message: '只增不删：来源行请改源文件后重新同步',
                        child: TextButton.icon(
                          key: Key('trade-edit-readonly-${r.trade.id}'),
                          onPressed: null,
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('编辑'),
                        ),
                      )),
              ],
            ),
        ],
      ),
    );
  }
}

/// 「管理已保存的对应关系」弹窗：列出表头指纹命中的列映射（工作表 · 表头行 · 前几个表头 · 最后使用时间），可单条删除。
class _SavedMappingsDialog extends StatefulWidget {
  const _SavedMappingsDialog({required this.controller});
  final AppController controller;

  @override
  State<_SavedMappingsDialog> createState() => _SavedMappingsDialogState();
}

class _SavedMappingsDialogState extends State<_SavedMappingsDialog> {
  late Future<List<SavedTradeMapping>> _future;
  String? _busyFp;

  @override
  void initState() {
    super.initState();
    _future = widget.controller.listSavedMappings();
  }

  void _reload() {
    setState(() {
      _future = widget.controller.listSavedMappings();
    });
  }

  Future<void> _delete(SavedTradeMapping m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这套对应关系？'),
        content: Text('将不再自动套用「${m.mapping.label}」（工作表「${m.mapping.sheetName}」· 表头第 ${m.mapping.headerRowIndex} 行）。\n\n只删除记住的列对应，不会改动已经导入的交易流水。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('删除')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busyFp = m.fingerprint);
    try {
      await widget.controller.deleteSavedMapping(m.fingerprint);
    } finally {
      if (mounted) {
        setState(() => _busyFp = null);
        _reload();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('已保存的对应关系', style: tt.titleLarge),
                  const Spacer(),
                  IconButton(tooltip: '关闭', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '在列映射向导里勾选「记住这套对应关系」后，同格式（表头完全一致）的文件下次导入会自动套用，无需再走向导。最多保留 5 套，超出时淘汰最久未用的。',
                style: tt.bodySmall,
              ),
              const SizedBox(height: 10),
              Flexible(
                child: FutureBuilder<List<SavedTradeMapping>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return ErrorPanel(error: snap.error, compact: true);
                    }
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                    final list = snap.data!;
                    if (list.isEmpty) return Text('还没有保存过对应关系（在列映射向导第 3 步勾选「记住」即可保存）', style: tt.bodySmall);
                    return SingleChildScrollView(
                      child: DataTable(
                        headingRowHeight: 34,
                        dataRowMinHeight: 30,
                        dataRowMaxHeight: 40,
                        columnSpacing: 14,
                        columns: const [
                          DataColumn(label: Text('文件表头（前几列）')),
                          DataColumn(label: Text('工作表')),
                          DataColumn(label: Text('表头行'), numeric: true),
                          DataColumn(label: Text('最后使用')),
                          DataColumn(label: Text('操作')),
                        ],
                        rows: [
                          for (final m in list)
                            DataRow(cells: [
                              DataCell(ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 240),
                                child: Text(m.mapping.label, overflow: TextOverflow.ellipsis),
                              )),
                              DataCell(Text(m.mapping.sheetName.isEmpty ? '—' : m.mapping.sheetName)),
                              DataCell(Text('第 ${m.mapping.headerRowIndex} 行')),
                              DataCell(Text(fmtLocalTime(m.lastUsedAt))),
                              DataCell(OutlinedButton.icon(
                                onPressed: _busyFp == m.fingerprint ? null : () => _delete(m),
                                icon: const Icon(Icons.delete_outline, size: 16),
                                label: const Text('删除'),
                              )),
                            ]),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('关闭')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 自动估值摘要里的一个小标签（名称 + 值）。
class _ValPill extends StatelessWidget {
  const _ValPill({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label：', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            TextSpan(text: value, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}