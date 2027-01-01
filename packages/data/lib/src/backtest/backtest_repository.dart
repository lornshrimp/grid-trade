/// 回测结果仓储：bt_runs / bt_trades / bt_equity 的保存、列表、加载、删除。
library;

import 'dart:convert';

import 'package:core_calc/core_calc.dart';
import 'package:drift/drift.dart';

import '../database.dart';

class BacktestRunSummary {
  const BacktestRunSummary({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.startDate,
    required this.endDate,
    required this.codes,
    required this.initialCapital,
    required this.endEquity,
    required this.totalReturn,
    required this.annualizedReturn,
    required this.maxDrawdown,
    required this.winRate,
    required this.turnoverRate,
    required this.tradeCount,
    required this.totalFee,
    required this.realizedPnl,
    required this.unrealizedPnl,
    required this.benchmarkReturn,
    required this.benchmarkAvailable,
    required this.paramName,
    required this.paramVersion,
    required this.dataFingerprint,
    required this.configJson,
  });

  final int id;
  final String name;
  final String createdAt;
  final String startDate;
  final String endDate;
  final List<String> codes;
  final double initialCapital;
  final double endEquity;
  final double totalReturn;
  final double annualizedReturn;
  final double maxDrawdown;
  final double? winRate;
  final double turnoverRate;
  final int tradeCount;
  final double totalFee;
  final double realizedPnl;
  final double unrealizedPnl;
  final double benchmarkReturn;
  final bool benchmarkAvailable;
  final String? paramName;
  final int? paramVersion;
  final String? dataFingerprint;
  final String configJson;
}

class BacktestRunDetail {
  const BacktestRunDetail({required this.summary, required this.trades, required this.equity});
  final BacktestRunSummary summary;
  final List<BacktestTrade> trades;
  final List<BacktestEquityPoint> equity;
  BacktestStats get stats => BacktestStats(
        initialCapital: summary.initialCapital,
        endEquity: summary.endEquity,
        totalReturn: summary.totalReturn,
        annualizedReturn: summary.annualizedReturn,
        maxDrawdown: summary.maxDrawdown,
        winRate: summary.winRate,
        turnoverRate: summary.turnoverRate,
        tradeCount: summary.tradeCount,
        buyCount: trades.where((t) => t.side == 'buy').length,
        sellCount: trades.where((t) => t.side == 'sell').length,
        totalFee: summary.totalFee,
        realizedPnl: summary.realizedPnl,
        unrealizedPnl: summary.unrealizedPnl,
        benchmarkEnd: summary.initialCapital * (1 + summary.benchmarkReturn),
        benchmarkReturn: summary.benchmarkReturn,
        benchmarkAvailable: summary.benchmarkAvailable,
      );
}

class BacktestRepository {
  BacktestRepository(this.db);
  final AppDatabase db;

  Future<int> saveRun({
    required String name,
    required String createdAt,
    required BacktestConfig config,
    required BacktestResult result,
    required String paramsJson,
    String? dataFingerprint,
    String? calcVersion,
    String? note,
  }) {
    return db.transaction(() async {
      final s = result.stats;
      final id = await db.into(db.btRuns).insert(BtRunsCompanion.insert(
            name: Value(name),
            createdAt: createdAt,
            startDate: config.startDate,
            endDate: config.endDate,
            codesJson: jsonEncode(config.codes),
            configJson: jsonEncode(config.toJson()),
            paramsJson: paramsJson,
            paramName: Value(config.paramSetName),
            paramVersion: Value(config.paramSetVersion),
            initialCapital: s.initialCapital,
            endEquity: s.endEquity,
            totalReturn: s.totalReturn,
            annualizedReturn: s.annualizedReturn,
            maxDrawdown: s.maxDrawdown,
            winRate: Value(s.winRate),
            turnoverRate: s.turnoverRate,
            tradeCount: s.tradeCount,
            totalFee: s.totalFee,
            realizedPnl: s.realizedPnl,
            unrealizedPnl: s.unrealizedPnl,
            benchmarkReturn: s.benchmarkReturn,
            benchmarkAvailable: Value(s.benchmarkAvailable),
            dataFingerprint: Value(dataFingerprint),
            calcVersion: Value(calcVersion),
            note: Value(note),
          ));
      for (var i = 0; i < result.trades.length; i++) {
        final t = result.trades[i];
        await db.into(db.btTrades).insert(BtTradesCompanion.insert(
              runId: id,
              seq: i,
              date: t.date,
              code: t.code,
              side: t.side,
              reason: t.reason,
              price: t.price,
              qty: t.qty,
              amount: t.amount,
              fee: t.fee,
              realizedPnl: Value(t.realizedPnl),
              cashAfter: t.cashAfter,
              positionAfter: t.positionAfter,
              note: Value(t.note),
            ));
      }
      for (final e in result.equity) {
        await db.into(db.btEquity).insert(BtEquityCompanion.insert(
              runId: id,
              date: e.date,
              equity: e.equity,
              cash: e.cash,
              marketValue: e.marketValue,
              benchmark: e.benchmark,
              drawdown: e.drawdown,
            ));
      }
      return id;
    });
  }

