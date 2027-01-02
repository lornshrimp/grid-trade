// 计算管线（M3）：读本地库 → 调 core_calc 内核 → 物化结果表（L2–L6）。
//
// 约定：
//  - 所有物化写入都幂等：目标范围内先删后插（insertOrReplace）。
//  - 水位线记录在 calc_states（layer = L2/L3/L4/L5/L6）；full=true 时清空对应表全量重算。
//  - 账本与指标每层全历史在内存中重算（毫秒级），仅把「水位之后」的行写库（增量）。
//  - v2 口径：交易日历（dim_calendar.is_trading_day=1，缺失时退回行情日期并集）。

import 'dart:convert';

import 'package:core_calc/core_calc.dart' as cc;
import 'package:drift/drift.dart';

import '../database.dart';
import '../job_cancel.dart';
import '../market/market_models.dart' show kQuoteHistoryStart;
import '../valuation/danjuan_provider.dart' show normalizeDanjuanIndexCode;
import '../valuation/valuation_algo_settings.dart';
import 'grid_history.dart';
import 'tracking_service.dart';

/// 计算进度回调：label 为当前阶段说明，progress 为 0..1 的总体进度（未知时为 null）。
typedef CalcProgressCallback = Future<void> Function(String label, double? progress);

/// 单次运行报告。
class CalcRunReport {
  CalcRunReport({
    required this.mode,
    required this.full,
    required this.fromDate,
    required this.upToDate,
    required this.tradingDays,
    required this.positionRows,
    required this.accountDailyRows,
    required this.indicatorRows,
    required this.thresholdRows,
    required this.decisionRows,
    required this.elapsedMs,
    this.scoped = false,
  });

  final cc.CalcMode mode;
  final bool full;

  /// 本次是否按 [CalcScope] 只重写了受影响部分（此时 pos/daily/thr/dec 是「本次写入行数」，
  /// 不代表全库行数）。
  final bool scoped;
  final String? fromDate;
  final String? upToDate;
  final int tradingDays;
  final int positionRows;
  final int accountDailyRows;
  final int indicatorRows;
  final int thresholdRows;
  final int decisionRows;
  final int elapsedMs;

  @override
  String toString() =>
      'CalcRunReport(${mode.code}, full=$full, scoped=$scoped, $fromDate..$upToDate, days=$tradingDays, '
      'pos=$positionRows, daily=$accountDailyRows, ind=$indicatorRows, thr=$thresholdRows, dec=$decisionRows, ${elapsedMs}ms)';
}

/// 一条流水变更的作用范围（v1.x 体验优化：手工记一笔后不再全库重建）。
///
/// 语义：只重写「[accountIds] 这些账户 × [fromDate] 及之后」的账本物化行（L2/L3），
/// 以及 [fromDate] 及之后的阈值/决策行（L5/L6）；其余账户、更早日期的物化行原样不动。
///
/// 为什么这样是对的：账本按账户独立计算（[CalcPipeline._matchTrades] 只按 代码+持有人+渠道
/// 归属），一笔流水只可能改变它所在账户的结果；而 L5/L6 的投资金额是「同一交易日、追踪标的
/// 之间的横截面分摊」，所以受影响日之后所有标的的决策都要重算（但通常只有最后 1 天）。
///
/// 计算量本身不变（管线仍然为所有账户算一遍，约几秒），省下的是**写库**与**逐日重算 L5/L6**
/// —— 全量重建里占大头的那部分。
class CalcScope {
  const CalcScope({
    required this.accountIds,
    required this.fromDate,
    this.fullDownstream = false,
  });

  /// 受影响的账户 id（`dim_accounts.id`）；为空表示没有账户受影响（仍会重算决策）。
  final Set<int> accountIds;

  /// 变更所在日期（`YYYY-MM-DD`）。这一日及之后的物化行需要重建。
  final String fromDate;

  /// 下游（L4 指标 / L5–L6 阈值与决策）需要全量重写：追踪范围因这次改动而变化
  /// （例如新增了一只此前没追踪的标的，它的历史指标行本来就不存在）。
  final bool fullDownstream;

  Map<String, Object?> toJson() => <String, Object?>{
        'accountIds': accountIds.toList()..sort(),
        'fromDate': fromDate,
        if (fullDownstream) 'fullDownstream': true,
      };

  static CalcScope? fromJson(Object? j) {
    if (j is! Map) return null;
    final raw = j['accountIds'];
    final date = '${j['fromDate'] ?? ''}'.trim();
    if (date.isEmpty) return null;
    final ids = <int>{};
    if (raw is List) {
      for (final e in raw) {
        if (e is num) ids.add(e.toInt());
      }
    }
    return CalcScope(
      accountIds: ids,
      fromDate: date,
      fullDownstream: j['fullDownstream'] == true,
    );
  }

  CalcScope copyWith({Set<int>? accountIds, String? fromDate, bool? fullDownstream}) => CalcScope(
        accountIds: accountIds ?? this.accountIds,
        fromDate: fromDate ?? this.fromDate,
        fullDownstream: fullDownstream ?? this.fullDownstream,
      );

  @override
  String toString() =>
      'CalcScope(${accountIds.join(',')} from $fromDate${fullDownstream ? ' + 下游全量' : ''})';
}

class CalcPipeline {
  CalcPipeline(
    this.db, {
    this.mode = cc.CalcMode.v2,
    this.params = const cc.CalcParams(),
    this.onProgress,
    this.isCancelled,
    this.scope,
    DateTime? historyStart,
  }) : historyStart = DateTime(
          (historyStart ?? kQuoteHistoryStart).year,
          (historyStart ?? kQuoteHistoryStart).month,
          (historyStart ?? kQuoteHistoryStart).day,
        );

