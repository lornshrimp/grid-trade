/// 自动估值服务（v1.1）：从蛋卷公开接口抓取指数 PE/PB 历史与截面，滚动计算历史分位，
/// 用 `computeAutoLowRate` 合成低估比例并写入 `fact_valuations`（`source='danjuan'`）。
///
/// 只拉调用方传入的本地指数所关联到的估值目标（直接命中或代理），不全量拉无关指数；
/// 手工 / Excel / 迁移行默认跳过（`overwriteManual=false`），代理估值只按真实估值指数存一份。
library;

import 'dart:convert';

import 'package:core_calc/core_calc.dart';
import 'package:drift/drift.dart';

import '../calc/tracking_service.dart';
import '../database.dart';
import '../security/sensitive_redactor.dart';
import 'danjuan_provider.dart';
import 'valuation_algo_settings.dart';

/// 一次自动估值同步的结果摘要。
class AutoValuationSyncResult {
  const AutoValuationSyncResult({
    this.written = 0,
    this.skippedManual = 0,
    this.failed = 0,
    this.failedIndices = const [],
    this.uncovered = const [],
    this.coveredKeys = const [],
    this.skipped = false,
    this.message = '',
  });

  final int written;
  final int skippedManual;
  final int failed;
  final List<String> failedIndices;

  /// 本地指数中自动估值源未覆盖（无直接命中也无代理）的代码
  final List<String> uncovered;

  /// 已覆盖的规范估值键
  final List<String> coveredKeys;

  /// 是否因当日已同步（非强制）而跳过
  final bool skipped;
  final String message;

  bool get allFailed => failed > 0 && written == 0 && failedIndices.isNotEmpty;
}

class AutoValuationService {
  AutoValuationService(this.db, {DanjuanApi? api, DateTime Function()? now})
      // ignore: prefer_initializing_formals
      : _api = api,
        _now = now ?? DateTime.now;

  final AppDatabase db;
  DanjuanApi? _api;
  final DateTime Function() _now;

  DanjuanApi get _client => _api ??= HttpDanjuanApi();

