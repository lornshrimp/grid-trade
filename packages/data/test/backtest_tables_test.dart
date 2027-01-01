import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:test/test.dart';

void main() {
  test('schemaVersion=3，bt_* 三表可增删查且不影响其他表', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    expect(db.schemaVersion, 3);
    await db.into(db.appMeta).insertOnConflictUpdate(AppMetaCompanion.insert(key: 'keep', value: '1'));
    final repo = BacktestRepository(db);
    const cfg = BacktestConfig(startDate: '2026-01-01', endDate: '2026-01-05', codes: ['510300']);
    final res = BacktestResult(
      trades: const [
        BacktestTrade(date: '2026-01-02', code: '510300', side: 'buy', reason: 'buildBase', price: 10, qty: 100, amount: 1000, fee: 0.3, cashAfter: 98999.7, positionAfter: 100),
        BacktestTrade(date: '2026-01-03', code: '510300', side: 'sell', reason: 'gridSell', price: 11, qty: 100, amount: 1100, fee: 1.43, realizedPnl: 98.27, cashAfter: 100098.27, positionAfter: 0),
      ],
      equity: const [
        BacktestEquityPoint(date: '2026-01-02', equity: 100000, cash: 98999.7, marketValue: 1000, benchmark: 100000, drawdown: 0),
        BacktestEquityPoint(date: '2026-01-03', equity: 100098.27, cash: 100098.27, marketValue: 0, benchmark: 101000, drawdown: 0),
      ],
      stats: const BacktestStats(
        initialCapital: 100000, endEquity: 100098.27, totalReturn: 0.0009827, annualizedReturn: 0.05,
        maxDrawdown: 0, winRate: 1, turnoverRate: 0.02, tradeCount: 2, buyCount: 1, sellCount: 1,
        totalFee: 1.73, realizedPnl: 98.27, unrealizedPnl: 0, benchmarkEnd: 101000, benchmarkReturn: 0.01, benchmarkAvailable: true,
      ),
    );
    final id = await repo.saveRun(name: 'T', createdAt: '2026-01-03T00:00:00Z', config: cfg, result: res, paramsJson: '{}', dataFingerprint: 'abc');
    final runs = await repo.listRuns();
    expect(runs.length, 1);
    expect(runs.first.id, id);
    expect(runs.first.tradeCount, 2);
    final detail = await repo.loadRun(id);
    expect(detail!.trades.length, 2);
    expect(detail.equity.length, 2);
    expect(detail.trades[1].realizedPnl, closeTo(98.27, 1e-9));
    expect(detail.stats.buyCount, 1);
    await repo.deleteRun(id);
    expect(await repo.listRuns(), isEmpty);
    final meta = await (db.select(db.appMeta)..where((t) => t.key.equals('keep'))).getSingle();
    expect(meta.value, '1');
  });
}