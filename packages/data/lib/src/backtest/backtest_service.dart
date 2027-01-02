/// 回测服务：从本地库装载行情/估值/参数快照，执行回测并以事务落库。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:core_calc/core_calc.dart';
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';

import '../database.dart';
import '../valuation/danjuan_provider.dart' show normalizeDanjuanIndexCode;
import '../valuation/valuation_algo_settings.dart';
import 'backtest_repository.dart';

class BacktestRunOutput {
  const BacktestRunOutput({required this.runId, required this.result, required this.config, required this.fingerprint});
  final int runId;
  final BacktestResult result;
  final BacktestConfig config;
  final String fingerprint;
}

class BacktestService {
  BacktestService(this.db) : repo = BacktestRepository(db);
  final AppDatabase db;
  final BacktestRepository repo;

  Future<Set<String>> availableCodes() async {
    final rows = await db.customSelect('''
      SELECT code FROM tracked_instruments
      UNION SELECT a.code FROM dim_accounts a
        JOIN fact_position_daily p ON p.account_id = a.id WHERE p.holding_qty > 0
      UNION SELECT code FROM dim_instruments WHERE is_active = 1 AND is_invested = 1
    ''').get();
    return {for (final r in rows) r.read<String>('code')};
  }

  Future<Map<String, String>> codeNames() async {
    final rows = await (db.select(db.dimInstruments)).get();
    return {for (final r in rows) r.code: r.name ?? r.code};
  }

  Future<String> _fingerprint(BacktestRequest request) async {
    final b = StringBuffer();
    b.writeln('${request.config.startDate}|${request.config.endDate}|${request.config.codes.join(',')}|${jsonEncode(request.config.toJson())}');
    for (final e in request.barsByCode.entries) {
      b.writeln('Q:${e.key}:${e.value.length}');
      for (final bar in e.value) {
        b.writeln('${bar.date},${bar.open},${bar.high},${bar.low},${bar.close},${bar.volume}');
      }
    }
    final bytes = utf8.encode(b.toString());
    final digest = await Sha256().hash(bytes);
    return digest.bytes.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  }

