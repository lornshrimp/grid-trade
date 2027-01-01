// v0.9.1 累计总收益口径自检（需求 1）：两条互相独立的路径交叉核对。
//
// - A 现金流恒等式（组合页显示口径）：
//     A1 累计总收益 = 持仓总市值 + Σ amount（全部流水，资金视角）
//     A2 已实现+分红 = 投入成本 + Σ amount（= A1 − 浮动盈亏）
// - B 账本路径：
//     B1 = Σ fact_position_daily.sell_profit（仅售出/清仓事件日的非零行，跨账户跨日期）
//     B2 = 股息净额（fact_trades.trade_class ∈ {cashDividend, dividendTax} 的 amount 合计）
//     B  = B1 + B2
// - 差额 diff = A2 − B；|diff| ≤ ¥1 判「一致」，缺少持仓记录或没有任何流水判「数据不足」。
//
// 自检**只呈现不自动改数**（DEC-003），组合页显示口径始终为 A；差额原因只列事实命中的项，不猜。

/// 口径自检结论。
enum PnlAuditConclusion {
  /// 两条路径差额绝对值 ≤ ¥1。
  consistent,

  /// 两条路径存在差额（原因见 `reasons`）。
  differs,

  /// 缺少持仓记录或没有任何交易流水，无法交叉核对。
  insufficient,
}

extension PnlAuditConclusionX on PnlAuditConclusion {
  String get label => switch (this) {
        PnlAuditConclusion.consistent => '一致',
        PnlAuditConclusion.differs => '有差额',
        PnlAuditConclusion.insufficient => '数据不足',
      };
}

/// 口径自检结果（只读快照；日期均为 `yyyy-MM-dd`）。
class PnlAudit {
  const PnlAudit({
    required this.asOf,
    required this.totalPnlIdentity,
    required this.realizedIdentity,
    required this.sellProfitSum,
    required this.sellProfitRows,
    required this.sellProfitFirstDate,
    required this.sellProfitLastDate,
    required this.dividendNet,
    required this.realizedLedger,
    required this.diff,
    required this.conclusion,
    required this.reasons,
  });

  /// 数据不足时的空结果（不抛异常）。
  const PnlAudit.insufficient(this.asOf, this.reasons)
      : totalPnlIdentity = null,
        realizedIdentity = null,
        sellProfitSum = 0,
        sellProfitRows = 0,
        sellProfitFirstDate = null,
        sellProfitLastDate = null,
        dividendNet = 0,
        realizedLedger = null,
        diff = null,
        conclusion = PnlAuditConclusion.insufficient;

  /// 核对截止日（`fact_position_daily` 最新持仓日；空库为空串）。
  final String asOf;

  /// A1 累计总收益 = 持仓总市值 + Σ amount。
  final double? totalPnlIdentity;

  /// A2 已实现+分红（显示口径）= 投入成本 + Σ amount。
  final double? realizedIdentity;

  /// B1 Σ sell_profit（账本清仓/售出周期收益）。
  final double sellProfitSum;

  /// 参与汇总的非零 `sell_profit` 行数。
  final int sellProfitRows;

  /// 非零 `sell_profit` 的最早 / 最晚日期。
  final String? sellProfitFirstDate;
  final String? sellProfitLastDate;

  /// B2 股息净额（现金股息 + 红利税，资金视角）。
  final double dividendNet;

  /// B = B1 + B2。
  final double? realizedLedger;

  /// diff = A2 − B。
  final double? diff;

  final PnlAuditConclusion conclusion;

  /// 命中的差异事实（最多 4 条；一致时为空）。
  final List<String> reasons;

  /// 是否两条路径一致。
  bool get isConsistent => conclusion == PnlAuditConclusion.consistent;

  /// 差额绝对值超过容差，或数据不足时无法判定（界面着色用）。
  bool get hasGap => conclusion == PnlAuditConclusion.differs;
}

/// 判定「一致」的容差（¥1）。
const double kPnlAuditTolerance = 1.0;

/// 原因文案里的金额格式（两位小数、千分位、带 ¥ 与正负号）。
String formatPnlAuditMoney(double v) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(2);
  final parts = s.split('.');
  final intPart = parts[0];
  final b = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) b.write(',');
    b.write(intPart[i]);
  }
  return '${neg ? '-' : ''}¥$b.${parts[1]}';
}

/// 由原始事实拼出原因清单（纯函数，便于单测；仅 `differs` 时调用）。
///
/// 规则（按事实判定，不猜；最多 4 条）：
/// 1. 股息净额非零 → 记「含股息/红利税净额 ¥x」；
/// 2. `sellProfitRows == 0` → 记「账本没有非零售出收益记录」；
/// 3. 非零 `sell_profit` 最早日期晚于最早流水日 → 记「清仓收益记录从 yyyy-mm-dd 起，早于此的清仓周期未覆盖」；
/// 4. 以上都没命中（或已命中但仍需说明）且 |diff| > 容差 → 记「差额 ¥x 可能来自送转/拆分或成本重置口径」。
List<String> buildPnlAuditReasons({
  required double diff,
  required double dividendNet,
  required int sellProfitRows,
  required String? sellProfitFirstDate,
  required String? firstTradeDate,
  double tolerance = kPnlAuditTolerance,
}) {
  final out = <String>[];
  if (dividendNet.abs() > 0.01) {
    out.add('含股息/红利税净额 ${formatPnlAuditMoney(dividendNet)}（已计入账本路径 B）');
  }
  if (sellProfitRows == 0) {
    out.add('账本没有非零售出收益记录');
  } else if (sellProfitFirstDate != null &&
      sellProfitFirstDate.isNotEmpty &&
      firstTradeDate != null &&
      firstTradeDate.isNotEmpty &&
      sellProfitFirstDate.compareTo(firstTradeDate) > 0) {
    out.add('清仓收益记录从 $sellProfitFirstDate 起，早于此的清仓周期未覆盖');
  }
  if (diff.abs() > tolerance && out.isEmpty) {
    out.add('差额 ${formatPnlAuditMoney(diff)} 可能来自送转/拆分或成本重置口径');
  }
  return out.take(4).toList();
}
