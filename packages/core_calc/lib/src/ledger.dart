/// 持仓账本引擎（L2 逐日持仓日志 + L3 账户日级分析）。
///
/// 两种口径：
///  - [CalcMode.compat]：严格复刻 PBIX `场内投资持仓日志` / `家庭投资分析` 的计算列 DAX（包括把
///    “数量=0 金额≠0”的股息/红利税行按金额正负混入买卖口径、自然日日历、BLANK 空值语义）。用于对拍。
///  - [CalcMode.v2]（R-14）：公司行为单独入账 —— 除息/红利税计入收益、不改数量与成本；
///    送转/拆分/份额折算只调数量、成本不变、均价重算；配股等缴款按买入；日历为交易日历、价格为前复权价。
library;

import 'package:core_models/core_models.dart';

// ---------------------------------------------------------------------------
// 输入模型
// ---------------------------------------------------------------------------

/// 一笔场内交易流水。
class TradeFlow {
  const TradeFlow({
    required this.date,
    required this.accountId,
    required this.code,
    required this.qty,
    required this.amount,
    this.remark,
    this.tradeClass = TradeClass.other,
  });

  final String date;
  final String accountId;
  final String code;

  /// 带符号股数（买入正、卖出负、公司行为行可为 0）。
  final double qty;

  /// 带符号发生金额（买入为正含费用；卖出为负净回款；股息正、红利税负）。
  final double amount;
  final String? remark;
  final TradeClass tradeClass;

  /// 现金类公司行为行：数量为 0、金额不为 0（股息 / 红利税）。
  bool get isCashCorporate => qty == 0 && amount != 0;

  /// 股份类公司行为行：金额为 0、数量不为 0（送股 / 拆分 / 份额折算）。
  bool get isShareCorporate => amount == 0 && qty != 0;
}

class PricePoint {
  const PricePoint(this.date, this.close);
  final String date;
  final double close;
}

/// 某标的的收盘价序列（升序），提供“截至某日最近一个价格”。
class PriceSeries {
  PriceSeries(List<PricePoint> points) : points = List.of(points)..sort((a, b) => a.date.compareTo(b.date));

  final List<PricePoint> points;

  /// 最近一个 日期 ≤ date 的收盘价（没有则 null）。
  double? closeAsOf(String date) {
    var lo = 0, hi = points.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (points[mid].date.compareTo(date) <= 0) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans < 0 ? null : points[ans].close;
  }
}

// ---------------------------------------------------------------------------
// 输出模型
// ---------------------------------------------------------------------------

/// L2：账户品种 × 日 的持仓日志。
class PositionLogRow {
  PositionLogRow({
    required this.date,
    required this.accountId,
    required this.code,
    this.holdQty,
    this.investCost,
    this.sellCost,
    this.sellProfit,
    this.cashIncomeNet,
    this.balance,
    this.todayBuyAmount,
    this.todayBuyQty,
    this.todaySellQty,
    this.todayAvgPrice,
    this.cycleBuyQtyBefore,
    this.cycleBuyAmountBefore,
    this.cycleSellQtyBefore,
    this.heldBefore,
    this.avgPrice,
    this.lastFlatDate,
    this.remark,
  });

  final String date;
  final String accountId;
  final String code;

  /// 持有数量（compat 下首笔非零数量流水之前为 null，对应 DAX BLANK）
  final double? holdQty;

  /// 持有数量（空按 0）
  double get holdQtyOrZero => holdQty ?? 0;

  /// 投入成本
  final double? investCost;

  /// 当日售出成本（正数）
  final double? sellCost;

  /// 当日售出收益
  final double? sellProfit;

  /// v2：当日股息/红利税净现金（compat 下为 null，股息/红利税已混入买卖口径）
  final double? cashIncomeNet;

  /// 余额 = 当日收盘价 × 持有数量
  final double? balance;

  final double? todayBuyAmount;
  final double? todayBuyQty;
  final double? todaySellQty;

  /// 今日平均交易价格
  final double? todayAvgPrice;

