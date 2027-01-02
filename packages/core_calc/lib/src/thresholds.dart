/// 估值取数与阈值引擎（L4）。
///
/// 对应 PBIX：股指估值表上的估值度量值 + 投资价格数据表上的阈值度量值。
/// 输入为某一天的指标行（[IndicatorRow]）、品种静态信息（[InstrumentInfo]）与手工录入的股指估值记录。
library;

import 'dart:math' as math;

import 'package:core_models/core_models.dart';

import 'indicators.dart';

/// 一条股指估值记录（手工录入 / Excel 导入 / 蛋卷自动分位）。
class ValuationRecord {
  const ValuationRecord({
    required this.date,
    this.lowRate,
    this.prosperity,
    this.pePbPct,
    this.pePct,
    this.pbPct,
    this.divPct,
  });

  final String date;

  /// 低估比例
  final double? lowRate;

  /// 景气度
  final double? prosperity;

  /// PE/PB 百分位（旧手工/导入口径）
  final double? pePbPct;

  /// PE(TTM) 滚动历史分位（0–1，自动估值口径）
  final double? pePct;

  /// PB 滚动历史分位（0–1，自动估值口径）
  final double? pbPct;

  /// 股息率滚动历史分位（0–1，自动估值口径，首版恒 null）
  final double? divPct;
}

/// 股指估值库：按品种投资索引（TZSY）分组，日期升序。
class ValuationStore {
  final Map<String, List<ValuationRecord>> _byIdx = {};

  void add(String investIdx, ValuationRecord r) {
    _byIdx.putIfAbsent(investIdx, () => []).add(r);
  }

  void seal() {
    for (final list in _byIdx.values) {
      list.sort((a, b) => a.date.compareTo(b.date));
    }
  }

  /// 该投资索引在 maxDate（含）之前的最新一条记录。
  ValuationRecord? latestOnOrBefore(String investIdx, String maxDate) {
    final list = _byIdx[investIdx];
    if (list == null || list.isEmpty) return null;
    var lo = 0, hi = list.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (list[mid].date.compareTo(maxDate) <= 0) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans < 0 ? null : list[ans];
  }
}

/// 品种静态信息（投资信息表一行）。
class InstrumentInfo {
  const InstrumentInfo({
    required this.investIdx,
    required this.code,
    required this.name,
    required this.type,
    required this.way,
    this.indexIdx,
    this.refRatio,
    this.isInvest = false,
    this.groupName,
    this.groupCoef = 1.0,
  });

  /// 投资索引（价格数据 / 指标的键）
  final String investIdx;
  final String code;
  final String name;

  /// 投资类型：股票 / 基金 / 指数 / 黄金 …
  final String type;

  /// 投资方式：场内 / 指数
  final String way;

  /// 指数索引（对应股指估值表的 投资索引）
  final String? indexIdx;

  /// 参考比例（CKBL）
  final double? refRatio;
  final bool isInvest;

  /// 投资分组 / 投资系数（家庭投资金额）
  final String? groupName;
  final double groupCoef;

  bool get isStock => type == '股票';
  bool get isOnExchange => way == '场内';

  /// 参考比例（CKBL）；缺失时按 0 处理（PBIX 中 `AVERAGE(参考比例)` 为 BLANK，
  /// 与数值相乘得 BLANK、参与加减视同 0，等价于 0）。
  double get ckbl => refRatio ?? 0.0;

  /// 最低交易数量：编码 68 开头 200，否则 100。
  int get minLot => code.startsWith('68') ? 200 : 100;
}

/// 估值字段选择。
enum ValuationField { lowRate, prosperity, pePbPct }

// DAX 空白值（BLANK）算术语义：加减把空白视同 0（空 + x = x）；乘法遇空白得空白；除数为空/0 得空白。
// 用可空 double 表达「空白」，保证缺失估值/指数/参考比例时仍按 PBIX 的方式继续计算。
double? _daxAdd(double? a, double? b) => a == null ? b : (b == null ? a : a + b);
double? _daxSub(double? a, double? b) => b == null ? a : (a == null ? -b : a - b);
double? _daxMul(double? a, double? b) => (a == null || b == null) ? null : a * b;
double? _daxDiv(double? a, double? b) {
  if (a == null) return null;
  if (b == null || b == 0) return null;
  return a / b;
}

