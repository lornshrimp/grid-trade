// 复盘看板与界面用的只读查询 + 参数集读写（M4）。

import 'dart:convert';

import 'package:core_models/core_models.dart';
import 'package:drift/drift.dart';

import '../database.dart';

/// 决策行 + 品种信息（界面展示用）。
class DecisionView {
  DecisionView(this.dec, this.ins);
  final FactDecisionDailyData dec;
  final DimInstrument? ins;

  String get code => dec.code;
  String get name => ins?.name ?? dec.code;
  String get investType => ins?.investType ?? '';
  String get investWay => ins?.investWay ?? '';
}

class CalcQueries {
  CalcQueries(this.db);

  final AppDatabase db;

  Future<String?> latestDecisionDate() async {
    final rows = await (db.select(db.factDecisionDaily)
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first.date;
  }

  Future<String?> latestQuoteDate() async {
    final rows = await (db.select(db.factQuoteAdj)
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first.date;
  }

  Future<List<String>> decisionDates({int limit = 60}) async {
    final rows = await db.customSelect(
      'SELECT DISTINCT date FROM fact_decision_daily ORDER BY date DESC LIMIT ?',
      variables: [Variable<int>(limit)],
      readsFrom: {db.factDecisionDaily},
    ).get();
    return [for (final r in rows) r.read<String>('date')];
  }

  /// 每个决策日的决策覆盖条数（用于区分「所有追踪标的都有决策的完整交易日」与盘中部分更新日）。
  Future<List<({String date, int count})>> decisionDateCounts({int limit = 60}) async {
    final rows = await db.customSelect(
      'SELECT date, COUNT(*) AS c FROM fact_decision_daily GROUP BY date ORDER BY date DESC LIMIT ?',
      variables: [Variable<int>(limit)],
      readsFrom: {db.factDecisionDaily},
    ).get();
    return [
      for (final r in rows) (date: r.read<String>('date'), count: r.read<int>('c')),
    ];
  }

  /// 是否已有可作为「上期网格」的已采纳 / 迁移版本（没有时所有有委托量的标的都会标记为需调整）。
  Future<bool> hasGridHistory() async {
    final rows = await (db.select(db.suggestionVersions)
          ..where((t) => t.status.equals('adopted') | t.status.equals('migrated'))
          ..limit(1))
        .get();
    return rows.isNotEmpty;
  }

  Future<List<DimInstrument>> instruments() async {
    return (db.select(db.dimInstruments)..orderBy([(t) => OrderingTerm.asc(t.code)])).get();
  }

  Future<List<DimInstrument>> investedInstruments() async {
    return (db.select(db.dimInstruments)
          ..where((t) => t.isInvested.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.code)]))
        .get();
  }

  /// 指定交易日的全部决策行（含品种名），按“是否投资=是”在前、代码排序。
  Future<List<DecisionView>> decisionsOn(String date) async {
    final decs = await (db.select(db.factDecisionDaily)
          ..where((t) => t.date.equals(date))
          ..orderBy([(t) => OrderingTerm.asc(t.code)]))
        .get();
    final insRows = await db.select(db.dimInstruments).get();
    final byCode = {for (final r in insRows) r.code: r};
    final out = [for (final d in decs) DecisionView(d, byCode[d.code])];
    out.sort((a, b) {
      final i = (b.ins?.isInvested ?? false ? 1 : 0).compareTo(a.ins?.isInvested ?? false ? 1 : 0);
      return i != 0 ? i : a.code.compareTo(b.code);
    });
    return out;
  }

  Future<FactThresholdDailyData?> thresholdOn(String code, String date) async {
    return (db.select(db.factThresholdDaily)..where((t) => t.code.equals(code) & t.date.equals(date))).getSingleOrNull();
  }

  Future<Map<String, FactThresholdDailyData>> thresholdsOn(String date) async {
    final rows = await (db.select(db.factThresholdDaily)..where((t) => t.date.equals(date))).get();
    return {for (final r in rows) r.code: r};
  }

  /// 指定交易日的原始收盘价（代码 → 价格），与「盘后简报」参考价同一口径（fact_quote_adj.raw_close）。
  /// 缺价的代码不会出现在结果里，界面应显示「—」而不是猜一个价格。
  Future<Map<String, double>> rawClosesOn(String date) async {
    final rows = await (db.select(db.factQuoteAdj)..where((t) => t.date.equals(date))).get();
    final out = <String, double>{};
    for (final r in rows) {
      final v = r.rawClose;
      if (v > 0) out[r.code] = v;
    }
    return out;
  }

  Future<List<DimAccount>> accountsOf(String code) async {
    return (db.select(db.dimAccounts)..where((t) => t.code.equals(code))).get();
  }

