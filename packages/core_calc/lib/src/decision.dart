/// 资金分配与交易决策引擎（L5 / L6）。
///
/// 对应 PBIX 的 `家庭投资分析` / `投资总额` / `家庭投资网格` 度量值：增量收益率、年化增量收益率、
/// 上一统计日持仓收益率、上一统计日最低收益率、可用投资金额/仓位、移动平均、加仓下跌比例（每下跌）、
/// 减仓上涨比例（每上涨）、买入/卖出委托数量、建底仓及三价三量、投资金额横截面分摊、调整网格。
///
/// 本模块的 PBIX 度量值未被物化，无法机器对拍；实现以公式逐条转写 + 单测金标准保证一致。
library;

import 'dart:math' as math;

import 'package:core_models/core_models.dart';

import 'calendar.dart';
import 'ledger.dart';
import 'thresholds.dart';

/// 按品种（投资索引）聚合的账户日级时间序列。
class InstrumentHistory {
  InstrumentHistory({
    required this.dates,
    required this.balance,
    required this.investCost,
    required this.holdQty,
    required this.profitDelta,
    required this.investCostDelta,
    required this.balanceDelta,
    required this.todayPriceAvg,
    required this.buyDay,
    required this.sellDay,
  }) : _idx = {for (var i = 0; i < dates.length; i++) dates[i]: i};

  final List<String> dates;
  final List<double?> balance;
  final List<double?> investCost;
  final List<double?> holdQty;
  final List<double?> profitDelta;
  final List<double?> investCostDelta;
  final List<double?> balanceDelta;

  /// 当日各账户「今日平均交易价格」的简单均值（AVERAGEX 忽略空值）。
  final List<double?> todayPriceAvg;
  final List<bool> buyDay; // 今日买入金额>0 且 今日平均交易价格>0
  final List<bool> sellDay; // 售出成本>0 且 今日平均交易价格>0
  final Map<String, int> _idx;

  int? indexOf(String d) => _idx[d];

  /// 单一账户的账户日级行 → 序列（dailyDates 升序且与 rows 对齐）。
  static InstrumentHistory fromAccount(List<AccountDailyRow> rows) =>
      InstrumentHistory._aggregate([rows]);

  /// 无任何交易/账本记录的追踪标的（如手动添加的观测标的）：按 0 填充的序列。
  /// 对应 PBIX 中该品种在 家庭投资分析 中没有行时，余额/投入成本/持仓数量为 BLANK，
  /// 参与加法视同 0、作为除数仍为 BLANK：增量收益率/上一统计日收益率取空，可用投资金额=投资金额。
  factory InstrumentHistory.empty(List<String> dates) {
    final n = dates.length;
    return InstrumentHistory(
      dates: List<String>.from(dates),
      balance: List<double?>.filled(n, 0.0),
      investCost: List<double?>.filled(n, 0.0),
      holdQty: List<double?>.filled(n, 0.0),
      profitDelta: List<double?>.filled(n, 0.0),
      investCostDelta: List<double?>.filled(n, 0.0),
      balanceDelta: List<double?>.filled(n, 0.0),
      todayPriceAvg: List<double?>.filled(n, null),
      buyDay: List<bool>.filled(n, false),
      sellDay: List<bool>.filled(n, false),
    );
  }

  /// 多账户合并（同一投资索引）。
  static InstrumentHistory merge(List<List<AccountDailyRow>> accounts) => InstrumentHistory._aggregate(accounts);

  factory InstrumentHistory._aggregate(List<List<AccountDailyRow>> accounts) {
    final first = accounts.map((a) => a.length).fold<int>(1 << 30, math.min);
    final n = accounts.isEmpty ? 0 : first;
    final dates = n == 0 ? <String>[] : [for (final r in accounts.first) r.date];
    double? sum(int i, double? Function(AccountDailyRow) f) {
      double? s;
      for (final a in accounts) {
        final v = f(a[i]);
        if (v != null) s = (s ?? 0) + v;
      }
      return s;
    }

    final balance = <double?>[];
    final investCost = <double?>[];
    final holdQty = <double?>[];
    final profitDelta = <double?>[];
    final investCostDelta = <double?>[];
    final balanceDelta = <double?>[];
    final todayPriceAvg = <double?>[];
    final buyDay = <bool>[];
    final sellDay = <bool>[];
    for (var i = 0; i < n; i++) {
      balance.add(sum(i, (r) => r.balance));
      investCost.add(sum(i, (r) => r.investCost));
      holdQty.add(sum(i, (r) => r.holdQty));
      profitDelta.add(sum(i, (r) => r.profitDelta));
      investCostDelta.add(sum(i, (r) => r.investCostDelta));
      balanceDelta.add(sum(i, (r) => r.balanceDelta));
      // 日内交易均价：各账户当日有成交（今日均价值非空）的简单平均
      final prices = <double>[];
      var hasBuy = false, hasSell = false;
      for (final a in accounts) {
        final r = a[i];
        if (r.todayAvgPrice != null) prices.add(r.todayAvgPrice!);
        if (r.hasBuyTrade) hasBuy = true;
        if (r.hasSellTrade) hasSell = true;
      }
      todayPriceAvg.add(prices.isEmpty ? null : prices.reduce((x, y) => x + y) / prices.length);
      buyDay.add(hasBuy);
      sellDay.add(hasSell);
    }
    return InstrumentHistory(
      dates: dates,
      balance: balance,
      investCost: investCost,
      holdQty: holdQty,
      profitDelta: profitDelta,
      investCostDelta: investCostDelta,
      balanceDelta: balanceDelta,
      todayPriceAvg: todayPriceAvg,
      buyDay: buyDay,
      sellDay: sellDay,
    );
  }
}

