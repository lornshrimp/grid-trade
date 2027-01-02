// 桌面端应用状态：持有数据库与各服务，统一执行耗时动作并向界面广播状态/消息。

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:flutter/foundation.dart';

import 'background_jobs.dart';
import 'format.dart' show fmtMoney;
import 'job_receipt.dart';
import 'paths.dart' show defaultBrokerStatementsDirPath, defaultFamilyAssetsExcelPath;
import 'ui_settings.dart';

class AppController extends ChangeNotifier {
  AppController(AppDatabase db, {this.dbPath, this.dbKey}) {
    _bind(db);
  }

  /// 数据库连接与服务；恢复备份后会重新打开并替换绑定（页面只持有 controller）。
  late AppDatabase db;

  /// 数据库文件路径；提供时行情同步与计算在后台 isolate 运行（独立连接同一 SQLite 文件），
  /// 主线程只负责刷新进度与界面。内存库测试不传路径，仍在主 isolate 运行。
  final String? dbPath;

  /// 本地数据库 SQLCipher 原始密钥（64 位 hex）；内存库/测试可为空（明文）。
  final String? dbKey;
  late CalcQueries queries;
  late SuggestionService suggestions;
  late ParamSetService paramSets;
  late TrackingService tracking;
  late InstrumentCatalogService catalog;
  late ReviewQueries review;
  late BriefQueries brief;
  late HealthQueries health;
  late BacktestService backtest;
  late ValuationSyncService valuationSync;
  late BacktestRepository backtestRepo;
  late TradeLedgerQueries ledger;
  late TradeMappingStore tradeMappings;
  late TradeAutoSyncService autoSync;

  /// 投资组合看板（v0.9）：只读聚合，默认首页与顶部快照条都走它。
  late PortfolioQueries portfolio;

  /// 界面偏好（v1.0）：涨跌配色 / 字号 / 持仓表隐藏列，持久化在 app_meta 的 `ui.*` 键。
  late final UiSettings ui = UiSettings(read: _metaGet, write: _metaSet);

  // ---------------------------------------------------------------------------
  // 数据新鲜度（v1.0 需求 3）：流水 / 行情 / 决策三级，缓存到 app_meta['ops.freshness_cache']
  // ---------------------------------------------------------------------------

  static const String kFreshnessCacheKey = 'ops.freshness_cache';
  static const String kOpsTimingKey = 'ops.timing';
  static const String kOpsRecentKey = 'ops.recent';

  /// 最近一次读到的新鲜度（内存）；FreshnessBar 首帧先用缓存渲染，再后台校验。
  Freshness? freshness;

  /// 各动作最近一次分段耗时（秒）：`{syncAndCalc:{trades,calendar,quotes,calc,total}, ...}`。
  Map<String, Map<String, int>> opsTiming = const {};

  /// 最近任务收据（最新在前，最多 10 条），与 `app_meta['ops.recent']` 同步（v1.0 需求 2.3）。
  List<JobReceipt> recentJobs = const [];

  /// 最近一次任务的收据（状态条消息可展开成它）。
  JobReceipt? lastReceipt;

  // ---------------------------------------------------------------------------
  // 页内跳转契约（v1.0 需求 7.3）：组合页「今日成交」→ 数据管理流水区并预置过滤。
  // 不新增页号：只设置一次性待消费的过滤参数，DataPage 监听 controller 取走后清空。
  // ---------------------------------------------------------------------------

  /// 待数据管理页消费的流水过滤（null = 无）。
  TradeListFocus? pendingTradeFocus;

  /// 请求数据管理页流水区按 [date] / [source] / [code] 预置过滤（调用方随后切页到数据管理）。
  void openTradeList({String? date, TradeSource? source, String? code}) {
    pendingTradeFocus = TradeListFocus(date: date, source: source, code: code);
    notifyListeners();
  }

  /// 取走待消费的流水过滤（取走即清空，只生效一次）。
  TradeListFocus? takeTradeFocus() {
    final f = pendingTradeFocus;
    pendingTradeFocus = null;
    return f;
  }

  /// 读上次落盘的最近动作（`ops.recent`）。
  Future<void> loadRecentJobs() async {
    try {
      final raw = await _metaGet(kOpsRecentKey);
      recentJobs = JobReceipt.decodeList(raw);
    } catch (_) {
      // 坏 JSON 当作没有记录。
    }
  }

  /// 读上次落盘的新鲜度缓存（`ops.freshness_cache`）；坏值当作没有缓存。
  Future<Freshness?> loadCachedFreshness() async {
    try {
      final f = Freshness.decode(await _metaGet(kFreshnessCacheKey));
      if (f != null && freshness == null) freshness = f;
      return freshness;
    } catch (_) {
      return freshness;
    }
  }

  /// 实时计算三级新鲜度并写回缓存（失败不覆盖旧缓存、不抛错）。
  Future<Freshness?> refreshFreshness({String? today}) async {
    try {
      final f = await portfolio.freshness(today: today);
      freshness = f;
      try {
        await _metaSet(kFreshnessCacheKey, f.encode());
      } catch (_) {
        // 缓存写失败不影响显示。
      }
      notifyListeners();
      return f;
    } catch (_) {
      return freshness;
    }
  }

  /// 读上次落盘的分段耗时（`ops.timing`）。
  Future<void> loadOpsTiming() async {
    try {
      final raw = await _metaGet(kOpsTimingKey);
      if (raw == null || raw.trim().isEmpty) return;
      final j = jsonDecode(raw);
      if (j is! Map) return;
      final out = <String, Map<String, int>>{};
      j.forEach((k, v) {
        if (v is Map) {
          out['$k'] = {
            for (final e in v.entries)
              if (e.value is num) '${e.key}': (e.value as num).round(),
          };
        }
      });
      opsTiming = out;
    } catch (_) {
      // 坏 JSON 忽略。
    }
  }

  /// 耗时档位文案：有历史实测 → 「约 N 秒」；没有 → [fallback]。
  String timingLabel(String key, {required String fallback}) {
    final t = opsTiming[key]?['total'];
    return t == null || t <= 0 ? fallback : '约 $t 秒';
  }

  void _bind(AppDatabase next) {
    db = next;
    freshness = null;
    recentJobs = const [];
    lastReceipt = null;
    lastIgnoredPurge = null;
    queries = CalcQueries(next);
    suggestions = SuggestionService(next);
    paramSets = ParamSetService(next);
    tracking = TrackingService(next);
    catalog = InstrumentCatalogService(next);
    review = ReviewQueries(next);
    brief = BriefQueries(next);
    health = HealthQueries(next);
    backtest = BacktestService(next);
    valuationSync = ValuationSyncService(next);
    backtestRepo = BacktestRepository(next);
    ledger = TradeLedgerQueries(next);
    tradeMappings = TradeMappingStore(next);
    autoSync = TradeAutoSyncService(next);
    portfolio = PortfolioQueries(next);
    _startupMaintenance = _purgeIgnoredOnStartup(next);
    _restartAutoSyncTimers();
    unawaited(ui.load());
    unawaited(loadOpsTiming());
    unawaited(loadRecentJobs());
  }

  /// 统一导出服务：导出到数据库同级的 exports 目录（内存库则用系统临时目录）。
  ExportService get exporter {
    final dir = dbPath == null
        ? '${Directory.systemTemp.path}${Platform.pathSeparator}grid_trade_exports'
        : '${File(dbPath!).parent.path}${Platform.pathSeparator}exports';
    return ExportService(outputDir: dir);
  }

  /// 当前默认参数集快照。
  Future<({CalcParams params, String name, int version})> backtestDefaultParams() async {
    final p = await paramSets.loadDefault();
    final rows = await db.customSelect(
      'SELECT name, version FROM param_sets WHERE is_default = 1 ORDER BY id DESC LIMIT 1',
    ).get();
    final name = rows.isEmpty ? '默认参数' : (rows.first.data['name']?.toString() ?? '默认参数');
    final version = rows.isEmpty ? 1 : ((rows.first.data['version'] as num?)?.toInt() ?? 1);
    return (params: p, name: name, version: version);
  }

  /// 运行回测（计算在后台 isolate，结束后给出落库 runId）。
  /// 运行中可通过 [cancelBacktest] 取消；取消不会保存任何半成品结果。
  int? lastBacktestRunId;
  bool backtestRunning = false;
  bool _backtestCancelRequested = false;

  Future<void> runBacktest(BacktestConfig config, {String? name}) async {
    if (busy) return;
    _backtestCancelRequested = false;
    backtestRunning = true;
    notifyListeners();
    try {
      await _run('回测计算中…', () async {
        busyLabel = '回测：加载数据…';
        busyProgress = null;
        notifyListeners();
        final BacktestRunOutput out;
        try {
          out = await backtest.run(
            config,
            name: name,
            inBackground: true,
            isCancelled: () => _backtestCancelRequested,
            onStage: (stage, done, total) {
              busyLabel = switch (stage) {
                BacktestStage.load => '回测：加载数据…',
                BacktestStage.indicators => '回测：计算指标 $done/$total',
                BacktestStage.simulate => '回测：逐日模拟 $done/$total',
                BacktestStage.save => '回测：保存结果…',
              };
              busyProgress = total <= 0 ? null : (done / total).clamp(0.0, 1.0);
              notifyListeners();
            },
          );
        } on BacktestCancelledException {
          return '已取消回测，未保存任何结果';
        }
        lastBacktestRunId = out.runId;
        return '回测完成：成交 ${out.result.stats.tradeCount} 笔，总收益 ${(out.result.stats.totalReturn * 100).toStringAsFixed(2)}%';
      }, cancellable: true, onCancel: () {
        _backtestCancelRequested = true;
      });
    } finally {
      backtestRunning = false;
      _backtestCancelRequested = false;
      notifyListeners();
    }
  }

  /// 请求取消正在运行的回测（下一阶段/下个交易日边界生效，随即销毁后台 isolate）。
  Future<void> cancelBacktest() async {
    if (!backtestRunning) return;
    _backtestCancelRequested = true;
    busyLabel = '正在取消回测…';
    notifyListeners();
  }

  Future<void> deleteBacktest(int id) async {
    await _run('删除回测记录…', () async {
      await backtestRepo.deleteRun(id);
      if (lastBacktestRunId == id) lastBacktestRunId = null;
      return '已删除回测记录';
    });
  }

  /// 追踪/持仓标的关联到的指数（估值同步与连接测试共用）。
  Future<List<({String code, String name})>> _valuationIndexes() async {
    final list = await db.customSelect('''
      SELECT DISTINCT i.index_code AS index_code, COALESCE(j.name, i.index_code) AS name
      FROM dim_instruments i
      LEFT JOIN dim_indices j ON j.code = i.index_code
      WHERE i.index_code IS NOT NULL AND i.index_code <> ''
        AND (i.code IN (SELECT code FROM tracked_instruments)
             OR i.code IN (SELECT a.code FROM fact_position_daily p
                           JOIN dim_accounts a ON a.id = p.account_id
                           WHERE p.holding_qty > 0))
    ''').get();
    return [for (final r in list) (code: r.read<String>('index_code'), name: r.read<String>('name'))];
  }

