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

  /// 用户显式忽略（列在「忽略的证券代码」里，且没有手动添加）。v1.0.6 起忽略 = 导入交易流水时整行忽略、
  /// 库里不留它的流水，因此正常情况下不会出现「被忽略又有持仓」；这里仅作兜底展示（如手动添加过的代码）。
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
  /// 忽略清单就是导入交易流水时整行忽略的那一份「忽略的证券代码」（见 [IgnoredCodesService]）：
  /// v1.0.6 起被忽略的代码在导入时就被整行剔除、旧残留也会[IgnoredCodesService.purge]清掉，
  /// 当前持仓里通常已没有它，这里的结果一般是空集；保留这个查询是兜底（例如测试里直接写库、
  /// 或数据来自未清理的旧库）。手动添加的代码仍优先——它照常取行情。
  Future<Set<String>> notQuotedCodes() async {
    final ignored = await IgnoredCodesService(db).codes();
    if (ignored.isEmpty) return <String>{};
    final held = await heldQuantities();
    final manual = await manualCodes();
    return ignored.intersection(held.keys.toSet()).difference(manual);
  }

  /// 追踪中的代码集合 = （手动添加 ∪ 当前持仓）− 被忽略且未手动添加的代码。
  ///
  /// v1.0.6 起忽略 = 导入时整行忽略、库里不留它的流水（见 [IgnoredCodesService.purge]），
  /// 所以被忽略的代码本来就不在持仓里，也就不会被追踪；手动添加优先——加进追踪池的代码即使
  /// 列在忽略清单里也照常取行情（只是它的交易流水仍然不导入）。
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

  /// 「忽略的证券代码」清单变动后的清账（v1.0.6：忽略 = 导入时整行忽略）：
  /// - 新增忽略 → 调 [IgnoredCodesService.purge] 把这些代码已入库的交易流水、账户、账本、指标/阈值/决策、
  ///   行情/复权因子、公司行为、待重算任务一并从库里清掉（不再保留持仓，组合市值与成本随之更新）；
  ///   若其中有被手动添加到追踪池的代码，清 L4–L6 水位并在下次计算重建（它照常取行情）。
  /// - 移出忽略 → 若该代码本来就在追踪范围里（手动添加；或库里恰好还有持仓），清 L4–L6 水位，等下一次计算补齐。
  ///
  /// 返回 `needRecalc`（是否需要后台重算）与 `purged`（清了什么，供界面提示）。
  Future<({bool needRecalc, IgnoredPurgeResult purged})> applyIgnoredChange({
    required Set<String> added,
    required Set<String> removed,
  }) async {
    final add = {for (final c in added) c.trim().toUpperCase()}..remove('');
    final rem = {for (final c in removed) c.trim().toUpperCase()}..remove('');
    var purged = IgnoredPurgeResult.empty;
    if (add.isNotEmpty) {
      purged = await IgnoredCodesService(db).purge(only: add);
      // 手动添加优先：仍在追踪池里的被忽略代码，L4–L6 被清了要重建（下次计算/同步行情时补）
      final manual = await manualCodes();
      if (add.any(manual.contains)) {
        await invalidateCalc();
        return (needRecalc: true, purged: purged);
      }
    }
    if (rem.isEmpty) return (needRecalc: false, purged: purged);
    // 移出忽略的代码如果本来就在追踪范围里（手动添加或仍有持仓），需要重新算指标与决策。
    final manual = await manualCodes();
    final held = await heldQuantities();
    final back = rem.where((c) => manual.contains(c) || held.containsKey(c)).toSet();
    if (back.isEmpty) return (needRecalc: false, purged: purged);
    await invalidateCalc();
    return (needRecalc: true, purged: purged);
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