  final AppDatabase db;
  final cc.CalcMode mode;
  final cc.CalcParams params;

  /// 可选的作用范围（见 [CalcScope]）：给定时只重写受影响部分，其余物化行保留。
  /// `full=true`、账本口径升级、行情基准替换等需要全量重建的情形会忽略它（自动退回全量）。
  final CalcScope? scope;

  /// 进度回调（界面用来刷新状态条，并在回调里 await 让出事件循环以避免界面假死）。
  final CalcProgressCallback? onProgress;

  /// 取消检查（v1.0 需求 2.4）：提供时整次运行放进单个事务，取消即抛 [JobCancelled]
  /// 回滚所有 L2–L6 物化写入，保证取消后账本与决策跟取消前完全一致。
  /// 只在进度回调处（L4 每个标的 / 账本每批 / L5–L6 每批）检查，粒度天然落在批次边界。
  final bool Function()? isCancelled;

  Future<void> _progress(String label, double? progress) async {
    final cb = onProgress;
    if (cb != null) await cb(label, progress);
    final cancel = isCancelled;
    if (cancel != null && cancel()) {
      throw const JobCancelled('已取消 · 数据仍是上一次计算的结果');
    }
  }

  /// 计算历史窗口起点（默认 [kQuoteHistoryStart] = 2019-05-01）。
  /// 早于该日期的交易日历与行情不参与计算（若最早一笔交易更早，则以交易日期为准，避免账本丢仓）。
  final DateTime historyStart;

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // -------------------------------------------------------------------------
  // 入口
  // -------------------------------------------------------------------------

  /// 运行计算管线。
  ///
  /// [full] 为 true：清空 L2–L6 物化表后全量重算；
  /// 否则按 calc_states 水位线只写「水位之后」的增量行。
  /// 提供 [scope] 时进一步把写入范围收窄到「受影响账户 × 受影响日期」。
  ///
  /// 提供 [isCancelled] 时整次运行包在单个事务里：取消抛 [JobCancelled] → 事务回滚，
  /// L2–L6 与水位保持取消前状态（不会留下半截决策，也不会改账本口径版本）。
  Future<CalcRunReport> run({String? upTo, bool full = false}) async {
    if (isCancelled == null) return _runBody(upTo: upTo, full: full);
    return db.transaction(() => _runBody(upTo: upTo, full: full));
  }

