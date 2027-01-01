// v1.0.6：忽略的证券代码 = 导入交易流水时整行忽略、库里不留它的流水。
//
// 守四件事：
//   1) ImportService.importTrades 不传 excludedCodes 时读「自动同步交易流水」设置里的忽略清单，
//      命中的行整行跳过（不写 fact_trades、不建 dim_accounts），并计入 ImportSummary.excludedByIgnore；
//   2) 显式传 excludedCodes（自动同步用 settingsOverride 时）优先于库内设置；
//   3) 手工记账 / 修改手工记录也不允许写进忽略清单里的代码；
//   4) IgnoredCodesService.purge 在没有任何残留时返回空结果、不报错（幂等）。

import 'package:core_calc/core_calc.dart' show TradeClass;
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

TradeDraft _draft({
  required String date,
  required String code,
  required String dedupKey,
  double qty = 100,
  double price = 1.0,
  double amount = -100,
}) =>
    TradeDraft(
      date: date,
      code: code,
      name: '示例',
      holder: '张三',
      channel: '证券',
      qty: qty,
      price: price,
      amount: amount,
      fee: 0,
      stampTax: 0,
      transferFee: 0,
      tradeClass: TradeClass.buy,
      remark: '',
      dedupKey: dedupKey,
      sourceRow: 1,
    );

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('importTrades 按库内忽略清单整行过滤：命中行不入库、不建账户，并计入 excludedByIgnore', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await TradeAutoSyncService(db).saveSettings(const TradeAutoSyncSettings(excludedCodes: {'949999', '940018'}));
    final svc = ImportService(db);

    final sum = await svc.importTrades([
      _draft(date: '2026-12-23', code: '940018', dedupKey: 'k1'),
      _draft(date: '2026-12-23', code: '940018', dedupKey: 'k2', qty: 200, amount: -200),
      _draft(date: '2026-12-23', code: '510300', dedupKey: 'k3', qty: 1000, price: 4.0, amount: -4000),
    ]);

    expect(sum.total, 3);
    expect(sum.inserted, 1);
    expect(sum.skipped, 2);
    expect(sum.excludedByIgnore, 2);
    expect(sum.manualDuplicates, 0);

    final rows = await db.select(db.factTrades).get();
    expect(rows.map((t) => t.code).toList(), ['510300']);
    final accs = await db.select(db.dimAccounts).get();
    expect(accs.map((a) => a.code).toList(), ['510300'], reason: '被忽略的代码连账户维度也不建');

    // 批次说明里写明「命中忽略代码 N 行，整行不导入」
    final batch = await (db.select(db.importBatches)..where((b) => b.id.equals(sum.batchId))).getSingle();
    expect(batch.message, contains('命中忽略代码 2 行'));
    expect(batch.insertedRows, 1);
  });

  test('importTrades 显式传 excludedCodes（如自动同步的 settingsOverride）优先于库内设置', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = ImportService(db); // 库内没有保存过设置 → 默认只忽略 949999

    final sum = await svc.importTrades(
      [
        _draft(date: '2026-12-23', code: '510300', dedupKey: 'e1', qty: 1000, amount: -4000),
        _draft(date: '2026-12-23', code: '510500', dedupKey: 'e2', qty: 100, amount: -500),
      ],
      excludedCodes: const {'510300'},
    );

    expect(sum.inserted, 1);
    expect(sum.excludedByIgnore, 1);
    final rows = await db.select(db.factTrades).get();
    expect(rows.map((t) => t.code).toList(), ['510500']);
  });

  test('addManualTrade / updateManualTrade 拒绝忽略清单里的代码（提示先移出忽略清单）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await TradeAutoSyncService(db).saveSettings(const TradeAutoSyncSettings(excludedCodes: {'949999', '940018'}));
    final svc = ImportService(db);

    await expectLater(
      svc.addManualTrade(const ManualTradeInput(
        date: '2026-12-26',
        code: '940018',
        tradeClass: TradeClass.buy,
        qty: 100,
        price: 1.0,
        holder: '张三',
        channel: '基金',
      )),
      throwsA(isA<StateError>().having((e) => e.message, 'message', allOf(contains('940018'), contains('忽略的证券代码')))),
    );
    expect(await db.select(db.factTrades).get(), isEmpty);

    // 先记一笔正常代码，再把它改成忽略清单里的代码 → 同样拒绝，原记录不变
    final ok = await svc.addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      tradeClass: TradeClass.buy,
      qty: 100,
      price: 4.0,
      holder: '张三',
      channel: '证券',
    ));
    await expectLater(
      svc.updateManualTrade(
        ok.tradeId!,
        const ManualTradeInput(
          date: '2026-12-26',
          code: '949999',
          tradeClass: TradeClass.buy,
          qty: 100,
          price: 1.0,
          holder: '张三',
          channel: '证券',
        ),
      ),
      throwsA(isA<StateError>()),
    );
    final row = await (db.select(db.factTrades)..where((t) => t.id.equals(ok.tradeId!))).getSingle();
    expect(row.code, '510300');
  });

  test('IgnoredCodesService.purge：库里没有残留时返回空结果且可重复调用（幂等）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = IgnoredCodesService(db);
    final r1 = await svc.purge(); // 默认清单 949999，库里没有任何数据
    expect(r1.changed, isFalse);
    expect(r1.summary, isEmpty);
    final r2 = await svc.purge(only: {'940018'});
    expect(r2.changed, isFalse);

    // 有残留时清一次，再清一次就没有了
    await db.customStatement(
      "INSERT INTO fact_trades (code, date, trade_class, qty, price, amount, dedup_key) VALUES ('940018', '2026-12-23', 'buy', 100, 1.0, -100, 'p1')",
    );
    final r3 = await svc.purge(only: {' 940018 '});
    expect(r3.changed, isTrue);
    expect(r3.codes, {'940018'});
    expect(r3.trades, 1);
    final r4 = await svc.purge(only: {'940018'});
    expect(r4.changed, isFalse);
    expect(await db.select(db.factTrades).get(), isEmpty);
  });
}
