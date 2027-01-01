// 建议版本生成与「与上期差异」对比（M3-3）。
//
// 数据来源：最新交易日（或指定日）的 fact_decision_daily；品种名称/类型来自 dim_instruments。
// 版本留存：suggestion_versions（status='draft', source='app'）；同一天重复生成会替换当天草稿。
// 差异口径：与 effectiveDate 早于本期的最近一个版本对比（优先 adopted / migrated，其次 draft）。
//   - 上期没有、本期有 → added
//   - 上期有、本期没有 → removed（保留上期数值到 oldValuesJson）
//   - 上期与本期都有，但 upStep / downStep / buyOrderQty / sellOrderQty 任一不同 → changed
//   - 否则 none

import 'dart:convert';

import 'package:drift/drift.dart';

import '../database.dart';
import 'tracking_service.dart';

class SuggestionDiffReport {
  SuggestionDiffReport({
    required this.versionId,
    required this.effectiveDate,
    required this.previousVersionId,
    required this.previousDate,
    required this.added,
    required this.removed,
    required this.changed,
    required this.unchanged,
  });

  final int versionId;
  final String effectiveDate;
  final int? previousVersionId;
  final String? previousDate;
  final int added;
  final int removed;
  final int changed;
  final int unchanged;

  int get total => added + removed + changed + unchanged;

  @override
  String toString() => 'SuggestionDiffReport(v$versionId@$effectiveDate vs v$previousVersionId@$previousDate, '
      'added=$added, removed=$removed, changed=$changed, unchanged=$unchanged)';
}

class SuggestionService {
  SuggestionService(this.db);

  final AppDatabase db;

