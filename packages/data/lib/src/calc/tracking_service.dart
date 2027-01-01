// 追踪标的（自选池）：用户手动添加的标的 + 当前持仓（交易流水动态推导，始终包含、不可移除）。
//
// 追踪范围是计算的品种集合：CalcPipeline 只对追踪标的（及追踪标的关联的指数）计算 L4 指标、
// L5 阈值、L6 决策；建议版本、行情同步、决策台/复盘看板也按追踪范围过滤。
// 追踪范围一旦变化，物化的 L4–L6 全部失效（清空），下次增量计算会从首个交易日重建；L2/L3 账本不受影响。

import 'package:drift/drift.dart';

import '../database.dart';
import 'ignored_codes.dart';

/// 追踪列表中的一行（界面展示用）。
class TrackedInstrumentView {
  const TrackedInstrumentView({
    required this.code,
    this.name,
    this.investType,
    this.investWay,
    required this.isHeld,
    required this.isManual,
    this.isExcluded = false,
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

  /// 用户显式忽略（列在「忽略的证券代码」里，且没有手动添加）：不取行情、不算指标与决策，
  /// 持仓与账本仍保留。
  final bool isExcluded;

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

  /// 被忽略、因此不取行情的代码 = 忽略清单 ∩ 当前持仓 − 手动添加（手动添加优先）。
  ///
  /// 忽略清单就是交割单导入时那一份「忽略的证券代码」（见 [IgnoredCodesService]），
  /// 不另存一份清单：导出阶段被忽略的代码本来就不进账本，自然不被追踪；
  /// 已进账本的代码按这份清单从追踪范围里减掉，也就不再取行情（940018 这类场外货币基金即此情形）。
  Future<Set<String>> notQuotedCodes() async {
    final ignored = await IgnoredCodesService(db).codes();
    if (ignored.isEmpty) return <String>{};
    final held = await heldQuantities();
    final manual = await manualCodes();
    return ignored.intersection(held.keys.toSet()).difference(manual);
  }

  /// 追踪中的代码集合 = （手动添加 ∪ 当前持仓）− 被忽略且未手动添加的代码。
  ///
  /// 忽略只影响「取行情 / 算指标决策」这一侧：账本 L2/L3 与持仓市值口径不变，
  /// 被忽略的标的仍是一条真实持仓。
  Future<Set<String>> trackedCodes() async {
    final held = await heldQuantities();
    final manual = await manualCodes();
    final skipped = await notQuotedCodes();
    return {...held.keys, ...manual}.difference(skipped);
  }

  /// 是否可追踪（场内基金/股票等；排除“指数”型基准标的）。
  static bool isTrackable(DimInstrument r) => (r.investType ?? '') != '指数' && (r.investWay ?? '') != '指数';

  /// 追踪列表（持仓在前，其次手动添加），附带品种名称与持仓数量。
  Future<List<TrackedInstrumentView>> list() async {
    final ins = await db.select(db.dimInstruments).get();
    final byCode = {for (final r in ins) r.code: r};
    final held = await heldQuantities();
    final manual = await manualCodes();
    final skipped = await notQuotedCodes();
    final codes = <String>{...held.keys, ...manual, ...skipped};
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
        isExcluded: skipped.contains(code),
        heldQty: held[code] ?? 0,
      ));
    }
    out.sort((a, b) {
      final c = (b.isHeld ? 1 : 0).compareTo(a.isHeld ? 1 : 0);
      if (c != 0) return c;
      final e = (a.isExcluded ? 1 : 0).compareTo(b.isExcluded ? 1 : 0);
      return e != 0 ? e : a.code.compareTo(b.code);
    });
    return out;
  }

  /// 可添加的候选：尚未追踪的可追踪标的（按代码排序）。
  /// 被忽略的代码也照常列出来 —— 手动添加优先于忽略清单，这是「想让它取行情」的出口。
  Future<List<DimInstrument>> addableCandidates() async {
    final ins = await db.select(db.dimInstruments).get();
    final tracked = await trackedCodes();
    final out = [
      for (final r in ins)
        if (!tracked.contains(r.code) && isTrackable(r)) r,
    ]..sort((a, b) => a.code.compareTo(b.code));
    return out;
  }

  /// 「忽略的证券代码」清单变动后的清账：新增忽略的删掉它的 L4–L6 行（立即生效、无需重建），
  /// 移出忽略的（重新要取行情）清 L4–L6 水位，等下一次计算补齐。
  /// 返回是否需要重算（真值 = 有代码重新纳入追踪）。
  Future<bool> applyIgnoredChange({
    required Set<String> added,
    required Set<String> removed,
  }) async {
    final add = {for (final c in added) c.trim().toUpperCase()}..remove('');
    final rem = {for (final c in removed) c.trim().toUpperCase()}..remove('');
    if (add.isNotEmpty) {
      final list = add.toList();
      await db.transaction(() async {
        await (db.delete(db.factIndicatorDaily)..where((t) => t.code.isIn(list))).go();
        await (db.delete(db.factThresholdDaily)..where((t) => t.code.isIn(list))).go();
        await (db.delete(db.factDecisionDaily)..where((t) => t.code.isIn(list))).go();
      });
    }
    if (rem.isEmpty) return false;
    // 移出忽略的代码如果本来就在追踪范围里（持仓或手动添加），需要重新算指标与决策。
    final manual = await manualCodes();
    final held = await heldQuantities();
    final back = rem.where((c) => manual.contains(c) || held.containsKey(c)).toSet();
    if (back.isEmpty) return false;
    await invalidateCalc();
    return true;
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