/// 单品种某一日的决策结果。
class InstrumentAdvice {
  InstrumentAdvice({
    required this.investIdx,
    required this.date,
    this.investAmount,
    this.availableInvestAmount,
    this.availablePosition,
    this.avgAvailableAmount84,
    this.avgHoldQty28,
    this.incrementalReturn,
    this.annualizedReturn,
    this.latestReturnRate,
    this.prevStatReturnRate,
    this.prevStatMinReturnRate,
    this.addDownRatio,
    this.reduceUpRatio,
    this.buyQty,
    this.sellQty,
    this.buildBasePosition = false,
    this.buildBaseQty,
    this.downBuildQty,
    this.upBuildQty,
    this.buildBaseAmount,
    this.basePositionPrice,
    this.downBasePositionPrice,
    this.upBasePositionPrice,
    this.stopLossThreshold,
    this.takeProfitThreshold,
    this.baseTakeProfitDiff,
    this.takeProfitRateDiff,
    this.reduceThreshold,
    this.basePositionPriceThreshold,
    this.includePriceLowRatio,
    this.computedLowRate,
    this.adjustFlag,
  });

  final String investIdx;
  final String date;
  double? investAmount;
  double? availableInvestAmount;
  double? availablePosition;
  double? avgAvailableAmount84;
  double? avgHoldQty28;
  double? incrementalReturn;
  double? annualizedReturn;
  double? latestReturnRate;
  double? prevStatReturnRate;
  double? prevStatMinReturnRate;
  double? addDownRatio; // 每下跌（加仓下跌比例，负值）
  double? reduceUpRatio; // 每上涨（减仓上涨比例，正值）
  double? buyQty; // 买入委托数量
  double? sellQty; // 卖出委托数量
  bool buildBasePosition; // 建底仓
  double? buildBaseQty;
  double? downBuildQty;
  double? upBuildQty;
  double? buildBaseAmount;
  double? basePositionPrice;
  double? downBasePositionPrice;
  double? upBasePositionPrice;
  double? stopLossThreshold;
  double? takeProfitThreshold;
  double? baseTakeProfitDiff;
  double? takeProfitRateDiff;
  double? reduceThreshold;
  double? basePositionPriceThreshold;
  double? includePriceLowRatio;
  double? computedLowRate;
  int? adjustFlag; // 调整网格：1 需要调整，0 不需要
}

/// 上期网格记录（家庭投资网格表最近生效的一条）。
class GridRecord {
  const GridRecord({required this.buyQty, required this.sellQty, required this.upRatio, required this.downRatio});
  final double buyQty;
  final double sellQty;
  final double upRatio;
  final double downRatio;
}

/// 品种级前缀缓存（单趟 O(n) 构建），供 DecisionEngine 逐日 O(1) 取用。
class _HistCache {
  _HistCache(this.h) {
    final n = h.dates.length;
    cumProfit = List<double?>.filled(n, null);
    cumInvestCostDelta = List<double?>.filled(n, null);
    latestReturn = List<double?>.filled(n, null);
    lastBuyIdx = List<int?>.filled(n, null);
    lastSellIdx = List<int?>.filled(n, null);
    firstPosIdx = List<int?>.filled(n, null);
    lastPosIdx = List<int?>.filled(n, null);
    maxProfitAfterSell = List<double?>.filled(n, null);
    double? cp, cc;
    double? runMax;
    for (var i = 0; i < n; i++) {
      final pd = h.profitDelta[i];
      if (pd != null) cp = (cp ?? 0) + pd;
      cumProfit[i] = cp;
      final cd = h.investCostDelta[i];
      if (cd != null) cc = (cc ?? 0) + cd;
      cumInvestCostDelta[i] = cc;
      final b = h.balance[i], c = h.investCost[i];
      final double? lr = (b == null || c == null || c == 0) ? null : (b - c) / c;
      latestReturn[i] = lr;
      lastBuyIdx[i] = h.buyDay[i] ? i : (i > 0 ? lastBuyIdx[i - 1] : null);
      lastSellIdx[i] = h.sellDay[i] ? i : (i > 0 ? lastSellIdx[i - 1] : null);
      if (b != null && b > 0) {
        firstPosIdx[i] = i > 0 ? (firstPosIdx[i - 1] ?? i) : i;
        lastPosIdx[i] = i;
      } else {
        firstPosIdx[i] = i > 0 ? firstPosIdx[i - 1] : null;
        lastPosIdx[i] = i > 0 ? lastPosIdx[i - 1] : null;
      }
      // 售出后最近收益率(i) = 业务日期(i) < 上一售出日期(i) ? 0 : 最近持仓收益率(i)
      final ls = lastSellIdx[i];
      final double? recent = (ls != null && i < ls) ? 0.0 : lr;
      if (recent != null && (runMax == null || recent > runMax)) runMax = recent;
      maxProfitAfterSell[i] = runMax;
    }
  }

