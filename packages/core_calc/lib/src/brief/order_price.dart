/// 参考委托价：把当日收盘价与「每涨/每跌」换算成可挂单的价格。
///
/// 口径（v0.4 定义，决策台/简报共用同一函数）：
/// - 卖出（减仓）：`收盘价 × (1 + 每涨)`，每涨为比例（0.05 = 5%）；
/// - 买入（加仓）：`收盘价 × (1 − 每跌)`；
/// - 建底仓：优先用决策载荷里的建底仓基准价（`basePositionPrice`），缺失时按买入口径推算；
/// - 收盘价或所需比例缺失时返回 `null`，由界面显示 `—` 并说明原因，不猜测。
library;

import 'action_kind.dart';

/// 返回参考委托价；无法确定时返回 null。
///
/// [close] 为当日原始收盘价（不是前复权价，委托按真实市价挂）；
/// [upStep] / [downStep] 为比例（`fact_decision_daily.up_step / down_step`）。
double? referenceOrderPrice({
  required ActionKind kind,
  double? close,
  double? upStep,
  double? downStep,
  double? buildBasePrice,
}) {
  if (kind == ActionKind.none) return null;
  if (buildBasePrice != null && buildBasePrice > 0 && kind == ActionKind.buildBase) {
    return buildBasePrice;
  }
  if (close == null || close <= 0) return null;
  switch (kind) {
    case ActionKind.sell:
      if (upStep == null || upStep <= 0) return null;
      return close * (1 + upStep);
    case ActionKind.buy:
    case ActionKind.buildBase:
      if (downStep == null || downStep <= 0) return null;
      return close * (1 - downStep);
    case ActionKind.none:
      return null;
  }
}

/// 委托金额 = 参考价 × 数量；建底仓优先用决策已有的金额。
double? orderAmountOf({
  required ActionKind kind,
  double? refPrice,
  double? qty,
  double? buildBaseAmount,
}) {
  if (kind == ActionKind.buildBase && buildBaseAmount != null && buildBaseAmount > 0) {
    return buildBaseAmount;
  }
  if (refPrice == null || refPrice <= 0 || qty == null || qty <= 0) return null;
  return refPrice * qty;
}

/// 资金缺口：Σ买入/建底仓金额 − 可用金额合计；≤ 0 表示资金充足（返回 0）。
double fundGap({required Iterable<double?> orderAmounts, required double? availableFunds}) {
  var total = 0.0;
  for (final a in orderAmounts) {
    if (a != null && a > 0) total += a;
  }
  if (availableFunds == null) return 0;
  final gap = total - availableFunds;
  return gap > 0 ? gap : 0;
}

/// 按金额降序（与需求 1.4「金额倒序」一致），可用金额能覆盖的前 N 只。
///
/// 只取排序后的前缀：遇到第一只装不下就停止（不跳过它去装更小的，避免「前 N 只」口径漂移）。
/// 金额未知的行视为装不下。
int coverableFirstN({required List<double?> orderAmounts, required double? availableFunds}) {
  if (availableFunds == null || availableFunds <= 0) return 0;
  final sorted = [for (final a in orderAmounts) (a != null && a > 0) ? a : null]
    ..sort((a, b) {
      if (a == null) return 1;
      if (b == null) return -1;
      return b.compareTo(a);
    });
  var left = availableFunds;
  var n = 0;
  for (final a in sorted) {
    if (a == null || a > left) break;
    left -= a;
    n++;
  }
  return n;
}