  // ---- 以下为过程列（计算过程表 / 对拍用）----
  final double? cycleBuyQtyBefore;
  final double? cycleBuyAmountBefore;
  final double? cycleSellQtyBefore;
  final double? heldBefore;
  final double? avgPrice;
  final String? lastFlatDate; // 上一不持仓日期（严格早于当日）
  final String? remark;
}

/// L3：账户日级分析（投入成本、余额、收益、三种增量）。
class AccountDailyRow {
  AccountDailyRow({
    required this.date,
    required this.accountId,
    required this.code,
    this.businessDate,
    this.investCost,
    this.balance,
    this.holdQty,
    this.profit,
    this.prevDate,
    this.balanceDelta,
    this.investCostDelta,
    this.profitDelta,
    this.sellTotalCost,
    this.sellTotalProfit,
    this.cashIncomeNet,
    this.todayAvgPrice,
    this.hasBuyTrade = false,
    this.hasSellTrade = false,
    this.remark,
  });

  /// 统计日期
  final String date;
  final String accountId;
  final String code;

  /// 业务日期（≤ 统计日期的最近一个账本日期）
  final String? businessDate;
  final double? investCost;
  final double? balance;
  final double? holdQty;

  /// 收益 = 余额 − 投入成本
  final double? profit;

  /// 上一统计日期
  final String? prevDate;

  /// 余额增量 / 投入成本增量 / 收益增量
  final double? balanceDelta;
  final double? investCostDelta;
  final double? profitDelta;

  /// 当日售出总成本 / 售出总收益（由持仓日志结转）
  final double? sellTotalCost;
  final double? sellTotalProfit;

  /// v2：当日股息/红利税净现金（compat 下为 null）
  final double? cashIncomeNet;

  /// 当日今日平均交易价格（来自持仓日志）
  final double? todayAvgPrice;

  /// 当日有买入成交（今日买入金额>0 且 今日平均交易价格>0）
  final bool hasBuyTrade;

  /// 当日有卖出成交（售出成本>0 且 今日平均交易价格>0）
  final bool hasSellTrade;
  final String? remark;
}

// ---------------------------------------------------------------------------
// 引擎
// ---------------------------------------------------------------------------

class LedgerEngine {
  LedgerEngine._();

  // ---- 空值算术语义（DAX：+ − 把 BLANK 当 0；× 遇 BLANK 传播 BLANK）----
  static double? _add(double? a, double? b) => (a == null && b == null) ? null : (a ?? 0) + (b ?? 0);
  static double? _sub(double? a, double? b) => (a == null && b == null) ? null : (a ?? 0) - (b ?? 0);
  static double? _mul(double? a, double? b) => (a == null || b == null) ? null : a * b;

  static const _eps = 1e-9;

  /// 生成某账户的逐日持仓日志。
  ///
  /// [dates]：账户日级序列（compat = 全自然日 [首笔交易日−1, 最后一日]；v2 = 交易日序列）。
  /// [prices]：该品种的收盘价序列。
  static List<PositionLogRow> computePositionLog({
    required String accountId,
    required String code,
    required List<TradeFlow> trades,
    required List<String> dates,
    required PriceSeries? prices,
    required CalcMode mode,
  }) {
    if (dates.isEmpty) return const [];
    final byDate = <String, List<TradeFlow>>{};
    for (final t in trades) {
      byDate.putIfAbsent(t.date, () => []).add(t);
    }
    return mode == CalcMode.compat
        ? _computeCompat(accountId, code, byDate, dates, prices)
        : _computeV2(accountId, code, byDate, dates, prices);
  }

