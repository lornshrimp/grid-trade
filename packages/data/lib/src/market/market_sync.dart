import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../database.dart';
import '../importers/xlsx_reader.dart' show fnv1a64Hex;
import '../security/sensitive_redactor.dart';
import 'market_models.dart';

/// 前复权（qfq）同步结局。
enum QfqSyncOutcome {
  /// 未执行（指数或不取复权）。
  skipped,

  /// 首次建立基准（全量入库 + 写指纹，不触发重算）。
  baseline,

  /// 指纹一致，仅追加了新的交易日。
  appended,

  /// 指纹一致，无新数据。
  unchanged,

  /// 检测到复权/修订 → 全量替换 + L1..L6 失效入队 + 告警检查。
  fullRefreshed,

  /// 取数或校验失败，旧数据未改动。
  failed,
}

/// 行情同步摘要。
class SyncSummary {
  SyncSummary({
    required this.code,
    required this.barsFetched,
    required this.barsWritten,
    required this.adjEvents,
    required this.lastDate,
    required this.ok,
    this.message,
    this.qfqOutcome = QfqSyncOutcome.skipped,
    this.qfqRows = 0,
    this.changedDates = const [],
    this.alerts = const [],
  });
  final String code;
  final int barsFetched;
  final int barsWritten;
  final int adjEvents;
  final String? lastDate;
  final bool ok;
  final String? message;
  final QfqSyncOutcome qfqOutcome;

  /// 本次写入 `fact_quote_adj` 的行数（全量替换时为总行数）。
  final int qfqRows;

  /// 全量替换时探测到 qfq 数值发生变化的已存日期（升序）。
  final List<String> changedDates;

  /// 本次产生的旁路告警（形如 `exDate`）。
  final List<String> alerts;

  @override
  String toString() =>
      'SyncSummary($code, fetched=$barsFetched, written=$barsWritten, adj=$adjEvents, qfq=${qfqOutcome.name}/$qfqRows, '
      'last=$lastDate, ok=$ok${alerts.isEmpty ? '' : ', alerts=$alerts'}${message == null ? '' : ', $message'})';
}

/// qfq 对账指纹（存 `app_meta` key = `qfq_fp:$code`）。
class QfqFingerprint {
  QfqFingerprint({
    required this.rows,
    required this.lastDate,
    required this.hash,
    required this.refreshedAt,
    required this.lastChangedDate,
  });

  final int rows;
  final String lastDate;

  /// 最近 ≤20 个交易日 `date:qfqClose(3位小数)` 的 FNV-1a 64 位哈希。
  final String hash;
  final String refreshedAt;