  final InstrumentHistory h;
  late final List<double?> cumProfit;
  late final List<double?> cumInvestCostDelta;
  late final List<double?> latestReturn;
  late final List<int?> lastBuyIdx;
  late final List<int?> lastSellIdx;
  late final List<int?> firstPosIdx;
  late final List<int?> lastPosIdx;
  late final List<double?> maxProfitAfterSell;

  double? maxProfitAfterSellAt(int idx) {
    final m = maxProfitAfterSell[idx];
    return (m != null && m > 0) ? m : null;
  }
}

class DecisionEngine {
  DecisionEngine({
    required this.params,
    required this.mode,
    required this.thresholds,
    required this.histories,
  });

  final CalcParams params;
  final CalcMode mode;
  final ThresholdEngine thresholds;
  final Map<String, InstrumentHistory> histories;
  final Map<String, _HistCache> _caches = {};

  _HistCache? _cache(String investIdx) {
    final h = histories[investIdx];
    if (h == null) return null;
    return _caches.putIfAbsent(investIdx, () => _HistCache(h));
  }

  // ---- 舍入（DAX ROUND 半值远离零；ROUNDUP/ROUNDDOWN 向 ±∞ 与向 0 截断）----
  static double roundAway(double x, int digits) {
    final f = math.pow(10, digits).toDouble();
    final v = x * f;
    if (v >= 0) return (v + 0.5 + 1e-9).floorToDouble() / f;
    return -((-v + 0.5 + 1e-9).floorToDouble()) / f;
  }

  static double roundUpAway(double x, int digits) {
    final f = math.pow(10, digits).toDouble();
    final v = x * f;
    final r = v.roundToDouble();
    final c = (v - r).abs() < 1e-9 ? r : (v >= 0 ? v.ceilToDouble() : v.floorToDouble());
    return c / f;
  }

  static double roundDownToward0(double x, int digits) {
    final f = math.pow(10, digits).toDouble();
    final v = x * f;
    final r = v.roundToDouble();
    final c = (v - r).abs() < 1e-9 ? r : (v >= 0 ? v.floorToDouble() : v.ceilToDouble());
    return c / f;
  }

  /// 日内窗口：mode=compat 用自然日 (d−n, d]；v2 用交易日 (idx−n, idx]。
  List<int> _windowIdxs(InstrumentHistory h, int idx, int n) {
    final out = <int>[];
    if (mode == CalcMode.v2) {
      for (var i = math.max(0, idx - n + 1); i <= idx; i++) {
        out.add(i);
      }
      return out;
    }
    // compat：日期 > d − n（自然日）
    final d = h.dates[idx];
    for (var i = idx; i >= 0; i--) {
      final days = DateUtil.diffDays(h.dates[i], d);
      if (days <= n) {
        out.add(i);
      } else {
        break;
      }
    }
    return out.reversed.toList();
  }

  // -------------------------------------------------------------------------
  // 收益率系列
  // -------------------------------------------------------------------------

  /// 最近持仓收益率(d) = (余额 − 投入成本) / 投入成本。
  double? latestReturnRate(String investIdx, int idx) {
    final c = _cache(investIdx);
    if (c == null || idx < 0 || idx >= c.h.dates.length) return null;
    return c.latestReturn[idx];
  }

  /// 增量收益率(d) = Σ收益增量 / (期初余额 + Σ投入成本增量)。
  double? incrementalReturn(String investIdx, int idx) {
    final c = _cache(investIdx);
    if (c == null || idx < 0 || idx >= c.h.dates.length) return null;
    final sy = c.cumProfit[idx];
    final cb = c.cumInvestCostDelta[idx];
    if (sy == null || cb == null || cb == 0) return null;
    return sy / cb;
  }