  /// 同步配置的估值接口（按当前追踪/持仓标的关联的指数逐个抓取），返回逐指数结果供页面展示（UX-12）。
  Future<List<ValuationSyncResult>> syncValuations({
    required String startDate,
    required String endDate,
    bool overwriteManual = false,
  }) async {
    final results = <ValuationSyncResult>[];
    await _run('同步估值数据…', () async {
      final list = await _valuationIndexes();
      var ok = 0, written = 0;
      final errors = <String>[];
      for (final r in list) {
        final res = await valuationSync.syncIndex(
          indexCode: r.code,
          indexName: r.name,
          startDate: startDate,
          endDate: endDate,
          overwriteManual: overwriteManual,
        );
        results.add(res);
        if (res.ok) {
          ok++;
          written += res.written;
        } else {
          errors.add('${res.indexName}: ${res.message ?? '失败'}');
        }
      }
      if (ok == 0 && errors.isNotEmpty) {
        throw StateError(errors.join('；'));
      }
      return '估值同步完成：成功 $ok 个指数，写入 $written 条';
    });
    return results;
  }

  // ---------------------------------------------------------------------------
  // 自动估值与指数自动关联（v1.1）：估值口径切换、蛋卷自动估值、后台自动关联与日志
  // ---------------------------------------------------------------------------

  /// 仅测试用：替换自动估值真实网络调用（`syncForIndices`）。
  @visibleForTesting
  Future<AutoValuationSyncResult> Function(Set<String> localIndexCodes, {bool force, bool overwriteManual})?
      debugAutoValuationOverride;

  /// 仅测试用：替换新标的后台单只自动关联评估（`evaluateFor`）。
  @visibleForTesting
  Future<AutoLinkEvaluation?> Function(String code)? debugAutoLinkOverride;

  /// 仅测试用：替换在线自动评估所用服务（批量弹窗在线模式）。
  @visibleForTesting
  AutoIndexLinkService Function()? debugAutoLinkServiceFactory;