  static List<PositionLogRow> _computeCompat(
    String accountId,
    String code,
    Map<String, List<TradeFlow>> byDate,
    List<String> dates,
    PriceSeries? prices,
  ) {
    final out = <PositionLogRow>[];
    double? holdQty; // null = 尚无任何 数量≠0 的流水（DAX BLANK）
    double? prevHold;
    var hasAnyQty = false;
    String? prevDate;
    String? lastFlatDate; // 上一个 持有数量=0 的日期（严格早于当日）
    double? cbq; // 本周期截至昨日总买入数量
    double? cba; // 本周期截至昨日总买入金额
    double? csq; // 本周期截至昨日总卖出数量
    for (var i = 0; i < dates.length; i++) {
      final d = dates[i];
      // DAX：持有数量 = BLANK 视同 0，故首笔买入前的日期也都是“不持仓日”
      if (i > 0 && (prevHold == null || prevHold == 0)) {
        lastFlatDate = prevDate;
        cbq = null;
        cba = null;
        csq = null;
      }
      final todays = byDate[d] ?? const <TradeFlow>[];
      double? buyAmt; // 今日买入金额：amount > 0
      double? sellProceeds; // −Σ amount<0
      double? buyQty; // qty > 0
      double? sellQty; // |qty<0|
      var sellQtySignedSum = 0.0;
      var hasSellAmtRow = false;
      var todayQtyDelta = 0.0;
      for (final t in todays) {
        todayQtyDelta += t.qty;
        if (t.qty != 0) hasAnyQty = true;
        if (t.amount > 0) buyAmt = (buyAmt ?? 0) + t.amount;
        if (t.amount < 0) {
          sellProceeds = (sellProceeds ?? 0) - t.amount;
          sellQtySignedSum += t.qty;
          hasSellAmtRow = true;
        }
        if (t.qty > 0) buyQty = (buyQty ?? 0) + t.qty;
        if (t.qty < 0) sellQty = (sellQty ?? 0) - t.qty;
      }
      // CONCATENATEX(..., ";") 不跳过空串：两条空备注 → ";"；单条空备注 → BLANK
      final String? remark = todays.isEmpty
          ? null
          : (() {
              final s = todays.map((t) => t.remark ?? '').join(';');
              return s.isEmpty ? null : s;
            })();

      // 持有数量（截至当日）
      if (hasAnyQty) holdQty = (prevHold ?? 0) + todayQtyDelta;

      final heldBefore = _sub(cbq, csq);
      final avgPrice = (cbq == null || cbq == 0) ? null : (cba ?? 0) / cbq;
      // 售出成本：当日无 amount<0 的行 → BLANK；有但均价 BLANK → BLANK（DAX 空值传播）
      final double? sellCostOut =
          hasSellAmtRow ? (avgPrice == null ? null : -(avgPrice * sellQtySignedSum)) : null;
      final sellProfit = _sub(sellProceeds, sellCostOut);
      final investCost = _add(_sub(_mul(avgPrice, heldBefore), sellCostOut), buyAmt);
      final close = prices?.closeAsOf(d);
      final balance = _mul(close, holdQty);
      final totalQty = (buyQty ?? 0) + (sellQty ?? 0);
      final todayAvgPrice = (totalQty > 0 && (sellCostOut != null || sellProfit != null || buyAmt != null))
          ? ((sellCostOut ?? 0) + (sellProfit ?? 0) + (buyAmt ?? 0)) / totalQty
          : null;

      out.add(PositionLogRow(
        date: d,
        accountId: accountId,
        code: code,
        holdQty: holdQty,
        investCost: investCost,
        sellCost: sellCostOut,
        sellProfit: sellProfit,
        balance: balance,
        todayBuyAmount: buyAmt,
        todayBuyQty: buyQty,
        todaySellQty: sellQty,
        todayAvgPrice: todayAvgPrice,
        cycleBuyQtyBefore: cbq,
        cycleBuyAmountBefore: cba,
        cycleSellQtyBefore: csq,
        heldBefore: heldBefore,
        avgPrice: avgPrice,
        lastFlatDate: lastFlatDate,
        remark: remark,
      ));

      // 当日流水并入“本周期截至昨日”累计（供明天使用）
      for (final t in todays) {
        if (t.qty > 0) cbq = (cbq ?? 0) + t.qty;
        if (t.amount > 0) cba = (cba ?? 0) + t.amount;
        if (t.qty < 0) csq = (csq ?? 0) - t.qty;
      }
      prevHold = holdQty;
      prevDate = d;
    }
    return out;
  }