/// 由「PE/PB 百分位、ROE、景气度」合成「低估比例」。
///
/// 公式来自 `家庭投资数据.xlsx → 股指估值数据` 的 F 列（原表为 Excel 公式）：
/// ```
/// ((1 − PE/PB百分位) + (ROE 非空 ? ROE/30% : 0) + (景气度 非空 ? 景气度/100 : 0))
///   / (1 + (ROE 非空 ? 1 : 0) + (景气度 非空 ? 1 : 0))
/// ```
/// 即三项（PE/PB 项权重 1、ROE 项权重 1、景气度项权重 1）对**实际录入的非空项**做平均；
/// ROE / 景气度为空时分子分母同时不计。PE/PB 百分位为空时按 Excel 语义 `1 − 空 = 1`（视同 0）。
/// 三项全空时返回 null（Excel 会得 1.0，这里视为无估值数据）。
double? computeUndervalueRatio({double? pePbPct, double? roe, double? prosperity}) {
  if (pePbPct == null && roe == null && prosperity == null) return null;
  var num = 1.0 - (pePbPct ?? 0.0);
  var den = 1.0;
  if (roe != null) {
    num += roe / 0.30;
    den += 1.0;
  }
  if (prosperity != null) {
    num += prosperity / 100.0;
    den += 1.0;
  }
  return num / den;
}

/// 由「PE 分位、PB 分位、股息率分位」合成自动低估比例 `V_auto`（v1.1）。
///
/// ```
/// scorePe  = 有效(pePct)  ? 1 − pePct : null
/// scorePb  = 有效(pbPct)  ? 1 − pbPct : null
/// scoreDiv = 有效(divPct) ? divPct   : null
/// 权重：pbPrimary=false → 0.45 / 0.35 / 0.20
///       pbPrimary=true  → 0.15 / 0.65 / 0.20
/// V_auto = Σ(有效项 w_i × score_i) / Σ(有效项 w_i)，夹 [0, 1]
/// ```
/// 有效 = 非 null、有限、且在 `[0, 1]` 内。缺失项分子分母同时剔除并自动归一
/// （`divPct=null` 时：非金融 `0.45/0.80=0.5625`、`0.35/0.80=0.4375`；金融 `0.1875`、`0.8125`）。
/// 全部无效返回 `null`。注意 `pePct = 0.0` 是合法的最低分位（得分 1.0），不等于缺失。
double? computeAutoLowRate({
  double? pePct,
  double? pbPct,
  double? divPct,
  required bool pbPrimary,
}) {
  double? valid(double? v) => (v == null || !v.isFinite || v < 0 || v > 1) ? null : v;
  final pe = valid(pePct);
  final pb = valid(pbPct);
  final dv = valid(divPct);
  final wPe = pbPrimary ? 0.15 : 0.45;
  final wPb = pbPrimary ? 0.65 : 0.35;
  const wDiv = 0.20;
  var num = 0.0;
  var den = 0.0;
  if (pe != null) {
    num += wPe * (1.0 - pe);
    den += wPe;
  }
  if (pb != null) {
    num += wPb * (1.0 - pb);
    den += wPb;
  }
  if (dv != null) {
    num += wDiv * dv;
    den += wDiv;
  }
  if (den <= 0) return null;
  return (num / den).clamp(0.0, 1.0).toDouble();
}

/// 阈值与估值合成引擎（无状态，按需调用）。
class ThresholdEngine {
  ThresholdEngine({
    required this.params,
    required this.mode,
    required this.instruments,
    required this.valuation,
    required this.indicatorOf,
    this.indexInfoKeys,
  });

  final CalcParams params;
  final CalcMode mode;
  final Map<String, InstrumentInfo> instruments;
  final ValuationStore valuation;

  /// 取某投资索引在目标日的指标行（找不到返回 null）。
  final IndicatorRow? Function(String investIdx) indicatorOf;

  /// 拥有「指数信息」记录的投资索引集合（用于判断“没有对应指数”）；null 时视为只要有该品种即存在。
  final Set<String>? indexInfoKeys;

  // -------------------------------------------------------------------------
  // 估值取数
  // -------------------------------------------------------------------------

  double? _fieldOf(ValuationRecord? r, ValuationField f) => switch (f) {
        ValuationField.lowRate => r?.lowRate,
        ValuationField.prosperity => r?.prosperity,
        ValuationField.pePbPct => r?.pePbPct,
      };