  /// qfq 序列最近一次发生变化的“生效日”（≥ 变化日期的下一交易日；首次基准 = 最后交易日）。
  final String lastChangedDate;

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'lastDate': lastDate,
        'hash': hash,
        'refreshedAt': refreshedAt,
        'lastChangedDate': lastChangedDate,
      };

  static QfqFingerprint? fromJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return QfqFingerprint(
        rows: (m['rows'] as num?)?.toInt() ?? 0,
        lastDate: (m['lastDate'] ?? '').toString(),
        hash: (m['hash'] ?? '').toString(),
        refreshedAt: (m['refreshedAt'] ?? '').toString(),
        lastChangedDate: (m['lastChangedDate'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }
}

class _QfqResult {
  _QfqResult({
    required this.outcome,
    this.rows = 0,
    this.changed = const [],
    this.alerts = const [],
    this.message,
  });
  final QfqSyncOutcome outcome;
  final int rows;
  final List<String> changed;
  final List<String> alerts;
  final String? message;
}

/// 行情入库服务：未复权日线增量 + 复权因子事件 + 前复权(qfq)指纹对账管线。
///
/// 完整交易日边界：只同步「完整交易日」的数据。本地时间 15:30 之前当日 K 线仍可能在盘中变动，
/// 同步截止日回退到昨天，晚于截止日的日历/行情/物化行会被清理，避免把盘中半成品当成当日收盘数据
/// （否则会误判“该日已同步”而跳过，或把盘中价格波动误判成除权除息触发全量刷新）。15:30 之后
/// （数据稳定）才把当日纳入；每个截止日首次同步会先清理旧版本可能写入的该日数据并重新拉取最终值。
///
/// 历史窗口：行情下载与对账只覆盖 [historyStart]（默认 [kQuoteHistoryStart] = 2019-05-01）之后，
/// 不再抓取上市以来的全部历史；首次同步拉窗口全量，之后每次只回溯 [syncTailDays] 天的尾段
/// （足够覆盖 qfq 尾部指纹对账与复权价差推导），有新增交易日再追加。
///
/// qfq 管线（用户确认方案）：
///  - 每日拉取前复权序列尾段，与库里已存序列逐日比对（容差 [qfqTolerance]）；
///  - 一致 → 仅追加新交易日；
///  - 不一致（除权除息/修订）→ 拉取窗口全量校验后，在**一个事务**内：删旧 qfq → 写新 qfq → 写指纹 →
///    删该标的 indicator/threshold/decision 物化行 → 向 `recalc_queue` 入队 L1..L6；
///    校验或写入失败则旧数据原封不动；
///  - 旧库中早于 [historyStart] 的全历史 qfq 会在下一次同步时自动裁剪为窗口数据（fullRefreshed）；
///  - 旁路告警：`fact_adj_factors` 已有“已过除权日”但本次未触发全量替换（指纹未变）时告警去重写入；
///  - 同一标的同步串行化。
class MarketSyncService {
  MarketSyncService(
    this.db,
    this.provider, {
    DateTime Function()? clock,
    DateTime? historyStart,
    this.syncTailDays = 10,
  })  : _clock = clock ?? DateTime.now,
        historyStart = _dateOnly(historyStart ?? kQuoteHistoryStart);

  final AppDatabase db;
  final MarketDataProvider provider;
  final DateTime Function() _clock;

  /// 历史窗口起点（早于该日期的行情不下载、不计算）。
  final DateTime historyStart;

  /// 增量同步回溯的自然日天数（只用于覆盖 qfq 尾部对账的少量重叠，不再重复下载大段历史）。
  final int syncTailDays;

  /// 当日收盘数据视为“完整”的本地时间（A 股 15:00 收盘，留 30 分钟给数据源落盘/更新复权价）。
  static const int completeHour = 15;
  static const int completeMinute = 30;

  static const String _completeDayCleanPrefix = 'complete_day_cleaned:';

  String? _preparedBoundaryFor;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// 当前可同步的“完整交易日”上限（yyyy-MM-dd，本地时间）。
  String completeEndDate() {
    final now = _clock();
    final day = DateTime(now.year, now.month, now.day);
    final settle = DateTime(day.year, day.month, day.day, completeHour, completeMinute);
    final end = now.isBefore(settle) ? day.subtract(const Duration(days: 1)) : day;
    return _fmtDate(end);
  }

  /// 清理晚于完整交易日的残留行（盘中误写的日历/行情/因子/物化行），并回滚计算水位；
  /// 对每个新的完整交易日只做一次「该日不可信数据清理」，保证旧版写入的盘中数据被最终数据替换。
  Future<void> _ensureCompleteDayBoundary() async {
    final end = completeEndDate();
    if (_preparedBoundaryFor == end) return;
    _preparedBoundaryFor = end;
    await db.transaction(() async {
      await (db.delete(db.dimCalendar)..where((t) => t.date.isBiggerThanValue(end))).go();
      await (db.delete(db.factQuoteRaw)..where((t) => t.date.isBiggerThanValue(end))).go();
      await (db.delete(db.factQuoteAdj)..where((t) => t.date.isBiggerThanValue(end))).go();
      await (db.delete(db.factAdjFactors)..where((t) => t.exDate.isBiggerThanValue(end))).go();
      await (db.delete(db.factPositionDaily)..where((t) => t.date.isBiggerThanValue(end))).go();
      await (db.delete(db.factAccountDaily)..where((t) => t.date.isBiggerThanValue(end))).go();
      await (db.delete(db.factIndicatorDaily)..where((t) => t.date.isBiggerThanValue(end))).go();
      await (db.delete(db.factThresholdDaily)..where((t) => t.date.isBiggerThanValue(end))).go();
      await (db.delete(db.factDecisionDaily)..where((t) => t.date.isBiggerThanValue(end))).go();
    });
    await _rollbackWatermarksFrom(end, inclusive: false);

    final cleanKey = '$_completeDayCleanPrefix$end';
    if (await _metaGet(cleanKey) == null) {
      final rawOnEnd = await (db.select(db.factQuoteRaw)
            ..where((t) => t.date.equals(end))
            ..limit(1))
          .get();
      final adjOnEnd = await (db.select(db.factQuoteAdj)
            ..where((t) => t.date.equals(end))
            ..limit(1))
          .get();
      if (rawOnEnd.isNotEmpty || adjOnEnd.isNotEmpty) {
        // 该完整交易日此前已有数据（可能是旧版本在盘中写入的），整日清除后按最终数据重拉
        await db.transaction(() async {
          await (db.delete(db.factQuoteRaw)..where((t) => t.date.equals(end))).go();
          await (db.delete(db.factQuoteAdj)..where((t) => t.date.equals(end))).go();
          await (db.delete(db.factPositionDaily)..where((t) => t.date.equals(end))).go();
          await (db.delete(db.factAccountDaily)..where((t) => t.date.equals(end))).go();
          await (db.delete(db.factIndicatorDaily)..where((t) => t.date.equals(end))).go();
          await (db.delete(db.factThresholdDaily)..where((t) => t.date.equals(end))).go();
          await (db.delete(db.factDecisionDaily)..where((t) => t.date.equals(end))).go();
        });
        await _rollbackWatermarksFrom(end, inclusive: true);
      }
      await _metaPut(cleanKey, _now());
    }
  }

  /// 回补的新交易日若已落在当前计算水位之内（先算了部分标的、后补齐其余标的），
  /// 把 L2–L6 水位回滚到该日期之前，让下一次增量计算重新覆盖这一天。
  Future<void> _rollbackIfBackfilled(List<String> newDates) async {
    if (newDates.isEmpty) return;
    final states = await db.select(db.calcStates).get();
    String? maxWm;
    for (final s in states) {
      if (!const ['L2', 'L3', 'L4', 'L5', 'L6'].contains(s.layer)) continue;
      final ld = s.lastDate;
      if (ld != null && (maxWm == null || ld.compareTo(maxWm) > 0)) maxWm = ld;
    }
    if (maxWm == null) return;
    final hit = newDates.where((d) => d.compareTo(maxWm!) <= 0).toList();
    if (hit.isEmpty) return;
    hit.sort();
    await _rollbackWatermarksFrom(hit.first, inclusive: true);
  }

  /// 把 L0/L2–L6 水位回滚到 [date] 之前最近的交易日（用于清理盘中数据或回补历史日期）。
  Future<void> _rollbackWatermarksFrom(String date, {required bool inclusive}) async {
    final prevRow = await (db.select(db.dimCalendar)
          ..where((t) => t.date.isSmallerThanValue(date))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .getSingleOrNull();
    final prevDate = prevRow?.date;
    final states = await db.select(db.calcStates).get();
    final now = _now();
    for (final s in states) {
      if (!const ['L0', 'L2', 'L3', 'L4', 'L5', 'L6'].contains(s.layer)) continue;
      final ld = s.lastDate;
      if (ld == null) continue;
      final hit = inclusive ? ld.compareTo(date) >= 0 : ld.compareTo(date) > 0;
      if (!hit) continue;
      await (db.update(db.calcStates)..where((t) => t.layer.equals(s.layer))).write(
        CalcStatesCompanion(lastDate: Value(prevDate), lastRunAt: Value(now)),
      );
    }
  }

  /// 本次抓取起点：显式 [start] 优先；已有数据则回溯 [syncTailDays]；否则从窗口起点开始。
  DateTime _fetchStart({String? lastDate, DateTime? start}) {
    if (start != null) return _dateOnly(start);
    if (lastDate != null) {
      final w = DateTime.tryParse(lastDate);
      if (w != null) {
        final tail = _dateOnly(w).subtract(Duration(days: syncTailDays));
        return tail.isAfter(historyStart) ? tail : historyStart;
      }
    }
    return historyStart;
  }

  /// qfq 对账容差（元，2 个最小价位）。
  static const double qfqTolerance = 0.002;

  /// 指纹取尾部交易日数量。
  static const int fingerprintTail = 20;

  /// 复权变化后需要失效重算的层。
  static const List<String> recalcLayers = ['L1', 'L2', 'L3', 'L4', 'L5', 'L6'];

  static const String _fpPrefix = 'qfq_fp:';
  static const String _alertPrefix = 'qfq_alert:';
  static const String _checkedPrefix = 'quote_checked:';

  /// qfq 尾部允许落后/缺失的日历天数（盘中源端当日复权价可能滞后）。
  static const int _tailLagToleranceDays = 5;

  final Map<String, Future<void>> _locks = {};

  static String _now() => DateTime.now().toUtc().toIso8601String();

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 同 code 串行锁。
  Future<T> _locked<T>(String code, Future<T> Function() action) async {
    final prev = _locks[code];
    final done = Completer<void>();
    final mine = done.future;
    _locks[code] = mine;
    if (prev != null) {
      await prev;
    }
    try {
      return await action();
    } finally {
      if (identical(_locks[code], mine)) {
        _locks.remove(code);
      }
      done.complete();
    }
  }

  /// 同步单个标的（或指数，isIndex=true）。
  Future<SyncSummary> syncSymbol(
    String code, {
    bool isIndex = false,
    DateTime? start,
    bool fetchAdj = true,
  }) {
    final c = code.trim().toUpperCase();
    if (isIndex) {
      return _syncIndex(c, start: start);
    }
    return _locked(c, () => _syncSymbolLocked(c, start: start, fetchAdj: fetchAdj));
  }

  Future<SyncSummary> _syncIndex(String code, {DateTime? start}) async {
    await _ensureCompleteDayBoundary();
    final startedAt = _now();
    final end = completeEndDate();
    final lastRow = await _lastRawRow(code);
    final latestCal = start == null ? await _latestCalendarDate() : null;
    final markerKey = '${_checkedPrefix}index:$code';
    if (latestCal != null &&
        lastRow != null &&
        lastRow.date.compareTo(latestCal) >= 0 &&
        await _isFreshChecked(markerKey, latestCal)) {
      // 旧库可能只有 raw 没有 adj（指数）；跳过网络前先幂等补齐，保证 L4 指数分位有数据
      await _syncIndexAdj(code, end);
      return SyncSummary(
        code: code,
        barsFetched: 0,
        barsWritten: 0,
        adjEvents: 0,
        lastDate: lastRow.date,
        ok: true,
        message: '已是最新，跳过',
      );
    }
    final from = _fetchStart(lastDate: lastRow?.date, start: start);
    try {
      final bars = (await provider.fetchIndexBars(code, start: from))
          .where((b) => b.date.compareTo(end) <= 0)
          .toList();
      final written = await _writeRaw(code, bars);
      // 指数不除权：把 raw 原样补进 fact_quote_adj（qfq=raw、factor=1），
      // 否则新绑定指数后 L4 价格序列 / U 指数分位取不到指数行情。
      await _syncIndexAdj(code, end);
      final lastDate = bars.isEmpty ? lastRow?.date : bars.last.date;
      if (latestCal != null && lastDate != null && lastDate.compareTo(latestCal) >= 0) {
        await _markChecked(markerKey, latestCal);
      }
      await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
            kind: 'quote',
            target: Value(code),
            startedAt: startedAt,
            finishedAt: Value(_now()),
            rows: Value(written),
            ok: const Value(true),
            message: const Value('index'),
          ));
      await _updateLayerWatermark('L0', lastDate);
      return SyncSummary(
        code: code,
        barsFetched: bars.length,
        barsWritten: written,
        adjEvents: 0,
        lastDate: lastDate,
        ok: true,
      );
    } catch (e) {
      final safe = redactErrorMessage(e);
      await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
            kind: 'quote',
            target: Value(code),
            startedAt: startedAt,
            finishedAt: Value(_now()),
            rows: const Value(0),
            ok: const Value(false),
            message: Value(safe),
          ));
      return SyncSummary(
        code: code,
        barsFetched: 0,
        barsWritten: 0,
        adjEvents: 0,
        lastDate: lastRow?.date,
        ok: false,
        message: safe,
      );
    }
  }

  Future<SyncSummary> _syncSymbolLocked(
    String code, {
    DateTime? start,
    bool fetchAdj = true,
  }) async {
    final startedAt = _now();
    await _ensureCompleteDayBoundary();
    final end = completeEndDate();
    final lastRow = await _lastRawRow(code);
    final latestCal = start == null ? await _latestCalendarDate() : null;
    final markerKey = '$_checkedPrefix$code';
    // 同一最新交易日近期内已完整同步过（raw + qfq 都到位）：重复点击不再发任何网络请求
    if (latestCal != null &&
        lastRow != null &&
        lastRow.date.compareTo(latestCal) >= 0 &&
        await _isFreshChecked(markerKey, latestCal)) {
      final adjLast = fetchAdj ? await _latestAdjDate(code) : latestCal;
      if (adjLast != null && adjLast.compareTo(latestCal) >= 0) {
        return SyncSummary(
          code: code,
          barsFetched: 0,
          barsWritten: 0,
          adjEvents: 0,
          lastDate: lastRow.date,
          ok: true,
          message: '已是最新，跳过',
          qfqOutcome: QfqSyncOutcome.unchanged,
        );
      }
    }
    final fullStart = start != null ? _dateOnly(start) : historyStart;
    // 首次：从窗口起点全量；之后：只回溯尾段（同步 raw 尾段、复权因子推导、qfq 尾段对账共用同一起点，便于命中缓存）
    final from = _fetchStart(lastDate: lastRow?.date, start: start);
    try {
      final bars = (await provider.fetchDailyBars(code, start: from))
          .where((b) => b.date.compareTo(end) <= 0)
          .toList();
      final written = await _writeRaw(code, bars);
      var adjCount = 0;
      if (fetchAdj) {
        final events = (await provider.fetchAdjFactors(code, start: from))
            .where((e) => e.exDate.compareTo(end) <= 0)
            .toList();
        await db.transaction(() async {
          await db.batch((b) {
            b.insertAll(
              db.factAdjFactors,
              events.map((e) => FactAdjFactorsCompanion.insert(
                    code: code,
                    exDate: e.exDate,
                    cashDiv: Value(e.cashDiv),
                    bonusRatio: Value(e.bonusRatio),
                    factor: e.factor,
                    source: Value(e.source),
                    note: Value(e.note),
                  )),
              mode: InsertMode.insertOrReplace,
            );
          });
        });
        adjCount = events.length;
      }
      _QfqResult qfq;
      if (fetchAdj) {
        qfq = await _syncQfq(code, startedAt: startedAt, fetchFrom: from, fullStart: fullStart);
      } else {
        qfq = _QfqResult(outcome: QfqSyncOutcome.skipped);
      }
      final rawLast = bars.isEmpty ? lastRow?.date : bars.last.date;
      final failed = qfq.outcome == QfqSyncOutcome.failed;
      final msg = [
        'adj=$adjCount',
        'qfq=${qfq.outcome.name}',
        if (qfq.rows > 0) 'qfqRows=${qfq.rows}',
        if (qfq.changed.isNotEmpty) 'changed=${qfq.changed.length}',
        if (qfq.alerts.isNotEmpty) 'alerts=${qfq.alerts.join('|')}',
        if (qfq.message != null) qfq.message!,
      ].join(' ');
      await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
            kind: 'quote',
            target: Value(code),
            startedAt: startedAt,
            finishedAt: Value(_now()),
            rows: Value(written),
            ok: Value(!failed),
            message: Value(msg),
          ));
      // L0 水位线
      await _updateLayerWatermark('L0', rawLast);
      if (!failed &&
          latestCal != null &&
          rawLast != null &&
          rawLast.compareTo(latestCal) >= 0) {
        final adjLast = fetchAdj ? await _latestAdjDate(code) : latestCal;
        if (adjLast != null && adjLast.compareTo(latestCal) >= 0) {
          await _markChecked(markerKey, latestCal);
        }
      }
      return SyncSummary(
        code: code,
        barsFetched: bars.length,
        barsWritten: written,
        adjEvents: adjCount,
        lastDate: rawLast,
        ok: !failed,
        message: failed ? qfq.message : null,
        qfqOutcome: qfq.outcome,
        qfqRows: qfq.rows,
        changedDates: qfq.changed,
        alerts: qfq.alerts,
      );
    } catch (e) {
      final safe = redactErrorMessage(e);
      await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
            kind: 'quote',
            target: Value(code),
            startedAt: startedAt,
            finishedAt: Value(_now()),
            rows: const Value(0),
            ok: const Value(false),
            message: Value(safe),
          ));
      return SyncSummary(
        code: code,
        barsFetched: 0,
        barsWritten: 0,
        adjEvents: 0,
        lastDate: lastRow?.date,
        ok: false,
        message: safe,
        qfqOutcome: fetchAdj ? QfqSyncOutcome.failed : QfqSyncOutcome.skipped,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // qfq 管线
  // ---------------------------------------------------------------------------

  Future<_QfqResult> _syncQfq(
    String code, {
    required String startedAt,
    required DateTime fetchFrom,
    required DateTime fullStart,
  }) async {
    try {
      final end = completeEndDate();
      final fetchedTail = (await provider.fetchQfqBars(code, start: fetchFrom))
          .where((b) => b.date.compareTo(end) <= 0)
          .toList();
      if (fetchedTail.isEmpty) {
        throw StateError('前复权行情为空（$code）');
      }
      final tail = _prepareSeries(code, fetchedTail);
      final tailDates = tail.dates;
      final tailByDate = tail.byDate;

      final stored = await _loadStoredQfq(code); // date -> qfqClose
      final oldFp = await _readFingerprint(code);
      final storedDates = stored.keys.toList()..sort();
      final fullStartStr = _fmtDate(fullStart);
      final sameRange = _fmtDate(fetchFrom) == fullStartStr;
      // 旧库若存有早于窗口起点的全历史 qfq，则在下一次同步时自动裁剪为窗口数据
      final windowTrim = storedDates.isNotEmpty && storedDates.first.compareTo(fullStartStr) < 0;

      QfqSyncOutcome outcome;
      var rowsWritten = 0;
      var changed = <String>[];
      var added = 0;

      if (storedDates.isEmpty || windowTrim) {
        // ---- 首次基准 / 旧库全历史裁剪 ----
        final fetchedFull = (storedDates.isEmpty && sameRange)
            ? fetchedTail
            : (await provider.fetchQfqBars(code, start: fullStart))
                .where((b) => b.date.compareTo(completeEndDate()) <= 0)
                .toList();
        final full = _prepareSeries(code, fetchedFull);
        if (storedDates.isNotEmpty) {
          for (final d in storedDates) {
            if (d.compareTo(fullStartStr) < 0) continue;
            final nb = full.byDate[d];
            if (nb != null && (nb.close - stored[d]!).abs() > qfqTolerance) changed.add(d);
          }
          changed.sort();
        }
        final oldWindowCount = storedDates.where((d) => d.compareTo(full.dates.first) >= 0).length;
        final problem = await _validateFull(
          code: code,
          dates: full.dates,
          byDate: full.byDate,
          oldFirst: storedDates.isEmpty ? full.dates.first : storedDates.first,
          oldWindowCount: oldWindowCount,
          skipRowShrinkCheck: storedDates.isEmpty,
        );
        if (problem != null) {
          throw StateError('前复权全量校验未通过（$code）：$problem');
        }
        final rows = await _buildAdjRows(code, full.dates, full.byDate);
        final now = _now();
        var lastChangedDate = full.dates.last;
        if (changed.isNotEmpty) {
          final idx = full.dates.indexOf(changed.last);
          if (idx >= 0 && idx + 1 < full.dates.length) lastChangedDate = full.dates[idx + 1];
        }
        final fp = QfqFingerprint(
          rows: rows.length,
          lastDate: full.dates.last,
          hash: _tailHash(full.dates, full.byDate),
          refreshedAt: now,
          lastChangedDate: storedDates.isEmpty ? full.dates.last : lastChangedDate,
        );
        added = full.dates.where((d) => !stored.containsKey(d)).length;
        if (storedDates.isEmpty) {
          // baseline：全量入库 + 写指纹，不触发重算
          await db.transaction(() async {
            await (db.delete(db.factQuoteAdj)..where((t) => t.code.equals(code))).go();
            await _insertAdj(rows);
            await _writeFingerprint(code, fp);
          });
          outcome = QfqSyncOutcome.baseline;
          rowsWritten = rows.length;
        } else {
          await _replaceAllAndInvalidate(code: code, rows: rows, fp: fp, now: now);
          await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
                kind: 'qfq_refresh',
                target: Value(code),
                startedAt: startedAt,
                finishedAt: Value(_now()),
                rows: Value(rows.length),
                ok: const Value(true),
                message: Value('window trim: changed=${changed.length} '
                    'old=${stored.length} new=${rows.length} '
                    'lastChangedDate=$lastChangedDate'),
              ));
          outcome = QfqSyncOutcome.fullRefreshed;
          rowsWritten = rows.length;
        }
      } else {
        // ---- 尾段对账：只比对与已存序列重叠的日期 ----
        final tailFirst = tailDates.first;
        final tailLast = tailDates.last;
        final storedLast = storedDates.last;
        final tailLastDt = DateTime.tryParse(tailLast);
        final missing = <String>[];
        final diff = <String>[];
        if (tailLast.compareTo(storedLast) < 0) {
          // 盘中/源端滞后：qfq 尾部比已存落后几天不算缺失，超过容忍天数才触发全量重拉
          final sl = DateTime.tryParse(storedLast);
          final lag = (sl != null && tailLastDt != null) ? sl.difference(tailLastDt).inDays : 999;
          if (lag > _tailLagToleranceDays) missing.add(storedLast);
        }
        for (final d in storedDates) {
          if (d.compareTo(tailFirst) < 0 || d.compareTo(tailLast) > 0) continue;
          final nb = tailByDate[d];
          if (nb == null) {
            final dd = DateTime.tryParse(d);
            final lag = (dd != null && tailLastDt != null) ? tailLastDt.difference(dd).inDays : 999;
            if (lag > _tailLagToleranceDays) missing.add(d);
          } else if ((nb.close - stored[d]!).abs() > qfqTolerance) {
            diff.add(d);
          }
        }
        final needFull = missing.isNotEmpty || diff.isNotEmpty;

        if (needFull) {
          // ---- 除权除息/修订：拉窗口全量校验后整体替换 ----
          final fetchedFull = sameRange
              ? fetchedTail
              : (await provider.fetchQfqBars(code, start: fullStart))
                  .where((b) => b.date.compareTo(completeEndDate()) <= 0)
                  .toList();
          final full = _prepareSeries(code, fetchedFull);
          changed = [
            for (final d in storedDates)
              if (full.byDate[d] != null && (full.byDate[d]!.close - stored[d]!).abs() > qfqTolerance) d,
          ];
          final oldWindowCount = storedDates.where((d) => d.compareTo(full.dates.first) >= 0).length;
          final problem = await _validateFull(
            code: code,
            dates: full.dates,
            byDate: full.byDate,
            oldFirst: storedDates.first,
            oldWindowCount: oldWindowCount,
            skipRowShrinkCheck: false,
          );
          if (problem != null) {
            throw StateError('前复权全量校验未通过（$code）：$problem');
          }
          final rows = await _buildAdjRows(code, full.dates, full.byDate);
          final now = _now();
          var lastChangedDate = full.dates.last;
          if (changed.isNotEmpty) {
            final idx = full.dates.indexOf(changed.last);
            if (idx >= 0 && idx + 1 < full.dates.length) lastChangedDate = full.dates[idx + 1];
          }
          final fp = QfqFingerprint(
            rows: rows.length,
            lastDate: full.dates.last,
            hash: _tailHash(full.dates, full.byDate),
            refreshedAt: now,
            lastChangedDate: lastChangedDate,
          );
          added = full.dates.where((d) => !stored.containsKey(d)).length;
          await _replaceAllAndInvalidate(code: code, rows: rows, fp: fp, now: now);
          await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
                kind: 'qfq_refresh',
                target: Value(code),
                startedAt: startedAt,
                finishedAt: Value(_now()),
                rows: Value(rows.length),
                ok: const Value(true),
                message: Value('full replace: changed=${changed.length}'
                    '${changed.isEmpty ? '' : '(${changed.first}..${changed.last})'} '
                    'missing=${missing.length} added=$added '
                    'lastChangedDate=$lastChangedDate'),
              ));
          outcome = QfqSyncOutcome.fullRefreshed;
          rowsWritten = rows.length;
        } else {
          // ---- 尾段一致：仅追加新交易日 ----
          final newDates = tailDates.where((d) => !stored.containsKey(d)).toList();
          if (newDates.isEmpty) {
            outcome = QfqSyncOutcome.unchanged;
          } else {
            final newBars = {for (final d in newDates) d: tailByDate[d]!};
            final rows = await _buildAdjRows(code, newDates, newBars);
            await _insertAdj(rows);
            outcome = QfqSyncOutcome.appended;
            rowsWritten = rows.length;
            added = rows.length;
          }
          final mergedLast = tailLast.compareTo(storedLast) > 0 ? tailLast : storedLast;
          // 指纹始终基于“已存 + 新拉尾段”合并后的最近 20 个交易日，尾段窗口缩小不影响指纹口径
          final mergedCloses = <String, double>{...stored};
          for (final d in tailDates) {
            mergedCloses[d] = tailByDate[d]!.close;
          }
          final fp = QfqFingerprint(
            rows: stored.length + newDates.length,
            lastDate: mergedLast,
            hash: _tailHashCloses(mergedCloses),
            refreshedAt: _now(),
            lastChangedDate: (oldFp?.lastChangedDate.isNotEmpty ?? false)
                ? oldFp!.lastChangedDate
                : mergedLast,
          );
          await _writeFingerprint(code, fp);
          await _rollbackIfBackfilled(newDates);
        }
      }

      // ---- 旁路告警：过了除权日但本次 qfq 未变 ----
      final fpNow = await _readFingerprint(code);
      final alerts = <String>[];
      if (fpNow != null && outcome != QfqSyncOutcome.fullRefreshed) {
        final today = _fmtDate(_clock());
        final latestEx = await _latestDueExDate(code, today);
        if (latestEx != null && fpNow.lastChangedDate.compareTo(latestEx) < 0) {
          final written = await _raiseAlert(code: code, exDate: latestEx, fp: fpNow);
          if (written) alerts.add(latestEx);
        }
      }

      return _QfqResult(
        outcome: outcome,
        rows: rowsWritten,
        changed: changed,
        alerts: alerts,
        message: added > 0 && outcome == QfqSyncOutcome.fullRefreshed ? 'added=$added' : null,
      );
    } catch (e) {
      final safe = redactErrorMessage(e);
      try {
        await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
              kind: 'qfq_refresh',
              target: Value(code),
              startedAt: startedAt,
              finishedAt: Value(_now()),
              rows: const Value(0),
              ok: const Value(false),
              message: Value(safe),
            ));
      } catch (_) {
        // 日志写入失败不掩盖原始错误
      }
      return _QfqResult(outcome: QfqSyncOutcome.failed, message: safe);
    }
  }

  ({List<String> dates, Map<String, RawBar> byDate}) _prepareSeries(String code, List<RawBar> fetched) {
    final byDate = <String, RawBar>{};
    for (final b in fetched) {
      if (b.close > 0) byDate[b.date] = b;
    }
    final dates = byDate.keys.toList()..sort();
    if (dates.isEmpty) {
      throw StateError('前复权行情无效（$code）');
    }
    return (dates: dates, byDate: byDate);
  }

  /// 全量校验：非空 / 行数（及以上） / 覆盖 raw 日期 / 最后日期与 raw 最新一致。返回 null 表示通过。
  Future<String?> _validateFull({
    required String code,
    required List<String> dates,
    required Map<String, RawBar> byDate,
    required String oldFirst,
    required int oldWindowCount,
    required bool skipRowShrinkCheck,
  }) async {
    if (dates.isEmpty) return '新序列为空';
    if (!skipRowShrinkCheck && oldWindowCount > 0 && dates.length * 10 < oldWindowCount * 9) {
      return '行数缩水过多（old=$oldWindowCount new=${dates.length}）';
    }
    final rawDates = await (db.select(db.factQuoteRaw)..where((t) => t.code.equals(code)))
        .map((r) => r.date)
        .get();
    if (rawDates.isEmpty) return 'raw 数据缺失，无法校验';
    rawDates.sort();
    final rawLast = rawDates.last;
    if (dates.last != rawLast) {
      // 允许 qfq 比 raw 滞后少量天数（如当日盘中：raw 已含当日、qfq 要等收盘后才更新）
      final qLast = DateTime.tryParse(dates.last);
      final rLast = DateTime.tryParse(rawLast);
      final lagDays = (qLast != null && rLast != null) ? rLast.difference(qLast).inDays : 999;
      if (lagDays < 0 || lagDays > 5) {
        return '最后日期不一致（qfq=${dates.last} raw=$rawLast）';
      }
    }
    final from = oldFirst.compareTo(dates.first) > 0 ? oldFirst : dates.first;
    final missingRaw = <String>[];
    for (final d in rawDates) {
      if (d.compareTo(from) < 0 || d.compareTo(dates.last) > 0) continue;
      if (!byDate.containsKey(d)) missingRaw.add(d);
    }
    // 容忍个别交易日 raw/qfq 不一致（实测个别标的在窗口前段缺若干天 qfq，
    // 部分镜像域名的历史 qfq 也有同类缺口）；大面积缺失（>1%，至少 5 天）或截断仍判失败，不覆盖旧数据。
    final allowedMissing = dates.length >= 500 ? math.max(5, dates.length ~/ 100) : 0;
    if (missingRaw.length > allowedMissing) {
      final sample = missingRaw.take(3).join(', ');
      return '新序列缺 raw 日期 $sample${missingRaw.length > 3 ? ' 等 ${missingRaw.length} 天' : ''}';
    }
    return null;
  }

  /// 一个事务内：删旧 qfq → 插新 qfq → 写指纹 → 删该 code 的 indicator/threshold/decision → 入队 L1..L6。
  Future<void> _replaceAllAndInvalidate({
    required String code,
    required List<FactQuoteAdjCompanion> rows,
    required QfqFingerprint fp,
    required String now,
  }) async {
    await db.transaction(() async {
      await (db.delete(db.factQuoteAdj)..where((t) => t.code.equals(code))).go();
      await _insertAdj(rows);
      await _writeFingerprint(code, fp);
      await (db.delete(db.factIndicatorDaily)..where((t) => t.code.equals(code))).go();
      await (db.delete(db.factThresholdDaily)..where((t) => t.code.equals(code))).go();
      await (db.delete(db.factDecisionDaily)..where((t) => t.code.equals(code))).go();
      for (final layer in recalcLayers) {
        await db.into(db.recalcQueue).insert(RecalcQueueCompanion.insert(
              layer: layer,
              scope: code,
              fromDate: const Value(null),
              reason: const Value('qfq_refresh'),
              state: const Value('queued'),
              createdAt: now,
              updatedAt: Value(now),
            ));
      }
    });
  }

  /// 指数行情补齐 `fact_quote_adj`（qfq=raw，后复权因子 1）。按代码覆盖写入，幂等。
  Future<void> _syncIndexAdj(String code, String end) async {
    await db.customStatement(
      'INSERT OR REPLACE INTO fact_quote_adj '
      '(code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor, volume) '
      'SELECT code, date, COALESCE(open, close), COALESCE(high, close), COALESCE(low, close), '
      'close, close, close, 1.0, volume FROM fact_quote_raw WHERE code = ? AND date <= ?',
      [code, end],
    );
  }

  /// 构造 `fact_quote_adj` 行：hfqClose = qfq + D_total（D_total = 最新 rawClose − 最新 qfqClose，通常为 0），
  /// adjFactor = hfqClose / rawClose（rawClose 取 `fact_quote_raw`，缺失时用 qfq + D_total 兜底）。
  Future<List<FactQuoteAdjCompanion>> _buildAdjRows(
    String code,
    List<String> dates,
    Map<String, RawBar> byDate,
  ) async {
    final rawClose = await _rawCloseMap(code);
    final lastDate = dates.last;
    final lastBar = byDate[lastDate]!;
    final lastRaw = rawClose[lastDate] ?? lastBar.close;
    final dTotal = lastRaw - lastBar.close;
    final out = <FactQuoteAdjCompanion>[];
    for (final d in dates) {
      final b = byDate[d]!;
      final qc = b.close;
      final rc = rawClose[d] ?? (qc + dTotal);
      final hfq = qc + dTotal;
      out.add(FactQuoteAdjCompanion.insert(
        code: code,
        date: d,
        qfqOpen: b.open ?? qc,
        qfqHigh: b.high ?? qc,
        qfqLow: b.low ?? qc,
        qfqClose: qc,
        hfqClose: hfq,
        rawClose: rc,
        adjFactor: rc > 0 ? hfq / rc : 1.0,
        volume: Value(b.volume),
      ));
    }
    return out;
  }

  Future<void> _insertAdj(List<FactQuoteAdjCompanion> rows) async {
    for (var i = 0; i < rows.length; i += 500) {
      final chunk = rows.sublist(i, i + 500 > rows.length ? rows.length : i + 500);
      await db.batch((b) {
        b.insertAll(db.factQuoteAdj, chunk, mode: InsertMode.insertOrReplace);
      });
    }
  }

  Future<Map<String, double>> _rawCloseMap(String code) async {
    final rows = await (db.select(db.factQuoteRaw)..where((t) => t.code.equals(code))).get();
    return {for (final r in rows) r.date: r.close};
  }

  Future<Map<String, double>> _loadStoredQfq(String code) async {
    final rows = await (db.select(db.factQuoteAdj)..where((t) => t.code.equals(code))).get();
    return {for (final r in rows) r.date: r.qfqClose};
  }

  /// 尾部 ≤[fingerprintTail] 个交易日 `date:qfqClose` 的哈希。
  static String _tailHash(List<String> sortedDates, Map<String, RawBar> byDate) =>
      _tailHashCloses({for (final d in sortedDates) d: byDate[d]!.close});

  static String _tailHashCloses(Map<String, double> closesByDate) {
    final sorted = closesByDate.keys.toList()..sort();
    final tail = sorted.length > fingerprintTail ? sorted.sublist(sorted.length - fingerprintTail) : sorted;
    final sb = StringBuffer();
    for (final d in tail) {
      sb.write(d);
      sb.write(':');
      sb.write(closesByDate[d]!.toStringAsFixed(3));
      sb.write(';');
    }
    return fnv1a64Hex(sb.toString());
  }

  Future<String?> _metaGet(String key) async {
    final row = await (db.select(db.appMeta)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _metaPut(String key, String value) async {
    await db.into(db.appMeta).insertOnConflictUpdate(AppMetaCompanion(key: Value(key), value: Value(value)));
  }

  Future<QfqFingerprint?> _readFingerprint(String code) async {
    return QfqFingerprint.fromJson(await _metaGet('$_fpPrefix$code'));
  }

  Future<void> _writeFingerprint(String code, QfqFingerprint fp) async {
    await _metaPut('$_fpPrefix$code', jsonEncode(fp.toJson()));
  }

  /// `fact_adj_factors` 中 ≤today 的最新除权除息日。
  Future<String?> _latestDueExDate(String code, String today) async {
    final rows = await (db.select(db.factAdjFactors)
          ..where((t) => t.code.equals(code) & t.exDate.isSmallerOrEqualValue(today))
          ..orderBy([(t) => OrderingTerm.desc(t.exDate)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first.exDate;
  }

  /// 写旁路告警（同一 `code+exDate` 去重）。返回是否新写入。
  Future<bool> _raiseAlert({required String code, required String exDate, required QfqFingerprint fp}) async {
    final key = '$_alertPrefix$code:$exDate';
    if (await _metaGet(key) != null) return false;
    final now = _now();
    await _metaPut(
      key,
      jsonEncode({'code': code, 'exDate': exDate, 'raisedAt': now, 'fpLastChangedDate': fp.lastChangedDate}),
    );
    await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
          kind: 'qfq_alert',
          target: Value(code),
          startedAt: now,
          finishedAt: Value(now),
          rows: const Value(0),
          ok: const Value(false),
          message: Value('除权除息日 $exDate 已过，但前复权序列未变化（lastChangedDate=${fp.lastChangedDate}），请人工核对数据源'),
        ));
    return true;
  }

  // ---------------------------------------------------------------------------
  // 基础写入
  // ---------------------------------------------------------------------------

  /// “已检查至某交易日”标记只在 30 分钟内有效：连续点击可秒返回，过了窗口再点仍会复查尾段
  /// （避免除权除息日源端前复权数据晚更新时被同日标记挡住）。
  static const int _checkedTtlMinutes = 30;

  Future<bool> _isFreshChecked(String key, String latestCal) async {
    final v = await _metaGet(key);
    if (v == null) return false;
    final parts = v.split('|');
    if (parts.length != 2 || parts[0] != latestCal) return false;
    final ms = int.tryParse(parts[1]);
    if (ms == null) return false;
    return DateTime.now().millisecondsSinceEpoch - ms <= const Duration(minutes: _checkedTtlMinutes).inMilliseconds;
  }

  Future<void> _markChecked(String key, String latestCal) async {
    await _metaPut(key, '$latestCal|${DateTime.now().millisecondsSinceEpoch}');
  }

  /// 最近一个不晚于「完整交易日上限」的交易日（来自本地 `dim_calendar`）。
  Future<String?> _latestCalendarDate() async {
    final end = completeEndDate();
    final rows = await (db.select(db.dimCalendar)
          ..where((t) => t.date.isSmallerOrEqualValue(end))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first.date;
  }

  Future<String?> _latestAdjDate(String code) async {
    final rows = await (db.select(db.factQuoteAdj)
          ..where((t) => t.code.equals(code))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first.date;
  }

  Future<FactQuoteRawData?> _lastRawRow(String code) {
    return (db.select(db.factQuoteRaw)
          ..where((t) => t.code.equals(code))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<int> _writeRaw(String code, List<RawBar> bars) async {
    var written = 0;
    final now = _now();
    await db.transaction(() async {
      for (var i = 0; i < bars.length; i += 500) {
        final chunk = bars.sublist(i, i + 500 > bars.length ? bars.length : i + 500);
        await db.batch((b) {
          b.insertAll(
            db.factQuoteRaw,
            chunk.map((x) => FactQuoteRawCompanion.insert(
                  code: code,
                  date: x.date,
                  open: Value(x.open),
                  high: Value(x.high),
                  low: Value(x.low),
                  close: x.close,
                  preClose: Value(x.preClose),
                  changePct: Value(x.changePct),
                  volume: Value(x.volume),
                  amount: Value(x.amount),
                  turnover: Value(x.turnover),
                  amplitude: Value(x.amplitude),
                  source: Value(provider.name),
                  fetchedAt: now,
                )),
            mode: InsertMode.insertOrReplace,
          );
        });
        written += chunk.length;
      }
    });
    return written;
  }

  /// 同步交易日历（取上证指数日线日期）。
  ///
  /// 默认只同步 [historyStart]（2019-05-01）起的交易日；[year] / [start] 可显式指定区间。
  /// 已有本地日历时只增量拉取“最后日期前 10 天 ~ 今天”的尾段，不重复下载全窗口。
  Future<int> syncCalendar({int? year, DateTime? start}) async {
    await _ensureCompleteDayBoundary();
    final end = completeEndDate();
    final startedAt = _now();
    List<String> dates;
    var incremental = false;
    if (start != null) {
      final bars = await provider.fetchIndexBars('000001', start: start);
      dates = bars.map((b) => b.date).toList();
    } else if (year != null) {
      dates = await provider.fetchTradeCalendar(year: year);
    } else {
      var from = historyStart;
      final lastRows = await (db.select(db.dimCalendar)
            ..orderBy([(t) => OrderingTerm.desc(t.date)])
            ..limit(1))
          .get();
      if (lastRows.isNotEmpty) {
        incremental = true;
        final ld = DateTime.tryParse(lastRows.first.date);
        if (ld != null) {
          final tail = _dateOnly(ld).subtract(const Duration(days: 10));
          if (tail.isAfter(historyStart)) from = tail;
        }
      }
      final bars = await provider.fetchIndexBars('000001', start: from);
      dates = bars.map((b) => b.date).toList();
    }
    // 只把完整交易日纳入日历（15:30 前不含当日，避免用盘中 bar 提前产生当日交易日）
    dates = dates.where((d) => d.compareTo(end) <= 0).toList();
    final sorted = dates.toSet().toList()..sort();
    await db.transaction(() async {
      await db.batch((b) {
        for (var i = 0; i < sorted.length; i++) {
          final d = sorted[i];
          final dt = DateTime.parse(d);
          final monthEnd = i == sorted.length - 1 || DateTime.parse(sorted[i + 1]).month != dt.month;
          b.insert(
            db.dimCalendar,
            DimCalendarCompanion.insert(
              date: d,
              isTradingDay: const Value(true),
              isMonthEnd: Value(monthEnd),
              isWeekEnd: Value(dt.weekday >= 6),
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });
    await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
          kind: 'calendar',
          target: Value(year?.toString() ?? (start != null ? _fmtDate(start) : _fmtDate(historyStart))),
          startedAt: startedAt,
          finishedAt: Value(_now()),
          rows: Value(sorted.length),
          ok: const Value(true),
        ));
    if (incremental) {
      final cnt = await db
          .customSelect(
            'SELECT COUNT(*) AS c FROM dim_calendar WHERE date >= ? AND date <= ?',
            variables: [Variable.withString(_fmtDate(historyStart)), Variable.withString(end)],
          )
          .get();
      return (cnt.first.data['c'] as num?)?.toInt() ?? sorted.length;
    }
    return sorted.length;
  }

  Future<void> _updateLayerWatermark(String layer, String? lastDate) async {
    final cur = await (db.select(db.calcStates)..where((t) => t.layer.equals(layer))).getSingleOrNull();
    final now = _now();
    if (cur == null) {
      await db.into(db.calcStates).insert(CalcStatesCompanion.insert(
            layer: layer,
            lastDate: Value(lastDate),
            lastRunAt: Value(now),
            status: const Value('idle'),
          ));
    } else if (lastDate != null && (cur.lastDate == null || lastDate.compareTo(cur.lastDate!) > 0)) {
      await (db.update(db.calcStates)..where((t) => t.layer.equals(layer))).write(
        CalcStatesCompanion(lastDate: Value(lastDate), lastRunAt: Value(now)),
      );
    }
  }
}