  /// 最新有（追踪标的）决策数据的交易日。
  Future<String?> latestDecisionDate() async {
    final tracked = await TrackingService(db).trackedCodes();
    if (tracked.isEmpty) return null;
    final rows = await (db.select(db.factDecisionDaily)
          ..where((t) => t.code.isIn(tracked))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first.date;
  }

  /// 基于 [date]（默认最新交易日）的决策结果生成草稿建议版本，并标注与上期的差异。
  /// 只包含当前追踪范围内的标的；追踪范围外的上期条目记为 removed。
  Future<SuggestionDiffReport> generate({String? date, String? note, bool markRemoved = true}) async {
    final tracked = await TrackingService(db).trackedCodes();
    if (tracked.isEmpty) {
      throw StateError('尚未追踪任何标的：请先在「追踪标的」添加（当前持仓会自动纳入）');
    }
    final d = date ?? await latestDecisionDate();
    if (d == null) {
      throw StateError('没有决策数据，请先运行 CalcPipeline');
    }
    final decisions = (await (db.select(db.factDecisionDaily)
              ..where((t) => t.date.equals(d))
              ..orderBy([(t) => OrderingTerm.asc(t.code)]))
            .get())
        .where((x) => tracked.contains(x.code))
        .toList();
    if (decisions.isEmpty) {
      throw StateError('日期 $d 没有追踪标的的决策数据，请先运行 CalcPipeline');
    }
    final insRows = await db.select(db.dimInstruments).get();
    final insByCode = {for (final r in insRows) r.code: r};

    return db.transaction(() async {
      // 上期版本：effectiveDate 更早的版本，优先 adopted / migrated
      final earlier = await (db.select(db.suggestionVersions)
            ..where((t) => t.effectiveDate.isSmallerThanValue(d))
            ..orderBy([(t) => OrderingTerm.desc(t.effectiveDate), (t) => OrderingTerm.desc(t.id)]))
          .get();
      SuggestionVersion? prevVer;
      for (final v in earlier) {
        if (v.status == 'adopted' || v.status == 'migrated') {
          prevVer = v;
          break;
        }
      }
      prevVer ??= earlier.isEmpty ? null : earlier.first;

      final prevByCode = <String, SuggestionItem>{};
      if (prevVer != null) {
        final prevItems = await (db.select(db.suggestionItems)..where((t) => t.versionId.equals(prevVer!.id))).get();
        for (final it in prevItems) {
          if (it.changeFlag != 'removed') prevByCode[it.code] = it;
        }
      }

      // 同日草稿替换
      final oldDrafts = await (db.select(db.suggestionVersions)
            ..where((t) => t.effectiveDate.equals(d) & t.status.equals('draft') & t.source.equals('app')))
          .get();
      for (final v in oldDrafts) {
        await (db.delete(db.suggestionItems)..where((t) => t.versionId.equals(v.id))).go();
        await (db.delete(db.suggestionVersions)..where((t) => t.id.equals(v.id))).go();
      }

      final nowIso = DateTime.now().toUtc().toIso8601String();
      final versionId = await db.into(db.suggestionVersions).insert(SuggestionVersionsCompanion.insert(
            effectiveDate: d,
            generatedAt: nowIso,
            note: Value(note),
            status: const Value('draft'),
            source: const Value('app'),
          ));

      var added = 0, removed = 0, changed = 0, unchanged = 0;
      final curCodes = <String>{};
      final out = <SuggestionItemsCompanion>[];
      for (final dec in decisions) {
        curCodes.add(dec.code);
        final ins = insByCode[dec.code];
        final payload = _decode(dec.payloadJson);
        final prev = prevByCode[dec.code];
        String flag;
        Map<String, dynamic>? oldVals;
        if (prev == null) {
          flag = 'added';
          added++;
        } else if (!_sameAdvice(prev, dec)) {
          flag = 'changed';
          changed++;
          oldVals = _vals(prev.upStep, prev.downStep, prev.buyOrderQty, prev.sellOrderQty);
        } else {
          flag = 'none';
          unchanged++;
        }
        out.add(SuggestionItemsCompanion.insert(
          versionId: versionId,
          code: dec.code,
          name: Value(ins?.name),
          investType: Value(ins?.investType),
          upStep: Value(dec.upStep),
          downStep: Value(dec.downStep),
          buyOrderQty: Value(dec.buyOrderQty),
          sellOrderQty: Value(dec.sellOrderQty),
          holdingReturn: Value(_asDouble(payload['latestReturnRate'])),
          incrReturn: Value(_asDouble(payload['incrementalReturn'])),
          changeFlag: Value(flag),
          oldValuesJson: Value(oldVals == null ? null : jsonEncode(oldVals)),
        ));
      }

      if (markRemoved) {
        for (final e in prevByCode.entries) {
          if (curCodes.contains(e.key)) continue;
          final p = e.value;
          removed++;
          out.add(SuggestionItemsCompanion.insert(
            versionId: versionId,
            code: e.key,
            name: Value(p.name),
            investType: Value(p.investType),
            upStep: const Value(null),
            downStep: const Value(null),
            buyOrderQty: const Value(null),
            sellOrderQty: const Value(null),
            holdingReturn: const Value(null),
            incrReturn: const Value(null),
            changeFlag: const Value('removed'),
            oldValuesJson: Value(jsonEncode(_vals(p.upStep, p.downStep, p.buyOrderQty, p.sellOrderQty))),
          ));
        }
      }

      if (out.isNotEmpty) {
        await db.batch((b) => b.insertAll(db.suggestionItems, out));
      }

      return SuggestionDiffReport(
        versionId: versionId,
        effectiveDate: d,
        previousVersionId: prevVer?.id,
        previousDate: prevVer?.effectiveDate,
        added: added,
        removed: removed,
        changed: changed,
        unchanged: unchanged,
      );
    });
  }

  /// 把草稿版本标记为已采纳（adopted）。
  Future<void> adopt(int versionId) async {
    await (db.update(db.suggestionVersions)..where((t) => t.id.equals(versionId)))
        .write(const SuggestionVersionsCompanion(status: Value('adopted')));
  }

  /// 读取某版本的明细（可按差异标记过滤），按变更优先排序。
  Future<List<SuggestionItem>> itemsOf(int versionId, {Set<String>? changeFlags}) async {
    final rows = await (db.select(db.suggestionItems)
          ..where((t) => t.versionId.equals(versionId))
          ..orderBy([(t) => OrderingTerm.asc(t.code)]))
        .get();
    final list = changeFlags == null ? rows : rows.where((r) => changeFlags.contains(r.changeFlag)).toList();
    const order = ['changed', 'added', 'removed', 'none'];
    list.sort((a, b) {
      final c = order.indexOf(a.changeFlag).compareTo(order.indexOf(b.changeFlag));
      return c != 0 ? c : a.code.compareTo(b.code);
    });
    return list;
  }

  /// 版本列表（按生效日倒序）。
  Future<List<SuggestionVersion>> versions() async {
    return (db.select(db.suggestionVersions)
          ..orderBy([(t) => OrderingTerm.desc(t.effectiveDate), (t) => OrderingTerm.desc(t.id)]))
        .get();
  }

  static bool _sameAdvice(SuggestionItem prev, FactDecisionDailyData dec) {
    return _eq(prev.upStep, dec.upStep) &&
        _eq(prev.downStep, dec.downStep) &&
        _eq(prev.buyOrderQty, dec.buyOrderQty) &&
        _eq(prev.sellOrderQty, dec.sellOrderQty);
  }

  static bool _eq(double? a, double? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return (a - b).abs() <= 1e-9;
  }

  static Map<String, dynamic> _decode(String? s) {
    if (s == null || s.isEmpty) return const {};
    try {
      final v = jsonDecode(s);
      return v is Map<String, dynamic> ? v : const {};
    } catch (_) {
      return const {};
    }
  }

  static double? _asDouble(Object? o) => o is num ? o.toDouble() : null;

  static Map<String, dynamic> _vals(double? up, double? down, double? buy, double? sell) =>
      {'upStep': up, 'downStep': down, 'buyOrderQty': buy, 'sellOrderQty': sell};
}