  static List<PositionLogRow> _computeV2(
    String accountId,
    String code,
    Map<String, List<TradeFlow>> byDate,
    List<String> dates,
    PriceSeries? prices,
  ) {
    final out = <PositionLogRow>[];
    var holdQty = 0.0;
    var investCost = 0.0;
    double? avgPrice;
    String? lastFlatDate;
    for (var i = 0; i < dates.length; i++) {
      final d = dates[i];
      final todays = byDate[d] ?? const <TradeFlow>[];
      // 公司行为 → 卖出 → 买入（同日顺序固定，保证可复现）
      bool isCorp(TradeFlow t) => t.isCashCorporate || t.isShareCorporate;
      final corporates = todays.where(isCorp).toList();
      final sells = todays.where((t) => !isCorp(t) && t.qty < 0 && t.amount < 0).toList();
      final buys = todays.where((t) => !isCorp(t) && t.qty > 0 && t.amount > 0).toList();

      double? cashIncomeNet; // 股息 − 红利税
      double? sellCostOut;
      double? sellProfitOut;
      double? buyAmtOut;
      double? buyQtyOut;
      double? sellQtyOut;
      final remarks = <String>[];
      void collectRemark(TradeFlow t) {
        final r = t.remark?.trim();
        if (r != null && r.isNotEmpty) remarks.add(r);
      }

      // 1) 公司行为
      for (final t in corporates) {
        collectRemark(t);
        if (t.isCashCorporate) {
          // 除息（amount>0）/ 红利税（amount<0）：现金回款计入收益，不改数量与成本
          cashIncomeNet = (cashIncomeNet ?? 0) + t.amount;
        } else {
          // 送股/转增/拆分/折算：只调数量，成本不变（均价随持仓数重算）
          holdQty += t.qty;
        }
      }
      if (holdQty < 0) holdQty = 0;
      avgPrice = holdQty > 0 ? investCost / holdQty : null;

      // 2) 卖出（按当日除权后的均价结转成本）
      //
      // T+0 品种（黄金 / 跨境 ETF、LOF 等）允许「当日买入的份额当日卖出」：卖出数量可能超过
      // 昨日持仓。超出昨日持仓的部分 sNew 视为当日买入当日卖出，按当日买入均价结转成本；
      // 不能像旧实现那样在买入之前把 holdQty 夹到 0 —— 那会把超卖部分吞掉，此后持仓数量虚高
      // （例如空仓当天买 500 卖 200，旧实现给出 500，正确是 300）。
      final holdAtStart = holdQty; // 当日公司行为之后、买卖之前
      final buysQty = buys.fold<double>(0, (s, t) => s + t.qty);
      final buysAmt = buys.fold<double>(0, (s, t) => s + t.amount);
      final todayBuyAvg = buysQty > _eps ? buysAmt / buysQty : 0.0; // 当日买入均价（含费用）
      var oldLeft = holdAtStart > 0 ? holdAtStart : 0.0; // 仍按昨日均价结转的卖出数量
      for (final t in sells) {
        collectRemark(t);
        final s = -t.qty;
        final proceeds = -t.amount;
        final sOld = s < oldLeft ? s : oldLeft; // 来自昨日持仓
        final sNew = s - sOld; // 来自当日买入（T+0 当日买当日卖）
        oldLeft -= sOld;
        final sc = (avgPrice == null ? 0.0 : avgPrice * sOld) + todayBuyAvg * sNew;
        final sp = proceeds - sc;
        sellCostOut = (sellCostOut ?? 0) + sc;
        sellProfitOut = (sellProfitOut ?? 0) + sp;
        sellQtyOut = (sellQtyOut ?? 0) + s;
        investCost -= sc;
        holdQty -= s;
      }
      avgPrice = holdQty > 0 ? investCost / holdQty : null;

      // 3) 买入（含配股等缴款）
      for (final t in buys) {
        collectRemark(t);
        buyAmtOut = (buyAmtOut ?? 0) + t.amount;
        buyQtyOut = (buyQtyOut ?? 0) + t.qty;
        investCost += t.amount;
        holdQty += t.qty;
      }
      // 清仓（含 T+0 当日买卖后归零）：把数量 / 成本的浮点残差归零；放在买入之后，
      // 这样「当日先卖后买 / 先买后卖」都不受影响。
      if (holdQty <= _eps) {
        holdQty = 0;
        investCost = 0;
      }
      avgPrice = holdQty > 0 ? investCost / holdQty : null;

      final close = prices?.closeAsOf(d);
      final balance = close == null ? null : close * holdQty;
      final totalQty = (buyQtyOut ?? 0) + (sellQtyOut ?? 0);
      final todayAvgPrice =
          totalQty > 0 ? ((sellCostOut ?? 0) + (sellProfitOut ?? 0) + (buyAmtOut ?? 0)) / totalQty : null;

      out.add(PositionLogRow(
        date: d,
        accountId: accountId,
        code: code,
        holdQty: holdQty,
        investCost: investCost,
        sellCost: sellCostOut,
        sellProfit: sellProfitOut,
        cashIncomeNet: cashIncomeNet,
        balance: balance,
        todayBuyAmount: buyAmtOut,
        todayBuyQty: buyQtyOut,
        todaySellQty: sellQtyOut,
        todayAvgPrice: todayAvgPrice,
        avgPrice: avgPrice,
        lastFlatDate: lastFlatDate,
        remark: remarks.isEmpty ? null : remarks.join(';'),
      ));

      if (holdQty == 0) lastFlatDate = d;
    }
    return out;
  }

