// v1.x 体验优化：手工流水改动按 CalcScope 局部重算。
//
// 这组用例守的是两件事：
//   1) 局部重算的结果与「改成全量重算」逐行一致（账本 L2/L3、阈值 L5、决策 L6 都不许差）；
//   2) 「忽略的证券代码」= 导入时整行忽略：加进忽略清单会清理库里已有残留，之后不在追踪范围里。

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

List<String> _tradingDays(int n) {
  final out = <String>[];
  var d = DateTime(2025, 3, 3);
  while (out.length < n) {
    if (d.weekday <= 5) {
      out.add('${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
    }
    d = d.add(const Duration(days: 1));
  }
  return out;
}

Future<void> _seed(AppDatabase db, List<String> days) async {
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '510300',
        name: const Value('沪深300ETF'),
        investType: const Value('指数基金'),
        investWay: const Value('场内'),
        indexName: const Value('沪深300'),
        refRatio: const Value(1.0),
        isInvested: const Value(true),
        groupName: const Value('A股'),
      ));
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '159928',
        name: const Value('消费ETF'),
        investType: const Value('指数基金'),
        investWay: const Value('场内'),
        indexName: const Value('中证消费'),
        refRatio: const Value(1.0),
        isInvested: const Value(true),
        groupName: const Value('A股'),
      ));
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '000300',
        name: const Value('沪深300'),
        investType: const Value('指数'),
        investWay: const Value('指数'),
        isInvested: const Value(false),
      ));
  await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));

  await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(holder: '张三', channel: '证券', code: '510300'));
  await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(holder: '李四', channel: '基金', code: '159928'));

  for (var i = 0; i < days.length; i++) {
    await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
    final p1 = 4.0 + i * 0.01 + (i % 5) * 0.005;
    final p2 = 3.2 + i * 0.008 + (i % 3) * 0.004;
    final idx = 3800.0 + i * 8.0 + (i % 7) * 4.0;
    for (final (code, px) in [('510300', p1), ('159928', p2), ('000300', idx)]) {
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: code,
            date: days[i],
            qfqOpen: px,
            qfqHigh: px * 1.01,
            qfqLow: px * 0.99,
            qfqClose: px,
            hfqClose: px,
            rawClose: px,
            adjFactor: 1.0,
            volume: const Value(1000000),
          ));
    }
  }

  // 两个账户各一笔买入，避免「无账本」分支影响对比
  await db.into(db.factTrades).insert(FactTradesCompanion.insert(
        date: days[0],
        code: '510300',
        holder: const Value('张三'),
        channel: const Value('证券'),
        qty: 1000,
        price: const Value(4.0),
        amount: -4000,
        tradeClass: 'buy',
        dedupKey: 'a1',
      ));
  await db.into(db.factTrades).insert(FactTradesCompanion.insert(
        date: days[0],
        code: '159928',
        holder: const Value('李四'),
        channel: const Value('基金'),
        qty: 800,
        price: const Value(3.2),
        amount: -2560,
        tradeClass: 'buy',
        dedupKey: 'b1',
      ));

  await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
        indexName: '沪深300',
        date: days[2],
        undervalueRatio: const Value(0.30),
        prosperity: const Value(55.0),
        pePbPct: const Value(0.35),
      ));
  await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
        indexName: '中证消费',
        date: days[3],
        undervalueRatio: const Value(0.38),
        prosperity: const Value(58.0),
        pePbPct: const Value(0.33),
      ));
}

