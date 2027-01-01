import 'dart:math' as math;

import 'package:core_calc/core_calc.dart';
import 'package:test/test.dart';

void main() {
  group('DateUtil', () {
    test('edate 月末对齐', () {
      expect(DateUtil.edate('2024-03-31', -1), '2024-02-29');
      expect(DateUtil.edate('2024-05-15', -6), '2023-11-15');
      expect(DateUtil.edate('2024-08-31', -6), '2024-02-29');
    });
    test('addDays / diffDays', () {
      expect(DateUtil.addDays('2024-02-28', 1), '2024-02-29');
      expect(DateUtil.diffDays('2024-01-01', '2024-01-31'), 30);
    });
  });

  group('IndicatorEngine 窗口口径', () {
    // 每 2 天一 bar：2024-01-01, 01-03, …, 01-19 共 10 根，收盘价 10..19，高=低=收
    final bars = [
      for (var k = 0; k < 10; k++)
        PriceBar(
          date: DateUtil.addDays('2024-01-01', 2 * k),
          open: 10.0 + k,
          high: 10.0 + k,
          low: 10.0 + k,
          close: 10.0 + k,
        ),
    ];

    test('v2 按交易日：ma7 = 最近 7 根均值', () {
      final rows = IndicatorEngine.compute(bars, mode: CalcMode.v2);
      // 第 10 根（i=9）最近 7 根收盘 13..19 → 16
      expect(rows[9].ma7, closeTo(16.0, 1e-9));
      expect(rows[9].ma84, closeTo(14.5, 1e-9)); // 84 交易日不足 → 用全部 10 根均值 (10+…+19)/10
      expect(rows[9].close, 19.0);
    });

    test('compat 按自然日：ma7 = 日期 > d−7 的 bar 均值', () {
      final rows = IndicatorEngine.compute(bars, mode: CalcMode.compat);
      // 2024-01-19 窗口 (01-12, 01-19] → 01-13/15/17/19 → 收盘 16,17,18,19 → 17.5
      expect(rows[9].ma7, closeTo(17.5, 1e-9));
    });

    test('波动率与分位', () {
      final b2 = [
        PriceBar(date: '2024-01-01', open: 10, high: 11, low: 9, close: 10),
        PriceBar(date: '2024-01-02', open: 10, high: 12, low: 8, close: 10),
      ];
      final rows = IndicatorEngine.compute(b2, mode: CalcMode.v2);
      expect(rows[1].vol1d, closeTo((12 - 8) / ((12 + 8) / 2), 1e-12));
      expect(rows[1].avgVol1dHalf, closeTo(((11 - 9) / 10 + (12 - 8) / 10) / 2, 1e-12));
      expect(rows[1].macdPct, 0.5); // macd = 0 → 分位 0.5
      expect(rows[1].pos2y, closeTo((10 - 8) / (12 - 8), 1e-12));
    });
  });

  group('账本 v2 公司行为入账', () {
    final trades = [
      TradeFlow(date: '2024-01-02', accountId: '1', code: '510300', qty: 1000, amount: 10000, tradeClass: TradeClass.buy),
      TradeFlow(date: '2024-01-03', accountId: '1', code: '510300', qty: 0, amount: 500, tradeClass: TradeClass.cashDividend),
      TradeFlow(date: '2024-01-04', accountId: '1', code: '510300', qty: 0, amount: -50, tradeClass: TradeClass.dividendTax),
      TradeFlow(date: '2024-01-05', accountId: '1', code: '510300', qty: 1000, amount: 0, tradeClass: TradeClass.shareBonus),
      TradeFlow(date: '2024-01-08', accountId: '1', code: '510300', qty: -500, amount: -3000, tradeClass: TradeClass.sell),
    ];
    final dates = ['2024-01-02', '2024-01-03', '2024-01-04', '2024-01-05', '2024-01-08'];
    final prices = PriceSeries([for (final d in dates) PricePoint(d, 10)]);

    test('除息/红利税计入收益不改数量成本；送股调数量；卖出按均价结转', () {
      final logs = LedgerEngine.computePositionLog(
        accountId: '1',
        code: '510300',
        trades: trades,
        dates: dates,
        prices: prices,
        mode: CalcMode.v2,
      );
      expect([for (final r in logs) r.holdQty], [1000, 1000, 1000, 2000, 1500]);
      expect(logs[1].investCost, closeTo(10000, 1e-9));
      expect(logs[3].investCost, closeTo(10000, 1e-9));
      expect(logs[3].avgPrice, closeTo(5, 1e-9));
      expect(logs[4].sellCost, closeTo(2500, 1e-9));
      expect(logs[4].sellProfit, closeTo(500, 1e-9));
      expect(logs[4].investCost, closeTo(7500, 1e-9));
      expect([for (final r in logs) r.balance], [10000, 10000, 10000, 20000, 15000]);
    });

    test('账户日级增量', () {
      final logs = LedgerEngine.computePositionLog(
        accountId: '1',
        code: '510300',
        trades: trades,
        dates: dates,
        prices: prices,
        mode: CalcMode.v2,
      );
      final daily = LedgerEngine.computeAccountDaily(
          accountId: '1', code: '510300', logs: logs, dailyDates: dates, mode: CalcMode.v2);
      expect(daily[0].profitDelta, isNull);
      expect(daily[1].balanceDelta, closeTo(500, 1e-9)); // 股息
      expect(daily[1].profitDelta, closeTo(500, 1e-9));
      expect(daily[2].profitDelta, closeTo(-50, 1e-9)); // 红利税
      expect(daily[3].profitDelta, closeTo(10000, 1e-9)); // 送股除权日市值跳升，不改成本
      expect(daily[4].balanceDelta, closeTo(-2000, 1e-9));
      expect(daily[4].investCostDelta, closeTo(0, 1e-9));
      expect(daily[4].profitDelta, closeTo(-2000, 1e-9));
    });
  });

  group('账本 v2 T+0 同日买卖（当日卖出可超过昨日持仓）', () {
    PriceSeries flat(List<String> dates) => PriceSeries([for (final d in dates) PricePoint(d, 10)]);

    List<PositionLogRow> run(String code, List<TradeFlow> trades, List<String> dates) => LedgerEngine.computePositionLog(
          accountId: '1',
          code: code,
          trades: trades,
          dates: dates,
          prices: flat(dates),
          mode: CalcMode.v2,
        );

    test('空仓当日买入 500 再卖出 200 → 持仓 300（旧实现会算成 500）', () {
      final logs = run('518999', [
        TradeFlow(date: '2026-02-02', accountId: '1', code: '518999', qty: 500, amount: 5000.00, tradeClass: TradeClass.buy),
        TradeFlow(date: '2026-02-02', accountId: '1', code: '518999', qty: -200, amount: -2000.00, tradeClass: TradeClass.sell),
      ], ['2026-02-02']);
      final r = logs.single;
      expect(r.holdQty, 300);
      // 超卖的 200 股按当日买入均价（5000 / 500 = 10.0）结转成本
      final buyAvg = 5000.00 / 500;
      expect(r.sellCost, closeTo(buyAvg * 200, 1e-6));
      expect(r.sellProfit, closeTo(2000.00 - buyAvg * 200, 1e-6));
      expect(r.investCost, closeTo(5000.00 - buyAvg * 200, 1e-6));
      expect(r.avgPrice, closeTo(buyAvg, 1e-9)); // 剩余 300 股成本 = 买入均价
      expect(r.balance, closeTo(3000, 1e-9));
    });

    test('底仓 600 当日卖 2800 买 2200 → 当日清零：旧仓按昨日均价、超卖部分按当日买入均价', () {
      final logs = run('510998', [
        TradeFlow(date: '2024-10-07', accountId: '1', code: '510998', qty: 600, amount: 600, tradeClass: TradeClass.buy),
        TradeFlow(date: '2024-10-08', accountId: '1', code: '510998', qty: -2800, amount: -2850, tradeClass: TradeClass.sell),
        TradeFlow(date: '2024-10-08', accountId: '1', code: '510998', qty: 2200, amount: 2332, tradeClass: TradeClass.buy),
      ], ['2024-10-07', '2024-10-08']);
      final r = logs.last;
      expect(r.holdQty, 0);
      expect(r.investCost, 0);
      final sc = 600 * 1.0 + 2200 * (2332 / 2200); // 600 + 2332
      expect(r.sellCost, closeTo(sc, 1e-6));
      expect(r.sellProfit, closeTo(2850 - sc, 1e-6));
    });

    test('部分超卖：底仓 1000@10，当日买 500@12、卖 1200@11 → 剩 300 股成本 3600（均价 12）', () {
      final logs = run('513998', [
        TradeFlow(date: '2025-01-09', accountId: '1', code: '513998', qty: 1000, amount: 10000, tradeClass: TradeClass.buy),
        TradeFlow(date: '2025-01-10', accountId: '1', code: '513998', qty: 500, amount: 6000, tradeClass: TradeClass.buy),
        TradeFlow(date: '2025-01-10', accountId: '1', code: '513998', qty: -1200, amount: -13200, tradeClass: TradeClass.sell),
      ], ['2025-01-09', '2025-01-10']);
      final r = logs.last;
      expect(r.holdQty, 300);
      expect(r.sellCost, closeTo(1000 * 10.0 + 200 * 12.0, 1e-6));
      expect(r.sellProfit, closeTo(13200 - 12400, 1e-6));
      expect(r.investCost, closeTo(3600, 1e-6));
      expect(r.avgPrice, closeTo(12, 1e-9));
    });

    test('回归：清仓（无当日买入）仍把数量与成本归零，次日再买按新成本计', () {
      final logs = run('510300', [
        TradeFlow(date: '2025-01-02', accountId: '1', code: '510300', qty: 1000, amount: 10000, tradeClass: TradeClass.buy),
        TradeFlow(date: '2025-01-03', accountId: '1', code: '510300', qty: -1000, amount: -11000, tradeClass: TradeClass.sell),
        TradeFlow(date: '2025-01-06', accountId: '1', code: '510300', qty: 300, amount: 3300, tradeClass: TradeClass.buy),
      ], ['2025-01-02', '2025-01-03', '2025-01-06']);
      expect(logs[1].holdQty, 0);
      expect(logs[1].investCost, 0);
      expect(logs[1].sellProfit, closeTo(1000, 1e-9));
      expect(logs[2].holdQty, 300);
      expect(logs[2].investCost, closeTo(3300, 1e-9));
      expect(logs[2].avgPrice, closeTo(11, 1e-9));
    });
  });

  group('阈值引擎（L4）', () {
    late ThresholdEngine th;

    InstrumentInfo ins(String idx, {required String type, String way = '场内', String? indexIdx, double ck = 1.0}) =>
        InstrumentInfo(investIdx: idx, code: '510300', name: '标的$idx', type: type, way: way, indexIdx: indexIdx, refRatio: ck);

    setUp(() {
      final instruments = {
        '100': ins('100', type: '基金', indexIdx: '200'),
        '300': InstrumentInfo(investIdx: '300', code: '000300', name: '指数', type: '指数', way: '指数', refRatio: 1),
      };
      final store = ValuationStore()
        ..add('100', const ValuationRecord(date: '2024-01-31', lowRate: 0.6));
      store.seal();
      final indexRow = IndicatorRow(date: '2024-01-31', close: 4000, ratioMa84vs1yMax: -0.10, ratio1yMinVs1yMax: -0.40, diff84to1y: 0.1);
      final row = IndicatorRow(
        date: '2024-01-31',
        close: 5.0,
        ma7: 4.5,
        ma28: 4.6,
        ma84: 4.8,
        ma120: 5.0,
        ma250: 5.2,
        ma500: 5.4,
        low250: 3.0,
        high250: 7.0,
        low500: 2.0,
        high500: 8.0,
        avgVol1dHalf: 0.00005,
        avgVol7d2y: 0.0002,
        maxCloseGrowth1y: 0.5,
        maxCloseDrop1y: -0.3,
        pos2y: 0.5,
        macdPct: 0.6,
        difdeaPct: 0.4,
        diff84to1y: 0.1,
        ratioMa84vs1yMax: -0.2,
        ratio1yMinVs1yMax: -0.5,
        ratioMa7vs84Max: -0.1,
        ratio1yMinVs84Max: -0.4,
      );
      th = ThresholdEngine(
        params: const CalcParams(),
        mode: CalcMode.v2,
        instruments: instruments,
        valuation: store,
        indicatorOf: (idx) => idx == '100' ? row : (idx == '200' ? indexRow : null),
      );
    });

    test('估值取数：自身>0 直接用；无则回退指数；再回退指数类均值', () {
      expect(th.latestRaw('100', '2024-01-31', ValuationField.lowRate), 0.6);
      expect(th.computedLowRate('100', '2024-01-31'), 0.6);
      // '300' 在股指估值里 300 自身无记录 → 回退到其指数索引(null) → self(null)
      expect(th.computedLowRate('300', '2024-01-31'), isNull);
      // 日期早于记录 → 无记录 → null
      expect(th.computedLowRate('100', '2024-01-30'), isNull);
    });

    test('含价格低估比例 U 与止损/止盈/减仓/建底仓阈值', () {
      // 第一项：估值 0.6 + 对应指数 84日/1年 = -0.10/-0.40 = 0.25；第二项：品种自身 84日/1年 = -0.2/-0.5 = 0.4
      // （PBIX 含价格低估比例第二项对基金用自身指标，不是指数指标）
      final own = (-0.2) / (-0.5);
      final u = ((0.6 * 4 + 0.25) / 5) * 0.67 + own * (1 - 0.67);
      expect(u, closeTo(0.4871, 1e-12));
      expect(th.includePriceLowRatio('100', '2024-01-31'), closeTo(u, 1e-12));
      // 止损 = d/2 + (U-0.5)/0.5 * d/4，d=-0.3
      expect(th.stopLossThreshold('100', '2024-01-31'), closeTo(-0.3 / 2 + (u - 0.5) / 0.5 * (-0.3) / 4, 1e-12));
      // 止盈 = g/2 + (U-0.5)/0.5 * g/4，g=0.5
      expect(th.takeProfitThreshold('100', '2024-01-31'), closeTo(0.5 / 2 + (u - 0.5) / 0.5 * 0.5 / 4, 1e-12));
      expect(th.reduceThreshold('100', '2024-01-31'), closeTo(u * 0.3, 1e-12));
      // 建底仓价格阈值：U<0.67 → rate=(0.33+U)/2 → -0.8+rate*0.8
      expect(th.basePositionPriceThreshold('100', '2024-01-31'), closeTo(-0.8 + ((0.33 + u) / 2) * 0.8, 1e-12));
    });

    test('基本止盈收益率差阈值与止盈收益率差阈值（compat vs v2）', () {
      final tp = th.takeProfitThreshold('100', '2024-01-31')!;
      final base = -(math.log(0.00005 * 10000) / math.ln10) * 3 / 100;
      final basePR = (tp / 0.5) * base;
      expect(th.baseTakeProfitDiff('100', '2024-01-31'), closeTo(basePR, 1e-12));
      final compat = ThresholdEngine(
        params: const CalcParams(),
        mode: CalcMode.compat,
        instruments: th.instruments,
        valuation: th.valuation,
        indicatorOf: th.indicatorOf,
      );
      // compat 原式 MAX(MIN(x, basePR), 2*basePR) 恒为 2*basePR
      expect(compat.takeProfitRateDiff('100', '2024-01-31', maxProfitAfterSell: 1.0), closeTo(2 * basePR, 1e-12));
      expect(compat.takeProfitRateDiff('100', '2024-01-31'), closeTo(2 * basePR, 1e-12));
      // v2 clamp(x, basePR, 2*basePR)
      final x = (1.0 / tp) * basePR;
      expect(th.takeProfitRateDiff('100', '2024-01-31', maxProfitAfterSell: 1.0),
          closeTo(math.max(basePR, math.min(x, 2 * basePR)), 1e-12));
      expect(th.takeProfitRateDiff('100', '2024-01-31', maxProfitAfterSell: 0.1), closeTo(basePR, 1e-12));
      expect(th.takeProfitRateDiff('100', '2024-01-31'), closeTo(basePR, 1e-12));
    });

    test('建底仓三价（四舍五入到 0.01，涨停价封顶）', () {
      // maxDiff = |(3.0-4.8)/4.8| = 0.375；阈值 = jj；diff84to1y(index)=0.1>0 → ZJJZCBL = jj*0.375 - 1*0.1
      final jj = th.basePositionPriceThreshold('100', '2024-01-31')!;
      final zjj = jj * 0.375 - 0.1;
      final raw = zjj * 4.8 + 4.8 - 0.02;
      final expected = ThresholdEngine.roundUp(raw, 2);
      final bp = th.basePositionPrice('100', '2024-01-31', buildPositionFlag: true);
      expect(bp, closeTo(expected, 1e-9));
      final bpv = bp!;
      // 下浮价 = ROUNDUP(min(low250=3.0, bp) - 0.02, 2) = 2.98
      expect(th.downBasePositionPrice('100', '2024-01-31', buildPositionFlag: true, basePrice: bp), closeTo(2.98, 1e-9));
      // 上浮价：bp*qty > 成本 → ma28=4.6
      expect(
          th.upBasePositionPrice('100', '2024-01-31',
              buildPositionFlag: true, basePrice: bp, downPrice: 2.98, buildQty: 1000, recentInvestCost: 1000),
          closeTo(4.6, 1e-9));
      // 否则 = bp + (bp − 下浮价)
      expect(
          th.upBasePositionPrice('100', '2024-01-31',
              buildPositionFlag: true, basePrice: bp, downPrice: 2.98, buildQty: 1000, recentInvestCost: 1e9),
          closeTo(ThresholdEngine.roundUp(bpv + (bpv - 2.98), 2), 1e-9));
    });
  });

  group('缺失估值/对应指数/参考比例时按 PBIX BLANK 语义继续计算', () {
    IndicatorRow row({
      double? ratioMa7vs84Max = -0.1,
      double? ratio1yMinVs84Max = -0.4,
      double? ratioMa84vs1yMax = -0.2,
      double? ratio1yMinVs1yMax = -0.5,
      double? pos2y = 0.5,
    }) =>
        IndicatorRow(
          date: '2024-01-31',
          close: 10.0,
          ma7: 9.8,
          ma28: 9.7,
          ma84: 10.0,
          ma120: 10.2,
          ma250: 10.4,
          ma500: 10.6,
          high84: 11.0,
          low250: 6.0,
          high250: 14.0,
          low500: 5.0,
          high500: 16.0,
          avgVol1dHalf: 0.02,
          avgVol7d2y: 0.025,
          maxCloseGrowth1y: 0.4,
          maxCloseDrop1y: -0.3,
          pos2y: pos2y,
          macdPct: 0.5,
          difdeaPct: 0.5,
          diff84to1y: 0.05,
          ratioMa84vs1yMax: ratioMa84vs1yMax,
          ratio1yMinVs1yMax: ratio1yMinVs1yMax,
          ratioMa7vs84Max: ratioMa7vs84Max,
          ratio1yMinVs84Max: ratio1yMinVs84Max,
        );

    InstrumentInfo stock({String idx = '600000', String? indexIdx, double? ck}) => InstrumentInfo(
          investIdx: idx,
          code: idx,
          name: '标的$idx',
          type: '股票',
          way: '场内',
          indexIdx: indexIdx,
          refRatio: ck,
          isInvest: true,
        );

    test('无对应指数、无参考比例、无任何估值：U = 自身价格位置分位，阈值照算', () {
      final r = row();
      final th = ThresholdEngine(
        params: const CalcParams(),
        mode: CalcMode.v2,
        instruments: {'600000': stock()},
        valuation: ValuationStore()..seal(),
        indicatorOf: (idx) => idx == '600000' ? r : null,
      );
      // 自身 7日/84日 = -0.1 / -0.4 = 0.25；CKBL 缺失按 0，第一项为 BLANK（不参与相加）
      expect(th.computedLowRate('600000', '2024-01-31'), isNull);
      expect(th.includePriceLowRatio('600000', '2024-01-31'), closeTo(0.25, 1e-12));
      const u = 0.25;
      expect(th.stopLossThreshold('600000', '2024-01-31'), closeTo(-0.3 / 2 + (u - 0.5) / 0.5 * (-0.3) / 4, 1e-12));
      expect(th.takeProfitThreshold('600000', '2024-01-31'), closeTo(0.4 / 2 + (u - 0.5) / 0.5 * 0.4 / 4, 1e-12));
      expect(th.reduceThreshold('600000', '2024-01-31'), closeTo(u * 0.3, 1e-12));
      expect(th.basePositionPriceThreshold('600000', '2024-01-31'), isNotNull);
      expect(th.baseTakeProfitDiff('600000', '2024-01-31'), isNotNull);
    });

    test('无指数但有参考比例：估值缺失时第一项不参与，估值存在时按 (V×4)/5 计', () {
      final r = row();
      final thNoVal = ThresholdEngine(
        params: const CalcParams(),
        mode: CalcMode.v2,
        instruments: {'600000': stock(ck: 0.95)},
        valuation: ValuationStore()..seal(),
        indicatorOf: (idx) => idx == '600000' ? r : null,
      );
      expect(thNoVal.includePriceLowRatio('600000', '2024-01-31'), closeTo(0.25 * (1 - 0.67 * 0.95), 1e-12));

      final store = ValuationStore()..add('600000', const ValuationRecord(date: '2024-01-31', lowRate: 0.6));
      store.seal();
      final thVal = ThresholdEngine(
        params: const CalcParams(),
        mode: CalcMode.v2,
        instruments: {'600000': stock(ck: 0.95)},
        valuation: store,
        indicatorOf: (idx) => idx == '600000' ? r : null,
      );
      final expected = (0.6 * 4 / 5) * (0.67 * 0.95) + 0.25 * (1 - 0.67 * 0.95);
      expect(thVal.includePriceLowRatio('600000', '2024-01-31'), closeTo(expected, 1e-12));
    });

    test('估值回退指数类均值只统计 >0 的值', () {
      final store = ValuationStore()
        ..add('300A', const ValuationRecord(date: '2024-01-31', lowRate: 0.8))
        ..add('300B', const ValuationRecord(date: '2024-01-31', lowRate: 0.0));
      store.seal();
      final ins = {
        '300A': const InstrumentInfo(investIdx: '300A', code: '300A', name: '指数A', type: '指数', way: '指数', indexIdx: '300A'),
        '300B': const InstrumentInfo(investIdx: '300B', code: '300B', name: '指数B', type: '指数', way: '指数', indexIdx: '300B'),
        '600000': stock(),
      };
      final th = ThresholdEngine(
        params: const CalcParams(),
        mode: CalcMode.v2,
        instruments: ins,
        valuation: store,
        indicatorOf: (idx) => idx == '600000' ? row() : null,
      );
      expect(th.computedLowRate('600000', '2024-01-31'), closeTo(0.8, 1e-12));
    });

    test('缺失输入时决策引擎仍算出每下跌/每上涨/买卖量/建底仓', () {
      final r = row();
      final dates = ['2024-01-30', '2024-01-31'];
      final th = ThresholdEngine(
        params: const CalcParams(),
        mode: CalcMode.v2,
        instruments: {'600000': stock()},
        valuation: ValuationStore()..seal(),
        indicatorOf: (idx) => idx == '600000' ? r : null,
      );
      final de = DecisionEngine(
        params: const CalcParams(),
        mode: CalcMode.v2,
        thresholds: th,
        histories: {'600000': InstrumentHistory.empty(dates)},
      );
      final amts = de.computeInvestAmounts('2024-01-31', {'600000': 1});
      expect(amts['600000'], isNotNull);
      final adv = de.computeAdvice('600000', '2024-01-31', 1, investAmount: amts['600000']);
      expect(adv.includePriceLowRatio, closeTo(0.25, 1e-12));
      expect(adv.addDownRatio, isNotNull);
      expect(adv.reduceUpRatio, isNotNull);
      expect(adv.buyQty, isNotNull);
      expect(adv.sellQty, isNotNull);
      expect(adv.buildBasePosition, isTrue);
      expect(adv.basePositionPrice, isNotNull);
      expect(adv.buildBaseQty, isNotNull);
      expect(adv.addDownRatio! <= -0.01, isTrue);
      expect(adv.reduceUpRatio! >= 0.01, isTrue);
      expect(adv.buyQty! >= 100, isTrue);
      expect(adv.sellQty! >= 100, isTrue);
    });
  });

  group('低估比例合成公式（家庭投资数据.xlsx 股指估值数据 F 列）', () {
    test('三项齐全 = 三项等权平均；缺项分子分母同时不计', () {
      // 中证银行（2026-12-11）：PE/PB 0.9538、ROE 0.0855、景气度 13
      // ((1-0.9538) + 0.0855/0.3 + 13/100) / 3 = 0.4612/3
      expect(
        computeUndervalueRatio(pePbPct: 0.9538, roe: 0.0855, prosperity: 13),
        closeTo(0.4612 / 3, 1e-12),
      );
      // CS计算机（2019-10-17）：只有 PE/PB 0.6573 → 1-0.6573
      expect(computeUndervalueRatio(pePbPct: 0.6573), closeTo(0.3427, 1e-12));
      // 有 ROE 无景气度：((1-0.5) + 0.15/0.3) / 2
      expect(computeUndervalueRatio(pePbPct: 0.5, roe: 0.15), closeTo((0.5 + 0.5) / 2, 1e-12));
      // 有景气度无 ROE：((1-0.5) + 0.4) / 2
      expect(computeUndervalueRatio(pePbPct: 0.5, prosperity: 40), closeTo(0.45, 1e-12));
      // 三项全空 → null
      expect(computeUndervalueRatio(), isNull);
    });

    test('PE/PB 百分位缺失时按 Excel 语义 1 − 空 = 1（养老产业：ROE 0.1636、景气度 27）', () {
      // (1 + 0.1636/0.3 + 27/100) / 3 = 1.81533…/3
      expect(
        computeUndervalueRatio(roe: 0.1636, prosperity: 27),
        closeTo((1 + 0.1636 / 0.3 + 0.27) / 3, 1e-12),
      );
    });
  });

  group('决策引擎舍入与调整网格', () {
    test('DAX 舍入语义', () {
      expect(DecisionEngine.roundAway(2.5, 0), 3);
      expect(DecisionEngine.roundAway(-2.5, 0), -3);
      expect(DecisionEngine.roundAway(1234, -2), 1200);
      expect(DecisionEngine.roundAway(1250, -2), 1300);
      expect(DecisionEngine.roundUpAway(12.01, 0), 13);
      expect(DecisionEngine.roundUpAway(1001, -2), 1100);
      expect(DecisionEngine.roundDownToward0(-0.19, 1), -0.1);
      expect(DecisionEngine.roundDownToward0(0.29, 1), 0.2);
    });

    test('adjustFlag', () {
      InstrumentAdvice adv({double? buy, double? sell, double? up, double? down}) => InstrumentAdvice(
            investIdx: '1',
            date: '2024-01-31',
            buyQty: buy,
            sellQty: sell,
            reduceUpRatio: up,
            addDownRatio: down,
          );
      const last = GridRecord(buyQty: 1000, sellQty: 500, upRatio: 0.05, downRatio: -0.04);
      expect(DecisionEngine.adjustFlag(adv(buy: 1000, sell: 500, up: 0.05, down: -0.04), last), 0);
      expect(DecisionEngine.adjustFlag(adv(buy: 1000, sell: 500, up: 0.06, down: -0.04), last), 1);
      expect(DecisionEngine.adjustFlag(adv(buy: 1000, sell: 500, up: 0.054, down: -0.04), last), 0); // 2 位后相等
      expect(DecisionEngine.adjustFlag(adv(buy: 1200, sell: 500, up: 0.05, down: -0.04), last), 1);
      // 无委托量时只看委托量
      expect(DecisionEngine.adjustFlag(adv(buy: 0, sell: 0, up: 0.09, down: -0.09), GridRecord(buyQty: 0, sellQty: 0, upRatio: 0.05, downRatio: -0.04)), 0);
      expect(DecisionEngine.adjustFlag(adv(buy: 0, sell: 0, up: 0.05, down: -0.04), last), 1);
    });
  });
}