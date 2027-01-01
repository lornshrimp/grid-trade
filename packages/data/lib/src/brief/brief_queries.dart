// 盘后简报查询：把某一交易日的决策 + 当日收盘价 + 追踪范围拼成「动作清单」与摘要。
//
// 只读，不改任何表；口径与决策台一致（同一批 fact_decision_daily 行、同一套追踪范围），
// 参考委托价/资金缺口等换算全部复用 core_calc 的 brief 纯函数，避免两处各算一套。

import 'dart:convert';

import 'package:core_calc/core_calc.dart';
import 'package:drift/drift.dart';

import '../calc/tracking_service.dart';
import '../database.dart';

/// 简报中的一行动作（已换算好参考价与金额，界面只负责展示/排序）。
class BriefAction {
  const BriefAction({
    required this.code,
    required this.name,
    required this.kind,
    required this.qty,
    required this.refPrice,
    required this.amount,
    required this.availableFunds,
    required this.availablePosition,
    required this.holdingQty,
    required this.note,
    required this.priceNote,
  });

  final String code;
  final String name;
  final ActionKind kind;
  final double? qty;

  /// 参考委托价（收盘价 × (1±每涨跌)，建底仓优先用决策基准价）；无法确定时为 null。
  final double? refPrice;
  final double? amount;

  /// 该标的的可用投资金额（决策表同口径）。
  final double? availableFunds;
  final double? availablePosition;

  /// 当前持仓（交易流水净数量，与决策台同口径）。
  final double holdingQty;

  /// 行备注：单笔超过可用金额等提示（不自动改数量）；无提示为 null。
  final String? note;

  /// 价格来源/缺失原因，导出与详情里直接展示，避免用户猜。
  final String priceNote;
}

/// 简报摘要：四个数字 + 资金缺口 + 覆盖能力 + 动作清单。
class BriefSummary {
  const BriefSummary({
    required this.date,
    required this.totalTracked,
    required this.coveredDecisions,
    required this.actions,
    required this.availableFunds,
    required this.orderTotal,
    required this.fundGap,
    required this.coverFirstN,
  });

  /// 决策日；没有任何决策数据时为 null（空态）。
  final String? date;

  /// 当前追踪标的数。
  final int totalTracked;

  /// 该日已有决策的追踪标的数（用于发现「部分更新」）。
  final int coveredDecisions;

  /// 需要动作的行（买入/卖出/建底仓），已排序：建底仓 → 卖出 → 买入，同类型按金额降序。
  final List<BriefAction> actions;

  /// 可用投资金额合计（Σ available_invest_amount，含全部追踪标的）。
  final double? availableFunds;

  /// 需投入金额合计（Σ 买入/建底仓金额；卖出不占资金）。
  final double orderTotal;

  /// 资金缺口（0 表示够用）。
  final double fundGap;

  /// 按金额从小到大能装进可用金额的动作行数。
  final int coverFirstN;

  int get buyCount => actions.where((a) => a.kind == ActionKind.buy).length;
  int get sellCount => actions.where((a) => a.kind == ActionKind.sell).length;
  int get buildCount => actions.where((a) => a.kind == ActionKind.buildBase).length;
  int get actionCount => actions.where((a) => a.kind != ActionKind.none).length;

  /// 合计买入金额 / 合计建底仓金额（摘要与导出脚注用，均为同一批行求和）。
  double get buyAmountTotal =>
      actions.where((a) => a.kind == ActionKind.buy).fold<double>(0, (s, a) => s + (a.amount ?? 0));
  double get buildAmountTotal =>
      actions.where((a) => a.kind == ActionKind.buildBase).fold<double>(0, (s, a) => s + (a.amount ?? 0));

  /// 资金充足时的剩余金额（可用金额 − 需投入），不足或未知时返回 null。
  double? get remainingAfterOrders {
    final f = availableFunds;
    if (f == null) return null;
    final left = f - orderTotal;
    return left >= 0 ? left : null;
  }

  bool get hasRealActions => actionCount > 0;

  bool get isEmpty => date == null || !hasRealActions;
}

class BriefQueries {
  BriefQueries(this.db, {TrackingService? tracking}) : _tracking = tracking ?? TrackingService(db);

  final AppDatabase db;
  final TrackingService _tracking;

  /// 最新决策日（MAX(fact_decision_daily.date)），无数据返回 null。
  Future<String?> latestDecisionDate() async {
    final rows = await db.customSelect(
      'SELECT MAX(date) AS d FROM fact_decision_daily',
      readsFrom: {db.factDecisionDaily},
    ).get();
    final v = rows.isEmpty ? null : rows.first.data['d'];
    return v is String && v.isNotEmpty ? v : null;
  }

  /// 可选的决策日（倒序，最多 [limit] 个；第一项即最新）。
  Future<List<String>> decisionDates({int limit = 30}) async {
    final rows = await db.customSelect(
      'SELECT DISTINCT date FROM fact_decision_daily ORDER BY date DESC LIMIT ?',
      variables: [Variable<int>(limit)],
      readsFrom: {db.factDecisionDaily},
    ).get();
    return [for (final r in rows) r.read<String>('date')];
  }

