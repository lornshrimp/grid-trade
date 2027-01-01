// v1.0 任务 4.4：ImportService.updateManualTrade 单事务更新手工流水；非手工来源拒绝。
import 'package:core_calc/core_calc.dart' show TradeClass;
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('updateManualTrade：更新数量 / 金额 / 日期 / 方向，dedupKey 与批次不变，其他行不动', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    final s = await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      name: '沪深300ETF',
      tradeClass: TradeClass.buy,
      qty: 1200,
      price: 3.851,
      amount: 4621.2,
      holder: '张三',
      channel: '证券',
      remark: '先买底仓',
    ));
    final other = await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-24',
      code: '510500',
      name: '中证500ETF',
      tradeClass: TradeClass.buy,
      qty: 100,
      price: 5,
    ));
    final rows = await db.select(db.factTrades).get();
    final target = rows.firstWhere((t) => t.code == '510300');
    final otherRow = rows.firstWhere((t) => t.code == '510500');
    final beforeBatch = target.importBatch;
    final beforeKey = target.dedupKey;

    final res = await svc.updateManualTrade(
      target.id,
      const ManualTradeInput(
        date: '2026-12-25',
        code: '510300',
        name: '沪深300ETF',
        tradeClass: TradeClass.sell,
        qty: 600,
        price: 4.0,
        fee: 5,
        stampTax: 1,
        holder: '张三',
        channel: '证券',
        remark: '改成了卖出',
      ),
    );
    expect(res.code, '510300');
    expect(res.oldCode, '510300');

    final after = await (db.select(db.factTrades)..where((t) => t.id.equals(target.id))).getSingle();
    expect(after.date, '2026-12-25');
    expect(after.qty, closeTo(-600, 1e-9));
    expect(after.amount, closeTo(600 * 4.0 - 6, 1e-9));
    expect(after.price, closeTo(4.0, 1e-9));
    expect(after.fee, closeTo(5, 1e-9));
    expect(after.stampTax, closeTo(1, 1e-9));
    expect(after.tradeClass, 'sell');
    expect(after.remark, '改成了卖出');
    expect(after.importBatch, beforeBatch);
    expect(after.dedupKey, beforeKey);

    final otherAfter = await (db.select(db.factTrades)..where((t) => t.id.equals(otherRow.id))).getSingle();
    expect(otherAfter.qty, closeTo(100, 1e-9));
    expect(otherAfter.date, '2026-12-24');
    expect(s.batchId, isNotEmpty);
    expect(other.batchId, isNotEmpty);
  });

  test('updateManualTrade：改代码时补齐维度并返回新旧代码', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      tradeClass: TradeClass.buy,
      qty: 100,
      price: 4,
      holder: '张三',
      channel: '证券',
    ));
    final row = (await db.select(db.factTrades).get()).single;
    final res = await svc.updateManualTrade(
      row.id,
      const ManualTradeInput(
        date: '2026-12-26',
        code: '159915',
        name: '创业板ETF',
        tradeClass: TradeClass.buy,
        qty: 200,
        price: 2.5,
        holder: '张三',
        channel: '证券',
      ),
    );
    expect(res.code, '159915');
    expect(res.oldCode, '510300');
    final ins = await (db.select(db.dimInstruments)..where((t) => t.code.equals('159915'))).getSingleOrNull();
    expect(ins, isNotNull);
    expect(ins!.name, '创业板ETF');
    final acc = await (db.select(db.dimAccounts)..where((t) => t.code.equals('159915'))).get();
    expect(acc, isNotEmpty);
    final after = await (db.select(db.factTrades)..where((t) => t.id.equals(row.id))).getSingle();
    expect(after.code, '159915');
    expect(after.qty, closeTo(200, 1e-9));
  });

  test('updateManualTrade：非手工来源（交割单 / Excel / 历史迁移）抛 StateError 且不改数据', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    await db.customStatement(
      "INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) "
      "VALUES ('510300', '2026-12-26', 'buy', 100, -400, 'jt-k', 'jt-1')",
    );
    final row = (await db.select(db.factTrades).get()).single;
    await expectLater(
      svc.updateManualTrade(
        row.id,
        const ManualTradeInput(date: '2026-12-27', code: '510300', tradeClass: TradeClass.buy, qty: 999, price: 4),
      ),
      throwsA(isA<StateError>()),
    );
    final after = (await db.select(db.factTrades).get()).single;
    expect(after.qty, closeTo(100, 1e-9));
    expect(after.date, '2026-12-26');
  });

  test('updateManualTrade：不存在的 id 抛 StateError', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db);
    await expectLater(
      svc.updateManualTrade(
        9999,
        const ManualTradeInput(date: '2026-12-27', code: '510300', tradeClass: TradeClass.buy, qty: 1, price: 1),
      ),
      throwsA(isA<StateError>()),
    );
  });
}