/// 把 L2–L6 物化结果拍成可比对的字符串快照（排序后逐行比较）。
Future<List<String>> _snapshot(AppDatabase db) async {
  final out = <String>[];
  final pos = await db.customSelect(
    'SELECT account_id, date, total_buy_qty, total_sell_qty, holding_qty, open_avg_cost, '
    'today_buy_amount, today_buy_qty, today_sell_qty, sell_cost, sell_profit, invest_cost, balance '
    'FROM fact_position_daily ORDER BY account_id, date',
  ).get();
  for (final r in pos) {
    out.add('POS ${r.data.values.join('|')}');
  }
  final daily = await db.customSelect(
    'SELECT account_id, date, invest_cost, balance, holding_qty, profit, balance_delta, invest_cost_delta '
    'FROM fact_account_daily ORDER BY account_id, date',
  ).get();
  for (final r in daily) {
    out.add('DAY ${r.data.values.join('|')}');
  }
  final thr = await db.customSelect(
    'SELECT code, date, payload_json FROM fact_threshold_daily ORDER BY code, date',
  ).get();
  for (final r in thr) {
    out.add('THR ${r.data.values.join('|')}');
  }
  final dec = await db.customSelect(
    'SELECT code, date, payload_json FROM fact_decision_daily ORDER BY code, date',
  ).get();
  for (final r in dec) {
    out.add('DEC ${r.data.values.join('|')}');
  }
  return out;
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('CalcScope 局部重算的结果与全量重算逐行一致', () async {
    final days = _tradingDays(24);
    final changeDay = days[10];

    // A：先全量算好，再插一笔流水，然后按 scope 局部重算
    final dbA = AppDatabase.memory();
    addTearDown(dbA.close);
    await _seed(dbA, days);
    final pipeA = CalcPipeline(dbA);
    final full = await pipeA.run(full: true);
    expect(full.tradingDays, 24);
    expect(full.scoped, isFalse);

    await dbA.into(dbA.factTrades).insert(FactTradesCompanion.insert(
          date: changeDay,
          code: '510300',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: -400,
          price: const Value(4.3),
          amount: 1720,
          tradeClass: 'sell',
          dedupKey: 'a2',
        ));
    final acc = await (dbA.select(dbA.dimAccounts)
          ..where((t) => t.code.equals('510300') & t.holder.equals('张三')))
        .getSingle();
    final scoped = await CalcPipeline(
      dbA,
      scope: CalcScope(accountIds: {acc.id}, fromDate: changeDay),
    ).run();
    expect(scoped.scoped, isTrue, reason: '应走局部重算而不是全量');
    // 只重写受影响账户在受影响日之后的行：另一只标的的账本行一行都不该被写
    expect(scoped.positionRows, lessThan(full.positionRows));

    // B：同一笔流水，直接全量重算
    final dbB = AppDatabase.memory();
    addTearDown(dbB.close);
    await _seed(dbB, days);
    await dbB.into(dbB.factTrades).insert(FactTradesCompanion.insert(
          date: changeDay,
          code: '510300',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: -400,
          price: const Value(4.3),
          amount: 1720,
          tradeClass: 'sell',
          dedupKey: 'a2',
        ));
    await CalcPipeline(dbB).run(full: true);

    final a = await _snapshot(dbA);
    final b = await _snapshot(dbB);
    expect(a.length, b.length, reason: '行数应一致（L2/L3/L5/L6）');
    expect(a, b, reason: '局部重算结果必须与全量重算逐行一致');

    // 水位线仍然推进到最新交易日
    for (final db in [dbA, dbB]) {
      final st = {for (final s in await db.select(db.calcStates).get()) s.layer: s.lastDate};
      for (final l in ['L2', 'L3', 'L4', 'L5', 'L6']) {
        expect(st[l], days.last, reason: '$l watermark');
      }
    }
  });

  test('CalcScope：改到更早日期时，从该日期起重算（之前的行不动）', () async {
    final days = _tradingDays(20);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db, days);
    await CalcPipeline(db).run(full: true);
    final acc = await (db.select(db.dimAccounts)
          ..where((t) => t.code.equals('510300') & t.holder.equals('张三')))
        .getSingle();

    // 补一笔「更早」的买入（days[4]）→ scope 的 fromDate 取 days[4]
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: days[4],
          code: '510300',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: 100,
          price: const Value(4.05),
          amount: -405,
          tradeClass: 'buy',
          dedupKey: 'a0',
        ));
    await CalcPipeline(
      db,
      scope: CalcScope(accountIds: {acc.id}, fromDate: days[4]),
    ).run();

    final day4 = await (db.select(db.factPositionDaily)
          ..where((t) => t.accountId.equals(acc.id) & t.date.equals(days[4])))
        .getSingle();
    expect(day4.holdingQty, 1100, reason: 'days[4] 的持仓要含这笔补记的 100');
    final day3 = await (db.select(db.factPositionDaily)
          ..where((t) => t.accountId.equals(acc.id) & t.date.equals(days[3])))
        .getSingle();
    expect(day3.holdingQty, 1000, reason: 'days[4] 之前不受影响（只有 days[0] 那笔 1000）');
  });

  test('「忽略的证券代码」= 导入时整行忽略：加进忽略清单会清掉库里已入库的流水/账户/账本，之后不在追踪与候选里', () async {
    final days = _tradingDays(10);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seed(db, days);
    // 一只场外货币基金（无前复权行情、invest_type 为空），模拟旧版本 Excel 漏过滤时已入库
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '940018',
          name: const Value('示例货基'),
        ));
    await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(holder: '张三', channel: '基金', code: '940018'));
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: days[0],
          code: '940018',
          holder: const Value('张三'),
          channel: const Value('基金'),
          qty: 10000,
          price: const Value(1.0),
          amount: -10000,
          tradeClass: 'buy',
          dedupKey: 'm1',
        ));
    final acc940018 = await (db.select(db.dimAccounts)..where((t) => t.code.equals('940018'))).getSingle();
    // 残留的账本 / 指标 / 决策 / 行情 / 待重算任务：验证 purge 一并清掉
    await db.into(db.factPositionDaily).insert(FactPositionDailyCompanion.insert(
          accountId: acc940018.id,
          date: days[0],
          holdingQty: const Value(10000),
        ));
    await db.into(db.factAccountDaily).insert(FactAccountDailyCompanion.insert(
          accountId: acc940018.id,
          date: days[0],
          investCost: const Value(10000),
          balance: const Value(10000),
        ));
    await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
          code: '940018',
          date: days[0],
          closeQfq: 1.0,
        ));
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(code: '940018', date: days[0]));
    await db.into(db.factQuoteRaw).insert(FactQuoteRawCompanion.insert(
          code: '940018',
          date: days[0],
          close: 1.0,
          fetchedAt: '2025-03-03T00:00:00Z',
        ));
    await db.into(db.recalcQueue).insert(RecalcQueueCompanion.insert(layer: 'L6', scope: '940018', createdAt: 'x'));

    final tracking = TrackingService(db);
    final autoSync = TradeAutoSyncService(db);
    expect(await tracking.trackedCodes(), contains('940018'), reason: '入库后、忽略前持仓默认纳入追踪');

    // 唯一的一份排除清单：自动同步交易流水设置里的「忽略的证券代码」
    await autoSync.saveSettings(const TradeAutoSyncSettings(excludedCodes: {'949999', '940018'}));
    expect(await IgnoredCodesService(db).codes(), {'949999', '940018'});

    // 清单变动 → applyIgnoredChange 清理库里残留（忽略 = 导入时整行忽略、库里不留它的流水）
    final res = await tracking.applyIgnoredChange(added: const {'940018'}, removed: const {});
    expect(res.needRecalc, isFalse);
    expect(res.purged.changed, isTrue);
    expect(res.purged.codes, {'940018'});
    expect(res.purged.trades, 1);
    expect(res.purged.accounts, 1);
    expect(res.purged.positions, 1);
    expect(res.purged.accountDays, 1);
    expect(res.purged.quotes, 1);
    expect(res.purged.summary, contains('940018'));

    // 流水、账户、账本、指标/决策、行情、待重算任务全部清掉；品种目录保留
    expect(await (db.select(db.factTrades)..where((t) => t.code.equals('940018'))).get(), isEmpty);
    expect(await (db.select(db.dimAccounts)..where((t) => t.code.equals('940018'))).get(), isEmpty);
    expect(await (db.select(db.factPositionDaily)..where((t) => t.accountId.equals(acc940018.id))).get(), isEmpty);
    expect(await (db.select(db.factAccountDaily)..where((t) => t.accountId.equals(acc940018.id))).get(), isEmpty);
    expect(await (db.select(db.factIndicatorDaily)..where((t) => t.code.equals('940018'))).get(), isEmpty);
    expect(await (db.select(db.factDecisionDaily)..where((t) => t.code.equals('940018'))).get(), isEmpty);
    expect(await (db.select(db.factQuoteRaw)..where((t) => t.code.equals('940018'))).get(), isEmpty);
    expect(await (db.select(db.recalcQueue)..where((t) => t.scope.equals('940018'))).get(), isEmpty);
    expect(await (db.select(db.dimInstruments)..where((t) => t.code.equals('940018'))).get(), hasLength(1),
        reason: '品种目录保留（仍可作为自选手动添加）');

    // 清理后不在追踪、不在「不取行情」清单（库里已经没有它）；目录里仍可手动添加
    expect((await tracking.trackedCodes()).contains('940018'), isFalse);
    expect(await tracking.notQuotedCodes(), isEmpty);
    expect((await tracking.list()).any((e) => e.code == '940018'), isFalse);
    expect((await tracking.addableCandidates()).any((e) => e.code == '940018'), isTrue);

    // 全量重算也再算不出 940018 的持仓（库里没有它的流水）
    await CalcPipeline(db).run(full: true);
    final pos = await (db.select(db.factPositionDaily)..where((t) => t.date.equals(days[9]))).get();
    expect(pos.where((p) => p.holdingQty == 10000), isEmpty);

    // 手动添加优先：加进追踪池后即使还在忽略清单里也照常要取行情（只是流水仍不导入）
    expect(await tracking.add(<String>['940018']), 1);
    expect(await tracking.trackedCodes(), contains('940018'), reason: '手动添加优先于忽略清单');
    expect(await tracking.notQuotedCodes(), isEmpty);
  });
}