  /// 组装某日简报；[date] 为空时取最新决策日。
  /// [includeNoAction] 为 true 时把「无需动作」的追踪标的也列出来（行备注标注），默认只列有动作的。
  Future<BriefSummary> build({String? date, bool includeNoAction = false}) async {
    final d = date ?? await latestDecisionDate();
    final tracked = await _tracking.trackedCodes();
    if (d == null) {
      return BriefSummary(
        date: null,
        totalTracked: tracked.length,
        coveredDecisions: 0,
        actions: const [],
        availableFunds: null,
        orderTotal: 0,
        fundGap: 0,
        coverFirstN: 0,
      );
    }

    final decs = await (db.select(db.factDecisionDaily)..where((t) => t.date.equals(d))).get();
    final ins = await db.select(db.dimInstruments).get();
    final byCode = {for (final r in ins) r.code: r};
    final closes = await _rawCloses(d);
    final holdings = await _tracking.heldQuantities();

    final actions = <BriefAction>[];
    var covered = 0;
    double? availableFunds;
    for (final dec in decs) {
      if (!tracked.contains(dec.code)) continue;
      covered++;
      if (dec.availableInvestAmount != null) {
        availableFunds = (availableFunds ?? 0) + dec.availableInvestAmount!;
      }
      final kind = actionKindOf(
        buyQty: dec.buyOrderQty,
        sellQty: dec.sellOrderQty,
        buildBase: dec.buildBaseFlag,
      );
      if (kind == ActionKind.none && !includeNoAction) continue;
      final payload = _payload(dec.payloadJson);
      final basePrice = _num(payload['basePositionPrice']);
      final close = closes[dec.code];
      final price = referenceOrderPrice(
        kind: kind,
        close: close,
        upStep: dec.upStep,
        downStep: dec.downStep,
        buildBasePrice: basePrice,
      );
      final qty = actionQtyOf(
        kind: kind,
        buyQty: dec.buyOrderQty,
        sellQty: dec.sellOrderQty,
        buildBaseQty: dec.buildBaseQty,
      );
      final amount = orderAmountOf(
        kind: kind,
        refPrice: price,
        qty: qty,
        buildBaseAmount: dec.buildBaseAmount,
      );
      final String? note;
      if (kind == ActionKind.none) {
        note = '当日无需动作';
      } else if (amount != null && dec.availableInvestAmount != null && amount > dec.availableInvestAmount!) {
        note = '单笔超过可用金额，建议按可用金额减小数量';
      } else {
        note = null;
      }
      actions.add(BriefAction(
        code: dec.code,
        name: byCode[dec.code]?.name ?? dec.code,
        kind: kind,
        qty: qty,
        refPrice: price,
        amount: amount,
        availableFunds: dec.availableInvestAmount,
        availablePosition: dec.availablePosition,
        holdingQty: holdings[dec.code] ?? 0,
        note: note,
        priceNote: _priceNote(
          kind: kind,
          close: close,
          upStep: dec.upStep,
          downStep: dec.downStep,
          buildBasePrice: basePrice,
        ),
      ));
    }

    int kindRank(ActionKind k) => switch (k) {
          ActionKind.buildBase => 0,
          ActionKind.sell => 1,
          ActionKind.buy => 2,
          ActionKind.none => 3,
        };
    actions.sort((a, b) {
      final r = kindRank(a.kind).compareTo(kindRank(b.kind));
      if (r != 0) return r;
      final amt = (b.amount ?? 0).compareTo(a.amount ?? 0);
      return amt != 0 ? amt : a.code.compareTo(b.code);
    });

    final buyLike = [
      for (final a in actions)
        if (a.kind == ActionKind.buy || a.kind == ActionKind.buildBase) a.amount,
    ];
    final total = buyLike.fold<double>(0, (s, a) => s + (a ?? 0));
    return BriefSummary(
      date: d,
      totalTracked: tracked.length,
      coveredDecisions: covered,
      actions: actions,
      availableFunds: availableFunds,
      orderTotal: total,
      fundGap: fundGap(orderAmounts: buyLike, availableFunds: availableFunds),
      coverFirstN: coverableFirstN(orderAmounts: buyLike, availableFunds: availableFunds),
    );
  }

  Future<Map<String, double>> _rawCloses(String date) async {
    final rows = await db.customSelect(
      'SELECT code, raw_close FROM fact_quote_adj WHERE date = ?',
      variables: [Variable<String>(date)],
      readsFrom: {db.factQuoteAdj},
    ).get();
    final out = <String, double>{};
    for (final r in rows) {
      final v = r.data['raw_close'];
      if (v is num && v > 0) out[r.read<String>('code')] = v.toDouble();
    }
    return out;
  }

  static String _priceNote({
    required ActionKind kind,
    required double? close,
    required double? upStep,
    required double? downStep,
    required double? buildBasePrice,
  }) {
    if (kind == ActionKind.buildBase && buildBasePrice != null && buildBasePrice > 0) {
      return '建底仓基准价（决策载荷）';
    }
    if (close == null || close <= 0) return '缺当日收盘价，无法换算';
    final step = kind == ActionKind.sell ? upStep : downStep;
    if (step == null || step <= 0) {
      return kind == ActionKind.sell ? '缺每涨比例，无法换算' : '缺每跌比例，无法换算';
    }
    return kind == ActionKind.sell ? '收盘价 × (1+每涨)' : '收盘价 × (1−每跌)';
  }

  static Map<String, dynamic> _payload(String? s) {
    if (s == null || s.isEmpty) return const {};
    try {
      final v = jsonDecode(s);
      return v is Map<String, dynamic> ? v : const {};
    } catch (_) {
      return const {};
    }
  }

  static double? _num(Object? o) => o is num ? o.toDouble() : null;
}
