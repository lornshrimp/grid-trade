// 追踪标的（自选池）：用户手动添加的标的 + 当前持仓（交易流水动态推导，始终包含、不可移除）。
//
// 追踪范围是计算的品种集合：CalcPipeline 只对追踪标的（及追踪标的关联的指数）计算 L4 指标、
// L5 阈值、L6 决策；建议版本、行情同步、决策台/复盘看板也按追踪范围过滤。
// 追踪范围一旦变化，物化的 L4–L6 全部失效（清空），下次增量计算会从首个交易日重建；L2/L3 账本不受影响。

import 'package:drift/drift.dart';

import '../database.dart';

/// 追踪列表中的一行（界面展示用）。
class TrackedInstrumentView {
  const TrackedInstrumentView({
    required this.code,
    this.name,
    this.investType,
    this.investWay,
    required this.isHeld,
    required this.isManual,
    required this.heldQty,
  });

  final String code;
  final String? name;
  final String? investType;
  final String? investWay;

  /// 当前持仓（交易流水净数量 > 0）→ 默认包含且不可移除
  final bool isHeld;

  /// 用户手动添加
  final bool isManual;

  /// 当前持仓数量（未持仓为 0）
  final double heldQty;

  bool get locked => isHeld;
}

class TrackingService {
  TrackingService(this.db);

  final AppDatabase db;

  /// 当前持仓：交易流水按代码汇总 qty > 0（与账本 holdQty 同口径：holdQty = Σqty）。
  Future<Map<String, double>> heldQuantities() async {
    final rows = await db.customSelect(
      'SELECT code, SUM(qty) AS q FROM fact_trades GROUP BY code HAVING SUM(qty) > 1e-9',
      readsFrom: {db.factTrades},
    ).get();
    final out = <String, double>{};
    for (final r in rows) {
      final v = r.data['q'];
      out[r.read<String>('code')] = v is num ? v.toDouble() : 0.0;
    }
    return out;
  }

  /// 用户手动添加的代码集合。
  Future<Set<String>> manualCodes() async {
    final rows = await db.select(db.trackedInstruments).get();
    return {for (final r in rows) r.code};
  }

  /// 追踪中的代码集合 = 手动添加 ∪ 当前持仓。
  Future<Set<String>> trackedCodes() async {
    final held = await heldQuantities();
    final manual = await manualCodes();
    return {...held.keys, ...manual};
  }

  /// 是否可追踪（场内基金/股票等；排除“指数”型基准标的）。
  static bool isTrackable(DimInstrument r) => (r.investType ?? '') != '指数' && (r.investWay ?? '') != '指数';

  /// 追踪列表（持仓在前，其次手动添加），附带品种名称与持仓数量。
  Future<List<TrackedInstrumentView>> list() async {
    final ins = await db.select(db.dimInstruments).get();
    final byCode = {for (final r in ins) r.code: r};
    final held = await heldQuantities();
    final manual = await manualCodes();
    final codes = <String>{...held.keys, ...manual};
    final out = <TrackedInstrumentView>[];
    for (final code in codes) {
      final r = byCode[code];
      out.add(TrackedInstrumentView(
        code: code,
        name: r?.name,
        investType: r?.investType,
        investWay: r?.investWay,
        isHeld: held.containsKey(code),
        isManual: manual.contains(code),
        heldQty: held[code] ?? 0,
      ));
    }
    out.sort((a, b) {
      final c = (b.isHeld ? 1 : 0).compareTo(a.isHeld ? 1 : 0);
      return c != 0 ? c : a.code.compareTo(b.code);
    });
    return out;
  }

  /// 可添加的候选：尚未追踪的可追踪标的（按代码排序）。
  Future<List<DimInstrument>> addableCandidates() async {
    final ins = await db.select(db.dimInstruments).get();
    final tracked = await trackedCodes();
    final out = [
      for (final r in ins)
        if (!tracked.contains(r.code) && isTrackable(r)) r,
    ]..sort((a, b) => a.code.compareTo(b.code));
    return out;
  }

  /// 手动添加追踪标的；会清空 L4–L6 物化结果（下次计算重建）。
  Future<int> add(Iterable<String> codes) async {
    final want = codes.toSet();
    if (want.isEmpty) return 0;
    final ins = await db.select(db.dimInstruments).get();
    final valid = {for (final r in ins) if (isTrackable(r)) r.code};
    final toAdd = want.where(valid.contains).toList();
    if (toAdd.isEmpty) return 0;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction(() async {
      await db.batch((b) => b.insertAll(
            db.trackedInstruments,
            [for (final c in toAdd) TrackedInstrumentsCompanion.insert(code: c, createdAt: now)],
            mode: InsertMode.insertOrIgnore,
          ));
      await invalidateCalc();
    });
    return toAdd.length;
  }

  /// 移除手动添加的追踪标的。当前持仓的标的不可移除（抛 StateError）。
  Future<int> remove(Iterable<String> codes) async {
    final want = codes.toSet();
    if (want.isEmpty) return 0;
    final held = await heldQuantities();
    final blocked = want.where(held.containsKey).toList()..sort();
    if (blocked.isNotEmpty) {
      throw StateError('当前持仓的标的不可移除：${blocked.join('、')}');
    }
    var n = 0;
    await db.transaction(() async {
      n = await (db.delete(db.trackedInstruments)..where((t) => t.code.isIn(want.toList()))).go();
      if (n > 0) await invalidateCalc();
    });
    return n;
  }

  /// 交易流水变化（导入新交易）→ 账本 L2/L3 与下游 L4–L6 全部失效并清空（下次计算从首个交易日起重建）。
  Future<void> invalidateLedgerAndCalc() async {
    await db.delete(db.factPositionDaily).go();
    await db.delete(db.factAccountDaily).go();
    await invalidateCalc();
    await (db.delete(db.calcStates)..where((t) => t.layer.isIn(const ['L2', 'L3', 'L4', 'L5', 'L6']))).go();
  }

  /// 追踪范围变化 → L4/L5/L6 物化行与水位全部失效（L2/L3 账本保留）。
  Future<void> invalidateCalc() async {
    await db.delete(db.factIndicatorDaily).go();
    await db.delete(db.factThresholdDaily).go();
    await db.delete(db.factDecisionDaily).go();
    await (db.delete(db.calcStates)..where((t) => t.layer.isIn(const ['L4', 'L5', 'L6']))).go();
  }
}