  /// 年化增量收益率(d) = (1+增量收益率)^(365/realDates) − 1，realDates = (最后余额>0日 +1) − 首次余额>0日（自然日）。
  double? annualizedReturn(String investIdx, int idx) {
    final c = _cache(investIdx);
    if (c == null || idx < 0 || idx >= c.h.dates.length) return null;
    final z = incrementalReturn(investIdx, idx);
    if (z == null) return null;
    final minI = c.firstPosIdx[idx], maxI = c.lastPosIdx[idx];
    if (minI == null || maxI == null) return null;
    final realDates = DateUtil.diffDays(c.h.dates[minI], c.h.dates[maxI]) + 1;
    if (realDates <= 0) return null;
    final base = 1 + z;
    if (base <= 0) return null;
    return math.pow(base, 365 / realDates) - 1;
  }

  /// 上一统计日持仓收益率：上一交易日未发生交易时取上一交易日持仓收益率，否则按上一买卖日重算。
  double? prevStatReturnRate(String investIdx, int idx) {
    final c = _cache(investIdx);
    if (c == null || idx <= 0 || idx >= c.h.dates.length) return null;
    final h = c.h;
    final lastBuy = c.lastBuyIdx[idx], lastSell = c.lastSellIdx[idx];
    final lastTradeIdx = (lastBuy == null)
        ? lastSell
        : (lastSell == null ? lastBuy : math.max(lastBuy, lastSell));
    // 最近投入成本（当日 investCost 合计）
    final curCost = h.investCost[idx];
    if (curCost == null || curCost == 0) return null;
    if (lastTradeIdx == null || (idx - 1) >= lastTradeIdx) {
      // 上一交易日（idx−1）持仓收益 / 最近投入成本
      final p = idx - 1;
      final b = h.balance[p], cc = h.investCost[p];
      if (b == null || cc == null || cc == 0) return null;
      return (b - cc) / curCost;
    }
    // 上一买卖日：均价 × 持有数量 − 投入成本
    final avg = h.todayPriceAvg[lastTradeIdx], q = h.holdQty[lastTradeIdx], cb = h.investCost[lastTradeIdx];
    if (avg == null || q == null) return null;
    final profit = avg * q - (cb ?? 0);
    return profit / curCost;
  }

  /// 上一统计日最低收益率 = MIN(上一统计日持仓收益率, 增量收益率)。
  double? prevStatMinReturnRate(String investIdx, int idx) {
    final a = prevStatReturnRate(investIdx, idx);
    final b = incrementalReturn(investIdx, idx);
    if (a == null && b == null) return null;
    if (a == null) return b;
    if (b == null) return a;
    return math.min(a, b);
  }

  // -------------------------------------------------------------------------
  // 可用投资金额 / 仓位 / 移动平均
  // -------------------------------------------------------------------------

  /// 可用投资金额(d)（是否投资="是"）。
  double? availableInvestAmount(String investIdx, int idx, double? investAmount) {
    final h = histories[investIdx];
    if (h == null || idx < 0 || idx >= h.dates.length || investAmount == null) return null;
    final c = h.investCost[idx];
    if (c == null) return null;
    final currentCB = roundAway(c, -3);
    final c0 = _cache(investIdx)!;
    final sySum = c0.cumProfit[idx];
    final currentSY = roundDownToward0(sySum ?? 0, 0);
    final totalMoney = roundAway(investAmount, -3);
    final double raw;
    if (currentSY < 0) {
      raw = math.min(totalMoney - currentCB, currentCB);
    } else {
      raw = totalMoney - currentCB + currentSY / 2;
    }
    return math.max(roundAway(raw, -3), 0);
  }

  /// 可用仓位(d) = clamp(可用投资金额 / 投资金额, 0, 1)。
  double? availablePosition(String investIdx, int idx, double? investAmount) {
    final a = availableInvestAmount(investIdx, idx, investAmount);
    if (a == null || investAmount == null || investAmount == 0) return null;
    return math.min(math.max(a / investAmount, 0), 1);
  }

  /// 84日移动平均可用投资金额(d)。
  double? avgAvailableAmount84(String investIdx, int idx, double? investAmount) {
    final h = histories[investIdx];
    if (h == null || idx < 0 || idx >= h.dates.length) return null;
    final idxs = _windowIdxs(h, idx, 84);
    final vals = <double>[];
    for (final i in idxs) {
      final v = availableInvestAmount(investIdx, i, investAmount);
      if (v != null) vals.add(v);
    }
    if (vals.isEmpty) return null;
    return vals.reduce((a, b) => a + b) / vals.length;
  }

  /// 28日移动平均持仓数量(d) = 近 28 日各日「最近持仓数量」均值。
  double? avgHoldQty28(String investIdx, int idx) {
    final h = histories[investIdx];
    if (h == null || idx < 0 || idx >= h.dates.length) return null;
    final idxs = _windowIdxs(h, idx, 28);
    final vals = <double>[];
    for (final i in idxs) {
      final v = h.holdQty[i];
      if (v != null) vals.add(v);
    }
    if (vals.isEmpty) return null;
    return vals.reduce((a, b) => a + b) / vals.length;
  }

  // -------------------------------------------------------------------------
  // 每下跌 / 每上涨
  // -------------------------------------------------------------------------

