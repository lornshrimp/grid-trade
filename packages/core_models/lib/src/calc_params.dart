/// 计算参数（全部可配置；默认值 = PBIX 原值，用于 compat 对拍与 v2 日常计算）。
///
/// 说明：
///  - 窗口类参数在 [CalcMode.compat] 下按自然日 / EDATE 月（PBIX 原口径）解释，
///    在 [CalcMode.v2] 下按**交易日个数**解释（短窗 7 / 28 / 84 个交易日，长窗 120 / 250 / 500 个交易日）。
///  - 其余常量在两种口径下共用。
library;

class CalcParams {
  const CalcParams({
    this.ma7Days = 7,
    this.ma28Days = 28,
    this.ma84Days = 84,
    this.deaWindowDays = 21,
    this.halfYearDays = 120,
    this.oneYearDays = 250,
    this.twoYearDays = 500,
    this.basePositionRatio = 0.67,
    this.lossRateThreshold = -0.1,
    this.gainRateThreshold = 0.2,
    this.quantileBucket = 2,
    this.keepSpaceCoef = 1.2,
    this.invKeepSpaceCoef = 0.833,
    this.upCapMultiple = 1.15,
    this.downFloorMultiple = 0.85,
    this.breakEvenFeeRate = 0.995,
    this.stockBreakEvenAdd = 0.06,
    this.stockCostBuyMid = 0.007,
    this.stockCostSellMid = 0.008,
    this.stockCostBuySmall = 0.012,
    this.stockCostSellSmall = 0.013,
    this.stockSmallPrice = 10,
    this.fundCostBuy = 0.002,
    this.fundCostSell = 0.003,
    this.minLotDefault = 100,
    this.minLotStar = 200,
    this.defaultInvestTotal = 20000,
    this.minInvestAmount = 20000,
    this.avgPriceTimesShares = 2000,
    this.minBaseTargetShares = 2000,
    this.investAmountDivisor = 7,
    this.minStepRatio = 0.01,
    this.reduceThresholdOnExchange = 0.3,
    this.reduceThresholdOffExchange = 0.5,
    this.stockBasePriceAdjust = -0.07,
    this.fundBasePriceAdjust = -0.02,
    this.tpDiffClampLowerMultiple = 1.0,
    this.tpDiffClampUpperMultiple = 2.0,
  });

  // ---- 窗口 ----
  final int ma7Days;
  final int ma28Days;
  final int ma84Days;
  final int deaWindowDays;
  final int halfYearDays;
  final int oneYearDays;
  final int twoYearDays;

  // ---- 估值与收益阈值 ----
  final double basePositionRatio; // 底仓比例 0.67
  final double lossRateThreshold; // 收益率下跌阈值 -0.1
  final double gainRateThreshold; // 收益率上涨阈值 0.2
  final double quantileBucket; // 加减仓分位划分区间 2
  final double keepSpaceCoef; // 留出空间系数 1.2
  final double invKeepSpaceCoef; // 0.833
  final double upCapMultiple; // 上沿上限 1.15
  final double downFloorMultiple; // 下沿下限 0.85
  final double breakEvenFeeRate; // 保本费率 0.995
  final double stockBreakEvenAdd; // 股票保本加价 0.06

  // ---- 交易成本补偿 ----
  final double stockCostBuyMid; // 股票 84日均价>=10：下跌补偿 0.007
  final double stockCostSellMid; // 0.008
  final double stockCostBuySmall; // 84日均价<10：0.012
  final double stockCostSellSmall; // 0.013
  final double stockSmallPrice; // 10
  final double fundCostBuy; // 基金 0.002
  final double fundCostSell; // 基金 0.003

  // ---- 委托数量 / 资金 ----
  final int minLotDefault; // 100
  final int minLotStar; // 688 开头 200
  final double defaultInvestTotal; // 20000
  final double minInvestAmount; // 20000
  final double avgPriceTimesShares; // 半年均价 × 2000
  final double minBaseTargetShares; // 2000
  final double investAmountDivisor; // 7
  final double minStepRatio; // 每上涨/每下跌最小 1%

  // ---- 减仓阈值 ----
  final double reduceThresholdOnExchange; // 0.3
  final double reduceThresholdOffExchange; // 0.5

  // ---- 建底仓价格 ----
  final double stockBasePriceAdjust; // -0.07
  final double fundBasePriceAdjust; // -0.02

