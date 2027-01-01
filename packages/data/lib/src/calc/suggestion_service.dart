// 历史网格（已采纳网格版本）的生成、采纳与「与上期差异」对比。
//
// 两个入口：
//  - [adoptDecision]（v1.0.3 起的主入口，决策台「采纳当前网格」）：把某交易日的决策结果直接存为
//    已采纳（adopted）版本，并立刻刷新该日及之后的「需调整（adjust_flag）」；
//  - [generate] / [adopt]（旧的两步草稿流程，保留给测试与兼容）：生成 draft 版本，再单独 adopt。
//
// 数据来源：指定交易日（默认最新交易日）的 fact_decision_daily；品种名称/类型来自 dim_instruments。
// 差异口径：与 effectiveDate 早于本期的最近一个版本对比（优先 adopted / migrated，其次 draft）。
//   - 上期没有、本期有 → added
//   - 上期有、本期没有 → removed（保留上期数值到 oldValuesJson）
//   - 上期与本期都有，但 upStep / downStep / buyOrderQty / sellOrderQty 任一不同 → changed
//   - 否则 none
// 「需调整（adjust_flag）」的对比基准：生效日不晚于当期、最近一个 adopted / migrated 版本（见 grid_history.dart）。

import 'dart:convert';

import 'package:core_calc/core_calc.dart' as cc;
import 'package:drift/drift.dart';

import '../database.dart';
import 'grid_history.dart';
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

/// 决策台「采纳当前网格」的结果。
class AdoptDecisionReport {
  const AdoptDecisionReport({
    required this.versionId,
    required this.effectiveDate,
    required this.replacedExisting,
    required this.previousVersionId,
    required this.previousDate,
    required this.added,
    required this.removed,
    required this.changed,
    required this.unchanged,
    required this.adjustCleared,
    required this.adjustRaised,
  });

  final int versionId;
  final String effectiveDate;

  /// 该生效日已有一个由本应用采纳的版本 → 本次原地更新了它（复用版本号）。
  final bool replacedExisting;

  final int? previousVersionId;
  final String? previousDate;
  final int added;
  final int removed;
  final int changed;
  final int unchanged;

  /// 刷新后「需调整」由是变否的决策行数（与刚采纳版本一致的标的）。
  final int adjustCleared;

  /// 刷新后「需调整」由否变是的决策行数（正常应为 0）。
  final int adjustRaised;

  int get total => added + removed + changed + unchanged;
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

