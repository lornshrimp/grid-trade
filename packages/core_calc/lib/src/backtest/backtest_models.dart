/// 回测输入/输出模型。
library;

import '../decision.dart' show InstrumentAdvice;
import '../indicators.dart' show PriceBar;
import '../thresholds.dart' show InstrumentInfo, ValuationStore;
import 'backtest_config.dart';

class BacktestRequest {
  const BacktestRequest({
    required this.config,
    required this.calendar,
    required this.instruments,
    required this.barsByCode,
    required this.valuations,
    this.codeToIndexKey,
  });

  final BacktestConfig config;
  final List<String> calendar;
  final Map<String, InstrumentInfo> instruments;
  final Map<String, List<PriceBar>> barsByCode;
  final ValuationStore valuations;
  final String? Function(String code)? codeToIndexKey;
}

class BacktestTrade {
  const BacktestTrade({
    required this.date,
    required this.code,
    required this.side,
    required this.reason,
    required this.price,
    required this.qty,
    required this.amount,
    required this.fee,
    this.realizedPnl,
    required this.cashAfter,
    required this.positionAfter,
    this.note,
  });

  final String date;
  final String code;
  /// buy / sell
  final String side;
  /// buildBase / gridBuy / gridSell
  final String reason;
  final double price;
  final double qty;
  final double amount;
  final double fee;
  final double? realizedPnl;
  final double cashAfter;
  final double positionAfter;
  final String? note;

  Map<String, dynamic> toJson() => {
        'date': date,
        'code': code,
        'side': side,
        'reason': reason,
        'price': price,
        'qty': qty,
        'amount': amount,
        'fee': fee,
        'realizedPnl': realizedPnl,
        'cashAfter': cashAfter,
        'positionAfter': positionAfter,
        'note': note,
      };
}

class BacktestEquityPoint {
  const BacktestEquityPoint({
    required this.date,
    required this.equity,
    required this.cash,
    required this.marketValue,
    required this.benchmark,
    required this.drawdown,
  });

  final String date;
  final double equity;
  final double cash;
  final double marketValue;
  final double benchmark;
  final double drawdown;

  Map<String, dynamic> toJson() => {
        'date': date,
        'equity': equity,
        'cash': cash,
        'marketValue': marketValue,
        'benchmark': benchmark,
        'drawdown': drawdown,
      };
}

class BacktestStats {
  const BacktestStats({
    required this.initialCapital,
    required this.endEquity,
    required this.totalReturn,
    required this.annualizedReturn,
    required this.maxDrawdown,
    this.winRate,
    required this.turnoverRate,
    required this.tradeCount,
    required this.buyCount,
    required this.sellCount,
    required this.totalFee,
    required this.realizedPnl,
    required this.unrealizedPnl,
    required this.benchmarkEnd,
    required this.benchmarkReturn,
    required this.benchmarkAvailable,
  });

  final double initialCapital;
  final double endEquity;
  final double totalReturn;
  final double annualizedReturn;
  final double maxDrawdown;
  final double? winRate;
  final double turnoverRate;
  final int tradeCount;
  final int buyCount;
  final int sellCount;
  final double totalFee;
  final double realizedPnl;
  final double unrealizedPnl;
  final double benchmarkEnd;
  final double benchmarkReturn;
  final bool benchmarkAvailable;

  Map<String, dynamic> toJson() => {
        'initialCapital': initialCapital,
        'endEquity': endEquity,
        'totalReturn': totalReturn,
        'annualizedReturn': annualizedReturn,
        'maxDrawdown': maxDrawdown,
        'winRate': winRate,
        'turnoverRate': turnoverRate,
        'tradeCount': tradeCount,
        'buyCount': buyCount,
        'sellCount': sellCount,
        'totalFee': totalFee,
        'realizedPnl': realizedPnl,
        'unrealizedPnl': unrealizedPnl,
        'benchmarkEnd': benchmarkEnd,
        'benchmarkReturn': benchmarkReturn,
        'benchmarkAvailable': benchmarkAvailable,
      };

  factory BacktestStats.fromJson(Map<String, dynamic> m) => BacktestStats(
        initialCapital: (m['initialCapital'] as num?)?.toDouble() ?? 0,
        endEquity: (m['endEquity'] as num?)?.toDouble() ?? 0,
        totalReturn: (m['totalReturn'] as num?)?.toDouble() ?? 0,
        annualizedReturn: (m['annualizedReturn'] as num?)?.toDouble() ?? 0,
        maxDrawdown: (m['maxDrawdown'] as num?)?.toDouble() ?? 0,
        winRate: (m['winRate'] as num?)?.toDouble(),
        turnoverRate: (m['turnoverRate'] as num?)?.toDouble() ?? 0,
        tradeCount: (m['tradeCount'] as num?)?.toInt() ?? 0,
        buyCount: (m['buyCount'] as num?)?.toInt() ?? 0,
        sellCount: (m['sellCount'] as num?)?.toInt() ?? 0,
        totalFee: (m['totalFee'] as num?)?.toDouble() ?? 0,
        realizedPnl: (m['realizedPnl'] as num?)?.toDouble() ?? 0,
        unrealizedPnl: (m['unrealizedPnl'] as num?)?.toDouble() ?? 0,
        benchmarkEnd: (m['benchmarkEnd'] as num?)?.toDouble() ?? 0,
        benchmarkReturn: (m['benchmarkReturn'] as num?)?.toDouble() ?? 0,
        benchmarkAvailable: m['benchmarkAvailable'] == true,
      );
}

class BacktestResult {
  const BacktestResult({required this.trades, required this.equity, required this.stats});
  final List<BacktestTrade> trades;
  final List<BacktestEquityPoint> equity;
  final BacktestStats stats;
}

/// 单日信号（引擎内部诊断用）。
class BacktestSignalSnapshot {
  const BacktestSignalSnapshot({required this.date, required this.code, required this.advice});
  final String date;
  final String code;
  final InstrumentAdvice advice;
}