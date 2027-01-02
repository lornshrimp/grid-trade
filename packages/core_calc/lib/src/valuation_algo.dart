/// 低估比例口径选择（v1.1）：`legacy`（原 Excel 三指标合成）与 `autoV2`（自动分位合成）。
library;

import 'package:core_models/core_models.dart';

import 'thresholds.dart';

/// 日常 `v2` 模式的低估比例合成口径。
///
/// 存储字符串为 `legacy` / `auto_v2`（缺省视为 [autoV2]）。`CalcMode.compat` 恒走旧口径。
enum ValuationAlgo {
  legacy,
  autoV2;

  /// 写入 `app_meta['valuation.algo_version']` 的字符串。
  String get storage => this == ValuationAlgo.autoV2 ? 'auto_v2' : 'legacy';

  /// 解析存储字符串；`legacy` 之外（含 null / 未知值）一律回落 [autoV2]。
  static ValuationAlgo parse(String? raw) {
    final s = (raw ?? '').trim().toLowerCase();
    return s == 'legacy' ? ValuationAlgo.legacy : ValuationAlgo.autoV2;
  }
}

/// 统一解析某条估值记录最终参与阈值计算的「低估比例」。
///
/// - `mode == CalcMode.compat` 或 `algo == legacy`：`lowRate ?? computeUndervalueRatio(...)`；
/// - `v2 + autoV2`：有新分位（`pePct/pbPct/divPct` 任一非 null）时优先 `computeAutoLowRate`
///   （结果非 null 即用），否则回退 `lowRate ?? computeUndervalueRatio(...)`。
///
/// 旧 manual/excel/migration 行三列新分位为 null，`auto_v2` 下也回退旧值（零回归）。
double? resolveValuationLowRate({
  required CalcMode mode,
  required ValuationAlgo algo,
  double? lowRate,
  double? pePbPct,
  double? roe,
  double? prosperity,
  double? pePct,
  double? pbPct,
  double? divPct,
  bool pbPrimary = false,
}) {
  double? legacyValue() =>
      lowRate ?? computeUndervalueRatio(pePbPct: pePbPct, roe: roe, prosperity: prosperity);
  if (mode == CalcMode.compat || algo == ValuationAlgo.legacy) return legacyValue();
  final hasAuto = pePct != null || pbPct != null || divPct != null;
  if (hasAuto) {
    final v = computeAutoLowRate(pePct: pePct, pbPct: pbPct, divPct: divPct, pbPrimary: pbPrimary);
    if (v != null) return v;
  }
  return legacyValue();
}