  /// 装载回测所需的日历、品种、行情与估值，并做配置校验；run 与指纹核对共用。
  Future<BacktestRequest> _buildRequest(BacktestConfig config) async {
    final available = await availableCodes();
    final tracked = await (db.select(db.trackedInstruments)).get();
    final trackedSet = {for (final t in tracked) t.code};

    // 日历
    var calRows = await (db.select(db.dimCalendar)..where((t) => t.isTradingDay.equals(true))..orderBy([(t) => OrderingTerm.asc(t.date)])).get();
    var calendar = [for (final c in calRows) c.date];
    if (calendar.isEmpty) {
      final q = await db.customSelect('SELECT DISTINCT date FROM fact_quote_adj ORDER BY date').get();
      calendar = [for (final r in q) r.read<String>('date')];
    }
    if (calendar.isEmpty) throw BacktestConfigException('暂无交易日历/行情数据，请先同步行情');

    // 品种静态信息
    final insRows = await (db.select(db.dimInstruments)).get();
    final refCodes = <String>{...trackedSet, ...config.codes};
    final instruments = <String, InstrumentInfo>{};
    for (final r in insRows) {
      final isInvest = refCodes.contains(r.code);
      instruments[r.code] = InstrumentInfo(
        investIdx: r.code,
        code: r.code,
        name: r.name ?? r.code,
        type: r.investType ?? '基金',
        way: r.investWay ?? '场内',
        indexIdx: r.indexCode,
        refRatio: r.refRatio,
        isInvest: isInvest,
        groupName: r.groupName,
      );
    }
    for (final c in refCodes) {
      instruments.putIfAbsent(
        c,
        () => InstrumentInfo(investIdx: c, code: c, name: c, type: '基金', way: '场内', isInvest: true),
      );
    }

    // 行情：所有追踪标的 + 品种关联的指数
    final quoteCodes = <String>{...refCodes};
    for (final r in insRows) {
      if (refCodes.contains(r.code) && r.indexCode != null && r.indexCode!.isNotEmpty) quoteCodes.add(r.indexCode!);
    }
    final barsByCode = <String, List<PriceBar>>{};
    for (final code in quoteCodes) {
      final rows = await (db.select(db.factQuoteAdj)
            ..where((t) => t.code.equals(code))
            ..orderBy([(t) => OrderingTerm.asc(t.date)]))
          .get();
      barsByCode[code] = [
        for (final q in rows)
          PriceBar(date: q.date, open: q.qfqOpen, high: q.qfqHigh, low: q.qfqLow, close: q.qfqClose, volume: q.volume),
      ];
    }

    // 校验（含区间内至少有 2 个交易日）
    config.validate(
      availableCodes: available,
      datesByCode: {for (final e in barsByCode.entries) e.key: [for (final b in e.value) b.date]},
    );

    // 估值：dim_instruments.indexCode → 有效估值键（v1.1 含代理映射）→ fact_valuations
    final indices = await (db.select(db.dimIndices)).get();
    final valNameByIndexCode = {for (final i in indices) i.code: i.valuationName};
    final nameByIndexCode = {for (final i in indices) i.code: (i.name ?? '').trim()};
    final keyRes = await loadValuationKeyResolution(db);
    final algo = await ValuationAlgoSetting.read(db);
    final valRows = await (db.select(db.factValuations)).get();
    final store = ValuationStore();
    for (final r in insRows) {
      final ic = r.indexCode;
      if (ic == null) continue;
      final icu = ic.trim().toUpperCase();
      final vn = keyRes.resolution.effectiveKeyByLocalCode[icu] ?? valNameByIndexCode[ic];
      if (vn == null) continue;
      for (final v in valRows.where((v) => v.indexName == vn)) {
        final pbPrimary = isPbPrimaryIndex(
          code: icu,
          name: nameByIndexCode[ic] ?? v.indexName,
          pbFlag: keyRes.context.djPbFlags[normalizeDanjuanIndexCode(icu)],
          overrideCodes: keyRes.context.pbPrimaryOverride,
        );
        final low = resolveValuationLowRate(
          mode: CalcMode.v2,
          algo: algo,
          lowRate: v.undervalueRatio,
          pePbPct: v.pePbPct,
          roe: v.roe,
          prosperity: v.prosperity,
          pePct: v.pePct,
          pbPct: v.pbPct,
          divPct: v.divPct,
          pbPrimary: pbPrimary,
        );
        store.add(ic, ValuationRecord(date: v.date, lowRate: low, prosperity: v.prosperity, pePbPct: v.pePbPct));
      }
    }
    store.seal();

    return BacktestRequest(
      config: config,
      calendar: calendar,
      instruments: instruments,
      barsByCode: barsByCode,
      valuations: store,
    );
  }

  /// 用「当前行情 + 当前参数」计算指纹，与历史结果的 dataFingerprint 比对即可判断结果是否过期（UX-05）。
  Future<String> currentFingerprint(BacktestConfig config) async {
    final request = await _buildRequest(config);
    return _fingerprint(request);
  }