  /// L3：由持仓日志生成账户日级分析。
  ///
  /// [logs]：该账户的持仓日志（日期升序）。
  /// [dailyDates]：账户日级序列（升序）—— compat 下比日志序列多首日前一天；v2 与日志一致。
  static List<AccountDailyRow> computeAccountDaily({
    required String accountId,
    required String code,
    required List<PositionLogRow> logs,
    required List<String> dailyDates,
    CalcMode mode = CalcMode.v2,
  }) {
    final logByDate = {for (final r in logs) r.date: r};
    final logDates = [for (final r in logs) r.date]; // 升序
    final out = <AccountDailyRow>[];
    final n = logDates.length;
    var ptr = -1; // 满足 logDates[ptr] <= d 的最大下标
    for (final d in dailyDates) {
      while (ptr + 1 < n && logDates[ptr + 1].compareTo(d) <= 0) {
        ptr++;
      }
      final bd = ptr >= 0 ? logDates[ptr] : null;
      final cur = bd == null ? null : logByDate[bd];
      String? prevDate;
      if (ptr >= 0) {
        prevDate = logDates[ptr] == d ? (ptr - 1 >= 0 ? logDates[ptr - 1] : null) : logDates[ptr];
      }
      final prev = prevDate == null ? null : logByDate[prevDate];

      final investCost = cur?.investCost;
      final balance = cur?.balance;
      final profit = _sub(balance, investCost);
      final sellCostTotal = cur?.sellCost;
      final sellProfitTotal = cur?.sellProfit;
      final cashIncomeTotal = cur?.cashIncomeNet;
      final balanceDelta = prev == null
          ? null
          : _add(_add(_add(_sub(balance, prev.balance), sellCostTotal), sellProfitTotal), cashIncomeTotal);
      final investCostDelta = prev == null ? null : _add(_sub(investCost, prev.investCost), sellCostTotal);
      final profitDelta = _sub(balanceDelta, investCostDelta);

      out.add(AccountDailyRow(
        date: d,
        accountId: accountId,
        code: code,
        businessDate: bd,
        investCost: investCost,
        balance: balance,
        holdQty: cur?.holdQty,
        profit: profit,
        prevDate: prevDate,
        balanceDelta: balanceDelta,
        investCostDelta: investCostDelta,
        profitDelta: profitDelta,
        sellTotalCost: sellCostTotal,
        sellTotalProfit: sellProfitTotal,
        cashIncomeNet: cashIncomeTotal,
        todayAvgPrice: cur?.todayAvgPrice,
        hasBuyTrade: cur?.todayAvgPrice != null && (cur?.todayBuyAmount ?? 0) > 0,
        hasSellTrade: cur?.todayAvgPrice != null && (cur?.sellCost ?? 0) > 0,
        remark: cur?.remark,
      ));
    }
    return out;
  }
}