  void close() {
    if (_api != null) _api!.close();
  }

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 同步指定本地指数关联到的估值（见类注释）。
  Future<AutoValuationSyncResult> syncForIndices({
    required Set<String> localIndexCodes,
    bool force = false,
    bool overwriteManual = false,
    bool includeBackfillHistory = true,
  }) async {
    final today = _fmtDate(_now());
    if (!force) {
      final last = await appMetaGet(db, kValLastAutoSyncKey);
      if (last != null && last.trim() == today) {
        return const AutoValuationSyncResult(
          skipped: true,
          message: '今日已自动同步过估值，跳过（手动「立即同步估值」可强制刷新）',
        );
      }
    }
    final wanted = {
      for (final c in localIndexCodes) c.trim().toUpperCase(),
    }..removeWhere((c) => c.isEmpty);
    if (wanted.isEmpty) {
      return const AutoValuationSyncResult(message: '当前追踪范围没有关联任何指数，无需同步估值');
    }

    final list = await _client.fetchList();
    await _cacheListMeta(list, today);

    final idxRows = await db.select(db.dimIndices).get();
    final rawKeyByLocalCode = <String, String>{};
    final localNameByLocalCode = <String, String>{};
    final localValNameByLocalCode = <String, String>{};
    for (final r in idxRows) {
      final c = r.code.trim().toUpperCase();
      if (c.isEmpty) continue;
      final nm = (r.name ?? '').trim();
      final vn = (r.valuationName ?? '').trim();
      localNameByLocalCode[c] = nm.isNotEmpty ? nm : c;
      localValNameByLocalCode[c] = vn;
      rawKeyByLocalCode[c] = vn.isNotEmpty ? vn : (nm.isNotEmpty ? nm : c);
    }
    final ctx = await loadValuationKeyContext(db);
    final proxyMap = ctx.proxyMap;

    // 本地指数 → 蛋卷估值目标
    final byDj = <String, _DjWork>{};
    final uncovered = <String>[];
    for (final code in wanted) {
      final target = matchValuationTarget(
        localIndexCode: code,
        localIndexName: localNameByLocalCode[code],
        localValuationName: localValNameByLocalCode[code],
        djItems: list,
        proxyMap: proxyMap,
        localNameByLocalCode: localNameByLocalCode,
        rawKeyByLocalCode: rawKeyByLocalCode,
      );
      if (target == null) {
        uncovered.add(code);
        continue;
      }
      final item = list.where((e) => normalizeDanjuanIndexCode(e.djCode) == target.djNormCode).firstOrNull;
      final existing = byDj[target.djNormCode];
      if (existing == null) {
        byDj[target.djNormCode] = _DjWork(
          target: target,
          item: item,
          overrideLocalCode: rawKeyByLocalCode.containsKey(target.djNormCode) ? target.djNormCode : code,
        );
      } else if (!target.isProxy && existing.target.isProxy) {
        // 同一蛋卷目标既有直接命中又有代理：规范估值键以直接命中的本地指数为准
        existing.target = target;
        existing.overrideLocalCode = target.djNormCode;
      }
    }

    var written = 0;
    var skippedManual = 0;
    final failedIndices = <String>[];
    final coveredKeys = <String>{for (final w in byDj.values) w.target.valuationKey};
    final batchId = 'danjuan:$today';
    final pending = <_ValuationRow>[];

    for (final w in byDj.values) {
      final target = w.target;
      try {
        final peHist = await _client.fetchPeHistory(target.djCodeRaw);
        final pbHist = await _client.fetchPbHistory(target.djCodeRaw);
        final peSeries = [
          for (final e in peHist) (date: djTimestampToDate(e.ts), value: e.value),
        ];
        final pbSeries = [
          for (final e in pbHist) (date: djTimestampToDate(e.ts), value: e.value),
        ];
        final dates = <String>{
          for (final e in peSeries) e.date,
          for (final e in pbSeries) e.date,
        }.toList()
          ..sort();
        final item = w.item;
        final pbPrimary = isPbPrimaryIndex(
          code: w.overrideLocalCode,
          name: item?.name ?? target.djName,
          pbFlag: item?.pbFlag,
          overrideCodes: ctx.pbPrimaryOverride,
        );
        if (includeBackfillHistory) {
          for (final d in dates) {
            final pePct = rollingPercentileRank(peSeries, asOf: d, windowYears: 10, minYears: 3);
            final pbPct = rollingPercentileRank(pbSeries, asOf: d, windowYears: 10, minYears: 3);
            if (pePct == null && pbPct == null) continue;
            final low = computeAutoLowRate(pePct: pePct, pbPct: pbPct, divPct: null, pbPrimary: pbPrimary);
            pending.add(_ValuationRow(
              indexName: target.valuationKey,
              date: d,
              lowRate: low,
              pePct: pePct,
              pbPct: pbPct,
            ));
          }
        }
        // 最新截面：优先用蛋卷列表自带分位，缺失项用自算滚动分位补
        if (item != null) {
          final latestDate = item.ts != null
              ? djTimestampToDate(item.ts!)
              : (dates.isNotEmpty ? dates.last : today);
          final pePct = item.pePercentile ??
              rollingPercentileRank(peSeries, asOf: latestDate, windowYears: 10, minYears: 3);
          final pbPct = item.pbPercentile ??
              rollingPercentileRank(pbSeries, asOf: latestDate, windowYears: 10, minYears: 3);
          final low = computeAutoLowRate(pePct: pePct, pbPct: pbPct, divPct: null, pbPrimary: pbPrimary);
          if (low != null || pePct != null || pbPct != null) {
            pending.add(_ValuationRow(
              indexName: target.valuationKey,
              date: latestDate,
              lowRate: low,
              pePct: pePct,
              pbPct: pbPct,
              replaceExisting: true,
            ));
          }
        }
      } catch (e) {
        failedIndices.add('${target.djNormCode}（${redactErrorMessage(e)}）');
      }
    }

    // 去重（同一 index_name+date 以最后一条为准：最新截面在历史之后追加，覆盖同日历史行）
    final dedup = <String, _ValuationRow>{};
    for (final r in pending) {
      dedup['${r.indexName}|${r.date}'] = r;
    }

    if (dedup.isNotEmpty || failedIndices.isEmpty) {
      await db.transaction(() async {
        final existing = await db.select(db.factValuations).get();
        final srcByKey = <String, String>{
          for (final v in existing) '${v.indexName}|${v.date}': v.source,
        };
        for (final r in dedup.values) {
          final prevSource = srcByKey['${r.indexName}|${r.date}'];
          if (prevSource != null && prevSource != 'danjuan' && !overwriteManual) {
            skippedManual++;
            continue;
          }
          await db.into(db.factValuations).insertOnConflictUpdate(FactValuationsCompanion.insert(
                indexName: r.indexName,
                date: r.date,
                undervalueRatio: Value(r.lowRate),
                pePbPct: const Value(null),
                roe: const Value(null),
                prosperity: const Value(null),
                pePct: Value(r.pePct),
                pbPct: Value(r.pbPct),
                divPct: const Value(null),
                source: const Value('danjuan'),
                batchId: Value(batchId),
              ));
          written++;
        }
        if (written > 0) {
          await TrackingService(db).invalidateCalc();
        }
      });
    }

    final allFailed = failedIndices.length == byDj.length && byDj.isNotEmpty;
    if (!allFailed) {
      await appMetaSet(db, kValLastAutoSyncKey, today);
    }
    final msg = '自动估值同步：写入 $written 条，跳过手工/旧来源 $skippedManual 条，'
        '失败 ${failedIndices.length}/${byDj.length} 个估值指数'
        '${uncovered.isEmpty ? '' : '，未覆盖 ${uncovered.length} 只'}';
    try {
      final nowIso = _now().toUtc().toIso8601String();
      await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
            kind: 'valuation',
            target: const Value('auto:danjuan'),
            startedAt: nowIso,
            finishedAt: Value(nowIso),
            rows: Value(written),
            ok: Value(!allFailed),
            message: Value(redactErrorMessage(msg)),
          ));
    } catch (_) {
      // 日志失败不影响主流程
    }
    return AutoValuationSyncResult(
      written: written,
      skippedManual: skippedManual,
      failed: failedIndices.length,
      failedIndices: failedIndices,
      uncovered: uncovered,
      coveredKeys: coveredKeys.toList(),
      message: msg,
    );
  }

  /// 把蛋卷列表的名称 / pbFlag 缓存进 `app_meta['valuation.dj_index_meta']`。
  Future<void> _cacheListMeta(List<DanjuanIndexItem> list, String today) async {
    try {
      final old = await appMetaGet(db, kValDjIndexMetaKey);
      final out = <String, dynamic>{};
      if (old != null && old.trim().isNotEmpty) {
        final d = jsonDecode(old);
        if (d is Map) {
          for (final e in d.entries) {
            out[e.key.toString()] = e.value;
          }
        }
      }
      for (final it in list) {
        final norm = normalizeDanjuanIndexCode(it.djCode);
        out[norm] = {'name': it.name, 'pbFlag': it.pbFlag, 'updatedAt': today};
      }
      await appMetaSet(db, kValDjIndexMetaKey, jsonEncode(out));
    } catch (_) {
      // 缓存写入失败不影响同步
    }
  }
}

class _DjWork {
  _DjWork({required this.target, this.item, required this.overrideLocalCode});
  ValuationTarget target;
  final DanjuanIndexItem? item;
  String overrideLocalCode;
}

class _ValuationRow {
  _ValuationRow({
    required this.indexName,
    required this.date,
    required this.lowRate,
    required this.pePct,
    required this.pbPct,
    this.replaceExisting = false,
  });
  final String indexName;
  final String date;
  final double? lowRate;
  final double? pePct;
  final double? pbPct;
  final bool replaceExisting;
}