  /// 截至 [date] 生效的最近一个已采纳 / 迁移版本（决策台「需调整」的对比基准）；没有则 null。
  Future<SuggestionVersion?> adoptedAsOf(String date) async {
    final rows = await (db.select(db.suggestionVersions)
          ..where((t) =>
              (t.status.equals('adopted') | t.status.equals('migrated')) & t.effectiveDate.isSmallerOrEqualValue(date))
          ..orderBy([(t) => OrderingTerm.desc(t.effectiveDate), (t) => OrderingTerm.desc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first;
  }

  /// 基于 [date]（默认最新交易日）的决策结果生成草稿建议版本，并标注与上期的差异。
  /// 只包含当前追踪范围内的标的；追踪范围外的上期条目记为 removed。
  Future<SuggestionDiffReport> generate({String? date, String? note, bool markRemoved = true}) async {
    final decisions = await _decisionsOf(date);
    final d = decisions.date;
    final insByCode = await _instrumentsByCode();

    return db.transaction(() async {
      final prevVer = await _previousVersionBefore(d);
      final prevByCode = prevVer == null ? <String, SuggestionItem>{} : await _itemsByCode(prevVer.id);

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

      final built = _buildItems(
        versionId: versionId,
        decisions: decisions.rows,
        insByCode: insByCode,
        prevByCode: prevByCode,
        markRemoved: markRemoved,
      );
      if (built.rows.isNotEmpty) {
        await db.batch((b) => b.insertAll(db.suggestionItems, built.rows));
      }

      return SuggestionDiffReport(
        versionId: versionId,
        effectiveDate: d,
        previousVersionId: prevVer?.id,
        previousDate: prevVer?.effectiveDate,
        added: built.added,
        removed: built.removed,
        changed: built.changed,
        unchanged: built.unchanged,
      );
    });
  }

  /// 决策台「采纳当前网格」：把 [date] 的决策结果直接存为一个已采纳（adopted）版本。
  ///
  /// - 同一天已有由本应用采纳的版本 → 原地更新（复用版本号，换掉明细 / 备注 / 生成时间）；
  /// - 同一天的旧草稿（source='app'，旧的两步流程遗留）→ 删除（与 [generate] 的「同日替换」一致）；
  /// - 明细的 changeFlag 相对更早的上一个已采纳 / 迁移版本（没有则相对更早的最近版本）；
  /// - 采纳完立刻按新基准刷新 `fact_decision_daily.adjust_flag`（含 payload 里的 adjustFlag）：
  ///   与刚采纳版本一致的标的马上不再「需调整」，以后的重算也按同一份历史网格（grid_history.dart）写入。
  Future<AdoptDecisionReport> adoptDecision({required String date, String? note}) async {
    final decisions = await _decisionsOf(date);
    final d = decisions.date;
    final insByCode = await _instrumentsByCode();

    late int versionId;
    var replaced = false;
    late SuggestionDiffReport diff;
    await db.transaction(() async {
      final prevVer = await _previousVersionBefore(d);
      final prevByCode = prevVer == null ? <String, SuggestionItem>{} : await _itemsByCode(prevVer.id);

      // 旧流程留下的同日草稿：不再保留
      final oldDrafts = await (db.select(db.suggestionVersions)
            ..where((t) => t.effectiveDate.equals(d) & t.status.equals('draft') & t.source.equals('app')))
          .get();
      for (final v in oldDrafts) {
        await (db.delete(db.suggestionItems)..where((t) => t.versionId.equals(v.id))).go();
        await (db.delete(db.suggestionVersions)..where((t) => t.id.equals(v.id))).go();
      }

      final nowIso = DateTime.now().toUtc().toIso8601String();
      final sameAdopted = await (db.select(db.suggestionVersions)
            ..where((t) => t.effectiveDate.equals(d) & t.status.equals('adopted') & t.source.equals('app'))
            ..orderBy([(t) => OrderingTerm.desc(t.id)]))
          .get();
      if (sameAdopted.isNotEmpty) {
        // 同一天重复采纳（例如改了参数重算后又采纳）：更新最新那一条，清掉多余的旧行
        versionId = sameAdopted.first.id;
        replaced = true;
        for (final extra in sameAdopted.skip(1)) {
          await (db.delete(db.suggestionItems)..where((t) => t.versionId.equals(extra.id))).go();
          await (db.delete(db.suggestionVersions)..where((t) => t.id.equals(extra.id))).go();
        }
        await (db.update(db.suggestionVersions)..where((t) => t.id.equals(versionId))).write(
          SuggestionVersionsCompanion(generatedAt: Value(nowIso), note: Value(note)),
        );
        await (db.delete(db.suggestionItems)..where((t) => t.versionId.equals(versionId))).go();
      } else {
        versionId = await db.into(db.suggestionVersions).insert(SuggestionVersionsCompanion.insert(
              effectiveDate: d,
              generatedAt: nowIso,
              note: Value(note),
              status: const Value('adopted'),
              source: const Value('app'),
            ));
      }

      final built = _buildItems(
        versionId: versionId,
        decisions: decisions.rows,
        insByCode: insByCode,
        prevByCode: prevByCode,
        markRemoved: true,
      );
      if (built.rows.isNotEmpty) {
        await db.batch((b) => b.insertAll(db.suggestionItems, built.rows));
      }

      diff = SuggestionDiffReport(
        versionId: versionId,
        effectiveDate: d,
        previousVersionId: prevVer?.id,
        previousDate: prevVer?.effectiveDate,
        added: built.added,
        removed: built.removed,
        changed: built.changed,
        unchanged: built.unchanged,
      );
    });

    final adj = await _refreshAdjustFlags(fromDate: d);
    return AdoptDecisionReport(
      versionId: versionId,
      effectiveDate: diff.effectiveDate,
      replacedExisting: replaced,
      previousVersionId: diff.previousVersionId,
      previousDate: diff.previousDate,
      added: diff.added,
      removed: diff.removed,
      changed: diff.changed,
      unchanged: diff.unchanged,
      adjustCleared: adj.cleared,
      adjustRaised: adj.raised,
    );
  }

  /// 把草稿版本标记为已采纳（adopted）。旧的两步流程入口；决策台现在走 [adoptDecision]。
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

  // ---------------------------------------------------------------------------
  // 内部
  // ---------------------------------------------------------------------------

  Future<({String date, List<FactDecisionDailyData> rows})> _decisionsOf(String? date) async {
    final tracked = await TrackingService(db).trackedCodes();
    if (tracked.isEmpty) {
      throw StateError('尚未追踪任何标的：请先在决策台添加标的（当前持仓会自动纳入）');
    }
    final d = date ?? await latestDecisionDate();
    if (d == null) {
      throw StateError('没有决策数据，请先同步行情并计算');
    }
    final decisions = (await (db.select(db.factDecisionDaily)
              ..where((t) => t.date.equals(d))
              ..orderBy([(t) => OrderingTerm.asc(t.code)]))
            .get())
        .where((x) => tracked.contains(x.code))
        .toList();
    if (decisions.isEmpty) {
      throw StateError('日期 $d 没有追踪标的的决策数据，请先同步行情并计算');
    }
    return (date: d, rows: decisions);
  }

  Future<Map<String, DimInstrument>> _instrumentsByCode() async {
    final insRows = await db.select(db.dimInstruments).get();
    return {for (final r in insRows) r.code: r};
  }

  /// 上期版本（差异对比用）：effectiveDate 严格早于 [date]；优先 adopted / migrated，其次最近的版本。
  Future<SuggestionVersion?> _previousVersionBefore(String date) async {
    final earlier = await (db.select(db.suggestionVersions)
          ..where((t) => t.effectiveDate.isSmallerThanValue(date))
          ..orderBy([(t) => OrderingTerm.desc(t.effectiveDate), (t) => OrderingTerm.desc(t.id)]))
        .get();
    for (final v in earlier) {
      if (v.status == 'adopted' || v.status == 'migrated') return v;
    }
    return earlier.isEmpty ? null : earlier.first;
  }

  Future<Map<String, SuggestionItem>> _itemsByCode(int versionId) async {
    final rows = await (db.select(db.suggestionItems)..where((t) => t.versionId.equals(versionId))).get();
    return {
      for (final it in rows)
        if (it.changeFlag != 'removed') it.code: it,
    };
  }

  ({List<SuggestionItemsCompanion> rows, int added, int removed, int changed, int unchanged}) _buildItems({
    required int versionId,
    required List<FactDecisionDailyData> decisions,
    required Map<String, DimInstrument> insByCode,
    required Map<String, SuggestionItem> prevByCode,
    required bool markRemoved,
  }) {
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
    return (rows: out, added: added, removed: removed, changed: changed, unchanged: unchanged);
  }

  /// 采纳（新增 / 替换已采纳版本）之后，把 [fromDate] 及之后的决策行 adjust_flag（连同 payload 里的
  /// adjustFlag）按新的历史网格基准刷新。判定用 `DecisionEngine.adjustFlag`，与 L6 计算同一函数、
  /// 同一份历史网格（[loadGridHistory]），所以结果与下一次重算一致。
  Future<({int cleared, int raised})> _refreshAdjustFlags({required String fromDate}) async {
    final history = await loadGridHistory(db);
    final rows = await (db.select(db.factDecisionDaily)..where((t) => t.date.isBiggerOrEqualValue(fromDate))).get();
    var cleared = 0, raised = 0;
    for (final r in rows) {
      final rec = gridAsOf(history[r.code], r.date);
      final adv = cc.InstrumentAdvice(investIdx: r.code, date: r.date)
        ..buyQty = r.buyOrderQty
        ..sellQty = r.sellOrderQty
        ..reduceUpRatio = r.upStep
        ..addDownRatio = r.downStep;
      final want = cc.DecisionEngine.adjustFlag(adv, rec) == 1;
      if (want == r.adjustFlag) continue;
      if (r.adjustFlag && !want) {
        cleared++;
      } else {
        raised++;
      }
      var payload = r.payloadJson;
      if (payload != null && payload.isNotEmpty) {
        try {
          final m = jsonDecode(payload);
          if (m is Map<String, dynamic>) {
            m['adjustFlag'] = want ? 1 : 0;
            payload = jsonEncode(m);
          }
        } catch (_) {
          // payload 是坏值：只改列，不动文本
        }
      }
      await (db.update(db.factDecisionDaily)..where((t) => t.code.equals(r.code) & t.date.equals(r.date)))
          .write(FactDecisionDailyCompanion(adjustFlag: Value(want), payloadJson: Value(payload)));
    }
    return (cleared: cleared, raised: raised);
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
