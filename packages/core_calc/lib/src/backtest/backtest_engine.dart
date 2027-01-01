/// 回测引擎（纯 Dart）：逐日复用指标/阈值/决策内核，模拟网格交易与基准。
library;

import 'dart:math' as math;

import '../decision.dart' show DecisionEngine, GridRecord, InstrumentAdvice, InstrumentHistory;
import '../indicators.dart' show IndicatorEngine, IndicatorRow, PriceBar;
import '../ledger.dart' show AccountDailyRow;
import '../thresholds.dart' show InstrumentInfo, ThresholdEngine;
import 'backtest_config.dart';
import 'backtest_models.dart';

class BacktestEngine {
  BacktestEngine._();

  static BacktestResult run(
    BacktestRequest request, {
    void Function(int done, int total)? onProgress,
    void Function(BacktestStage stage, int done, int total)? onStage,
    bool Function()? isCancelled,
  }) {
    final cfg = request.config;
    final calendar = request.calendar;
    final codes = cfg.codes.toSet().toList();

    // ---- 预热：为所有有行情的标的（含指数/非交易标的）计算指标 ----
    final indByCode = <String, Map<String, IndicatorRow>>{};
    var indDone = 0;
    final indTotal = request.barsByCode.length;
    for (final e in request.barsByCode.entries) {
      final bars = [...e.value]..sort((a, b) => a.date.compareTo(b.date));
      final rows = IndicatorEngine.compute(bars);
      final m = <String, IndicatorRow>{};
      for (var i = 0; i < bars.length; i++) {
        m[bars[i].date] = rows[i];
      }
      indByCode[e.key] = m;
      indDone++;
      onStage?.call(BacktestStage.indicators, indDone, indTotal);
      if (isCancelled?.call() ?? false) throw BacktestCancelledException();
    }

    final instruments = <String, InstrumentInfo>{...request.instruments};
    final codeIdx = request.codeToIndexKey;
    // 指数行情键回退：若指数投资索引没有独立行情，用品种行情键兜底。
    final indLookup = <String, Map<String, IndicatorRow>>{...indByCode};
    for (final ins in instruments.values) {
      final idxKey = codeIdx?.call(ins.investIdx);
      if (idxKey != null && !indLookup.containsKey(ins.indexIdx ?? '') && indByCode.containsKey(idxKey)) {
        indLookup[ins.indexIdx!] = indByCode[idxKey]!;
      }
    }
    // 重新以 indLookup 构建（上面的闭包引用 indByCode，这里修正为统一副本）。
    indByCode
      ..clear()
      ..addAll(indLookup);

    // 日历只保留 <= endDate，且从最早需要的日期开始；预热行需要早于 startDate 的记录。
    final allDates = [...calendar]..sort();
    final simStart = allDates.indexWhere((d) => d.compareTo(cfg.startDate) >= 0);
    if (simStart < 0) {
      throw BacktestConfigException('回测区间内没有交易日');
    }
    final simEnd = allDates.lastIndexWhere((d) => d.compareTo(cfg.endDate) <= 0);
    if (simEnd < simStart) throw BacktestConfigException('回测区间内没有交易日');

    String? curDate;
    final th = ThresholdEngine(
      params: cfg.params,
      mode: cfg.mode,
      instruments: instruments,
      valuation: request.valuations,
      indicatorOf: (key) {
        final m = indByCode[key];
        if (m == null || curDate == null) return null;
        return m[curDate];
      },
    );

    final barsByCode = <String, Map<String, PriceBar>>{
      for (final e in request.barsByCode.entries)
        e.key: {for (final b in e.value) b.date: b},
    };

    final priorRows = <String, List<AccountDailyRow>>{
      for (final c in codes) c: <AccountDailyRow>[],
    };
    // 预热期（模拟开始前）补零账本行，使历史序列索引与完整交易日历下标 i 对齐。
    for (final c in codes) {
      for (var k = 0; k < simStart; k++) {
        priorRows[c]!.add(AccountDailyRow(
          date: allDates[k],
          accountId: 'bt',
          code: c,
          businessDate: allDates[k],
          investCost: 0,
          balance: 0,
          holdQty: 0,
          profit: 0,
          prevDate: k > 0 ? allDates[k - 1] : '',
          balanceDelta: 0,
          investCostDelta: 0,
          profitDelta: 0,
          sellTotalCost: 0,
          sellTotalProfit: 0,
          hasBuyTrade: false,
          hasSellTrade: false,
        ));
      }
    }
    final posQty = <String, double>{for (final c in codes) c: 0};
    final posCost = <String, double>{for (final c in codes) c: 0};
    final lastClose = <String, double>{};
    final lastAdviceClose = <String, double>{};
    final anchor = <String, double?>{for (final c in codes) c: null};
    final lastGrid = <String, GridRecord?>{for (final c in codes) c: null};
    final pending = <String, _PendingOrder>{};
    double cash = cfg.initialCapital;

    final trades = <BacktestTrade>[];
    final equity = <BacktestEquityPoint>[];
    final totalFee = <double>[0];
    final realized = <double>[0];
    double runningPeak = cfg.initialCapital;
    double turnoverAmount = 0;

    // 基准组合
    var benchmarkInited = false;
    double benchCash = 0;
    final benchQty = <String, double>{};
    final benchCost = <String, double>{};
    final benchStartCapital = cfg.initialCapital;

    void execute(String code, _PendingOrder order, PriceBar? bar, String date, double prevClose) {
      final side = order.side;
      if (bar == null) return;
      final o = bar.open, h = bar.high, l = bar.low, c = bar.close;
      if (o <= 0 || c <= 0) return;
      if (bar.volume != null && bar.volume! <= 0) return;
      final onePrice = (o - h).abs() < 1e-9 && (h - l).abs() < 1e-9 && (l - c).abs() < 1e-9;
      if (onePrice && prevClose > 0) {
        final pct = (c - prevClose) / prevClose;
        if (side == 'buy' && pct >= 0.095) return;
        if (side == 'sell' && pct <= -0.095) return;
      }
      var price = cfg.fillPrice == BacktestFillPrice.nextOpen && order.fromPending ? o : c;
      if (price <= 0) return;
      final ins = instruments[code];
      final lot = (ins?.minLot ?? 100).toDouble();
      if (side == 'sell') {
        final held = posQty[code] ?? 0;
        var qty = math.min(order.qty, held);
        qty = (qty / lot).floor() * lot;
        if (qty <= 0) return;
        final amount = qty * price;
        final fee = amount * cfg.sellFeeRate;
        final costOut = posCost[code]! * (qty / held);
        final pnl = amount - fee - costOut;
        posQty[code] = held - qty;
        posCost[code] = held - qty <= 1e-9 ? 0 : posCost[code]! - costOut;
        cash += amount - fee;
        totalFee[0] += fee;
        realized[0] += pnl;
        turnoverAmount += amount;
        if (cfg.anchor == BacktestAnchor.lastFill) anchor[code] = price;
        trades.add(BacktestTrade(
          date: date,
          code: code,
          side: 'sell',
          reason: order.reason,
          price: price,
          qty: qty,
          amount: amount,
          fee: fee,
          realizedPnl: pnl,
          cashAfter: cash,
          positionAfter: posQty[code]!,
        ));
      } else {
        var qty = (order.qty / lot).floor() * lot;
        final per = price * (1 + cfg.buyFeeRate);
        final maxQty = (cash / per / lot).floor() * lot;
        if (qty > maxQty) qty = maxQty;
        if (qty <= 0) return;
        final amount = qty * price;
        final fee = amount * cfg.buyFeeRate;
        cash -= amount + fee;
        posQty[code] = (posQty[code] ?? 0) + qty;
        posCost[code] = (posCost[code] ?? 0) + amount + fee;
        totalFee[0] += fee;
        turnoverAmount += amount;
        if (cfg.anchor == BacktestAnchor.lastFill) anchor[code] = price;
        trades.add(BacktestTrade(
          date: date,
          code: code,
          side: 'buy',
          reason: order.reason,
          price: price,
          qty: qty,
          amount: amount,
          fee: fee,
          cashAfter: cash,
          positionAfter: posQty[code]!,
        ));
      }
    }

    // 当日成交追踪（用于 finalize 行）
    final orderTouched = <String, String>{};
    final orderLastPnl = <String, double>{};
    final orderLastCost = <String, double>{};
    final orderLastPrice = <String, double>{};
    // 包装 execute 以记录成交信息
    void executeTracked(String code, _PendingOrder order, PriceBar? bar, String date, double prevClose) {
      final beforeCount = trades.length;
      final beforeCash = cash;
      final beforeRealized = realized[0];
      execute(code, order, bar, date, prevClose);
      if (trades.length > beforeCount) {
        final t = trades.last;
        orderTouched[code] = t.side;
        orderLastPnl[code] = t.realizedPnl ?? 0;
        orderLastCost[code] = t.side == 'sell' ? (t.amount - t.fee - (t.realizedPnl ?? 0)) : 0;
        orderLastPrice[code] = t.price;
        cash = t.cashAfter;
        if (beforeCash == cash && beforeRealized != realized[0]) {
          // no-op
        }
      }
    }

    final total = simEnd - simStart + 1;
    for (var i = simStart; i <= simEnd; i++) {
      if (isCancelled?.call() ?? false) throw BacktestCancelledException();
      final date = allDates[i];
      final prevDate = i > 0 ? allDates[i - 1] : '';
      curDate = date;
      orderTouched.clear();
      orderLastPnl.clear();
      orderLastCost.clear();
      orderLastPrice.clear();

      // 1) 处理昨日信号（次日开盘成交）
      if (cfg.fillPrice == BacktestFillPrice.nextOpen) {
        final pend = Map<String, _PendingOrder>.from(pending);
        pending.clear();
        for (final e in pend.entries) {
          final code = e.key;
          final bar = barsByCode[code]?[date];
          final prevClose = lastAdviceClose[code] ?? lastClose[code] ?? 0;
          executeTracked(code, e.value, bar, date, prevClose);
        }
      }

      // 2) 更新当日收盘价
      for (final c in codes) {
        final bar = barsByCode[c]?[date];
        if (bar != null && bar.close > 0) lastClose[c] = bar.close;
      }

      // 3) 为每只可交易标的构建 provisional 行（使决策看到当日持仓估值）
      final todayProvisional = <String, AccountDailyRow>{};
      for (final c in codes) {
        final px = lastClose[c] ?? posCost[c]! / math.max(posQty[c]!, 1);
        final row = _buildRow(
          code: c,
          date: date,
          prevDate: prevDate,
          close: px,
          history: priorRows[c]!,
          qty: posQty[c]!,
          cost: posCost[c]!,
          hasBuy: false,
          hasSell: false,
          avgPrice: null,
          sellCost: 0,
          sellProfit: 0,
        );
        todayProvisional[c] = row;
      }

      // 4) 决策（全 universe 历史 = priorRows + 今日 provisional）
      final histories = <String, InstrumentHistory>{};
      final idxMap = <String, int>{};
      for (final ins in instruments.values) {
        final key = ins.investIdx;
        if (priorRows.containsKey(key)) {
          final rows = [...priorRows[key]!, todayProvisional[key]!];
          histories[key] = InstrumentHistory.fromAccount(rows);
        } else {
          histories[key] = InstrumentHistory.empty([for (var k = 0; k <= i && k < allDates.length; k++) allDates[k]]);
          // 仅保留到当日；上面日期列表从 0 开始（包含预热）与索引一致。
        }
        idxMap[key] = i;
      }

      final de = DecisionEngine(
        params: cfg.params,
        mode: cfg.mode,
        thresholds: th,
        histories: histories,
      );
      final investAmounts = de.computeInvestAmounts(date, idxMap);
      final advices = <String, InstrumentAdvice>{};
      for (final c in codes) {
        final ins = instruments[c];
        if (ins == null) continue;
        final adv = de.computeAdvice(
          c,
          date,
          i,
          investAmount: investAmounts[c],
          lastGrid: lastGrid[c],
        );
        advices[c] = adv;
        if (adv.addDownRatio != null || adv.reduceUpRatio != null) {
          lastGrid[c] = GridRecord(
            buyQty: adv.buyQty ?? lastGrid[c]?.buyQty ?? 0,
            sellQty: adv.sellQty ?? lastGrid[c]?.sellQty ?? 0,
            upRatio: adv.reduceUpRatio ?? lastGrid[c]?.upRatio ?? 0,
            downRatio: adv.addDownRatio ?? lastGrid[c]?.downRatio ?? 0,
          );
        }
      }

      // 5) 生成/执行当日信号
      for (final c in codes) {
        final adv = advices[c];
        final ins = instruments[c];
        if (adv == null || ins == null) continue;
        final bar = barsByCode[c]?[date];
        final close = lastClose[c];
        if (close == null || close <= 0) continue;

        if (cfg.anchor == BacktestAnchor.lastAdviceClose) {
          if (lastAdviceClose[c] != null) anchor[c] = lastAdviceClose[c];
        }
        // 空仓但没有锚点且未建底仓时，initAnchor 用最近可用收盘价
        double? anc = anchor[c];
        if (anc == null && (posQty[c] ?? 0) > 0) {
          anc = lastAdviceClose[c] ?? close;
          anchor[c] = anc;
        }

        _PendingOrder? signal;
        if ((posQty[c] ?? 0) <= 1e-9 && adv.buildBasePosition && (adv.buildBaseQty ?? 0) > 0) {
          signal = _PendingOrder('buy', adv.buildBaseQty!, 'buildBase', false);
        } else if ((posQty[c] ?? 0) > 1e-9 &&
            anc != null &&
            adv.reduceUpRatio != null &&
            adv.reduceUpRatio! > 0 &&
            close >= anc * (1 + adv.reduceUpRatio!) &&
            (adv.sellQty ?? 0) > 0) {
          signal = _PendingOrder('sell', adv.sellQty!, 'gridSell', false);
        } else if (anc != null &&
            adv.addDownRatio != null &&
            adv.addDownRatio! < 0 &&
            close <= anc * (1 + adv.addDownRatio!) &&
            (adv.buyQty ?? 0) > 0) {
          signal = _PendingOrder('buy', adv.buyQty!, 'gridBuy', false);
        }

        if (signal != null) {
          if (cfg.fillPrice == BacktestFillPrice.nextOpen) {
            signal.fromPending = true;
            pending[c] = signal;
          } else {
            // 当日收盘成交：使用上一个有效收盘价做涨跌停判断
            final prevClose = lastAdviceClose[c] ?? close;
            executeTracked(c, signal, bar ?? PriceBar(date: date, open: close, high: close, low: close, close: close), date, prevClose);
          }
        }
        lastAdviceClose[c] = close;
        if (cfg.anchor == BacktestAnchor.lastAdviceClose && posQty[c]! > 0) {
          anchor[c] = close;
        } else if (anchor[c] == null && posQty[c]! > 0) {
          anchor[c] = close;
        }
      }

      // 6) finalize 当日行
      for (final c in codes) {
        final px = lastClose[c] ?? 0;
        final row = _buildRow(
          code: c,
          date: date,
          prevDate: prevDate,
          close: px,
          history: priorRows[c]!,
          qty: posQty[c]!,
          cost: posCost[c]!,
          hasBuy: orderTouched[c] == 'buy',
          hasSell: orderTouched[c] == 'sell',
          avgPrice: orderLastPrice[c],
          sellCost: orderLastCost[c] ?? 0,
          sellProfit: orderLastPnl[c] ?? 0,
        );
        priorRows[c]!.add(row);
      }

      // 7) 基准组合：首个有行情的交易日等权买入并持有
      if (!benchmarkInited) {
        final avail = codes.where((c) => (barsByCode[c]?[date]?.close ?? 0) > 0).toList();
        if (avail.isNotEmpty) {
          benchmarkInited = true;
          final per = benchStartCapital / avail.length;
          for (final c in avail) {
            final px = barsByCode[c]![date]!.close;
            final amount = per / (1 + cfg.buyFeeRate);
            benchQty[c] = amount / px;
            benchCost[c] = per;
          }
          benchCash = 0;
        }
      }
      double benchVal = benchStartCapital;
      if (benchmarkInited) {
        benchVal = benchCash;
        for (final c in codes) {
          final q = benchQty[c] ?? 0;
          if (q > 0) benchVal += q * (lastClose[c] ?? barsByCode[c]![date]?.close ?? 0);
        }
      }

      // 8) 权益曲线
      var mv = 0.0;
      for (final c in codes) {
        mv += (posQty[c] ?? 0) * (lastClose[c] ?? 0);
      }
      final eq = cash + mv;
      if (eq > runningPeak) runningPeak = eq;
      final dd = runningPeak <= 0 ? 0.0 : 1 - eq / runningPeak;
      equity.add(BacktestEquityPoint(
        date: date,
        equity: eq,
        cash: cash,
        marketValue: mv,
        benchmark: benchVal,
        drawdown: dd,
      ));
      onProgress?.call(i - simStart + 1, total);
      onStage?.call(BacktestStage.simulate, i - simStart + 1, total);
    }

    // 统计
    final endEquity = equity.isEmpty ? cfg.initialCapital : equity.last.equity;
    final tradingDays = equity.length;
    final totalReturn = cfg.initialCapital <= 0 ? 0.0 : endEquity / cfg.initialCapital - 1;
    final annualized = tradingDays > 0 && endEquity > 0 && cfg.initialCapital > 0
        ? math.pow(endEquity / cfg.initialCapital, 250 / tradingDays).toDouble() - 1
        : 0.0;
    final maxDd = equity.fold<double>(0, (m, e) => math.max(m, e.drawdown));
    final sells = trades.where((t) => t.side == 'sell').toList();
    final wins = sells.where((t) => (t.realizedPnl ?? 0) > 0).length;
    final winRate = sells.isEmpty ? null : wins / sells.length;
    final avgEquity = equity.isEmpty
        ? cfg.initialCapital
        : equity.fold<double>(0, (s, e) => s + e.equity) / equity.length;
    final turnover = avgEquity <= 0 ? 0.0 : turnoverAmount / avgEquity;
    var unreal = 0.0;
    for (final c in codes) {
      unreal += (posQty[c] ?? 0) * (lastClose[c] ?? 0) - (posCost[c] ?? 0);
    }
    final benchEnd = equity.isEmpty ? cfg.initialCapital : equity.last.benchmark;
    final stats = BacktestStats(
      initialCapital: cfg.initialCapital,
      endEquity: endEquity,
      totalReturn: totalReturn,
      annualizedReturn: annualized,
      maxDrawdown: maxDd,
      winRate: winRate,
      turnoverRate: turnover,
      tradeCount: trades.length,
      buyCount: trades.where((t) => t.side == 'buy').length,
      sellCount: sells.length,
      totalFee: totalFee[0],
      realizedPnl: realized[0],
      unrealizedPnl: unreal,
      benchmarkEnd: benchEnd,
      benchmarkReturn: cfg.initialCapital <= 0 ? 0 : benchEnd / cfg.initialCapital - 1,
      benchmarkAvailable: benchmarkInited,
    );
    return BacktestResult(trades: trades, equity: equity, stats: stats);
  }