  Future<CalcRunReport> _runBody({String? upTo, bool full = false}) async {
    final sw = Stopwatch()..start();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _progress('计算中：读取基础数据…', 0.01);

    // ---------- 维度 ----------
    final insRows = await db.select(db.dimInstruments).get();
    final accRows = (await db.select(db.dimAccounts).get())..sort((a, b) => a.id.compareTo(b.id));
    final coefRows = await db.select(db.dimGroupCoefs).get();
    final idxRows = await db.select(db.dimIndices).get();
    final coefByGroup = {for (final c in coefRows) c.groupName: c.coef};
    final valNameByCode = <String, String>{
      for (final r in idxRows) r.code: (r.valuationName ?? r.name ?? r.code),
    };
    // dim_indices 为空（Excel 迁移未填）时：以指数标的名称匹配「股指估值.index_name」
    if (valNameByCode.isEmpty) {
      for (final r in insRows) {
        if ((r.investType ?? '') == '指数' || (r.investWay ?? '') == '指数') {
          final nm = r.name;
          if (nm != null && nm.isNotEmpty) valNameByCode[r.code] = nm;
        }
      }
    }

    // 追踪范围：当前持仓（交易流水净数量>0）∪ 用户手动添加。只有追踪标的产生阈值/决策；
    // 其关联指数（U 指数分位要用）也计算 L4 指标。
    final tracked = await TrackingService(db).trackedCodes();
    final instruments = _buildInstruments(insRows, coefByGroup, tracked);
    final neededL4 = <String>{
      for (final ins in instruments.values)
        if (ins.isInvest) ...[ins.investIdx, if (ins.indexIdx != null && ins.indexIdx!.isNotEmpty) ins.indexIdx!],
    };

    // ---------- 交易日历 ----------
    var cutoff = historyStart;
    final firstTrade = await (db.select(db.factTrades)
          ..orderBy([(t) => OrderingTerm.asc(t.date)])
          ..limit(1))
        .getSingleOrNull();
    if (firstTrade != null) {
      final ft = DateTime.tryParse(firstTrade.date);
      if (ft != null && ft.isBefore(cutoff)) cutoff = ft;
    }
    final cutoffStr = _fmtDate(cutoff);
    var calendar = await _loadCalendar();
    calendar = calendar.where((d) => d.compareTo(cutoffStr) >= 0).toList();
    if (upTo != null) calendar = calendar.where((d) => d.compareTo(upTo) <= 0).toList();
    if (calendar.isEmpty) {
      return CalcRunReport(
        mode: mode,
        full: full,
        fromDate: null,
        upToDate: null,
        tradingDays: 0,
        positionRows: 0,
        accountDailyRows: 0,
        indicatorRows: 0,
        thresholdRows: 0,
        decisionRows: 0,
        elapsedMs: sw.elapsedMilliseconds,
      );
    }
    final lastCalDate = calendar.last;

    // ---------- 行情（前复权） ----------
    final adjRows = await (db.select(db.factQuoteAdj)
        ..where((t) => t.date.isBiggerOrEqualValue(cutoffStr))
        ..orderBy([(t) => OrderingTerm.asc(t.code), (t) => OrderingTerm.asc(t.date)]))
        .get();
    final adjByCode = <String, List<FactQuoteAdjData>>{};
    for (final r in adjRows) {
      if (upTo != null && r.date.compareTo(upTo) > 0) continue;
      adjByCode.putIfAbsent(r.code, () => []).add(r);
    }
    final priceSeriesByCode = <String, cc.PriceSeries>{
      for (final e in adjByCode.entries) e.key: cc.PriceSeries([for (final r in e.value) cc.PricePoint(r.date, r.qfqClose)]),
    };

    // ---------- 水位线 ----------
    final states = await db.select(db.calcStates).get();
    String? wmOf(String layer) => states.where((s) => s.layer == layer).map((s) => s.lastDate).firstOrNull;

    int positionRows = 0, accountDailyRows = 0, indicatorRows = 0, thresholdRows = 0, decisionRows = 0;

    if (full) {
      await db.delete(db.factPositionDaily).go();
      await db.delete(db.factAccountDaily).go();
      await db.delete(db.factIndicatorDaily).go();
      await db.delete(db.factThresholdDaily).go();
      await db.delete(db.factDecisionDaily).go();
    }

    // 账本（L2/L3）的市值/盈亏依赖行情收盘价：首次补齐或整段替换行情后，历史账户日级里的
    // balance 会为空或过期。检测到「库里某天已有行情、账户日级 balance 仍为空」时自动全量重建账本；
    // 同时清理早于计算窗口的历史残留行（旧库从全历史切换为 2019-05 起窗口前的数据）。
    var ledgerFull = full;
    if (!ledgerFull) {
      final stale = await db
          .customSelect(
            'SELECT 1 AS x FROM fact_account_daily d '
            'JOIN dim_accounts a ON a.id = d.account_id '
            'JOIN fact_quote_adj q ON q.code = a.code AND q.date = d.date '
            'WHERE d.date >= ? AND d.holding_qty > 0 AND d.balance IS NULL AND q.qfq_close IS NOT NULL LIMIT 1',
            variables: [Variable<String>(cutoffStr)],
          )
          .get();
      if (stale.isNotEmpty) {
        ledgerFull = true;
        await db.delete(db.factPositionDaily).go();
        await db.delete(db.factAccountDaily).go();
      }
    }
    // 账本内核口径版本：内核修正后（如 T+0 同日买卖超卖不再把持仓夹到 0），旧物化行全部过期，
    // 自动按全量重建 L2–L6，用户不用手动点「全量重算」。
    final engineTag = '$kLedgerEngineVersion-${mode.code}';
    final engineSaved = await _metaGet(_kLedgerEngineMeta);
    if (!ledgerFull && engineSaved != engineTag) {
      ledgerFull = true;
      await db.delete(db.factPositionDaily).go();
      await db.delete(db.factAccountDaily).go();
    }
    // 历史数据修复：买卖行金额符号与方向相反（源表录入笔误，如「证券买入」却记了正金额）时，
    // 账本会把这笔买入跳过（TradeFlow.amount 转成交易视角后为负 → 既不算买也不算卖），等于凭空少一笔。
    // 以方向为准归一为资金视角（买负卖正）；只碰有数量的买卖行，现金类（qty=0）不动。
    if (ledgerFull) {
      await db.customStatement(
        "UPDATE fact_trades SET amount = -amount WHERE qty <> 0 AND amount <> 0 "
        "AND ((trade_class IN ('buy','rightsIssue') AND amount > 0) OR (trade_class = 'sell' AND amount < 0))",
      );
    }
    await (db.delete(db.factPositionDaily)..where((t) => t.date.isSmallerThanValue(cutoffStr))).go();
    await (db.delete(db.factAccountDaily)..where((t) => t.date.isSmallerThanValue(cutoffStr))).go();

    // ---------- 作用范围（CalcScope）：只重写受影响账户 × 受影响日期 ----------
    // 账本口径升级 / 行情基准替换 / full 都会走到上面把 L2–L6 清空的分支，此时 scope 自动作废。
    CalcScope? effScope;
    var scopePriorAccounts = <int>{};
    String? scopeWm;
    if (!ledgerFull && scope != null && scope!.fromDate.isNotEmpty) {
      final from = scope!.fromDate;
      // 受影响账户里「原本就有更早物化行」的那些：它们的旧行只有 >= from 被删，
      // 更早的仍在，所以从 from 前一天续写即可；没有更早行（新账户）则整段补写。
      final prior = await db
          .customSelect(
            'SELECT DISTINCT account_id AS a FROM fact_position_daily WHERE date < ?',
            variables: [Variable<String>(from)],
          )
          .get();
      final priorIds = {for (final r in prior) (r.data['a'] as num).toInt()};
      final ids = scope!.accountIds.toList();
      if (ids.isNotEmpty) {
        await (db.delete(db.factPositionDaily)
              ..where((t) => t.accountId.isIn(ids) & t.date.isBiggerOrEqualValue(from)))
            .go();
        await (db.delete(db.factAccountDaily)
              ..where((t) => t.accountId.isIn(ids) & t.date.isBiggerOrEqualValue(from)))
            .go();
      }
      // L5/L6 的投资金额是同日横截面分摊 → 受影响日之后所有标的的阈值/决策都要重写。
      await (db.delete(db.factThresholdDaily)..where((t) => t.date.isBiggerOrEqualValue(from))).go();
      await (db.delete(db.factDecisionDaily)..where((t) => t.date.isBiggerOrEqualValue(from))).go();
      effScope = CalcScope(accountIds: {...ids}, fromDate: from);
      scopePriorAccounts = priorIds;
      scopeWm = _lastDateBefore(calendar, from);
    }

    // =====================================================================
    // L4 指标
    // =====================================================================
    final indByCode = <String, List<cc.IndicatorRow>>{};
    final indLookup = <String, Map<String, cc.IndicatorRow>>{};
    final l4Entries = [for (final e in adjByCode.entries) if (neededL4.contains(e.key)) e];
    var l4Done = 0;
    for (final e in l4Entries) {
      l4Done++;
      await _progress(
        '计算中：L4 指标 $l4Done/${l4Entries.length}（${e.key}）…',
        0.02 + 0.29 * (l4Entries.isEmpty ? 1 : l4Done / l4Entries.length),
      );
      final bars = [
        for (final r in e.value)
          cc.PriceBar(
            date: r.date,
            open: r.qfqOpen,
            high: r.qfqHigh,
            low: r.qfqLow,
            close: r.qfqClose,
            volume: r.volume,
          ),
      ];
      final rows = cc.IndicatorEngine.compute(bars, mode: mode, params: params);
      indByCode[e.key] = rows;
      final m = <String, cc.IndicatorRow>{for (final r in rows) r.date: r};
      indLookup[e.key] = m;
    }
    await _progress('计算中：写入 L4 指标…', 0.32);
    {
      final wm = (full || (effScope?.fullDownstream ?? false)) ? null : wmOf('L4');
      final out = <FactIndicatorDailyCompanion>[];
      for (final e in indByCode.entries) {
        for (final r in e.value) {
          if (wm != null && r.date.compareTo(wm) <= 0) continue;
          out.add(FactIndicatorDailyCompanion.insert(
            code: e.key,
            date: r.date,
            closeQfq: r.close,
            maShort: Value(r.ma7),
            maLong: Value(r.ma84),
            volatility: Value(r.avgVol1dHalf),
            macd: Value(r.macd),
            macdPct: Value(r.macdPct),
            payloadJson: Value(jsonEncode(_indicatorToJson(r))),
            calcVersion: const Value(kCalcVersionTag),
          ));
        }
      }
      await _insertAll(out, (c) => db.batch((b) => b.insertAll(db.factIndicatorDaily, c, mode: InsertMode.insertOrReplace)));
      indicatorRows = out.length;
      await _setState('L4', lastCalDate, nowIso, rows: out.length);
    }

    // =====================================================================
    // L2 / L3 账本
    // =====================================================================
    final tradesAll = await db.select(db.factTrades).get();
    final posOut = <FactPositionDailyCompanion>[];
    final dailyOut = <FactAccountDailyCompanion>[];
    final accountDailiesByCode = <String, List<List<cc.AccountDailyRow>>>{};
    final wmPosGlobal = ledgerFull ? null : wmOf('L2');
    final wmDailyGlobal = ledgerFull ? null : wmOf('L3');
    for (var ai = 0; ai < accRows.length; ai++) {
      final acc = accRows[ai];
      if (ai % 2 == 0 || ai == accRows.length - 1) {
        await _progress(
          '计算中：L2/L3 账本 ${ai + 1}/${accRows.length} 账户…',
          0.32 + 0.18 * (accRows.isEmpty ? 1 : (ai + 1) / accRows.length),
        );
      }
      // 作用范围：不在范围内的账户照常算（L5/L6 要用它的历史序列），但不重写物化行。
      final inScope = effScope == null || effScope.accountIds.contains(acc.id);
      final String? wmPos;
      final String? wmDaily;
      if (effScope == null) {
        wmPos = wmPosGlobal;
        wmDaily = wmDailyGlobal;
      } else {
        // 原本就有更早物化行的账户：从「受影响日前一天」续写；新账户：整段补写。
        final hasPrior = scopePriorAccounts.contains(acc.id);
        wmPos = hasPrior ? scopeWm : null;
        wmDaily = hasPrior ? scopeWm : null;
      }
      final trades = _matchTrades(tradesAll, acc);
      final flows = [
        for (final t in trades) _toFlow(t, '${acc.id}', acc.code),
      ]..sort((a, b) => a.date.compareTo(b.date));
      final prices = priceSeriesByCode[acc.code];
      final logs = cc.LedgerEngine.computePositionLog(
        accountId: '${acc.id}',
        code: acc.code,
        trades: flows,
        dates: calendar,
        prices: prices,
        mode: mode,
      );
      final dailies = cc.LedgerEngine.computeAccountDaily(
        accountId: '${acc.id}',
        code: acc.code,
        logs: logs,
        dailyDates: calendar,
        mode: mode,
      );
      accountDailiesByCode.putIfAbsent(acc.code, () => []).add(dailies);

      if (!inScope) continue;
      for (final r in logs) {
        if (wmPos != null && r.date.compareTo(wmPos) <= 0) continue;
        posOut.add(FactPositionDailyCompanion.insert(
          accountId: acc.id,
          date: r.date,
          totalBuyQty: Value(r.cycleBuyQtyBefore),
          totalSellQty: Value(r.cycleSellQtyBefore),
          holdingQty: Value(r.holdQty),
          lastFlatDate: Value(r.lastFlatDate),
          openAvgCost: Value(r.avgPrice),
          todayBuyAmount: Value(r.todayBuyAmount),
          todayBuyQty: Value(r.todayBuyQty),
          todaySellQty: Value(r.todaySellQty),
          sellCost: Value(r.sellCost),
          sellProfit: Value(r.sellProfit),
          investCost: Value(r.investCost),
          balance: Value(r.balance),
          todayAvgPrice: Value(r.todayAvgPrice),
          remark: Value(r.remark),
        ));
      }
      for (final r in dailies) {
        if (wmDaily != null && r.date.compareTo(wmDaily) <= 0) continue;
        dailyOut.add(FactAccountDailyCompanion.insert(
          accountId: acc.id,
          date: r.date,
          investCost: Value(r.investCost),
          balance: Value(r.balance),
          holdingQty: Value(r.holdQty),
          profit: Value(r.profit),
          lastStatDate: Value(r.prevDate),
          balanceDelta: Value(r.balanceDelta),
          investCostDelta: Value(r.investCostDelta),
          profitDelta: Value(r.profitDelta),
        ));
      }
    }
    const chunk = 10000;
    for (var i = 0; i < posOut.length; i += chunk) {
      final end = i + chunk < posOut.length ? i + chunk : posOut.length;
      await _progress(
        '计算中：写入 L2 持仓日志 $end/${posOut.length} 行…',
        0.50 + 0.04 * (posOut.isEmpty ? 1 : end / posOut.length),
      );
      await _insertAll(posOut.sublist(i, end), (c) => db.batch((b) => b.insertAll(db.factPositionDaily, c, mode: InsertMode.insertOrReplace)));
    }
    for (var i = 0; i < dailyOut.length; i += chunk) {
      final end = i + chunk < dailyOut.length ? i + chunk : dailyOut.length;
      await _progress(
        '计算中：写入 L3 账户日级 $end/${dailyOut.length} 行…',
        0.54 + 0.04 * (dailyOut.isEmpty ? 1 : end / dailyOut.length),
      );
      await _insertAll(dailyOut.sublist(i, end), (c) => db.batch((b) => b.insertAll(db.factAccountDaily, c, mode: InsertMode.insertOrReplace)));
    }
    positionRows = posOut.length;
    accountDailyRows = dailyOut.length;
    await _setState('L2', lastCalDate, nowIso, rows: positionRows);
    await _setState('L3', lastCalDate, nowIso, rows: accountDailyRows);

    // =====================================================================
    // L5 / L6 阈值与决策（仅追踪标的）
    // =====================================================================
    final valuation = await _loadValuations(valNameByCode);
    final histories = <String, cc.InstrumentHistory>{};
    for (final e in accountDailiesByCode.entries) {
      histories[e.key] = cc.InstrumentHistory.merge(e.value);
    }
    // 无任何交易流水的追踪标的（手动添加的观测标的）：补一份按 0 填充的空账本，
    // 使其同样参与投资金额横截面分摊并算出每涨/每跌/买卖量（与 PBIX 对无账本行品种的 BLANK 语义一致）。
    for (final ins in instruments.values) {
      if (ins.isInvest) {
        histories.putIfAbsent(ins.investIdx, () => cc.InstrumentHistory.empty(calendar));
      }
    }
    final indexInfoKeys = <String>{
      ...idxRows.map((r) => r.code),
      for (final r in insRows)
        if ((r.investType ?? '') == '指数') r.code,
    };

    // 动态日期上下文：同一个 ThresholdEngine / DecisionEngine 复用到所有日期（保留前缀缓存）
    var curDate = calendar.first;
    cc.IndicatorRow? lookup(String code) => indLookup[code]?[curDate];
    final thresholds = cc.ThresholdEngine(
      params: params,
      mode: mode,
      instruments: instruments,
      valuation: valuation,
      indicatorOf: lookup,
      indexInfoKeys: indexInfoKeys,
    );
    final decision = cc.DecisionEngine(params: params, mode: mode, thresholds: thresholds, histories: histories);

    // 上期网格（历史网格 = 已采纳 / 迁移版本）→ 按生效日取最近一条
    final gridHistory = await loadGridHistory(db);

    final wmDec = (full || ledgerFull || (effScope?.fullDownstream ?? false))
        ? null
        : (effScope != null ? scopeWm : wmOf('L6'));
    var thrOut = <FactThresholdDailyCompanion>[];
    var decOut = <FactDecisionDailyCompanion>[];
    String? fromDate;
    var investableIdx = <String, int>{};
    // 各品种历史序列与交易日历同长度同顺序 → 目标日下标 = 日历下标 i
    final investableKeys = [
      for (final ins in instruments.values)
        if (ins.isInvest && histories.containsKey(ins.investIdx)) ins.investIdx,
    ];
    for (var i = 0; i < calendar.length; i++) {
      final d = calendar[i];
      if (i % 5 == 0 || i == calendar.length - 1) {
        await _progress(
          '计算中：L5/L6 阈值与决策 ${i + 1}/${calendar.length} 天（$d）…',
          0.58 + 0.40 * ((i + 1) / calendar.length),
        );
      }
      final skip = wmDec != null && d.compareTo(wmDec) <= 0;
      curDate = d;
      for (final k in investableKeys) {
        investableIdx[k] = i;
      }
      final investAmounts = skip ? const <String, double?>{} : decision.computeInvestAmounts(d, investableIdx);
      // 先算投资金额（横截面，参与集合 = 追踪标的），再逐只追踪标的算决策
      for (final ins in instruments.values) {
        if (!ins.isInvest) continue;
        final ind = lookup(ins.investIdx);
        if (skip || ind == null) continue;
        final advice = decision.computeAdvice(
          ins.investIdx,
          d,
          i,
          investAmount: investAmounts[ins.investIdx],
          lastGrid: gridAsOf(gridHistory[ins.investIdx], d),
        );
        fromDate ??= d;
        thrOut.add(_thresholdCompanion(ins, advice, d));
        decOut.add(_decisionCompanion(ins, advice, d));
      }
      if (thrOut.length > 4000 || decOut.length > 4000) {
        await _insertAll(thrOut, (c) => db.batch((b) => b.insertAll(db.factThresholdDaily, c, mode: InsertMode.insertOrReplace)));
        await _insertAll(decOut, (c) => db.batch((b) => b.insertAll(db.factDecisionDaily, c, mode: InsertMode.insertOrReplace)));
        thresholdRows += thrOut.length;
        decisionRows += decOut.length;
        thrOut = [];
        decOut = [];
      }
    }
    await _progress('计算中：写入 L5/L6 结果…', 0.99);
    await _insertAll(thrOut, (c) => db.batch((b) => b.insertAll(db.factThresholdDaily, c, mode: InsertMode.insertOrReplace)));
    await _insertAll(decOut, (c) => db.batch((b) => b.insertAll(db.factDecisionDaily, c, mode: InsertMode.insertOrReplace)));
    thresholdRows += thrOut.length;
    decisionRows += decOut.length;
    await _setState('L5', lastCalDate, nowIso, rows: thresholdRows);
    await _setState('L6', lastCalDate, nowIso, rows: decisionRows);
    await _metaSet(_kLedgerEngineMeta, engineTag);

    return CalcRunReport(
      mode: mode,
      full: full,
      scoped: effScope != null,
      fromDate: fromDate,
      upToDate: lastCalDate,
      tradingDays: calendar.length,
      positionRows: positionRows,
      accountDailyRows: accountDailyRows,
      indicatorRows: indicatorRows,
      thresholdRows: thresholdRows,
      decisionRows: decisionRows,
      elapsedMs: sw.elapsedMilliseconds,
    );
  }

