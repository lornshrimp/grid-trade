import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// v1.0 任务 2.4：计算段取消 → 事务回滚，L2–L6 与水位保持取消前状态。
List<String> _tradingDays(int n) {
  final out = <String>[];
  var d = DateTime(2025, 1, 2);
  while (out.length < n) {
    if (d.weekday <= 5) {
      out.add(
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      );
    }
    d = d.add(const Duration(days: 1));
  }
  return out;
}

Future<AppDatabase> _seed() async {
  final db = AppDatabase.memory();
  final days = _tradingDays(20);
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '510300',
        name: const Value('沪深300ETF'),
        investType: const Value('指数基金'),
        investWay: const Value('场内'),
        refRatio: const Value(1.0),
        isInvested: const Value(true),
        groupName: const Value('A股'),
      ));
  for (var i = 0; i < days.length; i++) {
    await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
    final px = 4.0 + i * 0.01;
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '510300',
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
  await db.into(db.factTrades).insert(FactTradesCompanion.insert(
        date: days[0],
        code: '510300',
        holder: const Value('张三'),
        channel: const Value('证券'),
        qty: 1000,
        price: const Value(4.0),
        amount: -4000,
        tradeClass: 'buy',
        dedupKey: 'k1',
      ));
  return db;
}

String _dump<T>(List<T> rows) => rows.map((e) => e.toString()).join('\n');

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('CalcPipeline：取消（isCancelled）→ 抛 JobCancelled 并回滚，账本/决策/水位与取消前一致', () async {
    final db = await _seed();
    addTearDown(db.close);

    // 先正常全量算一次，得到基线物化结果
    final base = await CalcPipeline(db).run(full: true);
    expect(base.decisionRows, greaterThan(0));
    final decisionsBefore = _dump(await db.select(db.factDecisionDaily).get());
    final positionsBefore = _dump(await db.select(db.factPositionDaily).get());
    final statesBefore = _dump(await db.select(db.calcStates).get());
    final engineMetaBefore = await (db.select(db.appMeta)..where((t) => t.key.equals('calc.ledger_engine_version'))).get();

    // 再跑一次全量：进度回调到第 6 次时要求取消（此时早已删表、进入计算）
    var calls = 0;
    final pipe = CalcPipeline(
      db,
      onProgress: (label, progress) async {
        calls++;
      },
      isCancelled: () => calls >= 6,
    );
    await expectLater(pipe.run(full: true), throwsA(isA<JobCancelled>()));

    // 事务回滚：账本、决策、水位、口径版本全部与取消前一致（没有半截决策）。
    expect(_dump(await db.select(db.factDecisionDaily).get()), decisionsBefore);
    expect(_dump(await db.select(db.factPositionDaily).get()), positionsBefore);
    expect(_dump(await db.select(db.calcStates).get()), statesBefore);
    final engineMetaAfter = await (db.select(db.appMeta)..where((t) => t.key.equals('calc.ledger_engine_version'))).get();
    expect(_dump(engineMetaAfter), _dump(engineMetaBefore));

    // 取消后仍可正常重跑（增量不报错、物化结果仍与取消前一致）
    final again = await CalcPipeline(db).run(full: false);
    expect(again.decisionRows, 0); // 水位没被取消打乱：增量没有重复写入
    expect(_dump(await db.select(db.factDecisionDaily).get()), decisionsBefore);
  });

  test('CalcPipeline：未取消（isCancelled 恒 false）时事务正常提交', () async {
    final db = await _seed();
    addTearDown(db.close);
    final rep = await CalcPipeline(db, isCancelled: () => false).run(full: true);
    expect(rep.decisionRows, greaterThan(0));
  });
}