  double? _addDownRatio(String investIdx, String date, int idx, {required double? availPos}) {
    final ins = thresholds.instruments[investIdx];
    final ind = thresholds.indicatorOf(investIdx);
    if (ins == null || ind == null) return null;
    final v1 = ind.avgVol1dHalf, v7 = ind.avgVol7d2y;
    if (v1 == null || v7 == null) return null; // 有行情即有波动率；缺失说明指标本身不可用
    // 以下输入在 PBIX 中可能为 BLANK，按 DAX 语义在加减/比较中视同 0 继续计算（不再直接返回空）：
    // U 缺失 → q1 项 = 1−BLANK = 1（等价 q1=0）；2年位置比例缺失 → q2 项被 BLANK 吞掉（等价 q2=0）；
    // MACD/DIFDEA 分位缺失 → 1.5−BLANK = 1.5（等价分位 0）；收益率/可用仓位缺失 → 视同 0。
    final u = thresholds.includePriceLowRatio(investIdx, date) ?? 0.0;
    final pos2y = ind.pos2y ?? 0.0, macdPct = ind.macdPct ?? 0.0, difdeaPct = ind.difdeaPct ?? 0.0;
    final syl = prevStatMinReturnRate(investIdx, idx) ?? 0.0;
    final ma84 = ind.ma84 ?? 0.0;
    final avail = availPos ?? 0.0;
    final j = params.quantileBucket.toDouble();
    final ck = ins.ckbl;
    final stock = ins.isStock;
    final xdyz = params.lossRateThreshold, szyz = params.gainRateThreshold;
    final q1 = roundAway((u / j) / 2, 1) * 2 * j;
    final q2 = roundAway((pos2y / j) / 2, 1) * 2 * j;
    final posCoef = roundAway(avail / (1 - params.basePositionRatio), 1);
    final fPos = 2 - math.max(math.min(posCoef, 1.5), 0.5);
    final fMacd = 1.5 - roundAway((macdPct / j) / 2, 1) * 2 * j;
    final fDifdea = 1.5 - roundAway((difdeaPct / j) / 2, 1) * 2 * j;
    final double state;
    if (syl < 3 * xdyz) {
      state = 7;
    } else if (syl < 2 * xdyz) {
      state = 4;
    } else if (syl < xdyz) {
      state = 2;
    } else if (syl > szyz) {
      state = 0.5;
    } else {
      state = 1;
    }
    final adj = (v7 - v1) * (((1 - q1) * ck + q2 * (2 - ck)) / 2) * fPos * fMacd * fDifdea * state * (stock ? 1 : 0.5);
    final fee = stock ? (ma84 < params.stockSmallPrice ? params.stockCostBuySmall : params.stockCostBuyMid) : params.fundCostBuy;
    final raw = (-v1 - adj - fee) * params.keepSpaceCoef;
    return math.min(roundUpAway(raw, 2), params.minStepRatio * -1);
  }

  double? _reduceUpRatio(String investIdx, String date, int idx, {required double? availPos}) {
    final ins = thresholds.instruments[investIdx];
    final ind = thresholds.indicatorOf(investIdx);
    if (ins == null || ind == null) return null;
    final v1 = ind.avgVol1dHalf, v7 = ind.avgVol7d2y;
    if (v1 == null || v7 == null) return null;
    // 与 _addDownRatio 相同的 DAX BLANK 语义：缺失输入视同 0 参与计算。
    final u = thresholds.includePriceLowRatio(investIdx, date) ?? 0.0;
    final pos2y = ind.pos2y ?? 0.0, macdPct = ind.macdPct ?? 0.0, difdeaPct = ind.difdeaPct ?? 0.0;
    final syl = prevStatMinReturnRate(investIdx, idx) ?? 0.0;
    final ma84 = ind.ma84 ?? 0.0;
    final avail = availPos ?? 0.0;
    final j = params.quantileBucket.toDouble();
    final ck = ins.ckbl;
    final stock = ins.isStock;
    final xdyz = params.lossRateThreshold, szyz = params.gainRateThreshold;
    final q1 = roundAway((u / j) / 2, 1) * 2 * j;
    final q2 = roundAway((pos2y / j) / 2, 1) * 2 * j;
    final posCoef = roundAway(avail / (1 - params.basePositionRatio), 1);
    final fPos = math.max(math.min(posCoef, 1.5), 0.5);
    final fMacd = 0.5 + roundAway((macdPct / j) / 2, 1) * 2 * j;
    final fDifdea = 0.5 + roundAway((difdeaPct / j) / 2, 1) * 2 * j;
    final double state;
    if (syl > 3 * szyz) {
      state = 7;
    } else if (syl > 2 * szyz) {
      state = 4;
    } else if (syl > szyz) {
      state = 2;
    } else if (syl < xdyz) {
      state = 0.5;
    } else {
      state = 1;
    }
    final adj = (v7 - v1) * ((q1 * ck + (1 - q2) * (2 - ck)) / 2) * fPos * fMacd * fDifdea * state * (stock ? 1 : 0.5);
    final fee = stock ? (ma84 < params.stockSmallPrice ? params.stockCostSellSmall : params.stockCostSellMid) : params.fundCostSell;
    final raw = (v1 + adj + fee) * params.keepSpaceCoef;
    return math.max(roundUpAway(raw, 2), params.minStepRatio);
  }

