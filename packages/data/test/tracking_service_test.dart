import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// 构造 n 个工作日交易日（2025-01-02 起）。
List<String> _tradingDays(int n) {
  final out = <String>[];
  var d = DateTime(2025, 1, 2);
  while (out.length < n) {
    if (d.weekday <= 5) {
      out.add('${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
    }
    d = d.add(const Duration(days: 1));
  }
  return out;
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  Future<AppDatabase> buildDb(List<String> days) async {
    final db = AppDatabase.memory();
    // 510300：场内基金，有持仓；510500：场内基金，无持仓；000300：指数基准；518999：贵金属/指数型，不可追踪
    for (final r in [
      ('510300', '沪深300ETF', '基金', '场内', '沪深300'),
      ('510500', '中证500ETF', '基金', '场内', '中证500'),
      ('000300', '沪深300', '指数', '指数', null),
      ('518999', '示例贵金属指数', '贵金属', '指数', null),
    ]) {
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: r.$1,
            name: Value(r.$2),
            investType: Value(r.$3),
            investWay: Value(r.$4),
            indexName: Value(r.$5),
          ));
    }
    await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));
    await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(holder: '张三', channel: '证券', code: '510300'));

    for (var i = 0; i < days.length; i++) {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
      for (final p in [('510300', 4.0 + i * 0.01), ('510500', 6.0 + i * 0.02), ('000300', 3800.0 + i * 8.0)]) {
        await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
              code: p.$1,
              date: days[i],
              qfqOpen: p.$2,
              qfqHigh: p.$2,
              qfqLow: p.$2,
              qfqClose: p.$2,
              hfqClose: p.$2,
              rawClose: p.$2,
              adjFactor: 1.0,
            ));
      }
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

  test('TrackingService：当前持仓自动包含且不可移除；手动添加/移除 + 失效 L4–L6', () async {
    final days = _tradingDays(10);
    final db = await buildDb(days);
    addTearDown(db.close);
    final svc = TrackingService(db);

    // 初始：只有持仓 510300，自动纳入且锁定
    expect(await svc.trackedCodes(), {'510300'});
    var list = await svc.list();
    expect(list.map((e) => e.code).toList(), ['510300']);
    expect(list.first.isHeld, isTrue);
    expect(list.first.locked, isTrue);
    expect(list.first.heldQty, 1000);

    // 候选：只含未追踪的场内基金/股票，不含指数/贵金属基准，不含已追踪
    final cand = await svc.addableCandidates();
    expect(cand.map((e) => e.code).toList(), ['510500']);

    // 持仓标的不可移除
    await expectLater(svc.remove(['510300']), throwsA(isA<StateError>()));

    // 先跑一次全量计算 → 物化 L2–L6
    await CalcPipeline(db).run(full: true);
    expect((await db.select(db.calcStates).get()).map((e) => e.layer).toSet(), {'L2', 'L3', 'L4', 'L5', 'L6'});
    expect((await db.select(db.factDecisionDaily).get()).map((e) => e.code).toSet(), {'510300'});

    // 添加 510500 → 手动列表增加，L4–L6 清空、L2/L3 水位保留
    expect(await svc.add(['510500', '000300', 'UNKNOWN']), 1); // 000300 指数、UNKNOWN 不存在 → 忽略
    expect(await svc.trackedCodes(), {'510300', '510500'});
    list = await svc.list();
    expect(list.map((e) => e.code).toList(), ['510300', '510500']); // 持仓在前
    expect(list[1].isManual, isTrue);
    expect(list[1].isHeld, isFalse);
    expect(await db.select(db.factDecisionDaily).get(), isEmpty);
    expect(await db.select(db.factThresholdDaily).get(), isEmpty);
    expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
    expect((await db.select(db.calcStates).get()).map((e) => e.layer).toSet(), {'L2', 'L3'});

    // 增量计算（L4–L6 水位已失效）→ 两只追踪标的都有决策
    final rep = await CalcPipeline(db).run();
    expect(rep.decisionRows, 20);
    expect(rep.positionRows, 0); // L2 不重写
    expect((await db.select(db.factDecisionDaily).get()).map((e) => e.code).toSet(), {'510300', '510500'});

    // 移除 510500 → 再次失效；重算后只剩 510300
    expect(await svc.remove(['510500']), 1);
    expect(await svc.trackedCodes(), {'510300'});
    expect(await db.select(db.factDecisionDaily).get(), isEmpty);
    await CalcPipeline(db).run();
    expect((await db.select(db.factDecisionDaily).get()).map((e) => e.code).toSet(), {'510300'});

    // 建议版本只包含追踪标的
    final s = SuggestionService(db);
    final diff = await s.generate();
    final items = await s.itemsOf(diff.versionId);
    expect(items.map((e) => e.code).toList(), ['510300']);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('TrackingService：空库安全（无品种、无持仓、无追踪）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TrackingService(db);
    expect(await svc.trackedCodes(), isEmpty);
    expect(await svc.list(), isEmpty);
    expect(await svc.addableCandidates(), isEmpty);
    expect(await svc.add(['510300']), 0);
    expect(await svc.remove(['510300']), 0);
    expect(await SuggestionService(db).latestDecisionDate(), isNull);
  });
}