  /// 在线自动评估一组标的（批量弹窗用）：串行限速、可取消，返回已收集结果（取消后保留已返回部分）。
  Future<List<AutoLinkEvaluation>> evaluateAutoLinks(
    List<String> codes, {
    bool includeAutoReevaluate = false,
    void Function(int done, int total, String code)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final svc = debugAutoLinkServiceFactory?.call() ?? AutoIndexLinkService(db);
    try {
      return await svc.evaluateAll(
        codes,
        includeAutoReevaluate: includeAutoReevaluate,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );
    } finally {
      svc.close();
    }
  }

  /// 当前低估比例算法版本（v1.1，缺省 auto_v2）。
  Future<ValuationAlgo> loadValuationAlgo() => ValuationAlgoSetting.read(db);

  static String valuationAlgoLabel(ValuationAlgo algo) =>
      algo == ValuationAlgo.autoV2 ? '自动分位估值（推荐）' : '原 Excel 三指标合成';

  /// 切换低估比例算法版本：写 `app_meta` → 仅失效 L4–L6（不重建 L2/L3 账本）→ 增量重算。
  Future<void> setValuationAlgoVersion(ValuationAlgo algo) =>
      _run('切换低估比例口径并重算…', () async {
        final cur = await ValuationAlgoSetting.read(db);
        if (cur == algo) return '当前已是「${valuationAlgoLabel(algo)}」';
        await ValuationAlgoSetting.write(db, algo);
        await tracking.invalidateCalc();
        final tail = await _runJob('calc');
        return '已切换低估比例口径为「${valuationAlgoLabel(algo)}」，已失效 L4–L6 并重算：$tail';
      });

  Future<void> _logSync(String kind, {String? target, required bool ok, required String message, int? rows}) async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await db.customStatement(
        'INSERT INTO sync_logs (kind, target, started_at, finished_at, "rows", ok, message) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [kind, target, now, now, rows, ok ? 1 : 0, redactErrorMessage(message)],
      );
    } catch (_) {
      // 日志失败不影响主流程
    }
  }

  /// 当前追踪/持仓标的关联到的非 BK 本地指数代码（自动估值范围）。
  Future<Set<String>> _valuationLocalIndexCodes() async {
    final list = await _valuationIndexes();
    return {
      for (final r in list)
        if (r.code.trim().isNotEmpty && !r.code.trim().toUpperCase().startsWith('BK')) r.code.trim().toUpperCase(),
    };
  }

  /// 自动估值（蛋卷）同步：仅 `auto_v2` 口径执行、当日节流、单指数失败继续、整体异常不抛出。
  /// 返回非阻断提示文案（一切正常为 null）。写入 > 0 时服务内部已调用一次 `invalidateCalc`。
  Future<String?> _syncAutoValuationIfNeeded({required bool force, bool overwriteManual = false}) async {
    const nonBlocking = '自动估值未完全更新，已沿用已有估值与价格位置继续计算';
    try {
      final algo = await ValuationAlgoSetting.read(db);
      if (algo != ValuationAlgo.autoV2) return null;
      final codes = await _valuationLocalIndexCodes();
      if (codes.isEmpty) return null;
      final AutoValuationSyncResult r;
      final override = debugAutoValuationOverride;
      if (override != null) {
        r = await override(codes, force: force, overwriteManual: overwriteManual);
      } else {
        r = await AutoValuationService(db).syncForIndices(
          localIndexCodes: codes,
          force: force,
          overwriteManual: overwriteManual,
        );
      }
      if (r.allFailed) return nonBlocking;
      if (r.failed > 0 || r.failedIndices.isNotEmpty) return nonBlocking;
      return null;
    } catch (e) {
      await _logSync('valuation', target: 'auto:danjuan', ok: false, message: '$e');
      return nonBlocking;
    }
  }

  /// 手动「立即同步估值」（数据管理页）：强制绕过节流，写入后增量重算，返回摘要文案。
  Future<String> syncAutoValuations({bool force = true, bool overwriteManual = false}) async {
    var out = '自动估值：未更新';
    await _run('同步自动估值（蛋卷）…', () async {
      final codes = await _valuationLocalIndexCodes();
      if (codes.isEmpty) {
        out = '没有可自动估值的关联指数：请先为追踪标的绑定对应指数';
        return out;
      }
      final AutoValuationSyncResult r;
      final override = debugAutoValuationOverride;
      if (override != null) {
        r = await override(codes, force: force, overwriteManual: overwriteManual);
      } else {
        r = await AutoValuationService(db).syncForIndices(
          localIndexCodes: codes,
          force: force,
          overwriteManual: overwriteManual,
        );
      }
      if (r.skipped) {
        out = '今日已自动同步过估值（如需重拉请稍后重试或等待明日）';
        return out;
      }
      out = '自动估值：写入 ${r.written} 条，跳过手工 ${r.skippedManual} 条，'
          '失败指数 ${r.failedIndices.length} 个${r.uncovered.isEmpty ? '' : '，未覆盖 ${r.uncovered.length} 只'}';
      if (r.written > 0) {
        final tail = await _runJob('calc');
        out = '$out；$tail';
      }
      return out;
    });
    return out;
  }

  /// 新添加非指数且未绑定指数的标的：后台异步评估一次自动关联，仅 high 自动落库；
  /// medium/low/none/异常静默写脱敏日志不打扰用户。
  Future<void> _autoLinkAfterAdd(String code) async {
    try {
      final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals(code))).getSingleOrNull();
      if (row == null) return;
      if ((row.indexCode ?? '').trim().isNotEmpty) return;
      if ((row.investType ?? '') == '指数' || (row.investWay ?? '') == '指数') return;
      if (code.trim().toUpperCase().startsWith('BK')) return;
      final AutoLinkEvaluation? ev;
      final override = debugAutoLinkOverride;
      if (override != null) {
        ev = await override(code);
      } else {
        final svc = AutoIndexLinkService(db);
        try {
          ev = await svc.evaluateFor(code);
        } finally {
          svc.close();
        }
      }
      if (ev == null) return;
      if (ev.confidence != IndexLinkConfidence.high || ev.indexCode == null) {
        await _logSync('autolink', target: code, ok: true, message: '未自动关联：${ev.reason}');
        return;
      }
      final src = ev.source?.storage ?? 'auto';
      await catalog.batchUpdateIndexLinks(
        [IndexLinkBatchEdit(code: code, indexCode: ev.indexCode, source: src)],
        automatic: true,
      );
      await _logSync('autolink', target: code, ok: true, message: '已自动关联指数 ${ev.indexCode}（$src）');
    } catch (e) {
      await _logSync('autolink', target: code, ok: false, message: '$e');
    }
  }

  /// 解除手工锁定并恢复自动关联（保留当前绑定与参考比例；下次自动评估纳入）。
  Future<void> unlockIndexLinks(List<String> codes) => _run('解除锁定并恢复自动关联…', () async {
        if (codes.isEmpty) return '未选择任何标的';
        final n = await catalog.unlockIndexLinks(codes);
        return n == 0 ? '所选标的均未处于锁定状态' : '已解除 $n 只标的的手工锁定，下次自动评估会纳入它们';
      });

  /// 测试估值接口连通性：保存地址/令牌后，用第一个关联指数拉取一个较短区间（UX-12）。
  Future<String> testValuationEndpoint({
    required String endpoint,
    String? token,
    required String startDate,
    required String endDate,
  }) async {
    final ep = endpoint.trim();
    if (ep.isEmpty) throw StateError('请先填写估值接口地址');
    Uri.parse(ep); // 格式非法时抛出
    final list = await _valuationIndexes();
    if (list.isEmpty) throw StateError('没有可测试的指数：请先在「维护与配置」里为追踪标的维护对应指数');
    await valuationSync.saveEndpoint(ep, token: token);
    final first = list.first;
    final inputs = await valuationSync.provider.fetch(
      endpoint: ep,
      indexCode: first.code,
      indexName: first.name,
      startDate: startDate,
      endDate: endDate,
      token: (token?.trim().isEmpty ?? true) ? null : token!.trim(),
    );
    return '连接成功：${first.name} 返回 ${inputs.length} 条估值数据';
  }

  /// 每次数据发生变化后自增，页面据此重载。
  int revision = 0;

  String? busyLabel;
  double? busyProgress;
  String? message;
  bool messageIsError = false;

  // ---- 分段进度与取消（v1.0 需求 2.2） ----
  /// 本次任务声明的阶段（空 = 单段任务，只显示 busyLabel）。
  List<JobStage> busyStages = const [];

  /// 当前所在段（-1 = 无阶段）。
  int busyStageIndex = -1;
  String? busyStageDetail;
  int busyStageDone = 0;
  int busyStageTotal = 0;

  /// 预计剩余秒数（按历史耗时或已用时间外推；未知为 null）。
  int? busyEtaSeconds;

  /// 当前任务是否可取消（同步/计算/回测）。
  bool busyCancelable = false;

  bool get busy => busyLabel != null;

  // 任务内部记账（不直接暴露给界面）
  Stopwatch _runSw = Stopwatch();
  String? _runTimingKey;
  Map<String, int> _stageMs = {};
  DateTime? _stageStartedAt;
  int _tradesInserted = 0;
  Map<String, Object?>? _lastJobMetrics;
  bool _jobCancelRequested = false;
  BackgroundJobControl? _jobControl;
  VoidCallback? _customCancel;

  /// 请求取消当前任务：在下一段边界 / 下一标的边界生效（正在写的那一段照常完成）。
  void cancelBusy() {
    if (!busy || !busyCancelable) return;
    _jobCancelRequested = true;
    _jobControl?.cancel();
    _customCancel?.call();
    busyLabel = '正在取消…';
    notifyListeners();
  }

  EastMoneyProvider? _searchProvider;

  @override
  void dispose() {
    _searchProvider?.close();
    _searchProvider = null;
    _autoSyncKick?.cancel();
    _autoSyncKick = null;
    super.dispose();
  }

  void clearMessage() {
    message = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 首次使用向导
  // ---------------------------------------------------------------------------

  static const String _kOnboardingMeta = 'onboarding_completed';

  Future<String?> _metaGet(String key) async {
    final safe = key.replaceAll("'", "''");
    final rows = await db.customSelect("SELECT value FROM app_meta WHERE key = '$safe'").get();
    if (rows.isEmpty) return null;
    final v = rows.first.data['value'];
    return v == null ? null : '$v';
  }

  Future<void> _metaSet(String key, String value) async {
    await db.customStatement(
      'INSERT INTO app_meta (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [key, value],
    );
  }

  /// 是否需要展示首次使用向导：仅真实落盘数据库、未标记完成、且尚无任何决策行时展示。
  /// 已有数据的老用户（已有决策行）自动视为完成，不弹向导。
  Future<bool> needsOnboarding() async {
    if (dbPath == null) return false; // 内存库（单元测试）不弹
    if (await _metaGet(_kOnboardingMeta) == '1') return false;
    final count = await _count('fact_decision_daily');
    if (count > 0) {
      await _metaSet(_kOnboardingMeta, '1');
      return false;
    }
    return true;
  }

  Future<void> completeOnboarding() => _metaSet(_kOnboardingMeta, '1');

  Future<int> _count(String table) async {
    final rows = await db.customSelect('SELECT COUNT(*) AS c FROM $table').getSingle();
    final v = rows.data['c'];
    return v is num ? v.toInt() : 0;
  }

  /// 首次向导用计数：交易流水行数 / 决策行数 / 追踪标的数。
  Future<({int trades, int decisions, int tracked})> onboardingCounts() async {
    final t = await _count('fact_trades');
    final d = await _count('fact_decision_daily');
    final tr = (await tracking.trackedCodes()).length;
    return (trades: t, decisions: d, tracked: tr);
  }

  Future<void> _run(
    String label,
    Future<String> Function() body, {
    List<JobStage> stages = const [],
    String? timingKey,
    String? receiptAction,
    bool cancellable = false,
    VoidCallback? onCancel,
  }) async {
    if (busy) return;
    final started = DateTime.now();
    _runSw = Stopwatch()..start();
    _runTimingKey = timingKey;
    _stageMs = {for (final s in stages) s.id: 0};
    _stageStartedAt = null;
    _tradesInserted = 0;
    _lastJobMetrics = null;
    _jobCancelRequested = false;
    _jobControl = null;
    _customCancel = onCancel;
    busyCancelable = cancellable;
    busyStages = stages;
    busyStageIndex = stages.isEmpty ? -1 : 0;
    busyStageDetail = null;
    busyStageDone = 0;
    busyStageTotal = 0;
    busyEtaSeconds = null;
    if (stages.isNotEmpty) _stageStartedAt = DateTime.now();
    busyLabel = label;
    busyProgress = stages.isEmpty ? null : 0.0;
    lastReceipt = null;
    message = null;
    notifyListeners();
    var ok = true;
    var cancelled = false;
    try {
      final m = await body();
      message = m;
      messageIsError = false;
    } on JobCancelled catch (e) {
      cancelled = true;
      ok = false;
      message = e.message;
      messageIsError = false;
    } catch (e) {
      ok = false;
      message = '失败：${redactErrorMessage(e)}';
      messageIsError = true;
    } finally {
      _closeCurrentStage();
      final totalMs = _runSw.elapsedMilliseconds;
      final finished = DateTime.now();
      final stagesOut = [
        for (final s in busyStages) StageElapsed(s.id, s.name, _stageMs[s.id] ?? 0),
      ];
      final action = receiptAction ?? timingKey;
      if (action != null) {
        final r = JobReceipt(
          action: action,
          label: kJobActionLabels[action] ?? label.replaceAll('…', ''),
          ok: ok,
          cancelled: cancelled,
          startedAt: started.toIso8601String(),
          finishedAt: finished.toIso8601String(),
          totalMs: totalMs,
          stages: stagesOut,
          tradesInserted: _tradesInserted,
          quotesWritten: (_lastJobMetrics?['quotes'] as num?)?.round(),
          decisionDate: _lastJobMetrics?['decisionDate'] as String?,
          message: message ?? '',
        );
        lastReceipt = r;
        recentJobs = [r, ...recentJobs].take(10).toList(growable: false);
        try {
          await _metaSet(kOpsRecentKey, jsonEncode([for (final x in recentJobs) x.toJson()]));
        } catch (_) {
          // 收据落盘失败不影响主流程。
        }
      }
      final tk = _runTimingKey;
      if (tk != null && busyStages.isNotEmpty) {
        final sec = <String, int>{
          for (final s in busyStages) s.id: ((_stageMs[s.id] ?? 0) / 1000).round(),
          'total': (totalMs / 1000).round(),
        };
        opsTiming = {...opsTiming, tk: sec};
        try {
          await _metaSet(kOpsTimingKey, jsonEncode(opsTiming));
        } catch (_) {
          // 耗时记录失败不影响主流程。
        }
      }
      busyLabel = null;
      busyProgress = null;
      busyStages = const [];
      busyStageIndex = -1;
      busyStageDetail = null;
      busyStageDone = 0;
      busyStageTotal = 0;
      busyEtaSeconds = null;
      busyCancelable = false;
      _jobControl = null;
      _customCancel = null;
      _jobCancelRequested = false;
      revision++;
      notifyListeners();
    }
  }

  /// 关闭当前段计时并累加到 [_stageMs]。
  void _closeCurrentStage() {
    final i = busyStageIndex;
    final st = _stageStartedAt;
    if (i < 0 || i >= busyStages.length || st == null) return;
    final id = busyStages[i].id;
    _stageMs[id] = (_stageMs[id] ?? 0) + DateTime.now().difference(st).inMilliseconds;
    _stageStartedAt = null;
  }

  /// 切换到指定段（段边界）：结算上一段耗时、重置段内计数、重算加权进度。
  void _enterStageIndex(int idx) {
    if (idx < 0 || idx >= busyStages.length) return;
    if (idx == busyStageIndex) return;
    _closeCurrentStage();
    busyStageIndex = idx;
    _stageStartedAt = DateTime.now();
    busyStageDetail = null;
    busyStageDone = 0;
    busyStageTotal = 0;
    _recomputeWeightedProgress(0);
  }

  /// 按 id 进段（供主线程自己驱动阶段的任务用，如「只检查交易流水」里进入计算段）。
  void _enterStage(String id) {
    final idx = busyStages.indexWhere((s) => s.id == id);
    if (idx >= 0) _enterStageIndex(idx);
  }

  /// 加权总进度 = Σ 已完成段权重 + 当前段权重 × 段内比例。
  void _recomputeWeightedProgress(double? stageFraction) {
    if (busyStages.isEmpty) {
      busyProgress = stageFraction;
      return;
    }
    final totalW = busyStages.fold<double>(0, (a, s) => a + s.weight);
    if (totalW <= 0) return;
    var doneW = 0.0;
    for (var i = 0; i < busyStageIndex && i < busyStages.length; i++) {
      doneW += busyStages[i].weight;
    }
    final curW = busyStageIndex >= 0 && busyStageIndex < busyStages.length
        ? busyStages[busyStageIndex].weight
        : 0.0;
    double f;
    if (stageFraction != null) {
      f = stageFraction.clamp(0.0, 1.0);
    } else if (busyStageTotal > 0) {
      f = (busyStageDone / busyStageTotal).clamp(0.0, 1.0);
    } else {
      f = 0;
    }
    busyProgress = ((doneW + curW * f) / totalW).clamp(0.0, 0.999);
    busyEtaSeconds = _estimateEta();
  }

  /// 估算剩余秒数：优先按已用时间 × 剩余比例外推；进度不可用则按上次实测总耗时倒扣。
  int? _estimateEta() {
    final p = busyProgress;
    final elapsed = _runSw.elapsedMilliseconds / 1000;
    if (p != null && p >= 0.05 && p < 1) {
      final rem = elapsed * (1 - p) / p;
      if (rem > 0 && rem < 7200) return rem.ceil();
    }
    final tk = _runTimingKey;
    final hist = tk == null ? null : opsTiming[tk]?['total'];
    if (hist != null && hist > 0) {
      final rem = (hist - elapsed).ceil();
      if (rem > 0) return rem;
    }
    return null;
  }

  static final RegExp _kStageFractionRe = RegExp(r'(\d+)\s*/\s*(\d+)');

  /// 任务进度回调（v1.0 需求 2.2）：分清「哪一段 + 段内进度」，再折算成加权总进度与剩余时间。
  Future<void> _onCalcProgress(String label, double? progress, [String? stage]) async {
    busyLabel = label;
    if (busyStages.isEmpty) {
      busyProgress = progress;
      notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 1));
      return;
    }
    if (stage != null && stage.isNotEmpty) {
      final idx = busyStages.indexWhere((s) => s.id == stage);
      if (idx >= 0) {
        _enterStageIndex(idx);
        busyStageDetail = label;
        final m = _kStageFractionRe.firstMatch(label);
        if (m != null) {
          busyStageDone = int.tryParse(m.group(1)!) ?? 0;
          busyStageTotal = int.tryParse(m.group(2)!) ?? 0;
        }
      }
    } else {
      busyStageDetail = label;
      final m = _kStageFractionRe.firstMatch(label);
      if (m != null) {
        busyStageDone = int.tryParse(m.group(1)!) ?? 0;
        busyStageTotal = int.tryParse(m.group(2)!) ?? 0;
      }
    }
    // 段内比例：管线给的 0..1 直接用；否则用解析出的 n/N。
    double? frac = progress;
    if (frac == null && busyStageTotal > 0) frac = busyStageDone / busyStageTotal;
    _recomputeWeightedProgress(frac);
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }

  /// 测试用：手动喂一条后台进度事件（`stage` 为空表示单段任务）。
  @visibleForTesting
  Future<void> debugJobProgress(String label, double? progress, [String? stage]) =>
      _onCalcProgress(label, progress, stage);

  /// 主线程自己驱动某一段时更新段内文字 / 段内比例（如「检查流水」段的「检查 家庭资产数据.xlsx…」）。
  void _stageProgress({String? detail, double? fraction, int? done, int? total}) {
    if (detail != null) busyStageDetail = detail;
    if (done != null) busyStageDone = done;
    if (total != null) busyStageTotal = total;
    _recomputeWeightedProgress(fraction);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 在线搜索
  // ---------------------------------------------------------------------------

  /// 在线搜索场内可交易标的（A 股 / 场内基金），用于决策台「添加标的」自动补全。
  Future<List<SymbolSuggestion>> searchSymbols(String keyword) async {
    final p = _searchProvider ??= EastMoneyProvider();
    final list = await p.searchSymbols(keyword);
    return [for (final s in list) if (s.isOnExchange) s];
  }

  Future<int> _calendarCount() async {
    final row = await db.customSelect('SELECT COUNT(*) AS c FROM dim_calendar WHERE is_trading_day = 1').getSingle();
    final v = row.data['c'];
    return v is num ? v.toInt() : 0;
  }

  // ---------------------------------------------------------------------------
  // 计算
  // ---------------------------------------------------------------------------

  Future<String> _runJob(String kind, {bool full = false, CalcScope? scope}) async {
    final override = debugJobOverride;
    if (override != null) return override(kind, full); // 测试替身：不跑真实行情同步
    _lastJobMetrics = <String, Object?>{};
    final metrics = _lastJobMetrics!;
    bool isCancelled() => _jobCancelRequested;
    final path = dbPath;
    if (path == null) {
      // 内存库（单元测试）不能跨 isolate 共享，直接在主 isolate 调用同一套任务实现
      switch (kind) {
        case 'syncAndCalc':
          return runSyncAndCalcJob(db, _onCalcProgress,
              full: full, isCancelled: isCancelled, metrics: metrics);
        case 'syncMarket':
          return runSyncMarketJob(db, _onCalcProgress);
        case 'syncCalendar':
          return runSyncCalendarJob(db, _onCalcProgress);
        case 'calc':
          return runCalcJob(db, _onCalcProgress,
              full: full, isCancelled: isCancelled, metrics: metrics, scope: scope);
        case 'paramsRecalc':
          return runParamsRecalcJob(db, _onCalcProgress);
        default:
          throw StateError('未知后台任务：$kind');
      }
    }
    final control = BackgroundJobControl();
    _jobControl = control;
    return runBackgroundJob(
      dbPath: path,
      dbKey: dbKey,
      kind: kind,
      full: full,
      onProgress: _onCalcProgress,
      extra: scope == null ? const {} : <String, Object?>{'scope': scope.toJson()},
      control: control,
      onMetrics: (m) => _lastJobMetrics = m,
    );
  }

  Future<void> _runBackground(String label, String kind, {bool full = false}) =>
      _run(label, () => _runJob(kind, full: full));

  Future<void> runCalc({bool full = false}) => _run(
        full ? '全量重算中（约 1–2 分钟）…' : '增量计算中…',
        () => _runJob('calc', full: full),
        stages: kCalcStages,
        receiptAction: full ? 'calcFull' : 'calc',
        cancellable: true,
      );

  // ---------------------------------------------------------------------------
  // 行情同步
  // ---------------------------------------------------------------------------

  static const String _kMarketSourceMeta = 'market_source';

  /// 打开行情数据源：报价行情固定优先腾讯（3 镜像域名 + 全局限速），东财作为备用；
  /// 当前网络下东财 push2his 频繁重置连接，不再优先探测它，避免每次白等约 5 秒。
  Future<FallbackMarketDataProvider> _openMarketProvider() async {
    final em = EastMoneyProvider(minInterval: const Duration(milliseconds: 350));
    final tc = TencentProvider(minInterval: const Duration(milliseconds: 300));
    return FallbackMarketDataProvider([tc, em]);
  }

  /// 记录本次实际使用的行情源，下次优先使用它（避免源来回切换导致复权口径反复全量替换）。
  Future<void> _saveMarketSource(MarketDataProvider provider) async {
    final name = provider.name;
    if (name != 'eastmoney' && name != 'tencent') return;
    await db.customStatement(
      'INSERT INTO app_meta (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [_kMarketSourceMeta, name],
    );
  }

  /// 同步交易日历（默认 2019-05-01 起，上证指数日线日期）。
  Future<void> syncCalendar() => _runBackground('同步交易日历（2019-05 起）…', 'syncCalendar');

  Future<void> syncMarket() => _runBackground('同步行情…', 'syncMarket');

  /// 一键：先检查并同步交易流水（家庭资产数据.xlsx + 交割单）→ 同步交易日历（2019-05 起）→
  /// 同步追踪标的及其关联指数行情 → 计算。
  ///
  /// 手动点按钮一律刷新流水（不看「启动时自动检查」开关，开关只管打开软件时那一次）；
  /// 来源没变时按指纹直接跳过，有新增则导入（已失效 L2–L6）并并入后面的计算。
  /// 仅测试用：替换流水检查（[TradeAutoSyncService.sync] 的真实文件 stat / 扫描），
  /// 让 widget 测试不必等 dart:io 异步（假时钟下不会推进）。
  @visibleForTesting
  Future<TradeAutoSyncResult> Function(bool force)? debugAutoSyncOverride;

  Future<TradeAutoSyncResult> _checkTradesOnce(TradeAutoSyncSettings s) {
    final o = debugAutoSyncOverride;
    if (o != null) return o(false);
    return autoSync.sync(force: false, settingsOverride: s);
  }

  Future<void> syncAndCalc({bool full = false}) => _run(
        full ? '全量重算中（约 1–2 分钟）…' : '同步行情并计算…',
        () async {
          _stageProgress(detail: '检查交易流水与交割单…', fraction: 0.2);
          final s = await loadAutoSyncSettings();
          final r = await _checkTradesOnce(s);
          _tradesInserted = r.inserted;
          // v1.1：计算阶段前自动同步蛋卷估值（仅 auto_v2；按日节流；失败非阻断）
          String? valNote;
          if (!_jobCancelRequested) {
            _stageProgress(detail: '自动估值（蛋卷）…', fraction: 0.32);
            valNote = await _syncAutoValuationIfNeeded(force: full);
          }
          _closeCurrentStage();
          if (_jobCancelRequested) {
            throw const JobCancelled('已取消 · 已入库的流水保留，未重新计算');
          }
          final tail = await _runJob('syncAndCalc', full: full);
          final notes = <String>[
            if (r.inserted > 0) r.summary,
            ?valNote,
            tail,
          ];
          return notes.join('；');
        },
        stages: kSyncAndCalcStages,
        timingKey: full ? 'full' : 'syncAndCalc',
        receiptAction: full ? 'full' : 'syncAndCalc',
        cancellable: true,
      );

  /// 只检查交易流水（家庭资产数据.xlsx + 交割单）：不碰交易日历 / 行情；
  /// 有新流水才导入并触发增量计算（流水已入库、计算失败不回滚流水）。
  Future<void> syncTradesOnly({bool force = false}) => _run(
        '检查交易流水…',
        () async {
          _stageProgress(detail: '检查交易流水与交割单…', fraction: 0.2);
          final s = await loadAutoSyncSettings();
          final r = force ? await autoSync.sync(force: true, settingsOverride: s) : await _checkTradesOnce(s);
          _tradesInserted = r.inserted;
          _closeCurrentStage();
          if (_jobCancelRequested) {
            throw const JobCancelled('已取消 · 已入库的流水保留，未重新计算');
          }
          if (r.inserted > 0) {
            _enterStage('calc');
            final tail = await _runJob('calc');
            return '${r.summary}；$tail';
          }
          // 指纹未变时 sync() 直接返回上次的 summary（含「新增 N 笔」），这里不能照抄。
          if (r.unchanged) return '已检查，无新增流水（来源未变化）';
          return r.summary;
        },
        stages: kTradesOnlyStages,
        timingKey: 'tradesOnly',
        receiptAction: 'tradesOnly',
        cancellable: true,
      );

  // ---------------------------------------------------------------------------
  // 导入（仅交易流水为必须；其余为可选历史迁移）
  // ---------------------------------------------------------------------------

  /// 上次「导入交易流水」的附加状态（供数据管理页展示错误块 / 已套用映射提示）。
  /// - [lastTradesImportAutoFailed]：自动识别失败（找不到流水表 / 缺「日期」「编码」列）→ 可转列映射向导；
  /// - [lastImportAutoFailMessage]：自动识别失败的原文（错误块里展示，含当前表头 / 工作表名）；
  /// - [lastImportAppliedMapping]：本次自动导入套用了上次保存的列映射（命中表头指纹）；
  /// - [lastImportMappingNote]：本次导入使用的映射说明（「本次使用映射：文件 · 工作表 · 表头第 N 行」）。
  bool lastTradesImportAutoFailed = false;
  String? lastImportAutoFailMessage;
  TradeMapping? lastImportAppliedMapping;
  String? lastImportMappingNote;

  /// 补齐交易涉及品种的类型 / 方式（股票 / 基金 / 场内）；已补齐的不会重复请求。
  Future<String> _resolveMissingCatalog() async {
    var meta = '';
    final provider = EastMoneyProvider(minInterval: const Duration(milliseconds: 150));
    try {
      busyLabel = '补全品种信息（在线搜索）…';
      notifyListeners();
      final rr = await catalog.resolveMissing(provider, onProgress: (i, n, code) {
        busyLabel = '补全品种信息 $code（${i + 1}/$n）…';
        notifyListeners();
      });
      if (rr.resolved > 0 || rr.unresolved.isNotEmpty) {
        meta = '；品种信息：在线补全 ${rr.resolved} 个'
            '${rr.unresolved.isEmpty ? '' : '，未解析 ${rr.unresolved.length} 个（${rr.unresolved.take(3).join('、')}${rr.unresolved.length > 3 ? '…' : ''}）'}';
      }
    } finally {
      provider.close();
    }
    return meta;
  }

  /// 导入交易流水（Excel，唯一需要导入的数据）：自动识别工作表与列别名。
  ///
  /// 先查「已保存的列映射」：若本次文件的某张表（表头行与上次相同）指纹命中
  /// [TradeMappingStore]，直接按上次的映射解析、不弹向导，并在结果里说明「已套用上次的列对应」。
  /// 自动识别失败（找不到流水表 / 缺日期或编码列）时把错误与原文留在
  /// [lastTradesImportAutoFailed] / [lastImportAutoFailMessage]，数据管理页据此给出
  /// 「手动指定列对应」入口（打开列映射向导）。
  Future<void> importTradesExcel(String path) => _run('导入交易流水（Excel）…', () async {
        lastTradesImportAutoFailed = false;
        lastImportAutoFailMessage = null;
        lastImportAppliedMapping = null;
        lastImportMappingNote = null;
        final trimmed = path.trim();
        final f = File(trimmed);
        if (trimmed.isEmpty || !f.existsSync()) throw '文件不存在：$path';
        if (!trimmed.toLowerCase().endsWith('.xlsx')) {
          throw '当前只支持 .xlsx：请在 Excel / WPS 里另存为 .xlsx 后重试';
        }
        final fileName = f.uri.pathSegments.isEmpty ? null : f.uri.pathSegments.last;
        final bytes = f.readAsBytesSync();
        final XlsxWorkbook wb;
        try {
          wb = XlsxWorkbook.decode(bytes);
        } catch (_) {
          throw '这个文件无法按 .xlsx 解析（可能已加密、损坏，或只是改了扩展名）。请在 Excel / WPS 中重新另存为 .xlsx 后重试';
        }

        // ① 已保存的列映射：遍历最多 5 套记忆，找 worksheet + 表头行 + 表头指纹 完全命中的那套
        MappedTradePreview? mapped;
        TradeMapping? hit;
        try {
          for (final saved in await tradeMappings.list()) {
            final m = saved.mapping;
            final rows = wb.sheet(m.sheetName);
            final hi = m.headerRowIndex - 1;
            if (rows == null || hi < 0 || hi >= rows.length) continue;
            final headers = [for (final h in rows[hi]) h.trim()];
            if (TradeMapping.fingerprintOf(headers) != saved.fingerprint) continue;
            final mp = ExcelImporters.parseTradesMapped(bytes, m);
            if (mp.rows.isEmpty) continue; // 映射已不适用 → 回落自动识别
            mapped = mp;
            hit = m;
            break;
          }
        } catch (_) {
          // 记忆读取失败不影响自动识别
        }

        final ImportPreview<TradeDraft> prev;
        var note = '';
        if (mapped != null && hit != null) {
          prev = ImportPreview(rows: mapped.rows, errors: mapped.errors, totalRows: mapped.totalRows);
          note = '本次使用映射：${fileName ?? ''} · 工作表「${hit.sheetName}」· 表头第 ${hit.headerRowIndex} 行（已套用上次的列对应）';
          lastImportAppliedMapping = hit;
          lastImportMappingNote = note;
          await tradeMappings.save(mapped.fingerprint, hit); // 刷新 last_used_at
        } else {
          prev = ExcelImporters.parseTrades(bytes);
          if (prev.rows.isEmpty && prev.errors.isNotEmpty) {
            lastTradesImportAutoFailed = true;
            lastImportAutoFailMessage = prev.errors.first.message;
          }
        }

        final s = await ImportService(db).importTrades(prev.rows, sourceFile: fileName, note: note.isEmpty ? null : note);
        if (s.inserted > 0) {
          await tracking.invalidateLedgerAndCalc();
        }
        final meta = await _resolveMissingCatalog();
        final held = await tracking.heldQuantities();
        final err = prev.errors.isEmpty
            ? ''
            : '；解析错误 ${prev.errors.length} 行（首条：${redactErrorMessage(prev.errors.first, maxLength: 80)}）';
        final dup = s.manualDuplicates == 0
            ? ''
            : '；其中 ${s.manualDuplicates} 行疑似与手工记录重复，已跳过（${s.manualDuplicateHints.map((h) => '${h.date} ${h.code} 数量 ${h.qty}').join('；')}）';
        final applied = lastImportAppliedMapping == null
            ? ''
            : '；已套用上次的列对应（工作表「${lastImportAppliedMapping!.sheetName}」· 表头第 ${lastImportAppliedMapping!.headerRowIndex} 行，如需修改请在「导入交易记录」区点「修改列对应」）';
        final next = s.inserted == 0 ? '' : '。当前持仓 ${held.length} 只已自动纳入追踪，下一步请点「同步行情并计算」';
        final ignored = s.excludedByIgnore == 0 ? '' : '；命中忽略代码 ${s.excludedByIgnore} 行，整行未导入';
        return '交易流水：共 ${s.total} 行（新增 ${s.inserted}，已存在/跳过 ${s.skipped}）$meta$dup$ignored$err$applied$next';
      });

  /// 按列映射解析一份交易流水文件（只在内存解析，不写库）。向导第 2/3 步与测试用。
  Future<MappedTradePreview> previewTradeImport(String path, TradeMapping mapping) async {
    final trimmed = path.trim();
    final f = File(trimmed);
    if (trimmed.isEmpty || !f.existsSync()) throw '文件不存在：$path';
    return ExcelImporters.parseTradesMapped(f.readAsBytesSync(), mapping);
  }

  /// 按列映射导入交易流水（列映射向导「确认导入」）：
  /// 复用 [ImportService.importTrades]（不新增第二条写库路径），导入后照常失效账本并补全品种；
  /// 批次说明写入「本次使用映射：文件 · 工作表 · 表头第 N 行」；[remember] 为真时记住这套映射。
  Future<void> importTradesWithMapping(String path, TradeMapping mapping, {bool remember = true}) =>
      _run('按列映射导入交易流水…', () async {
        lastTradesImportAutoFailed = false;
        lastImportAutoFailMessage = null;
        lastImportAppliedMapping = null;
        lastImportMappingNote = null;
        final trimmed = path.trim();
        final f = File(trimmed);
        if (trimmed.isEmpty || !f.existsSync()) throw '文件不存在：$path';
        if (!trimmed.toLowerCase().endsWith('.xlsx')) {
          throw '当前只支持 .xlsx：请在 Excel / WPS 里另存为 .xlsx 后重试';
        }
        final fileName = f.uri.pathSegments.isEmpty ? null : f.uri.pathSegments.last;
        final bytes = f.readAsBytesSync();
        final mp = ExcelImporters.parseTradesMapped(bytes, mapping);
        if (mp.rows.isEmpty) {
          throw mp.errors.isEmpty ? '这张表有表头但没有数据行' : '没有可导入的行：${mp.errors.first}';
        }
        final note = '本次使用映射：${fileName ?? ''} · 工作表「${mapping.sheetName}」· 表头第 ${mapping.headerRowIndex} 行'
            '${mapping.directionSource == DirectionSource.signedQty ? ' · 数量带符号' : ' · 有方向列'}'
            '${mp.qtySignFilled ? ' · 已按方向补数量符号' : ''}'
            '${mapping.amountConvention == AmountConvention.tradeView ? ' · 交易视角金额已翻转为资金视角' : ''}';
        final s = await ImportService(db).importTrades(mp.rows, sourceFile: fileName, note: note);
        if (s.inserted > 0) await tracking.invalidateLedgerAndCalc();
        if (remember && mp.fingerprint.isNotEmpty) {
          await tradeMappings.save(mp.fingerprint, mapping);
        }
        final meta = await _resolveMissingCatalog();
        final held = await tracking.heldQuantities();
        final err = mp.errors.isEmpty
            ? ''
            : '；跳过 ${mp.errors.length} 行（首条：${redactErrorMessage(mp.errors.first, maxLength: 80)}）';
        final dup = s.manualDuplicates == 0 ? '' : '；其中 ${s.manualDuplicates} 行疑似与手工记录重复，已跳过';
        final ignored = s.excludedByIgnore == 0 ? '' : '；命中忽略代码 ${s.excludedByIgnore} 行，整行未导入';
        final other = mp.otherCount == 0 ? '' : '；分类为「其他」${mp.otherCount} 行（不影响持仓，请确认方向列是否选对）';
        final next = s.inserted == 0 ? '' : '。当前持仓 ${held.length} 只已自动纳入追踪，下一步请点「同步行情并计算」';
        lastImportMappingNote = note;
        return '交易流水：共 ${s.total} 行（新增 ${s.inserted}，已存在/跳过 ${s.skipped}）$meta$dup$ignored$err$other$next；$note';
      });

  // ---------------------------------------------------------------------------
  // 交易流水同步（v0.8：监视 家庭资产数据.xlsx 与 交割单 文件夹）
  //
  // 交割单一天只更新一次，没必要轮询：只在「打开软件时检查一次」和「手动点刷新 / 立即检查并同步」
  // 时比对文件指纹（指纹没变就自动跳过），不再做 15 秒定时轮询。
  // 盘中实时价属于另一件事（将来另立的实时行情档，15 秒刷新），且决策计算只用完整交易日的
  // 开高低收，不与流水同步混在一起。
  // ---------------------------------------------------------------------------

  /// 启动后首轮检查的延迟（让首页先完成首次加载）。
  static const Duration kAutoSyncFirstDelay = Duration(seconds: 3);

  /// 启动自动同步里「日历 / 行情 / 计算」这一段最近一次自动尝试的时间（UTC ISO，app_meta）：
  /// 同一已收盘工作日只自动试一次，避免失败后每次开窗重跑几十秒。
  static const String _kAutoMarketAttemptMeta = 'auto_sync.market_attempt_at';

  /// 仅测试用：替换 [_runJob] 的后台任务实现（如断言 syncAndCalc 先刷了流水，又不真连行情接口）。
  @visibleForTesting
  Future<String> Function(String kind, bool full)? debugJobOverride;

  Timer? _autoSyncKick;

  /// 尚未保存过设置时的默认值：家庭财务目录下的 家庭资产数据.xlsx 与 交割单 文件夹，忽略 949999。
  /// 不写死本机路径：按 [defaultFinanceDir] 的探测顺序解析（可用环境变量 GRID_TRADE_FINANCE_DIR 覆盖）。
  TradeAutoSyncSettings defaultAutoSyncSettings() => TradeAutoSyncSettings(
        enabled: true,
        excelPath: defaultFamilyAssetsExcelPath(),
        brokerDir: defaultBrokerStatementsDirPath(),
        excludedCodes: const {'949999'},
      );

  /// 读取自动同步设置（从未保存过 → 默认路径；已被用户在数据管理里改过 → 用户的值）。
  Future<TradeAutoSyncSettings> loadAutoSyncSettings() => autoSync.loadSettings(defaultAutoSyncSettings());

  // ---------------------------------------------------------------------------
  // 现金与仓位比例（v0.10-cash-position）：手工现金快照存 app_meta['portfolio.cash']。
  // 只影响组合页的展示口径（含现金总资产 / 仓位比例 / 现金比例），不触发同步 / 计算 / 备份。
  // ---------------------------------------------------------------------------

  /// 现金校验的「今天」与 `updatedAt` 时钟；测试可注入固定时钟。
  @visibleForTesting
  DateTime Function() cashClock = DateTime.now;

  CashService get _cash => CashService(db, clock: cashClock);

  /// 读取现金设置（缺失 / 损坏 → `CashSettings.empty`，不抛、不覆盖原值）。
  Future<CashSettings> loadCashSettings() => _cash.load();

  /// 保存现金设置：成功写 `app_meta`、`revision++`、`notifyListeners()`，返回给界面用的顶部
  /// 提示文案（「已保存现金余额 ¥X（截至 asOf）」或「已清除现金设置」）。
  /// 校验失败抛中文 [ArgumentError] 且不写库、不改状态；不调用 `_run` / `_runJob`。
  Future<String> saveCashSettings(CashSettings settings) async {
    final stored = await _cash.save(settings);
    revision++;
    notifyListeners();
    if (!stored.hasCash) return '已清除现金设置';
    return '已保存现金余额 ${fmtMoney(stored.totalAmount)}（截至 ${stored.asOf ?? ''}）';
  }

  // ---------------------------------------------------------------------------
  // 分类与目标（v0.9.2-classification-targets）：赛道标签 / 目标占比 / 偏离
  // 存 app_meta['portfolio.taxonomy']；只影响组合页展示与健康项，不触发同步 / 计算 / 备份。
  // ---------------------------------------------------------------------------

  TaxonomyService get _taxonomy => TaxonomyService(db);

  /// 读取分类与目标设置（缺失 / 坏 JSON → `TaxonomySettings.empty`，不抛、不覆盖原值）。
  Future<TaxonomySettings> loadTaxonomy() => _taxonomy.load();

  /// 保存分类与目标：成功写 `app_meta`、`revision++`、`notifyListeners()`，返回给界面用的
  /// 顶部提示文案（「已保存 N 个标签、M 只已归类」，M = 落库归属条数）。
  /// 校验失败抛中文 [ArgumentError]（原样上抛，弹窗做行内错误）且不写库、不改状态；
  /// 不调用 `_run` / `_runJob`，不触发任何同步 / 计算 / 备份。
  Future<String> saveTaxonomy(TaxonomySettings settings) async {
    final stored = await _taxonomy.save(settings);
    revision++;
    notifyListeners();
    return '已保存 ${stored.tags.length} 个标签、${stored.assignments.length} 只已归类';
  }

  /// 上次自动同步的状态（指纹 / 时间 / 结果摘要）。
  Future<TradeAutoSyncState> autoSyncState() => autoSync.loadState();

  /// 最近一次「按忽略清单从库里清理残留」的结果（保存设置时由 [saveAutoSyncSettings] 写入、
  /// 启动清理时由 [_purgeIgnoredOnStartup] 写入）；界面据此提示清掉了什么。没有清理时为 null。
  IgnoredPurgeResult? lastIgnoredPurge;

  Future<void>? _startupMaintenance;

  /// 仅测试用：等待「打开软件时按忽略清单清理残留」这一维护任务完成。
  @visibleForTesting
  Future<void> get startupMaintenance => _startupMaintenance ?? Future<void>.value();

  /// 打开软件/换库时按「忽略的证券代码」清单清一次库（v1.0.6：忽略 = 库里不应存在它的流水）。
  ///
  /// 旧版本里 Excel 导入没有按忽略清单过滤，像场外货币基金这类后来才被忽略的代码可能还留着交易流水、
  /// 账户与账本行；这里把它们清掉并通知各页重取（组合市值/成本、复盘、决策台随之更新）。
  /// 没有残留时什么都不做；异常静默（不打断启动）。
  Future<void> _purgeIgnoredOnStartup(AppDatabase target) async {
    try {
      final r = await IgnoredCodesService(target).purge();
      if (!r.changed || !identical(target, db)) return;
      lastIgnoredPurge = r;
      revision++;
      notifyListeners();
    } catch (_) {
      // 启动清理失败不打断界面；保存忽略清单时还会再清一次
    }
  }

  /// 保存同步设置（启动时是否检查 / 监视路径 / 忽略代码 / 默认持有人与渠道）。
  ///
  /// v1.0.6：忽略的证券代码 = 导入交易流水时整行忽略、库里不应存在它的流水：
  /// 新增忽略 → [TrackingService.applyIgnoredChange] 会把这些代码已入库的交易流水、账户、账本、
  /// 指标/阈值/决策、行情与复权因子一并从库里清掉（组合市值与成本随之更新），不再只是不取行情；
  /// 移出忽略且本来就在追踪里 → 清 L4–L6 水位并在后台补算。
  /// 保存后 0.4 秒做一次检查（指纹没变会自动跳过）。
  Future<void> saveAutoSyncSettings(TradeAutoSyncSettings s) async {
    final before = await autoSync.loadSettings(defaultAutoSyncSettings());
    await autoSync.saveSettings(s);
    lastIgnoredPurge = null;
    var codesChanged = false;
    if (!_sameCodes(before.excludedCodes, s.excludedCodes)) {
      codesChanged = true;
      final added = s.excludedCodes.difference(before.excludedCodes);
      final removed = before.excludedCodes.difference(s.excludedCodes);
      final res = await tracking.applyIgnoredChange(added: added, removed: removed);
      lastIgnoredPurge = res.purged;
      if (res.needRecalc && !busy && dbPath != null) {
        unawaited(_runJob('calc').catchError((Object _) => ''));
      }
    }
    // 忽略清单变了也算数据变了：决策台 / 复盘看板 / 组合页按新清单重取（被忽略的标的与其流水不再出现），
    // 否则它们挂在 IndexedStack 里不会重新查询，仍显示旧列表。
    if (codesChanged) revision++;
    notifyListeners();
    if (dbPath == null) return; // 内存库（widget 测试）不启定时器
    _autoSyncKick?.cancel();
    _autoSyncKick = Timer(const Duration(milliseconds: 400), () => _autoSyncTick());
  }

  /// 启动时安排一次检查（`enabled = false` 时完全不动）。没有周期轮询。
  void _restartAutoSyncTimers() {
    _autoSyncKick?.cancel();
    _autoSyncKick = null;
    if (dbPath == null) return; // 内存库（单元/widget 测试）不自动检查
    _autoSyncKick = Timer(kAutoSyncFirstDelay, () => _autoSyncTick());
  }

  /// 启动时的一次检查（v1.0.2：不只刷交易流水；数据落后到最近收盘日时把交易日历 / 行情 / 计算一起补上）。
  ///
  /// 1. 交易流水指纹变了 → 直接走「同步行情并计算」整条管线（内部先刷流水，与手动按钮同一条路）；
  /// 2. 指纹没变 → 体检里「行情完整性 / 交易日历 / 计算结果」有落后时，自动跑一次同一条管线；
  /// 3. 同一「已收盘工作日」（[lastSettledBoundary]：本地 15:30，周末回退到周五）最多自动尝试一次 ——
  ///    失败了不反复重跑拖慢启动，留给用户手动重试（手动按钮不看这个标记）。
  ///
  /// 正忙（导入 / 同步 / 计算 / 回测中）时让路；没有任何追踪标的（还没导入流水、正在首次向导）时不跑。
  /// 返回 true 表示本次触发了同步。异常由 [_autoSyncTick] 静默吞掉，不打断界面。
  @visibleForTesting
  Future<bool> runStartupAutoSync() async {
    if (busy) return false;
    final s = await loadAutoSyncSettings();
    if (!s.enabled) return false;
    if (busy) return false;
    final fp = await autoSync.fingerprintFor(s);
    final st = await autoSync.loadState();
    final tradesChanged = !(st.fingerprint != null && st.fingerprint!.isNotEmpty && st.fingerprint == fp);
    if (!tradesChanged) {
      if (!await _marketDataBehind()) return false;
      final tried = DateTime.tryParse(await _metaGet(_kAutoMarketAttemptMeta) ?? '');
      final boundary = lastSettledBoundary(DateTime.now()).toUtc();
      if (tried != null && !tried.toUtc().isBefore(boundary)) return false;
    }
    if (busy) return false; // 判定期间可能已有其它动作开始
    await _metaSet(_kAutoMarketAttemptMeta, DateTime.now().toUtc().toIso8601String());
    await syncAndCalc();
    return true;
  }

  /// 数据是否落后到需要同步：体检的「行情完整性 / 交易日历 / 计算结果」任一不是 ok 即算落后。
  /// 没有任何追踪标的（还没导入流水、也没手动添加）时一律返回 false —— 没东西可同步。
  Future<bool> _marketDataBehind() async {
    if ((await tracking.trackedCodes()).isEmpty) return false;
    final r = await health.check();
    for (final it in r.items) {
      if (it.key != 'quote_missing' && it.key != 'calendar_incomplete' && it.key != 'calc_stale') continue;
      if (it.level != HealthLevel.ok) return true;
    }
    return false;
  }

  /// 启动时的一次检查：异常静默（手动「立即同步并计算」会显示原因）。
  Future<void> _autoSyncTick() async {
    try {
      await runStartupAutoSync();
    } catch (_) {
      // 启动检查失败不打断界面；手动「立即同步并计算」会显示原因
    }
  }

  /// 立即检查并同步交易流水（界面「刷新 / 立即检查并同步 / 组合页同步并计算」共用）。
  ///
  /// [force] 为 true 时不看指纹直接重扫（仍靠 dedupKey 幂等 + 跨来源语义去重保证不重复入库）。
  /// 有新流水时：导入服务已失效 L2–L6 → 这里接着跑增量计算（失败时流水保留并提示重试计算）。
  /// 返回 true 表示本次有新增流水并已触发重算。
  Future<bool> autoSyncTrades({bool force = false}) async {
    if (busy) return false;
    final s = await loadAutoSyncSettings();
    var inserted = 0;
    await _run('检查并同步交易流水…', () async {
      final r = await autoSync.sync(force: force, settingsOverride: s);
      inserted = r.inserted;
      if (r.inserted > 0) {
        try {
          await _runJob('calc');
        } catch (e) {
          throw '${r.summary}；但增量重算失败：${redactErrorMessage(e)}。流水已入库，请到「数据管理 → 数据体检」点「增量计算」重试';
        }
        return '${r.summary}；已增量重算';
      }
      return r.summary;
    });
    return inserted > 0;
  }

  /// 已保存的列映射（「管理已保存的对应关系」）。
  Future<List<SavedTradeMapping>> listSavedMappings() => tradeMappings.list();

  /// 删除一条已保存的列映射（只删记忆，不动已导入的流水）。
  Future<void> deleteSavedMapping(String fingerprint) async {
    await tradeMappings.delete(fingerprint);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 手工记账（v0.7 记录成交一笔）
  // ---------------------------------------------------------------------------

  /// 记账表单的默认日期：最近一个交易日（≤ 今天）；没有交易日历时退回今天。
  Future<String> defaultTradeDate() async {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final today = '${now.year}-${two(now.month)}-${two(now.day)}';
    final rows = await db.customSelect(
      "SELECT MAX(date) AS d FROM dim_calendar WHERE is_trading_day = 1 AND date <= '$today'",
    ).get();
    final d = rows.isEmpty ? null : rows.first.data['d'];
    return d == null || '$d'.isEmpty ? today : '$d';
  }

  /// 语义查重：同日期 + 同代码 + 同方向 + 数量 ±0.001 + 金额差 < 1 元。
  Future<List<DuplicateTrade>> findDuplicateTrades({
    required String date,
    required String code,
    required TradeClass tradeClass,
    required double qty,
    required double amount,
  }) =>
      ImportService(db).findDuplicateTrades(date: date, code: code, tradeClass: tradeClass, qty: qty, amount: amount);

  /// 该代码最近一条流水的持有人 / 渠道（记账表单的默认值）。
  Future<({String holder, String channel})> lastHolderChannel(String code) async {
    final t = await ledger.latestOfCode(code);
    return (holder: t?.holder ?? '', channel: t?.channel ?? '');
  }

  /// 某代码是否在追踪范围（当前持仓自动纳入 ∪ 手动添加）。
  Future<bool> isTracked(String code) async => (await tracking.trackedCodes()).contains(code.trim().toUpperCase());

  static bool _sameCodes(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);


  /// 手工记一笔并重算：写库 → 按受影响范围局部重算 → 返回「已记账并重算：持仓 X 只、决策更新到 YYYY-MM-DD」。
  ///
  /// 局部重算（[CalcScope]）只重写这笔流水所在账户、这个日期及之后的账本行，不再清空 L2–L6
  /// 全库重建（那是 2 分钟级等待的来源）；只有账本口径升级、行情基准替换等情形才会自动退回全量。
  ///
  /// 重算失败不回滚账本：返回的 [ManualTradeResult.recorded] 仍为 true，消息说明失败原因并指引
  /// 到「数据管理 → 数据体检」重试；只有写库本身失败才 recorded=false。
  Future<ManualTradeResult> addManualTrade(ManualTradeInput input) async {
    final code = input.code.trim().toUpperCase();
    ManualTradeResult? out;
    await _run('记账并重算…', () async {
      final svc = ImportService(db);
      final wasTracked = await isTracked(code);
      final s = await svc.addManualTrade(input);
      if (s.inserted != 1) throw '写入失败：没有新增流水（可能被去重）';
      var scope = await svc.scopeForChange(
        code: code,
        date: input.date,
        holder: input.holder,
        channel: input.channel,
      );
      // 这笔流水让一只此前没追踪的标的进入追踪范围 → 它的历史指标/决策要全量补写。
      if (!wasTracked && await isTracked(code)) scope = scope.copyWith(fullDownstream: true);
      final String latest;
      final int heldCount;
      try {
        await _runJob('calc', scope: scope);
        latest = (await queries.latestDecisionDate()) ?? '—';
        heldCount = (await tracking.heldQuantities()).length;
      } catch (e) {
        final msg = '已记账（${input.tradeClass.label} $code ${input.date}），但重算失败：${redactErrorMessage(e)}。'
            '账本记录已保留，请到「数据管理 → 数据体检」查看后点「增量计算」重试';
        out = ManualTradeResult(ok: true, recorded: true, message: msg, code: code, name: input.name);
        throw msg;
      }
      final now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final today = '${now.year}-${two(now.month)}-${two(now.day)}';
      final updatedToday = latest != '—' && latest == today;
      final msg = '已记账并重算：持仓 $heldCount 只、决策更新到 $latest。${updatedToday ? '今日决策已按新流水更新。' : ''}';
      out = ManualTradeResult(
        ok: true,
        recorded: true,
        message: msg,
        code: code,
        name: input.name,
        tracked: await isTracked(code),
        tradeId: s.tradeId,
      );
      return msg;
    });
    return out ?? ManualTradeResult(ok: false, recorded: false, message: message ?? '正在执行其他任务，未记账', code: code, name: input.name);
  }

  /// 编辑一条手工录入的流水并重算（v1.0 需求 7.4）：单事务更新 → 按改动范围局部重算。
  /// 非手工来源的行由 [ImportService.updateManualTrade] 抛 [StateError]（提示改源文件后重新同步）。
  Future<ManualTradeResult> updateManualTrade(int id, ManualTradeInput input) async {
    final code = input.code.trim().toUpperCase();
    ManualTradeResult? out;
    await _run('修改手工记录并重算…', () async {
      final trackedBefore = await tracking.trackedCodes();
      final s = await ImportService(db).updateManualTrade(id, input);
      var scope = s.scope;
      // 改动让追踪范围变化（新增或移除某只标的）→ 下游 L4–L6 全量补写。
      final trackedAfter = await tracking.trackedCodes();
      if (!_sameCodes(trackedBefore, trackedAfter)) scope = scope.copyWith(fullDownstream: true);
      final String latest;
      final int heldCount;
      try {
        await _runJob('calc', scope: s.scope);
        latest = (await queries.latestDecisionDate()) ?? '—';
        heldCount = (await tracking.heldQuantities()).length;
      } catch (e) {
        final msg = '已保存修改（${input.tradeClass.label} ${s.code} ${input.date}），但重算失败：${redactErrorMessage(e)}。'
            '修改已保留，请到「数据管理 → 数据体检」查看后点「增量计算」重试';
        out = ManualTradeResult(ok: true, recorded: true, message: msg, code: code, name: input.name, tradeId: id);
        throw msg;
      }
      final msg = '已保存修改并重算：持仓 $heldCount 只、决策更新到 $latest。';
      out = ManualTradeResult(
        ok: true,
        recorded: true,
        message: msg,
        code: code,
        name: input.name,
        tracked: await isTracked(code),
        tradeId: id,
      );
      return msg;
    });
    return out ?? ManualTradeResult(ok: false, recorded: false, message: message ?? '正在执行其他任务，未保存', code: code, name: input.name);
  }

  /// 删除一条手工录入的流水并重算（只影响账本与后续决策；不触碰 Excel 导入 / 历史迁移的流水）。
  Future<void> deleteManualTrade(int id) => _run('删除手工记录并重算…', () async {
        final svc = ImportService(db);
        final before = await svc.scopeOfTrade(id);
        if (before == null) throw '这条流水不存在（可能已被删除）';
        final wasTracked = await isTracked(before.code);
        final ok = await svc.deleteManualTrade(id);
        if (!ok) throw '这条流水不存在（可能已被删除）';
        var scope = before.scope;
        // 删掉最后一条相关流水 → 该标的退出追踪范围，下游要全量补写（不再有它的行）。
        if (wasTracked && !await isTracked(before.code)) scope = scope.copyWith(fullDownstream: true);
        final String latest;
        final int heldCount;
        try {
          await _runJob('calc', scope: scope);
          latest = (await queries.latestDecisionDate()) ?? '—';
          heldCount = (await tracking.heldQuantities()).length;
        } catch (e) {
          throw '已删除，但重算失败：${redactErrorMessage(e)}。请到「数据管理 → 数据体检」查看后点「增量计算」重试';
        }
        return '已删除手工记录并重算：持仓 $heldCount 只、决策更新到 $latest。';
      });

  /// 把某代码加入追踪范围并重算（手工记了一笔非持仓类流水、且该标的不在追踪范围时的后续入口）。
  Future<void> trackCode(String code) => _run('加入追踪并重算（约 1 分钟）…', () async {
        final c = code.trim().toUpperCase();
        final n = await tracking.add([c]);
        if (n == 0) return '$c 已在追踪列表中，无需重复加入';
        final tail = await _runJob('calc');
        final held = (await tracking.heldQuantities()).length;
        final latest = (await queries.latestDecisionDate()) ?? '—';
        return '已把 $c 加入追踪并重算：持仓 $held 只、决策更新到 $latest。$tail';
      });

  /// 生成「交易流水」导入模板（含 3 行示例）到数据库同级的 exports 目录。
  Future<File> writeTradeTemplate() async {
    final path = dbPath;
    final dir = path == null || path.isEmpty
        ? '${Directory.systemTemp.path}${Platform.pathSeparator}grid_trade_exports'
        : '${File(path).parent.path}${Platform.pathSeparator}exports';
    return TradeTemplate.write(dir);
  }

  /// 生成模板并打开所在文件夹（「下载模板」按钮）。
  Future<void> exportTradeTemplate() => _run('生成交易流水模板…', () async {
        final f = await writeTradeTemplate();
        await ExportService.revealInExplorer(f.path);
        return '模板已生成：${f.path}（照着填日期、编码、名称、买卖方向、数量、价格即可，其余列可留空）';
      });

  /// 「一键体验」用的示例标的：3 只常见场内 ETF。
  ///
  /// 不造假行情：真实调用行情接口同步，因此新手看到的就是自己将来会看到的数据。
  static const List<String> demoCodes = ['510300', '510500', '159915'];

  /// 一键体验：添加 3 只常见 ETF → 同步行情 → 计算，让零数据的用户 1–2 分钟内看到决策结果。
  Future<void> loadDemoWatchlist() =>
      _run('载入体验标的 510300 / 510500 / 159915（同步行情并计算，约 1–2 分钟）…', () async {
        final have = await tracking.trackedCodes();
        final added = <String>[];
        final missing = <String>[];
        for (final code in demoCodes) {
          if (have.contains(code)) continue;
          busyLabel = '在线解析 $code…';
          notifyListeners();
          final hits = await searchSymbols(code);
          final exact = hits.where((s) => s.code == code).toList();
          if (exact.isEmpty) {
            missing.add(code);
            continue;
          }
          await catalog.upsertFromSuggestion(exact.first);
          added.add(code);
        }
        if (added.isEmpty && have.isEmpty) {
          throw '在线搜索没有找到体验标的（${demoCodes.join('、')}），请检查网络后重试；也可以改用「我有交易记录」或手动「添加标的」';
        }
        if (added.isNotEmpty) await tracking.add(added);
        busyLabel = '同步行情并计算（约 1–2 分钟）…';
        notifyListeners();
        final tail = await _runJob('syncAndCalc');
        final total = {...have, ...added}.length;
        final skip = missing.isEmpty ? '' : '；未找到 ${missing.join('、')}（不影响体验）';
        return '已载入 $total 只追踪标的（新增 ${added.join('、')}）$skip。$tail';
      });

  Future<void> migrate(String excelDir, String migrationDataDir) => _run('迁移旧版历史数据（约 20–60 秒）…', () async {
        if (excelDir.trim().isEmpty || migrationDataDir.trim().isEmpty) {
          throw '请填写「家庭财务」目录与 migration_data 目录';
        }
        final r = await MigrationService(db).run(excelDir: excelDir.trim(), migrationDataDir: migrationDataDir.trim());
        return '迁移完成：$r';
      });

  Future<void> importValuationsExcel(String path) => _run('导入股指估值 Excel…', () async {
        final f = File(path.trim());
        if (path.trim().isEmpty || !f.existsSync()) throw '文件不存在：$path';
        final prev = ExcelImporters.parseValuations(f.readAsBytesSync());
        final s = await ImportService(db).importValuations(
          prev.rows,
          sourceFile: f.uri.pathSegments.isEmpty ? null : f.uri.pathSegments.last,
          source: 'excel',
        );
        final err = prev.errors.isEmpty
            ? ''
            : '；解析错误 ${prev.errors.length} 行（首条：${redactErrorMessage(prev.errors.first, maxLength: 80)}）';
        return '股指估值导入：共 ${s.total} 行，新增 ${s.inserted}，更新/已存在 ${s.skipped}$err。导入后请运行计算';
      });

  Future<void> saveValuation({
    required String indexName,
    required String date,
    double? undervalueRatio,
    double? pePbPct,
    double? roe,
    double? prosperity,
  }) =>
      _run('保存估值…', () async {
        final s = await ImportService(db).importValuations(
          [
            ValuationDraft(
              date: date,
              indexName: indexName,
              prosperity: prosperity,
              pePbPct: pePbPct,
              roe: roe,
              undervalueRatio: undervalueRatio ??
                  computeUndervalueRatio(pePbPct: pePbPct, roe: roe, prosperity: prosperity),
              sourceRow: 0,
            ),
          ],
          source: 'manual',
        );
        return '估值已保存：$indexName @ $date（${s.inserted == 1 ? '新增' : '覆盖'}）。保存后请运行计算使其生效';
      });

  // ---------------------------------------------------------------------------
  // 追踪标的（添加/移除都在决策台页面内完成）
  // ---------------------------------------------------------------------------

  /// 在线搜索选中一条 → 写入品种维度 + 加入追踪 → 同步该标的行情 → 重算。
  Future<void> addTrackedFromSearch(SymbolSuggestion s) => _run(
        '添加 ${s.code} ${s.name}：同步行情并重算（约 1 分钟）…',
        () async {
          if (!s.isOnExchange) return '只支持添加场内股票 / 基金：${s.code} ${s.name}';
          if ((await tracking.trackedCodes()).contains(s.code)) return '${s.code} ${s.name} 已在追踪列表中';
          final provider = await _openMarketProvider();
          try {
            await catalog.upsertFromSuggestion(s);
            final n = await tracking.add([s.code]);
            if (n == 0) return '未能添加 ${s.code}';
            final svc = MarketSyncService(db, provider);
            var calNote = '';
            if (await _calendarCount() == 0) {
              busyLabel = '同步交易日历（2019-05 起）…';
              notifyListeners();
              final c = await svc.syncCalendar();
              calNote = '交易日历 $c 天；';
            }
            busyLabel = '同步 ${s.code} 行情（前复权对账）…';
            notifyListeners();
            final sum = await svc.syncSymbol(s.code);
            await _saveMarketSource(provider);
            busyLabel = '重算指标/阈值/决策（约 1 分钟）…';
            busyProgress = null;
            notifyListeners();
            final p = await paramSets.loadDefault();
            final rep = await CalcPipeline(db, params: p, onProgress: _onCalcProgress).run();
            final mkt = sum.ok ? '行情已同步至 ${sum.lastDate ?? '—'}' : '行情同步失败（${sum.message ?? '未知错误'}）';
            final tail = rep.decisionRows == 0
                ? '；暂未产生决策行：请到「数据管理」确认已同步交易日历 / 录入股指估值后计算'
                : '';
            // v1.1：新添加的非指数且未绑定指数标的，后台异步自动尝试关联（仅 high 落库，不阻塞）
            unawaited(_autoLinkAfterAdd(s.code));
            return '已添加 ${s.code} ${s.name}：$calNote$mkt；重算写入 指标 ${rep.indicatorRows} / 阈值 ${rep.thresholdRows} / '
                '决策 ${rep.decisionRows} 行（${(rep.elapsedMs / 1000).toStringAsFixed(1)} 秒）$tail';
          } finally {
            provider.close();
          }
        },
      );

  /// 移除手动添加的追踪标的（当前持仓的标的不可移除）→ 自动增量重算。
  Future<void> removeTracked(List<String> codes) => _run('移除追踪标的并重算（重建全部追踪标的历史，约 1 分钟）…', () async {
        if (codes.isEmpty) return '未移除任何标的';
        final n = await tracking.remove(codes);
        if (n == 0) return '未移除任何标的';
        final p = await paramSets.loadDefault();
        final rep = await CalcPipeline(db, params: p, onProgress: _onCalcProgress).run();
        return '已移除 $n 只追踪标的并重算：写入 指标 ${rep.indicatorRows} / 阈值 ${rep.thresholdRows} / 决策 ${rep.decisionRows} 行，'
            '耗时 ${(rep.elapsedMs / 1000).toStringAsFixed(1)} 秒';
      });

  /// 维护追踪标的的对应指数与参考比例，保存后失效受影响的层并自动重算。
  /// 新绑定/缺少行情的指数会先同步其行情（同步+计算在后台 isolate 执行，界面保持响应）。
  Future<void> saveInstrumentLink(
    String code, {
    String? indexCode,
    String? indexName,
    double? refRatio,
  }) =>
      _run('保存指数关联并重算…', () async {
        final r = await catalog.updateIndexLink(
          code,
          indexCode: indexCode,
          indexName: indexName,
          refRatio: refRatio,
        );
        if (!r.changed) return '${code.trim().toUpperCase()} 的指数关联未变化，无需重算。';
        final idx = (indexCode ?? '').trim().toUpperCase();
        final head = idx.isEmpty
            ? '已清除 ${code.trim().toUpperCase()} 的对应指数关联'
            : '已保存 ${code.trim().toUpperCase()} 的对应指数 $idx，参考比例 ${refRatio?.toString() ?? '未设置'}';
        final String tail;
        if (r.needsIndexSync) {
          tail = await _runJob('syncAndCalc');
        } else {
          tail = await _runJob('calc');
        }
        return '$head；已失效 L4–L6 并重算：$tail';
      });

  /// 批量补齐指数关联（v0.9.1）：单事务整批保存（只清一次 L4–L6、只入队一次）；
  /// 有新绑定/改绑的指数时先同步指数行情再计算，否则直接增量重算。
  Future<void> batchIndexLinks(List<IndexLinkBatchEdit> edits) =>
      _run('批量保存指数关联并重算…', () async {
        if (edits.isEmpty) return '未勾选任何标的，未做修改。';
        final r = await catalog.batchUpdateIndexLinks(edits);
        if (r.changed == 0) {
          return '所选 ${edits.length} 只的指数关联均未变化（跳过 ${r.skipped} 只），无需重算。';
        }
        final String tail;
        String syncNote = '';
        if (r.needsIndexSync) {
          syncNote = '（新绑定 ${r.indexCodes.length} 个指数，先同步指数行情）';
          tail = await _runJob('syncAndCalc');
        } else {
          tail = await _runJob('calc');
        }
        return '已更新 ${r.changed} 只（清除 ${r.cleared} 只），跳过 ${r.skipped} 只；'
            '已失效 L4–L6 并重算$syncNote：$tail';
      });

  /// 在线自动评估后的保存（v1.1）：`automatic: true` 语义——不碰参考比例（CKBL），写实际来源、不加手工锁。
  Future<void> applyAutoIndexLinks(List<IndexLinkBatchEdit> edits, {bool includeUnlockedReevaluate = false}) =>
      _run('保存自动关联的指数并重算…', () async {
        if (edits.isEmpty) return '未勾选任何标的，未做修改。';
        final r = await catalog.batchUpdateIndexLinks(edits, automatic: true, includeUnlockedReevaluate: includeUnlockedReevaluate);
        if (r.changed == 0) {
          return '所选 ${edits.length} 只的指数关联均未变化（跳过 ${r.skipped} 只），无需重算。';
        }
        final String tail;
        String syncNote = '';
        if (r.needsIndexSync) {
          syncNote = '（新绑定 ${r.indexCodes.length} 个指数，先同步指数行情）';
          tail = await _runJob('syncAndCalc');
        } else {
          tail = await _runJob('calc');
        }
        return '已自动关联 ${r.changed} 只，跳过 ${r.skipped} 只；'
            '已失效 L4–L6 并重算$syncNote：$tail';
      });

  // ---------------------------------------------------------------------------
  // 历史网格（决策台「采纳当前网格」）
  // ---------------------------------------------------------------------------

  /// 决策台「采纳当前网格」：把 [date] 的决策结果直接存为已采纳的历史网格版本，并立刻刷新
  /// 「需调整（adjust_flag）」——与刚采纳的网格一致的标的马上不再标「需调整」，以后的「需调整」
  /// 也只标与最近一个已采纳版本不同的标的。结果摘要见 [message]。
  Future<void> adoptCurrentGrid({required String date, String? note}) => _run('采纳当前网格…', () async {
        final n = (note ?? '').trim();
        final rep = await suggestions.adoptDecision(date: date, note: n.isEmpty ? null : n);
        final prev =
            rep.previousVersionId == null ? '首期历史网格' : '较上一版 v${rep.previousVersionId}（${rep.previousDate}）';
        final verb = rep.replacedExisting ? '已更新同日采纳版本' : '已采纳为历史网格';
        final cleared = rep.adjustCleared > 0 ? '；${rep.adjustCleared} 只与它一致、不再标「需调整」' : '';
        return '$verb v${rep.versionId}（生效日 ${rep.effectiveDate}），$prev：'
            '新增 ${rep.added}、变化 ${rep.changed}、移除 ${rep.removed}、不变 ${rep.unchanged}'
            '$cleared。之后「需调整」只标与它不同的标的。';
      });

  // ---------------------------------------------------------------------------
  // 参数
  // ---------------------------------------------------------------------------

  Future<String> _runParamsRecalc() => _runJob('paramsRecalc');

  Future<void> saveParams(CalcParams p) => _run('保存参数集并重算（L4–L6）…', () async {
        final res = await paramSets.saveDefaultAndInvalidate(p);
        if (!res.changed) return '参数未变化，无需重算。';
        final recalc = await _runParamsRecalc();
        return '参数已保存（v${res.version}），指标 / 阈值 / 决策三层已自动重算。$recalc。'
            '已采纳的历史网格仍作为「需调整」的对比基准；如需固化新网格，请到「决策 → 明细」点「采纳当前网格」。';
      });

  Future<void> resetParams() => _run('恢复默认参数并重算（L4–L6）…', () async {
        final res = await paramSets.saveDefaultAndInvalidate(const CalcParams(), note: '出厂默认值');
        if (!res.changed) return '当前已是出厂默认参数，无需重算。';
        final recalc = await _runParamsRecalc();
        return '已恢复为出厂默认参数（v${res.version}）。$recalc';
      });

  // ---------------------------------------------------------------------------
  // 数据备份 / 恢复（加密 .gtbackup）
  // ---------------------------------------------------------------------------

  String? get backupDir => dbPath == null ? null : BackupService.defaultBackupDir(dbPath!);

  /// 列出本地 `.gtbackup` 备份（按时间倒序）。
  Future<List<BackupInfo>> listBackups() async {
    final dir = backupDir;
    if (dir == null) return const [];
    return BackupService.listBackups(dir);
  }

  /// 创建加密备份：后台 isolate 内完成快照 → gzip → zip → AES-256-GCM。
  Future<void> createBackup(String password) => _run('创建加密备份…', () async {
        final path = dbPath;
        if (path == null) throw '当前数据库未落盘，无法创建备份';
        if (password.length < BackupService.minPasswordLength) {
          throw '备份口令至少 ${BackupService.minPasswordLength} 位';
        }
        return runBackgroundJob(
          dbPath: path,
          dbKey: dbKey,
          kind: 'backup',
          full: false,
          extra: {'password': password},
          onProgress: (label, progress, [stage]) async {
            busyLabel = label;
            busyProgress = progress;
            notifyListeners();
          },
        );
      });

  /// 从 `.gtbackup` 恢复：后台 isolate 解密/解包/校验到临时库 → 关闭主连接 → 原子替换 → 重新打开并刷新界面。
  Future<void> restoreBackup(String backupPath, String password) => _run('恢复备份…', () async {
        final path = dbPath;
        if (path == null) throw '当前数据库未落盘，无法恢复备份';
        if (password.isEmpty) throw '请输入备份口令';
        final tmpDir = await Directory.systemTemp.createTemp('grid_trade_restore_');
        final tmpSqlite = '${tmpDir.path}${Platform.pathSeparator}restore.sqlite';
        try {
          final prep = await runBackgroundJob(
            dbPath: path,
            dbKey: dbKey,
            kind: 'restorePrepare',
            full: false,
            extra: {'backupPath': backupPath, 'password': password, 'outPath': tmpSqlite},
            onProgress: (label, progress, [stage]) async {
              busyLabel = label;
              busyProgress = progress;
              notifyListeners();
            },
          );
          busyLabel = '替换数据库并重新加载…';
          busyProgress = null;
          notifyListeners();

          await db.close();
          final dbFile = File(path);
          final oldFile = File('$path.restore_old');
          final wal = File('$path-wal');
          final shm = File('$path-shm');
          AppDatabase? opened;
          try {
            if (await oldFile.exists()) await oldFile.delete();
            if (await dbFile.exists()) await dbFile.rename(oldFile.path);
            for (final f in [wal, shm]) {
              if (await f.exists()) await f.delete();
            }
            await File(tmpSqlite).copy(path);
            final fresh = openAppDatabase(DbOpenConfig(path: path, key: dbKey));
            opened = fresh;
            await fresh.customSelect('SELECT COUNT(*) AS n FROM app_meta').getSingle();
            _bind(fresh);
            opened = null;
            try {
              if (await oldFile.exists()) await oldFile.delete();
            } catch (_) {
              // 旧库文件清理失败不影响恢复结果，残留的 .restore_old 可在下次恢复时覆盖
            }
          } catch (e) {
            await opened?.close();
            try {
              if (await dbFile.exists()) await dbFile.delete();
              for (final f in [wal, shm]) {
                if (await f.exists()) await f.delete();
              }
              if (await oldFile.exists()) await oldFile.rename(path);
              _bind(openAppDatabase(DbOpenConfig(path: path, key: dbKey)));
            } catch (_) {
              // 回滚失败时保持异常向上抛出，避免静默使用损坏状态
            }
            rethrow;
          }
          final name = backupPath.split(Platform.pathSeparator).last;
          return '已从「$name」恢复数据库（$prep），界面数据已重新加载';
        } finally {
          try {
            await tmpDir.delete(recursive: true);
          } catch (_) {}
        }
      });
}

/// 手工记账的结果（「记一笔」弹窗返回给调用方，用于顶部提示与「加入追踪」后续入口）。
class ManualTradeResult {
  const ManualTradeResult({
    required this.ok,
    required this.message,
    this.recorded = false,
    this.code = '',
    this.name = '',
    this.tracked = false,
    this.tradeId,
  });

  /// 流程本身是否成功（true = 记录已入库；重算失败也仍为 true，只是 message 里说明失败原因）。
  final bool ok;

  /// 已入库（账本已写入）。
  final bool recorded;

  /// 面向用户的提示（已记账并重算：持仓 X 只、决策更新到 YYYY-MM-DD…）。
  final String message;
  final String code;
  final String name;

  /// 记账后该标的是否在追踪范围（false 时调用方可追问「加入追踪」）。
  final bool tracked;

  /// 写入 / 更新的 `fact_trades.id`（「记一笔」保存后 8 秒内「撤销」用）。
  final int? tradeId;
}

/// 组合页 → 数据管理流水区的一次性过滤参数（v1.0 需求 7.3）：日期 / 来源 / 代码，任意项可为空。
class TradeListFocus {
  const TradeListFocus({this.date, this.source, this.code});

  final String? date;
  final TradeSource? source;
  final String? code;
}