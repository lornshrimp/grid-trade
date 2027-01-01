/// 盘后简报的动作口径：把「已算好的决策」映射成展示用的动作类型。
///
/// 只做展示层映射，不参与任何阈值/决策计算，避免与 `decision.dart` 的口径打架。
library;

enum ActionKind {
  buy('买入'),
  sell('卖出'),
  buildBase('建底仓'),
  none('无需动作');

  const ActionKind(this.label);
  final String label;

  /// 需要用户实际下单的动作（用于摘要计数与资金缺口）。
  bool get isOrder => this == ActionKind.buy || this == ActionKind.sell || this == ActionKind.buildBase;
}

/// 判定动作类型：建底仓优先展示（同一标的当日不会再给网格买卖动作）。
///
/// 买卖量为 0 / null 且非建底仓时返回 [ActionKind.none]，简报不生成 0 股委托行。
ActionKind actionKindOf({
  double? buyQty,
  double? sellQty,
  bool buildBase = false,
}) {
  if (buildBase) return ActionKind.buildBase;
  if ((sellQty ?? 0) > 0) return ActionKind.sell;
  if ((buyQty ?? 0) > 0) return ActionKind.buy;
  return ActionKind.none;
}

/// 该动作对应的委托数量（建底仓用 [buildBaseQty]，买卖用对应委托量）。
double? actionQtyOf({
  required ActionKind kind,
  double? buyQty,
  double? sellQty,
  double? buildBaseQty,
}) {
  final q = switch (kind) {
    ActionKind.buy => buyQty,
    ActionKind.sell => sellQty,
    ActionKind.buildBase => buildBaseQty,
    ActionKind.none => null,
  };
  return (q == null || q <= 0) ? null : q;
}