  static AccountDailyRow _buildRow({
    required String code,
    required String date,
    required String prevDate,
    required double close,
    required List<AccountDailyRow> history,
    required double qty,
    required double cost,
    required bool hasBuy,
    required bool hasSell,
    required double? avgPrice,
    required double sellCost,
    required double sellProfit,
  }) {
    final bal = qty * close;
    final prev = history.isNotEmpty ? history.last : null;
    final prevBal = prev?.balance ?? 0;
    final prevCost = prev?.investCost ?? 0;
    final prevProfit = prev?.profit ?? 0;
    final profit = bal - cost;
    return AccountDailyRow(
      date: date,
      accountId: 'bt',
      code: code,
      businessDate: date,
      investCost: cost,
      balance: bal,
      holdQty: qty,
      profit: profit,
      prevDate: prevDate,
      balanceDelta: bal - prevBal,
      investCostDelta: cost - prevCost,
      profitDelta: profit - prevProfit,
      sellTotalCost: sellCost,
      sellTotalProfit: sellProfit,
      todayAvgPrice: avgPrice,
      hasBuyTrade: hasBuy,
      hasSellTrade: hasSell,
    );
  }
}

class _PendingOrder {
  _PendingOrder(this.side, this.qty, this.reason, this.fromPending);
  final String side;
  final double qty;
  final String reason;
  bool fromPending;
}