  Future<List<BacktestRunSummary>> listRuns({int limit = 100}) async {
    final rows = await (db.select(db.btRuns)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt), (t) => OrderingTerm.desc(t.id)])
          ..limit(limit))
        .get();
    return rows.map(_summary).toList();
  }

  BacktestRunSummary _summary(BtRun r) => BacktestRunSummary(
        id: r.id,
        name: r.name,
        createdAt: r.createdAt,
        startDate: r.startDate,
        endDate: r.endDate,
        codes: [for (final c in (jsonDecode(r.codesJson) as List? ?? const [])) c.toString()],
        initialCapital: r.initialCapital,
        endEquity: r.endEquity,
        totalReturn: r.totalReturn,
        annualizedReturn: r.annualizedReturn,
        maxDrawdown: r.maxDrawdown,
        winRate: r.winRate,
        turnoverRate: r.turnoverRate,
        tradeCount: r.tradeCount,
        totalFee: r.totalFee,
        realizedPnl: r.realizedPnl,
        unrealizedPnl: r.unrealizedPnl,
        benchmarkReturn: r.benchmarkReturn,
        benchmarkAvailable: r.benchmarkAvailable,
        paramName: r.paramName,
        paramVersion: r.paramVersion,
        dataFingerprint: r.dataFingerprint,
        configJson: r.configJson,
      );

  Future<BacktestRunDetail?> loadRun(int id) async {
    final run = await (db.select(db.btRuns)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (run == null) return null;
    final tradeRows = await (db.select(db.btTrades)
          ..where((t) => t.runId.equals(id))
          ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
        .get();
    final eqRows = await (db.select(db.btEquity)
          ..where((t) => t.runId.equals(id))
          ..orderBy([(t) => OrderingTerm.asc(t.date)]))
        .get();
    return BacktestRunDetail(
      summary: _summary(run),
      trades: [
        for (final t in tradeRows)
          BacktestTrade(
            date: t.date,
            code: t.code,
            side: t.side,
            reason: t.reason,
            price: t.price,
            qty: t.qty,
            amount: t.amount,
            fee: t.fee,
            realizedPnl: t.realizedPnl,
            cashAfter: t.cashAfter,
            positionAfter: t.positionAfter,
            note: t.note,
          ),
      ],
      equity: [
        for (final e in eqRows)
          BacktestEquityPoint(
            date: e.date,
            equity: e.equity,
            cash: e.cash,
            marketValue: e.marketValue,
            benchmark: e.benchmark,
            drawdown: e.drawdown,
          ),
      ],
    );
  }

  Future<List<BacktestEquityPoint>> loadEquity(int id) async {
    final rows = await (db.select(db.btEquity)
          ..where((t) => t.runId.equals(id))
          ..orderBy([(t) => OrderingTerm.asc(t.date)]))
        .get();
    return [
      for (final e in rows)
        BacktestEquityPoint(
          date: e.date,
          equity: e.equity,
          cash: e.cash,
          marketValue: e.marketValue,
          benchmark: e.benchmark,
          drawdown: e.drawdown,
        ),
    ];
  }

  /// 只删除 bt_* 三张表，不影响其他业务数据。
  Future<void> deleteRun(int id) {
    return db.transaction(() async {
      await (db.delete(db.btTrades)..where((t) => t.runId.equals(id))).go();
      await (db.delete(db.btEquity)..where((t) => t.runId.equals(id))).go();
      await (db.delete(db.btRuns)..where((t) => t.id.equals(id))).go();
    });
  }
}