  /// 原始「最新低估比例 / 最新景气度 / 最新PE/PB百分位」（按 TZSY 取数）：
  /// 先取 TZSY 自身在 ≤maxDate 的最新记录的值；若 ≤0（或为空）则回退到其 指数索引 对应的记录。
  double? latestRaw(String tzsy, String maxDate, ValuationField f) {
    final self = _fieldOf(valuation.latestOnOrBefore(tzsy, maxDate), f);
    if (self != null && self > 0) return self;
    final index = instruments[tzsy]?.indexIdx;
    if (index == null || index.isEmpty) return self;
    return _fieldOf(valuation.latestOnOrBefore(index, maxDate), f);
  }

  /// 「最新计算股指低估比例 / 景气度 / PE/PB百分位」：
  /// 若该品种自身的最新值 >0 用它，否则取所有“投资方式=指数”的品种最新值（仅 >0）的平均；
  /// 一个都没有时返回 null（对应 DAX BLANK）。
  double? computedValuation(String investIdx, String maxDate, ValuationField f) {
    final last = latestRaw(investIdx, maxDate, f);
    if (last != null && last > 0) return last;
    final vals = <double>[];
    for (final ins in instruments.values) {
      if (ins.way != '指数') continue;
      final v = latestRaw(ins.investIdx, maxDate, f);
      if (v != null && v > 0) vals.add(v);
    }
    if (vals.isEmpty) return null;
    return vals.reduce((a, b) => a + b) / vals.length;
  }

  /// 最新计算股指低估比例（V）。
  double? computedLowRate(String investIdx, String maxDate) =>
      computedValuation(investIdx, maxDate, ValuationField.lowRate);

  /// 品种所在指数标的（投资索引 = 指数索引）的指标行。
  IndicatorRow? _indexIndicator(String? indexIdx) => indexIdx == null ? null : indicatorOf(indexIdx);

  /// 指数标的的「84日平均价格相对1年最大价格差比例 / 1年最小相对最大价格差比例」。
  double? _idxRatio(String? indexIdx) {
    final ind = _indexIndicator(indexIdx);
    if (ind == null) return null;
    final den = ind.ratio1yMinVs1yMax;
    if (den == null || den == 0) return null;
    final num = ind.ratioMa84vs1yMax;
    if (num == null) return null;
    return num / den;
  }

  // -------------------------------------------------------------------------
  // 含价格低估比例 U
  // -------------------------------------------------------------------------

  /// 含价格低估比例 U（严格按 PBIX DAX 的 BLANK 语义计算）：
  /// U = (V×4 + 指数价格分位比)/5 × (0.67×CKBL) + 自身价格位置分位比 × (1 − 0.67×CKBL)。
  ///
  /// - V（最新计算股指低估比例）缺失时为 BLANK：在加法中视同 0，不阻断计算；
  /// - 指数价格分位比（对应指数 84日/1年）在无对应指数或指数无行情时为 BLANK：加法中视同 0；
  /// - CKBL（参考比例）缺失时为 BLANK：第一项相乘得 BLANK（不参与相加），第二项系数 (1−BLANK)=1，
  ///   故 U = 自身价格位置分位比（PBIX 中原本就有 7 只持仓标的没有对应指数/参考比例，仍逐日算出决策）；
  /// - 自身价格位置分位比：股票用 7日/84日，其他（基金等）用 84日/1年，均取该品种自身指标（不是指数指标）。
  double? includePriceLowRatio(String investIdx, String maxDate) {
    final ins = instruments[investIdx];
    if (ins == null) return null;
    final ind = indicatorOf(investIdx);
    if (ind == null) return null;
    final v = computedLowRate(investIdx, maxDate);
    final idxRatio = _idxRatio(ins.indexIdx);
    final ck = ins.refRatio;
    final ckTerm = _daxMul(params.basePositionRatio, ck);
    final first = _daxMul(_daxDiv(_daxAdd(_daxMul(v, 4.0), idxRatio), 5.0), ckTerm);
    final double? num, den;
    if (ins.isStock) {
      num = ind.ratioMa7vs84Max;
      den = ind.ratio1yMinVs84Max;
    } else {
      num = ind.ratioMa84vs1yMax;
      den = ind.ratio1yMinVs1yMax;
    }
    final posRatio = _daxDiv(num, den);
    final second = _daxMul(posRatio, _daxSub(1.0, ckTerm));
    return _daxAdd(first, second);
  }