  // -------------------------------------------------------------------------
  // 辅助
  // -------------------------------------------------------------------------

  static const String kCalcVersionTag = '0.1.0-m3';

  /// 账本内核口径版本（app_meta 键 `calc.ledger_engine_version`，值带 mode 后缀）。
  /// 修正口径后改这里：旧库下次计算会自动全量重建 L2–L6。
  ///
  /// `v2-t0-1`：T+0 同日超卖不再被夹零吞掉（超卖部分按当日买入均价结转）。
  /// `v2-t0-2`（已撤回）：曾给 `amount=0` 且有数量的买卖行按「数量 × 价格 ± 三费」补成本。
  /// `v2-t0-3`：撤回 v2-t0-2 —— 这类行不是金额漏填，而是 ETF 份额拆分（1:4 等）的新增份额，
  /// 应以 `amount = 0` 走「公司行为：只增数量、成本不变」；补成本会把成本价抬高
  /// （按「数量 × 价格」补成本会把成本价显著抬高，属误算）。
  static const String kLedgerEngineVersion = 'v2-t0-3';
  static const String _kLedgerEngineMeta = 'calc.ledger_engine_version';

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

  /// [dates] 中严格早于 [d] 的最后一天；没有则 null（表示需要从头重算）。
  static String? _lastDateBefore(List<String> dates, String d) {
    String? out;
    for (final x in dates) {
      if (x.compareTo(d) < 0) {
        out = x;
      } else {
        break;
      }
    }
    return out;
  }