  // ---- 止盈收益率差阈值 clamp 区间（v2）----
  final double tpDiffClampLowerMultiple; // basePR × 1
  final double tpDiffClampUpperMultiple; // basePR × 2

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CalcParams) return false;
    final a = toJson();
    final b = other.toJson();
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(toJson().values);

  CalcParams copyWith({Map<String, dynamic>? patch}) => CalcParams.fromJson({
        ...toJson(),
        ...?patch,
      });

  Map<String, dynamic> toJson() => {
        'ma7Days': ma7Days,
        'ma28Days': ma28Days,
        'ma84Days': ma84Days,
        'deaWindowDays': deaWindowDays,
        'halfYearDays': halfYearDays,
        'oneYearDays': oneYearDays,
        'twoYearDays': twoYearDays,
        'basePositionRatio': basePositionRatio,
        'lossRateThreshold': lossRateThreshold,
        'gainRateThreshold': gainRateThreshold,
        'quantileBucket': quantileBucket,
        'keepSpaceCoef': keepSpaceCoef,
        'invKeepSpaceCoef': invKeepSpaceCoef,
        'upCapMultiple': upCapMultiple,
        'downFloorMultiple': downFloorMultiple,
        'breakEvenFeeRate': breakEvenFeeRate,
        'stockBreakEvenAdd': stockBreakEvenAdd,
        'stockCostBuyMid': stockCostBuyMid,
        'stockCostSellMid': stockCostSellMid,
        'stockCostBuySmall': stockCostBuySmall,
        'stockCostSellSmall': stockCostSellSmall,
        'stockSmallPrice': stockSmallPrice,
        'fundCostBuy': fundCostBuy,
        'fundCostSell': fundCostSell,
        'minLotDefault': minLotDefault,
        'minLotStar': minLotStar,
        'defaultInvestTotal': defaultInvestTotal,
        'minInvestAmount': minInvestAmount,
        'avgPriceTimesShares': avgPriceTimesShares,
        'minBaseTargetShares': minBaseTargetShares,
        'investAmountDivisor': investAmountDivisor,
        'minStepRatio': minStepRatio,
        'reduceThresholdOnExchange': reduceThresholdOnExchange,
        'reduceThresholdOffExchange': reduceThresholdOffExchange,
        'stockBasePriceAdjust': stockBasePriceAdjust,
        'fundBasePriceAdjust': fundBasePriceAdjust,
        'tpDiffClampLowerMultiple': tpDiffClampLowerMultiple,
        'tpDiffClampUpperMultiple': tpDiffClampUpperMultiple,
      };

  static double _d(dynamic v, double fallback) => v is num ? v.toDouble() : fallback;
  static int _i(dynamic v, int fallback) => v is num ? v.toInt() : fallback;

  factory CalcParams.fromJson(Map<String, dynamic> m) {
    const d = CalcParams();
    return CalcParams(
      ma7Days: _i(m['ma7Days'], d.ma7Days),
      ma28Days: _i(m['ma28Days'], d.ma28Days),
      ma84Days: _i(m['ma84Days'], d.ma84Days),
      deaWindowDays: _i(m['deaWindowDays'], d.deaWindowDays),
      halfYearDays: _i(m['halfYearDays'], d.halfYearDays),
      oneYearDays: _i(m['oneYearDays'], d.oneYearDays),
      twoYearDays: _i(m['twoYearDays'], d.twoYearDays),
      basePositionRatio: _d(m['basePositionRatio'], d.basePositionRatio),
      lossRateThreshold: _d(m['lossRateThreshold'], d.lossRateThreshold),
      gainRateThreshold: _d(m['gainRateThreshold'], d.gainRateThreshold),
      quantileBucket: _d(m['quantileBucket'], d.quantileBucket),
      keepSpaceCoef: _d(m['keepSpaceCoef'], d.keepSpaceCoef),
      invKeepSpaceCoef: _d(m['invKeepSpaceCoef'], d.invKeepSpaceCoef),
      upCapMultiple: _d(m['upCapMultiple'], d.upCapMultiple),
      downFloorMultiple: _d(m['downFloorMultiple'], d.downFloorMultiple),
      breakEvenFeeRate: _d(m['breakEvenFeeRate'], d.breakEvenFeeRate),
      stockBreakEvenAdd: _d(m['stockBreakEvenAdd'], d.stockBreakEvenAdd),
      stockCostBuyMid: _d(m['stockCostBuyMid'], d.stockCostBuyMid),
      stockCostSellMid: _d(m['stockCostSellMid'], d.stockCostSellMid),
      stockCostBuySmall: _d(m['stockCostBuySmall'], d.stockCostBuySmall),
      stockCostSellSmall: _d(m['stockCostSellSmall'], d.stockCostSellSmall),
      stockSmallPrice: _d(m['stockSmallPrice'], d.stockSmallPrice),
      fundCostBuy: _d(m['fundCostBuy'], d.fundCostBuy),
      fundCostSell: _d(m['fundCostSell'], d.fundCostSell),
      minLotDefault: _i(m['minLotDefault'], d.minLotDefault),
      minLotStar: _i(m['minLotStar'], d.minLotStar),
      defaultInvestTotal: _d(m['defaultInvestTotal'], d.defaultInvestTotal),
      minInvestAmount: _d(m['minInvestAmount'], d.minInvestAmount),
      avgPriceTimesShares: _d(m['avgPriceTimesShares'], d.avgPriceTimesShares),
      minBaseTargetShares: _d(m['minBaseTargetShares'], d.minBaseTargetShares),
      investAmountDivisor: _d(m['investAmountDivisor'], d.investAmountDivisor),
      minStepRatio: _d(m['minStepRatio'], d.minStepRatio),
      reduceThresholdOnExchange: _d(m['reduceThresholdOnExchange'], d.reduceThresholdOnExchange),
      reduceThresholdOffExchange: _d(m['reduceThresholdOffExchange'], d.reduceThresholdOffExchange),
      stockBasePriceAdjust: _d(m['stockBasePriceAdjust'], d.stockBasePriceAdjust),
      fundBasePriceAdjust: _d(m['fundBasePriceAdjust'], d.fundBasePriceAdjust),
      tpDiffClampLowerMultiple: _d(m['tpDiffClampLowerMultiple'], d.tpDiffClampLowerMultiple),
      tpDiffClampUpperMultiple: _d(m['tpDiffClampUpperMultiple'], d.tpDiffClampUpperMultiple),
    );
  }
}