  // -------------------------------------------------------------------------
  // 委托数量
  // -------------------------------------------------------------------------

  int _minLot(String investIdx) => thresholds.instruments[investIdx]?.minLot ?? params.minLotDefault;

  double? buyOrderQty(String investIdx, String date, int idx,
      {required double? investAmount, required double? addDownRatio}) {
    final ins = thresholds.instruments[investIdx];
    final ind = thresholds.indicatorOf(investIdx);
    if (ins == null || ind == null || !ins.isInvest || addDownRatio == null) return null;
    final ma84 = ind.ma84, up = ind.high500, down = ind.low500, avg2y = ind.ma500;
    if (ma84 == null || up == null || down == null || avg2y == null || ma84 == 0) return null;
    final avgAvail = avgAvailableAmount84(investIdx, idx, investAmount);
    if (avgAvail == null) return null;
    final canBuyNumer = avgAvail / ma84;
    final buyTotalMoney =
        (canBuyNumer <= 10000 ? roundAway(canBuyNumer / 1000, 0) * 1000 : roundAway(canBuyNumer / 10000, 0) * 10000) * ma84;
    final len = up - down;
    if (len == 0) return null;
    final space = len * (1 + (up - avg2y) / len);
    final buysplit = (1 - math.max(up - space, down * params.downFloorMultiple) / ma84) / -(addDownRatio * params.invKeepSpaceCoef);
    final denom = roundAway(buysplit, 0);
    double wt;
    if (denom == 0) {
      wt = 0;
    } else {
      final buyMoney = buyTotalMoney / denom;
      final buyNumer = math.max(buyMoney / ma84, 100.0);
      wt = roundAway(buyNumer, -2);
    }
    return math.max(wt, _minLot(investIdx).toDouble());
  }

  double? sellOrderQty(String investIdx, String date, int idx,
      {required double? investAmount, required double? reduceUpRatio, required double? prevMinReturnRate}) {
    final ins = thresholds.instruments[investIdx];
    final ind = thresholds.indicatorOf(investIdx);
    if (ins == null || ind == null || !ins.isInvest || reduceUpRatio == null) return null;
    // 28日均持仓量缺失（无账本记录）→ 视同 0；上一统计日最低收益率缺失（BLANK）→ 视同 0（走非负分支）。
    final haveNumber = avgHoldQty28(investIdx, idx) ?? 0.0;
    final ma84 = ind.ma84, up = ind.high500, down = ind.low500, avg2y = ind.ma500;
    if (ma84 == null || up == null || down == null || avg2y == null) return null;
    final prevMin = prevMinReturnRate ?? 0.0;
    final ownNumber =
        haveNumber <= 10000 ? roundAway(haveNumber / 1000, 0) * 1000 : roundAway(haveNumber / 10000, 0) * 10000;
    final avagePrice = roundAway(ma84, 1);
    if (avagePrice == 0) return null;
    final len = up - down;
    if (len == 0) return null;
    final space = len * (1 + (avg2y - down) / len);
    final syl = roundDownToward0(prevMin, 1);
    final jcszbl = reduceUpRatio * params.invKeepSpaceCoef;
    if (jcszbl == 0) return null;
    final double sellSplit;
    if (syl < 0) {
      sellSplit = math.max(-syl / jcszbl, 1.0) * 2;
    } else {
      sellSplit = math.max(((math.min(down + space, up * params.upCapMultiple) / avagePrice) - 1) / jcszbl, 1.0);
    }
    final denom = roundAway(sellSplit, 0);
    double wt;
    if (denom == 0) {
      wt = 0;
    } else {
      final sellNumber = roundAway(ownNumber, -3) / denom;
      wt = roundAway(sellNumber, -2);
    }
    return math.max(wt, _minLot(investIdx).toDouble());
  }

  // -------------------------------------------------------------------------
  // 投资金额（横截面分摊）
  // -------------------------------------------------------------------------