  Future<List<String>> _loadCalendar() async {
    final rows = await (db.select(db.dimCalendar)
          ..where((t) => t.isTradingDay.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.date)]))
        .get();
    if (rows.isNotEmpty) return [for (final r in rows) r.date];
    final q = await db.customSelect('SELECT DISTINCT date FROM fact_quote_adj ORDER BY date').get();
    return [for (final r in q) r.read<String>('date')];
  }

  Future<void> _setState(String layer, String lastDate, String nowIso, {int? rows}) async {
    await db.into(db.calcStates).insertOnConflictUpdate(CalcStatesCompanion.insert(
          layer: layer,
          lastDate: Value(lastDate),
          lastRunAt: Value(nowIso),
          status: const Value('idle'),
          note: Value(rows == null ? null : 'rows=$rows'),
        ));
  }

  static Future<void> _insertAll<T>(List<T> rows, Future<void> Function(List<T>) ins) async {
    if (rows.isEmpty) return;
    await ins(rows);
  }

  static List<FactTrade> _matchTrades(List<FactTrade> all, DimAccount acc) {
    final strict = <FactTrade>[
      for (final t in all)
        if (t.code == acc.code && t.holder == acc.holder && t.channel == acc.channel) t,
    ];
    if (strict.isNotEmpty) return strict;
    // 兜底：流水未填持有人/渠道时按「同代码 + 持有/渠道为空」归入该账户
    return [
      for (final t in all)
        if (t.code == acc.code && (t.holder == null || t.holder!.isEmpty) && (t.channel == null || t.channel!.isEmpty)) t,
    ];
  }

  /// FactTrades（来自 Excel「场内交易记录」）→ 内核 TradeFlow。
  ///
  /// 符号口径不同：Excel 的发生金额是资金视角（买入为负、卖出为正），
  /// 而内核 TradeFlow.amount 用交易视角（买入为正含费用、卖出为负净回款）。
  /// 现金类公司行为（股息正 / 红利税负）两边一致，不翻转。
  ///
  /// **不要**给 `amount == 0` 且有数量的买卖行补金额：这类行是 ETF 份额拆分（1:4 等）在
  /// 券商流水里以「证券买入、数量 = 新增份额、金额为空」记录的新增份额（例：某 ETF 于
  /// 份额拆分 1:4，拆分前一日买入新增份额、金额 0，拆分前持有 300 份 → 1200 份）。
  /// 原样进账本（amount = 0）会命中 `TradeFlow.isShareCorporate`，按公司行为只增数量、成本不变。
  static cc.TradeFlow _toFlow(FactTrade t, String accountId, String code) {
    final cls = _tradeClassOf(t.tradeClass);
    final flip = cls == cc.TradeClass.buy || cls == cc.TradeClass.sell;
    final amount = t.amount;
    return cc.TradeFlow(
      date: t.date,
      accountId: accountId,
      code: code,
      qty: t.qty,
      amount: flip ? -amount : amount,
      remark: t.remark,
      tradeClass: cls,
    );
  }

  static cc.TradeClass _tradeClassOf(String s) => switch (s) {
        'buy' => cc.TradeClass.buy,
        'sell' => cc.TradeClass.sell,
        'cashDividend' => cc.TradeClass.cashDividend,
        'dividendTax' => cc.TradeClass.dividendTax,
        'shareBonus' => cc.TradeClass.shareBonus,
        'shareConvert' => cc.TradeClass.shareConvert,
        'rightsIssue' => cc.TradeClass.rightsIssue,
        _ => cc.TradeClass.other,
      };

  static Map<String, cc.InstrumentInfo> _buildInstruments(List<DimInstrument> rows, Map<String, double> coefByGroup, Set<String> tracked) {
    // 真实迁移数据里 指数索引 为空，指数关联靠「对应指数（indexName）」→ 指数标的名称匹配到 code
    final codeByIndexName = <String, String>{
      for (final r in rows)
        if ((r.investType ?? '') == '指数' || (r.investWay ?? '') == '指数') (r.name ?? ''): r.code,
    };
    final out = <String, cc.InstrumentInfo>{};
    for (final r in rows) {
      final isIndexInst = (r.investType ?? '') == '指数' || (r.investWay ?? '') == '指数';
      var indexIdx = r.indexCode;
      if (isIndexInst) {
        // 指数类标的的「指数索引」指向自身（其价格序列就是指数点位），U 的指数分位才有输入
        indexIdx = r.code;
      } else if ((indexIdx == null || indexIdx.isEmpty)) {
        final nm = r.indexName;
        if (nm != null && nm.isNotEmpty) indexIdx = codeByIndexName[nm];
      }
      out[r.code] = cc.InstrumentInfo(
        investIdx: r.code,
        code: r.code,
        name: r.name ?? r.code,
        type: r.investType ?? '',
        way: r.investWay ?? '场内',
        indexIdx: indexIdx,
        refRatio: r.refRatio,
        // 是否参与决策 = 是否在追踪范围（不再看 PBIX 迁移的「是否投资」列）
        isInvest: tracked.contains(r.code),
        groupName: r.groupName,
        groupCoef: coefByGroup[r.groupName] ?? 1.0,
      );
    }
    // 对应的指数标的可能仅在行情里（未建投资信息行）：补一个合成条目，供 U 的指数分位计算使用
    for (final r in rows) {
      final ic = r.indexCode;
      if (ic == null || ic.isEmpty || out.containsKey(ic)) continue;
      out[ic] = cc.InstrumentInfo(
        investIdx: ic,
        code: ic,
        name: r.indexName ?? ic,
        type: '指数',
        way: '指数',
        refRatio: 1.0,
      );
    }
    return out;
  }

  Future<cc.ValuationStore> _loadValuations(Map<String, String> valNameByCode) async {
    final store = cc.ValuationStore();
    final rows = await db.select(db.factValuations).get();
    // v1.1：估值口径（compat 恒走旧口径）+ 代理估值键解析（多个本地指数可共享同一份代理估值行）
    final algo = mode == cc.CalcMode.compat ? cc.ValuationAlgo.legacy : await ValuationAlgoSetting.read(db);
    final ctx = await loadValuationKeyContext(db);
    final idxRows = await db.select(db.dimIndices).get();
    final localNames = <String, String>{
      for (final r in idxRows)
        if (r.code.trim().isNotEmpty)
          r.code.trim().toUpperCase(): ((r.name ?? '').trim().isEmpty ? r.code.trim() : r.name!.trim()),
    };
    final existingNames = {for (final v in rows) v.indexName};
    final res = resolveValuationKeys(
      rawKeyByLocalCode: {for (final e in valNameByCode.entries) e.key.trim().toUpperCase(): e.value},
      localNameByCode: localNames,
      proxyMap: ctx.proxyMap,
      djNameByNormCode: ctx.djNames,
    );
    final effectiveValNameByCode = <String, String>{};
    for (final e in valNameByCode.entries) {
      final c = e.key.trim().toUpperCase();
      effectiveValNameByCode[e.key] = effectiveValuationKey(
        c,
        e.value,
        ctx.proxyMap,
        res.proxyKeyByDj,
        existingValuationNames: existingNames,
      );
    }
    final codesByValName = <String, List<String>>{};
    for (final e in effectiveValNameByCode.entries) {
      codesByValName.putIfAbsent(e.value, () => []).add(e.key);
    }
    for (final v in rows) {
      final codes = codesByValName[v.indexName];
      if (codes == null) continue;
      for (final c in codes) {
        final cu = c.trim().toUpperCase();
        final pbPrimary = cc.isPbPrimaryIndex(
          code: cu,
          name: localNames[cu] ?? v.indexName,
          pbFlag: ctx.djPbFlags[normalizeDanjuanIndexCode(cu)],
          overrideCodes: ctx.pbPrimaryOverride,
        );
        // 统一取值（v1.1）：auto_v2 且新分位有效 → V_auto；否则回退 old lowRate ?? 旧公式。
        final low = cc.resolveValuationLowRate(
          mode: mode,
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
        store.add(
          c,
          cc.ValuationRecord(
            date: v.date,
            lowRate: low,
            prosperity: v.prosperity,
            pePbPct: v.pePbPct,
            pePct: v.pePct,
            pbPct: v.pbPct,
            divPct: v.divPct,
          ),
        );
      }
    }
    store.seal();
    return store;
  }

  static FactThresholdDailyCompanion _thresholdCompanion(cc.InstrumentInfo ins, cc.InstrumentAdvice a, String d) {
    return FactThresholdDailyCompanion.insert(
      code: ins.investIdx,
      date: d,
      undervalueRatio: Value(a.computedLowRate),
      priceAdjUndervalue: Value(a.includePriceLowRatio),
      stopLossThreshold: Value(a.stopLossThreshold),
      takeProfitThreshold: Value(a.takeProfitThreshold),
      baseProfitDiffThreshold: Value(a.baseTakeProfitDiff ?? _basePrOf(a)),
      takeProfitProfitDiffThreshold: Value(a.takeProfitRateDiff),
      reduceThreshold: Value(a.reduceThreshold),
      buildBasePriceThreshold: Value(a.basePositionPriceThreshold),
      payloadJson: Value(jsonEncode({
        'computedLowRate': a.computedLowRate,
        'includePriceLowRatio': a.includePriceLowRatio,
        'stopLossThreshold': a.stopLossThreshold,
        'takeProfitThreshold': a.takeProfitThreshold,
        'takeProfitRateDiff': a.takeProfitRateDiff,
        'reduceThreshold': a.reduceThreshold,
        'basePositionPriceThreshold': a.basePositionPriceThreshold,
        'basePositionPrice': a.basePositionPrice,
        'downBasePositionPrice': a.downBasePositionPrice,
        'upBasePositionPrice': a.upBasePositionPrice,
      })),
    );
  }

  static double? _basePrOf(cc.InstrumentAdvice a) => a.baseTakeProfitDiff;

  static FactDecisionDailyCompanion _decisionCompanion(cc.InstrumentInfo ins, cc.InstrumentAdvice a, String d) {
    return FactDecisionDailyCompanion.insert(
      code: ins.investIdx,
      date: d,
      investAmount: Value(a.investAmount),
      availableInvestAmount: Value(a.availableInvestAmount),
      availablePosition: Value(a.availablePosition),
      upStep: Value(a.reduceUpRatio),
      downStep: Value(a.addDownRatio),
      buyOrderQty: Value(a.buyQty),
      sellOrderQty: Value(a.sellQty),
      buildBaseFlag: Value(a.buildBasePosition),
      buildBaseQty: Value(a.buildBaseQty),
      buildBaseAmount: Value(a.buildBaseAmount),
      adjustFlag: Value(a.adjustFlag == 1),
      payloadJson: Value(jsonEncode({
        'avgAvailableAmount84': a.avgAvailableAmount84,
        'avgHoldQty28': a.avgHoldQty28,
        'incrementalReturn': a.incrementalReturn,
        'annualizedReturn': a.annualizedReturn,
        'latestReturnRate': a.latestReturnRate,
        'prevStatReturnRate': a.prevStatReturnRate,
        'prevStatMinReturnRate': a.prevStatMinReturnRate,
        'downBuildQty': a.downBuildQty,
        'upBuildQty': a.upBuildQty,
        'basePositionPrice': a.basePositionPrice,
        'downBasePositionPrice': a.downBasePositionPrice,
        'upBasePositionPrice': a.upBasePositionPrice,
        'adjustFlag': a.adjustFlag,
      })),
    );
  }

  static Map<String, dynamic> _indicatorToJson(cc.IndicatorRow r) => {
        'date': r.date,
        'close': r.close,
        'ma7': r.ma7,
        'ma28': r.ma28,
        'ma84': r.ma84,
        'ma120': r.ma120,
        'ma250': r.ma250,
        'ma500': r.ma500,
        'high7': r.high7,
        'low7': r.low7,
        'high28': r.high28,
        'low28': r.low28,
        'high84': r.high84,
        'low84': r.low84,
        'high120': r.high120,
        'low120': r.low120,
        'high250': r.high250,
        'low250': r.low250,
        'high500': r.high500,
        'low500': r.low500,
        'maxClose1y': r.maxClose1y,
        'minClose1y': r.minClose1y,
        'vol1d': r.vol1d,
        'vol7d': r.vol7d,
        'avgVol1dHalf': r.avgVol1dHalf,
        'avgVol7d2y': r.avgVol7d2y,
        'dif': r.dif,
        'dea': r.dea,
        'macd': r.macd,
        'maxMacd2y': r.maxMacd2y,
        'minMacd2y': r.minMacd2y,
        'macdPct': r.macdPct,
        'difdeaAvg': r.difdeaAvg,
        'maxDifdea2y': r.maxDifdea2y,
        'minDifdea2y': r.minDifdea2y,
        'difdeaPct': r.difdeaPct,
        'pos2y': r.pos2y,
        'maxCloseGrowth1y': r.maxCloseGrowth1y,
        'maxCloseDrop1y': r.maxCloseDrop1y,
        'diff84to1y': r.diff84to1y,
        'ratioMa84vs1yMax': r.ratioMa84vs1yMax,
        'ratio1yMinVs1yMax': r.ratio1yMinVs1yMax,
        'ratioMa7vs84Max': r.ratioMa7vs84Max,
        'ratio1yMinVs84Max': r.ratio1yMinVs84Max,
        'klinePatterns': r.klinePatterns,
      };
}