  /// 某品种（全部账户汇总）的账户日级序列（升序）。
  Future<List<FactAccountDailyData>> accountDailySeries(String code, {String? from, String? to}) async {
    final accs = await accountsOf(code);
    if (accs.isEmpty) return const [];
    final ids = [for (final a in accs) a.id];
    final q = db.select(db.factAccountDaily)
      ..where((t) => t.accountId.isIn(ids))
      ..orderBy([(t) => OrderingTerm.asc(t.date)]);
    if (from != null) q.where((t) => t.date.isBiggerOrEqualValue(from));
    if (to != null) q.where((t) => t.date.isSmallerOrEqualValue(to));
    return q.get();
  }

  /// 某品种（单账户）的持仓日志序列（升序）。
  Future<List<FactPositionDailyData>> positionSeries(int accountId, {String? from, String? to}) async {
    final q = db.select(db.factPositionDaily)
      ..where((t) => t.accountId.equals(accountId))
      ..orderBy([(t) => OrderingTerm.asc(t.date)]);
    if (from != null) q.where((t) => t.date.isBiggerOrEqualValue(from));
    if (to != null) q.where((t) => t.date.isSmallerOrEqualValue(to));
    return q.get();
  }

  /// 某代码的指标序列（升序）。
  Future<List<FactIndicatorDailyData>> indicatorSeries(String code, {String? from, String? to}) async {
    final q = db.select(db.factIndicatorDaily)
      ..where((t) => t.code.equals(code))
      ..orderBy([(t) => OrderingTerm.asc(t.date)]);
    if (from != null) q.where((t) => t.date.isBiggerOrEqualValue(from));
    if (to != null) q.where((t) => t.date.isSmallerOrEqualValue(to));
    return q.get();
  }

  /// 前复权收盘价序列（升序）。
  Future<List<FactQuoteAdjData>> quoteSeries(String code, {String? from, String? to}) async {
    final q = db.select(db.factQuoteAdj)
      ..where((t) => t.code.equals(code))
      ..orderBy([(t) => OrderingTerm.asc(t.date)]);
    if (from != null) q.where((t) => t.date.isBiggerOrEqualValue(from));
    if (to != null) q.where((t) => t.date.isSmallerOrEqualValue(to));
    return q.get();
  }

  Future<List<CalcState>> calcStates() async {
    return (db.select(db.calcStates)..orderBy([(t) => OrderingTerm.asc(t.layer)])).get();
  }

  /// 各事实表行数（数据管理页概览）。
  Future<Map<String, int>> factRowCounts() async {
    const tables = [
      'fact_quote_raw',
      'fact_quote_adj',
      'fact_trades',
      'fact_valuations',
      'fact_position_daily',
      'fact_account_daily',
      'fact_indicator_daily',
      'fact_threshold_daily',
      'fact_decision_daily',
      'dim_instruments',
      'dim_calendar',
      'suggestion_versions',
      'suggestion_items',
    ];
    final out = <String, int>{};
    for (final t in tables) {
      final r = await db.customSelect('SELECT COUNT(*) AS n FROM $t').getSingle();
      out[t] = r.read<int>('n');
    }
    return out;
  }

  /// 估值表中已录入的指数名称（去重）。
  Future<List<String>> valuationIndexNames() async {
    final rows = await db.customSelect(
      'SELECT DISTINCT index_name FROM fact_valuations ORDER BY index_name',
      readsFrom: {db.factValuations},
    ).get();
    return [for (final r in rows) r.read<String>('index_name')];
  }

  /// 最近几条估值记录（用于数据页展示/校验）。
  Future<List<FactValuation>> recentValuations({int limit = 20}) async {
    return (db.select(db.factValuations)
          ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.asc(t.indexName)])
          ..limit(limit))
        .get();
  }

  /// 最近一次导入批次。
  Future<List<ImportBatche>> recentBatches({int limit = 10}) async {
    return (db.select(db.importBatches)..orderBy([(t) => OrderingTerm.desc(t.startedAt)])..limit(limit)).get();
  }
}

/// 保存参数集的结果：是否发生变化、新版本号、入队的重算任务 id。
class ParamSaveResult {
  const ParamSaveResult({required this.changed, this.version, this.queueIds = const []});
  final bool changed;
  final int? version;
  final List<int> queueIds;
}

/// 参数集读写：默认参数集存 param_sets 表（is_default=1），CalcParams 未保存时回落到 PBIX 默认值。
class ParamSetService {
  ParamSetService(this.db);

  final AppDatabase db;

  static const String paramChangeReason = '参数集变更';