  /// 投资金额（对所有 是否投资="是" 的品种一次性计算）。
  /// [date] 为目标日；[idxOfInvestIdx] 给出各品种在目标日的下标。
  Map<String, double?> computeInvestAmounts(String date, Map<String, int> idxOfInvestIdx) {
    final items = <String, ({double v, double t2, double vol})>{};
    final ivs = thresholds.instruments.values.where((i) => i.isInvest).toList();
    for (final ins in ivs) {
      final idx = idxOfInvestIdx[ins.investIdx];
      if (idx == null) continue;
      final ind = thresholds.indicatorOf(ins.investIdx);
      if (ind == null) continue;
      // PBIX：ROUND([最新计算股指低估比例],1) 为 BLANK 时该品种第一项不参与求和（等价 0），后两项照算。
      final v = thresholds.computedLowRate(ins.investIdx, date);
      final vr = v == null ? 0.0 : roundAway(v, 1);
      final ann = annualizedReturn(ins.investIdx, idx);
      final double t2;
      if (ann == null) {
        t2 = 1.0; // ROUND(BLANK,8)=0 → (1+MIN(0,1))^3 = 1
      } else {
        final a = roundAway(ann, 8);
        final a3 = a * a * a;
        final inner = 1.0 + math.min(a3, 1.0);
        t2 = inner * inner * inner;
      }
      final volRaw = ind.avgVol7d2y;
      final vol = volRaw == null ? 0.0 : roundAway(volRaw, 2);
      items[ins.investIdx] = (v: vr, t2: t2, vol: vol);
    }
    final sumV = items.values.fold<double>(0, (s, e) => s + e.v);
    final sumT2 = items.values.fold<double>(0, (s, e) => s + e.t2);
    final sumVol = items.values.fold<double>(0, (s, e) => s + e.vol);
    final out = <String, double?>{};
    for (final ins in ivs) {
      final e = items[ins.investIdx];
      final ind = thresholds.indicatorOf(ins.investIdx);
      if (e == null || ind == null) {
        out[ins.investIdx] = null;
        continue;
      }
      final ck = ins.ckbl;
      final s1 = sumV == 0 ? 0.0 : e.v / sumV * ck;
      final s2 = sumT2 == 0 ? 0.0 : e.t2 / sumT2 * (2 - ck) * 2;
      final s3 = sumVol == 0 ? 0.0 : e.vol / sumVol * 4;
      final raw = (s1 + s2 + s3) / 7 * params.defaultInvestTotal;
      final ma120 = ind.ma120;
      final floor2 = ma120 == null ? params.minInvestAmount : ma120 * params.avgPriceTimesShares;
      final amount = math.max(math.max(raw, floor2), params.minInvestAmount.toDouble());
      final coef = ins.groupCoef > 0 ? ins.groupCoef : 1.0;
      out[ins.investIdx] = amount * coef;
    }
    return out;
  }

  // -------------------------------------------------------------------------
  // 售出后最大收益率（止盈收益率差阈值的输入）
  // -------------------------------------------------------------------------

  /// 售出后最大收益率：对 j≤idx 取「售出后最近收益率」的最大值；≤0 视为无（null）。
  /// 售出后最近收益率(j) = 业务日期(j) < 上一售出日期(j) ? 0 : 最近持仓收益率(j)。
  double? maxProfitAfterSell(String investIdx, int idx) {
    final c = _cache(investIdx);
    if (c == null || idx < 0 || idx >= c.h.dates.length) return null;
    return c.maxProfitAfterSellAt(idx);
  }

  // -------------------------------------------------------------------------
  // 单品种建议（汇总）
  // -------------------------------------------------------------------------