  // -------------------------------------------------------------------------
  // 止损 / 止盈 / 减仓 / 建底仓 阈值
  // -------------------------------------------------------------------------

  /// 止损阈值 = d/2 + (U−0.5)/0.5 × d/4，d = 1年移动最大收盘价降幅。
  double? stopLossThreshold(String investIdx, String maxDate) {
    final u = includePriceLowRatio(investIdx, maxDate);
    final d = indicatorOf(investIdx)?.maxCloseDrop1y;
    if (u == null || d == null) return null;
    return d / 2 + (u - 0.5) / 0.5 * d / 4;
  }

  /// 止盈阈值 = g/2 + (U−0.5)/0.5 × g/4，g = 1年移动最大收盘价涨幅。
  double? takeProfitThreshold(String investIdx, String maxDate) {
    final u = includePriceLowRatio(investIdx, maxDate);
    final g = indicatorOf(investIdx)?.maxCloseGrowth1y;
    if (u == null || g == null) return null;
    return g / 2 + (u - 0.5) / 0.5 * g / 4;
  }

  /// 基本止盈收益率差阈值 basePR = MAX( (止盈阈值/g)*base , −止盈阈值/2 )，
  /// base = −LOG10(半年移动1日平均波动率 × 10000) × (场内 3 / 其他 5) / 100。
  double? baseTakeProfitDiff(String investIdx, String maxDate) {
    final ins = instruments[investIdx];
    final ind = indicatorOf(investIdx);
    if (ins == null || ind == null) return null;
    final vol = ind.avgVol1dHalf;
    final g = ind.maxCloseGrowth1y;
    final tp = takeProfitThreshold(investIdx, maxDate);
    if (vol == null || vol <= 0 || g == null || g == 0 || tp == null) return null;
    final base = -(math.log(vol * 10000) / math.ln10) * (ins.isOnExchange ? 3 : 5) / 100;
    final basePR = (tp / g) * base;
    return math.max(basePR, -tp / 2);
  }

  /// 止盈收益率差阈值。
  ///
  /// compat：`MAX(MIN((售出后最大收益率/止盈阈值)*basePR, basePR), basePR*2)`（PBIX 原式，恒 ≥ 2×basePR）；
  /// v2：修正为 `clamp((售出后最大收益率/止盈阈值)*basePR, basePR, 2*basePR)`；无正收益记录时取 basePR。
  double? takeProfitRateDiff(String investIdx, String maxDate, {double? maxProfitAfterSell}) {
    final basePR = baseTakeProfitDiff(investIdx, maxDate);
    final tp = takeProfitThreshold(investIdx, maxDate);
    if (basePR == null || tp == null || tp == 0) return null;
    if (mode == CalcMode.compat) {
      final x = maxProfitAfterSell == null ? 0.0 : (maxProfitAfterSell / tp) * basePR;
      final m = math.min(x, basePR);
      return math.max(m, basePR * 2);
    }
    if (maxProfitAfterSell == null) return basePR;
    final x = (maxProfitAfterSell / tp) * basePR;
    return math.max(basePR, math.min(x, basePR * 2));
  }

  /// 减仓阈值 = U × (场内 0.3 / 其他 0.5)。
  double? reduceThreshold(String investIdx, String maxDate) {
    final ins = instruments[investIdx];
    final u = includePriceLowRatio(investIdx, maxDate);
    if (ins == null || u == null) return null;
    return u * (ins.isOnExchange ? params.reduceThresholdOnExchange : params.reduceThresholdOffExchange);
  }

  /// 建底仓价格阈值：−0.8 + rate × 0.8；rate = U>底仓比例 ? U : (1−底仓比例+U)/2。
  double? basePositionPriceThreshold(String investIdx, String maxDate) {
    final u = includePriceLowRatio(investIdx, maxDate);
    if (u == null) return null;
    final base = params.basePositionRatio;
    final rate = u > base ? u : (1 - base + u) / 2;
    return -0.8 + rate * 0.8;
  }

  // -------------------------------------------------------------------------
  // 建底仓三价
  // -------------------------------------------------------------------------

  /// 价格取整：ROUNDUP(x, digits)。
  static double roundUp(double x, int digits) {
    final f = math.pow(10, digits).toDouble();
    final v = x * f;
    final r = v.roundToDouble();
    final c = (v - r).abs() < 1e-9 ? r : v.ceilToDouble();
    return c / f;
  }