  /// 装载并执行回测，成功后保存到 bt_* 三张表。
  ///
  /// - [onProgress] 逐日模拟进度（done/total）。
  /// - [onStage] 阶段进度：加载数据 → 计算指标 → 逐日模拟 → 保存结果。
  /// - [isCancelled] 返回 true 即中止；取消不会写入任何回测结果。
  /// - [inBackground] 计算放到独立 isolate，进度经端口回报主 isolate。
  Future<BacktestRunOutput> run(
    BacktestConfig config, {
    String? name,
    void Function(int done, int total)? onProgress,
    void Function(BacktestStage stage, int done, int total)? onStage,
    bool Function()? isCancelled,
    bool inBackground = false,
  }) async {
    onStage?.call(BacktestStage.load, 0, 1);
    final request = await _buildRequest(config);
    onStage?.call(BacktestStage.load, 1, 1);
    if (isCancelled?.call() ?? false) throw BacktestCancelledException();

    final fingerprint = await _fingerprint(request);
    if (isCancelled?.call() ?? false) throw BacktestCancelledException();

    final BacktestResult result;
    if (inBackground) {
      // 纯计算在后台 isolate 运行（逐日决策期间界面不冻结），阶段/逐日进度经端口回报。
      result = await _runInIsolate(request, onStage: onStage, isCancelled: isCancelled);
    } else {
      result = BacktestEngine.run(request, onProgress: onProgress, onStage: onStage, isCancelled: isCancelled);
    }
    if (isCancelled?.call() ?? false) throw BacktestCancelledException();

    onStage?.call(BacktestStage.save, 0, 1);
    final createdAt = DateTime.now().toIso8601String();
    final runName = (name != null && name.trim().isNotEmpty) ? name.trim() : '${config.startDate}~${config.endDate} 网格回测';
    final runId = await repo.saveRun(
      name: runName,
      createdAt: createdAt,
      config: config,
      result: result,
      paramsJson: jsonEncode(config.params.toJson()),
      dataFingerprint: fingerprint,
      calcVersion: kCoreCalcVersion,
      note: '成交 ${result.stats.tradeCount} 笔 · 标的 ${config.codes.length} 只',
    );
    onStage?.call(BacktestStage.save, 1, 1);
    return BacktestRunOutput(runId: runId, result: result, config: config, fingerprint: fingerprint);
  }

  /// 在独立 isolate 中执行回测，阶段/逐日进度通过端口回报；取消即 kill isolate，不落结果。
  Future<BacktestResult> _runInIsolate(
    BacktestRequest request, {
    void Function(BacktestStage stage, int done, int total)? onStage,
    bool Function()? isCancelled,
  }) async {
    final rx = ReceivePort();
    final errPort = ReceivePort();
    final done = Completer<BacktestResult>();
    Isolate? iso;
    StreamSubscription<Object?>? sub;
    StreamSubscription<Object?>? errSub;
    void cancelIsolate() {
      iso?.kill(priority: Isolate.immediate);
      if (!done.isCompleted) done.completeError(BacktestCancelledException());
    }

    try {
      iso = await Isolate.spawn(
        _backtestIsolateEntry,
        [request, rx.sendPort],
        onError: errPort.sendPort,
        errorsAreFatal: true,
        debugName: 'grid_trade_backtest',
      );
      sub = rx.listen((msg) {
        if (msg is! List || msg.isEmpty) return;
        switch (msg[0]) {
          case 'stage':
            final idx = (msg[1] as num).toInt();
            if (idx >= 0 && idx < BacktestStage.values.length) {
              onStage?.call(BacktestStage.values[idx], (msg[2] as num).toInt(), (msg[3] as num).toInt());
            }
            if (isCancelled?.call() ?? false) cancelIsolate();
          case 'ok':
            if (!done.isCompleted) done.complete(msg[1] as BacktestResult);
          case 'cancel':
            if (!done.isCompleted) done.completeError(BacktestCancelledException('${msg[1]}'));
          case 'err':
            if (!done.isCompleted) {
              final type = msg.length > 1 ? '${msg[1]}' : '';
              final text = msg.length > 2 ? '${msg[2]}' : '回测后台计算失败';
              done.completeError(type.contains('BacktestConfigException') ? BacktestConfigException(text) : StateError(text));
            }
        }
      });
      errSub = errPort.listen((msg) {
        if (!done.isCompleted) done.completeError(StateError('回测后台计算异常：$msg'));
      });
      return await done.future;
    } finally {
      iso?.kill(priority: Isolate.immediate);
      await sub?.cancel();
      await errSub?.cancel();
      rx.close();
      errPort.close();
    }
  }
}

/// isolate 入口：必须是顶层函数。
void _backtestIsolateEntry(List<Object?> args) {
  final request = args[0] as BacktestRequest;
  final port = args[1] as SendPort;
  try {
    final result = BacktestEngine.run(
      request,
      onStage: (stage, done, total) => port.send(['stage', stage.index, done, total]),
    );
    port.send(['ok', result]);
  } on BacktestCancelledException catch (e) {
    port.send(['cancel', e.message]);
  } catch (e) {
    port.send(['err', '${e.runtimeType}', '$e']);
  }
}