  /// 计算某品种在 [date]（对应序列下标 [idx]）的完整建议。
  InstrumentAdvice computeAdvice(
    String investIdx,
    String date,
    int idx, {
    double? investAmount,
    GridRecord? lastGrid,
  }) {
    final th = thresholds;
    final ins = th.instruments[investIdx];
    final advice = InstrumentAdvice(investIdx: investIdx, date: date);

    advice.computedLowRate = th.computedLowRate(investIdx, date);
    final u = th.includePriceLowRatio(investIdx, date);
    advice.includePriceLowRatio = u;
    advice.stopLossThreshold = th.stopLossThreshold(investIdx, date);
    advice.takeProfitThreshold = th.takeProfitThreshold(investIdx, date);
    advice.reduceThreshold = th.reduceThreshold(investIdx, date);
    advice.basePositionPriceThreshold = th.basePositionPriceThreshold(investIdx, date);

    final h = histories[investIdx];
    if (h != null && idx >= 0 && idx < h.dates.length) {
      advice.latestReturnRate = latestReturnRate(investIdx, idx);
      advice.incrementalReturn = incrementalReturn(investIdx, idx);
      advice.annualizedReturn = annualizedReturn(investIdx, idx);
      advice.prevStatReturnRate = prevStatReturnRate(investIdx, idx);
      advice.prevStatMinReturnRate = prevStatMinReturnRate(investIdx, idx);
    }
    if (ins == null || !ins.isInvest || investAmount == null) return advice;

    advice.investAmount = investAmount;
    advice.availableInvestAmount = availableInvestAmount(investIdx, idx, investAmount);
    advice.availablePosition = availablePosition(investIdx, idx, investAmount);
    advice.avgAvailableAmount84 = avgAvailableAmount84(investIdx, idx, investAmount);
    advice.avgHoldQty28 = avgHoldQty28(investIdx, idx);
    advice.addDownRatio = _addDownRatio(investIdx, date, idx, availPos: advice.availablePosition);
    advice.reduceUpRatio = _reduceUpRatio(investIdx, date, idx, availPos: advice.availablePosition);
    advice.buyQty = buyOrderQty(investIdx, date, idx, investAmount: investAmount, addDownRatio: advice.addDownRatio);
    advice.sellQty = sellOrderQty(investIdx, date, idx,
        investAmount: investAmount, reduceUpRatio: advice.reduceUpRatio, prevMinReturnRate: advice.prevStatMinReturnRate);
    advice.baseTakeProfitDiff = th.baseTakeProfitDiff(investIdx, date);
    advice.takeProfitRateDiff =
        th.takeProfitRateDiff(investIdx, date, maxProfitAfterSell: maxProfitAfterSell(investIdx, idx));

    // ---- 建底仓 ----
    final recentCost = (h != null && idx >= 0 && idx < h.dates.length) ? h.investCost[idx] : null;
    final roundedCost = recentCost == null ? null : roundAway(recentCost, -3);
    final buildFlag = roundedCost != null && roundedCost < investAmount * (params.basePositionRatio / 2);
    advice.buildBasePosition = buildFlag;
    if (buildFlag) {
      final minLot = _minLot(investIdx).toDouble();
      final bp = th.basePositionPrice(investIdx, date, buildPositionFlag: true);
      advice.basePositionPrice = bp;
      if (bp != null) {
        final v = th.computedLowRate(investIdx, date) ?? 0;
        final rate = math.max(params.basePositionRatio, v);
        final priceRound1 = roundAway(bp, 1);
        if (priceRound1 != 0) {
          final targetNumber = investAmount * params.basePositionRatio * rate / priceRound1;
          final hold28 = advice.avgHoldQty28 ?? 0;
          final buyNumber =
              roundUpAway((math.max(targetNumber, params.minBaseTargetShares.toDouble()) - hold28) / 4 / 500, 0) * 500;
          final qty = math.max(buyNumber, minLot);
          advice.buildBaseQty = qty;
          final dp = th.downBasePositionPrice(investIdx, date, buildPositionFlag: true, basePrice: bp);
          advice.downBasePositionPrice = dp;
          if (dp != null && dp > 0) {
            final dq = roundUpAway((qty * bp * 2 / dp) / 500, 0) * 500;
            advice.downBuildQty = math.max(dq, minLot);
          }
          final up = th.upBasePositionPrice(investIdx, date,
              buildPositionFlag: true, basePrice: bp, downPrice: dp, buildQty: qty, recentInvestCost: recentCost);
          advice.upBasePositionPrice = up;
          if (up != null && up > 0) {
            final upBuyMoney = bp * qty;
            final zjcb = recentCost ?? 0;
            final numer = upBuyMoney > zjcb ? (upBuyMoney - zjcb / 2) / up : upBuyMoney / up;
            final uq = roundUpAway(numer / 500, 0) * 500;
            advice.upBuildQty = math.max(uq, minLot);
          }
          advice.buildBaseAmount =
              bp * qty + (dp ?? 0) * (advice.downBuildQty ?? 0) + (up ?? 0) * (advice.upBuildQty ?? 0);
        }
      }
    }
    advice.adjustFlag = adjustFlag(advice, lastGrid);
    return advice;
  }

  // -------------------------------------------------------------------------
  // 调整网格
  // -------------------------------------------------------------------------

  /// 调整网格：与上期网格记录比较；买卖委托量任一不等 → 1；若两量均非 0，还要求每上涨/每下跌（2 位）一致。
  static int adjustFlag(InstrumentAdvice advice, GridRecord? last) {
    final nb = advice.buyQty, ns = advice.sellQty;
    if (last == null) {
      // 无历史网格记录：有委托量即视为需要建立网格
      return (nb != null && nb != 0) || (ns != null && ns != 0) ? 1 : 0;
    }
    final lastBuy = roundAway(last.buyQty, 0);
    final lastSell = roundAway(last.sellQty, 0);
    final buyDiff = nb == null || roundAway(nb, 0) != lastBuy;
    final sellDiff = ns == null || roundAway(ns, 0) != lastSell;
    final hasOrder = (nb != null && nb != 0) || (ns != null && ns != 0);
    if (hasOrder) {
      final upDiff = advice.reduceUpRatio == null || roundAway(advice.reduceUpRatio!, 2) != roundAway(last.upRatio, 2);
      final downDiff = advice.addDownRatio == null || roundAway(advice.addDownRatio!, 2) != roundAway(last.downRatio, 2);
      return (buyDiff || sellDiff || upDiff || downDiff) ? 1 : 0;
    }
    return (buyDiff || sellDiff) ? 1 : 0;
  }
}