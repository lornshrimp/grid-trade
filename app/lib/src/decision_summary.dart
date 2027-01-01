// 决策结论卡与「复制委托」文本（v0.6 UX2-06 / UX2-07）。
//
// 纯函数：只根据已有字段拼一句「为什么」和一行委托文本，不做任何计算口径改动。
// 参考价沿用 `core_calc.referenceOrderPrice()`（与「盘后简报」同口径），缺价时显示「—」。

import 'package:core_calc/core_calc.dart';

import 'format.dart';

/// 结论卡的四种形态。
enum DecisionTone { buildBase, sell, buy, none }

class DecisionSummary {
  const DecisionSummary({
    required this.tone,
    required this.conclusion,
    required this.kind,
    this.code = '',
    this.name = '',
    this.qty,
    this.refPrice,
    this.orderLine,
    this.csv,
  });

  final DecisionTone tone;

  /// 一句「为什么」：为什么今天要买 / 卖 / 建底仓 / 不动。
  final String conclusion;
  final ActionKind kind;

  /// 标的代码与名称（「已按此单成交」带入记账弹窗用；旧调用方可不传）。
  final String code;
  final String name;
  final double? qty;
  final double? refPrice;

  /// 可粘贴到券商 App 的一行委托（无需动作时为 null）。
  final String? orderLine;

  /// 与上面同一笔委托的 CSV（表头 + 一行）。
  final String? csv;
}

String actionLabel(ActionKind k) => switch (k) {
      ActionKind.buy => '买入',
      ActionKind.sell => '卖出',
      ActionKind.buildBase => '建底仓',
      ActionKind.none => '无需动作',
    };

/// 组装结论卡。
DecisionSummary summarizeDecision({
  required String code,
  required String name,
  required bool buildBase,
  required double? buyQty,
  required double? sellQty,
  required double? buildBaseQty,
  required double? buildBaseAmount,
  required double? latestReturnRate,
  required double? undervalueRatio,
  required double? close,
  required double? upStep,
  required double? downStep,
  required double? basePrice,
}) {
  final kind = actionKindOf(buyQty: buyQty, sellQty: sellQty, buildBase: buildBase);
  final qty = actionQtyOf(kind: kind, buyQty: buyQty, sellQty: sellQty, buildBaseQty: buildBaseQty);
  final refPrice = referenceOrderPrice(
    kind: kind,
    close: close,
    upStep: upStep,
    downStep: downStep,
    buildBasePrice: basePrice,
  );

  final (DecisionTone tone, String conclusion) = switch (kind) {
    ActionKind.buildBase => (
        DecisionTone.buildBase,
        '现价低于建底仓价，触发首期建网格：建底仓 ${fmtQty(buildBaseQty)} 股 / ${fmtMoney(buildBaseAmount)}。',
      ),
    ActionKind.sell => (
        DecisionTone.sell,
        '持仓收益率 ${fmtPct(latestReturnRate, signed: true)} 已高于减仓阈值，减仓 ${fmtQty(sellQty)} 股。',
      ),
    ActionKind.buy => (
        DecisionTone.buy,
        '持仓收益率 ${fmtPct(latestReturnRate, signed: true)} 低于加仓阈值，加仓 ${fmtQty(buyQty)} 股'
            '${undervalueRatio == null ? '' : '；当前估值 ${fmtPct(undervalueRatio)} 分位'}。',
      ),
    ActionKind.none => (
        DecisionTone.none,
        '现价在正常网格区间内（收益率 ${fmtPct(latestReturnRate, signed: true)}），今日无需调整。',
      ),
  };

  final orderLine = kind == ActionKind.none ? null : '$code $name ${actionLabel(kind)} ${fmtQty(qty)}股 @${fmtPrice(refPrice)}';
  final csv = kind == ActionKind.none
      ? null
      : '代码,名称,方向,数量,参考价\n$code,$name,${actionLabel(kind)},${fmtQty(qty, empty: '0')},${fmtPrice(refPrice, empty: '')}';

  return DecisionSummary(
    tone: tone,
    conclusion: conclusion,
    kind: kind,
    code: code,
    name: name,
    qty: qty,
    refPrice: refPrice,
    orderLine: orderLine,
    csv: csv,
  );
}