  int _digitsFor(InstrumentInfo ins, double price) => ins.isStock ? (price > 10 ? 0 : 1) : 2;

  /// 最近涨停价 = 最近收盘价 × 1.1。
  double? _limitUpPrice(IndicatorRow? ind) {
    final c = ind?.close;
    return c == null ? null : c * 1.1;
  }

  /// 建底仓价格（仅场内）。[buildPositionFlag] 为真（建底仓=1）时才计算。
  double? basePositionPrice(String investIdx, String maxDate, {required bool buildPositionFlag}) {
    final ins = instruments[investIdx];
    final ind = indicatorOf(investIdx);
    if (ins == null || ind == null || !buildPositionFlag || !ins.isOnExchange) return null;
    final ma120 = ind.ma120, ma84 = ind.ma84;
    if (ma120 == null || ma84 == null) return null;
    final minMa = math.min(ma120, ma84);
    final jjcyzz = basePositionPriceThreshold(investIdx, maxDate);
    if (jjcyzz == null) return null;
    final float1y = ind.low250;
    if (float1y == null) return null;
    final maxDiff = ((float1y - minMa) / minMa).abs();
    final indexIdx = ins.indexIdx;
    final indexExists = _indexIndicator(indexIdx) != null &&
        (indexInfoKeys == null || indexInfoKeys!.contains(indexIdx));
    final zjzsfcbl = indexIdx == null ? null : _indexIndicator(indexIdx)?.diff84to1y;
    final ck = ins.ckbl;
    double zjjzcbl;
    if (!indexExists || zjzsfcbl == null || zjzsfcbl * ck < 0) {
      zjjzcbl = jjcyzz * maxDiff;
    } else {
      zjjzcbl = jjcyzz * maxDiff - ck * zjzsfcbl;
    }
    final price = zjjzcbl * minMa + minMa + (ins.isStock ? params.stockBasePriceAdjust : params.fundBasePriceAdjust);
    final cap = _limitUpPrice(ind);
    final capped = (cap != null && price > cap) ? cap : price;
    return roundUp(capped, _digitsFor(ins, price));
  }

  /// 下浮建底仓价格 = ROUNDUP(min(1年最低价, 建底仓价格) + 调整, 涨停价封顶)。
  double? downBasePositionPrice(String investIdx, String maxDate,
      {required bool buildPositionFlag, double? basePrice}) {
    final ins = instruments[investIdx];
    final ind = indicatorOf(investIdx);
    if (ins == null || ind == null || !buildPositionFlag || !ins.isOnExchange) return null;
    final bp = basePrice ?? basePositionPrice(investIdx, maxDate, buildPositionFlag: buildPositionFlag);
    final low1y = ind.low250;
    if (bp == null || low1y == null) return null;
    final price = math.min(low1y, bp) + (ins.isStock ? params.stockBasePriceAdjust : params.fundBasePriceAdjust);
    final cap = _limitUpPrice(ind);
    final capped = (cap != null && price > cap) ? cap : price;
    return roundUp(capped, _digitsFor(ins, price));
  }

  /// 上浮建底仓价格：若 建底仓价格×建底仓数量 > 最近投入成本 → 28日均价；否则 建底仓价格+(建底仓价格−下浮价)；封顶并取整。
  double? upBasePositionPrice(
    String investIdx,
    String maxDate, {
    required bool buildPositionFlag,
    double? basePrice,
    double? downPrice,
    required double buildQty,
    required double? recentInvestCost,
  }) {
    final ins = instruments[investIdx];
    final ind = indicatorOf(investIdx);
    if (ins == null || ind == null || !buildPositionFlag || !ins.isOnExchange) return null;
    final bp = basePrice ?? basePositionPrice(investIdx, maxDate, buildPositionFlag: buildPositionFlag);
    if (bp == null) return null;
    final double price;
    if (recentInvestCost != null && bp * buildQty > recentInvestCost) {
      final m28 = ind.ma28;
      if (m28 == null) return null;
      price = m28;
    } else {
      final dp = downPrice ?? downBasePositionPrice(investIdx, maxDate, buildPositionFlag: buildPositionFlag, basePrice: bp);
      if (dp == null) return null;
      price = bp + (bp - dp);
    }
    final cap = _limitUpPrice(ind);
    final capped = (cap != null && price > cap) ? cap : price;
    return roundUp(capped, _digitsFor(ins, price));
  }
}