  Future<CalcParams> loadDefault() async {
    final row = await (db.select(db.paramSets)
          ..where((t) => t.isDefault.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.id)])
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return const CalcParams();
    try {
      final m = jsonDecode(row.paramsJson);
      if (m is Map<String, dynamic>) return CalcParams.fromJson(m);
    } catch (_) {
      // 坏数据回落默认
    }
    return const CalcParams();
  }

  Future<DateTime?> defaultUpdatedAt() async {
    final row = await (db.select(db.paramSets)
          ..where((t) => t.isDefault.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.id)])
          ..limit(1))
        .getSingleOrNull();
    return row == null ? null : DateTime.tryParse(row.createdAt);
  }

  /// 写入默认参数集（调用方负责事务；取消其他默认，存在则更新，不存在则插入），返回新版本号。
  Future<int> _writeDefault(CalcParams p, {String name = '默认参数集', String? note}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final existing = await (db.select(db.paramSets)
          ..where((t) => t.isDefault.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.id)])
          ..limit(1))
        .getSingleOrNull();
    await (db.update(db.paramSets)..where((t) => t.isDefault.equals(true))).write(const ParamSetsCompanion(isDefault: Value(false)));
    if (existing != null) {
      final v = existing.version + 1;
      await (db.update(db.paramSets)..where((t) => t.id.equals(existing.id))).write(ParamSetsCompanion(
        name: Value(name),
        paramsJson: Value(jsonEncode(p.toJson())),
        version: Value(v),
        isDefault: const Value(true),
        note: Value(note),
        createdAt: Value(now),
      ));
      return v;
    }
    await db.into(db.paramSets).insert(ParamSetsCompanion.insert(
          name: name,
          paramsJson: jsonEncode(p.toJson()),
          isDefault: const Value(true),
          note: Value(note),
          createdAt: now,
        ));
    return 1;
  }

  /// 保存为默认参数集（取消其他默认，存在则更新，不存在则插入）。
  Future<void> saveDefault(CalcParams p, {String name = '默认参数集', String? note}) async {
    await db.transaction(() async {
      await _writeDefault(p, name: name, note: note);
    });
  }

  /// 参数变更自动失效：参数有变化时在**同一事务**内写入默认参数集、清空 L4–L6 物化行与水位、
  /// 并向 recalc_queue 入队 L4/L5/L6 三个全量重算任务；参数未变化时不做任何写入。
  Future<ParamSaveResult> saveDefaultAndInvalidate(CalcParams p, {String name = '默认参数集', String? note}) async {
    final current = await loadDefault();
    if (current == p) return const ParamSaveResult(changed: false);
    final now = DateTime.now().toUtc().toIso8601String();
    int? version;
    final queueIds = <int>[];
    await db.transaction(() async {
      version = await _writeDefault(p, name: name, note: note);
      await db.delete(db.factIndicatorDaily).go();
      await db.delete(db.factThresholdDaily).go();
      await db.delete(db.factDecisionDaily).go();
      await (db.delete(db.calcStates)..where((t) => t.layer.isIn(const ['L4', 'L5', 'L6']))).go();
      for (final layer in const ['L4', 'L5', 'L6']) {
        final id = await db.into(db.recalcQueue).insert(RecalcQueueCompanion.insert(
              layer: layer,
              scope: 'all',
              reason: const Value(paramChangeReason),
              createdAt: now,
            ));
        queueIds.add(id);
      }
    });
    return ParamSaveResult(changed: true, version: version, queueIds: queueIds);
  }

  /// 当前排队中的参数变更重算任务 id（供重算任务完成后回写状态）。
  Future<List<int>> pendingParamRecalcIds() async {
    final rows = await (db.select(db.recalcQueue)
          ..where((t) => t.state.equals('queued') & t.reason.equals(paramChangeReason)))
        .get();
    return [for (final r in rows) r.id];
  }

  Future<void> _finishRecalc(List<int> ids, String state) async {
    if (ids.isEmpty) return;
    await (db.update(db.recalcQueue)..where((t) => t.id.isIn(ids))).write(RecalcQueueCompanion(
      state: Value(state),
      updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
    ));
  }

  /// 参数变更重算完成 → recalc_queue 对应任务标记 done。
  Future<void> completeParamRecalc(List<int> ids) => _finishRecalc(ids, 'done');

  /// 参数变更重算失败 → recalc_queue 对应任务标记 failed。
  Future<void> failParamRecalc(List<int> ids) => _finishRecalc(ids, 'failed');

  /// 恢复 PBIX 默认值（写回一条默认参数集）。
  Future<void> resetDefault() => saveDefault(const CalcParams(), note: 'PBIX 默认值');
}