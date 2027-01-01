// 「决策台采纳当前网格」的数据层测试：
//  - adoptDecision 生成 adopted 历史网格版本（同一天重复采纳原地更新、不增版本）；
//  - 采纳后立刻刷新 adjust_flag：与刚采纳的网格一致的标的马上不再「需调整」，payload 里的 adjustFlag 同步改写；
//  - 之后的 CalcPipeline 全量重算按同一份历史网格写入「需调整」：旧基准有变化的才为 1；
//  - adoptedAsOf 返回生效日不晚于当期的最近一个已采纳 / 迁移版本。

import 'package:core_calc/core_calc.dart' as cc;
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

List<String> _tradingDays(int n) {
  final out = <String>[];
  var d = DateTime(2025, 1, 2);
  while (out.length < n) {
    if (d.weekday <= 5) out.add(d.toIso8601String().substring(0, 10));
    d = d.add(const Duration(days: 1));
  }
  return out;
}

Future<AppDatabase> _seed() async {
  final db = AppDatabase.memory();
  final days = _tradingDays(10);
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '510300',
        name: const Value('沪深300ETF'),
        investType: const Value('指数基金'),
        investWay: const Value('场内'),
        indexCode: const Value('000300'),
        refRatio: const Value(1.0),
        isInvested: const Value(true),
        groupName: const Value('A股'),
      ));
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '510500',
        name: const Value('中证500ETF'),
        investType: const Value('指数基金'),
        investWay: const Value('场内'),
        indexCode: const Value('000300'),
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
  await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(
        code: '510500',
        createdAt: '2025-01-01T00:00:00Z',
      ));
  await CalcPipeline(db).run(full: true);
  return db;
}

void main() {
  test('adoptDecision：采纳后当日「需调整」立刻清零，同日重复采纳原地更新，变化才标需调整', () async {
    final db = await _seed();
    addTearDown(db.close);
    final svc = SuggestionService(db);
    final date = (await svc.latestDecisionDate())!;

    Future<Map<String, FactDecisionDailyData>> decisionsOn(String d) async {
      final rows = await (db.select(db.factDecisionDaily)..where((t) => t.date.equals(d))).get();
      return {for (final r in rows) r.code: r};
    }

    // 采纳前：还没有任何历史网格 → 有买卖量的标的全部按首期建网格标「需调整」
    for (final r in (await decisionsOn(date)).values) {
      expect(r.adjustFlag, isTrue, reason: '${r.code} 无历史网格时应需调整');
    }
    expect(await svc.adoptedAsOf(date), isNull);

    // 第一次采纳
    final rep = await svc.adoptDecision(date: date, note: '按建议调整完');
    expect(rep.effectiveDate, date);
    expect(rep.replacedExisting, isFalse);
    expect(rep.previousVersionId, isNull);
    expect(rep.added, 2, reason: '两只都有买卖量，上期没有 → added');
    expect(rep.adjustCleared, 2);
    expect(rep.adjustRaised, 0);

    final ver = await (db.select(db.suggestionVersions)..where((t) => t.id.equals(rep.versionId))).getSingle();
    expect(ver.status, 'adopted');
    expect(ver.source, 'app');
    expect(ver.note, '按建议调整完');

    // 采纳后：当日两条立刻不再需调整，payload 里的 adjustFlag 同步改写成 0
    for (final r in (await decisionsOn(date)).values) {
      expect(r.adjustFlag, isFalse, reason: '${r.code} 采纳后应与历史网格一致');
      expect(r.payloadJson, isNotNull);
      expect(r.payloadJson, contains('"adjustFlag":0'));
    }
    // adoptedAsOf 取到刚采纳的版本；早于生效日的日期取不到
    expect((await svc.adoptedAsOf(date))?.id, rep.versionId);
    expect(await svc.adoptedAsOf('2000-01-01'), isNull);

    // 同一天再次采纳（如改参数重算后又采纳）：原地更新同一条版本，不新增
    final rep2 = await svc.adoptDecision(date: date, note: '再确认一次');
    expect(rep2.versionId, rep.versionId);
    expect(rep2.replacedExisting, isTrue);
    expect((await svc.versions()).length, 1);
    expect((await svc.itemsOf(rep.versionId)).length, 2);

    // 模拟「历史网格与未来决策不同」：把 510300 的买入量改掉，再全量重算 → 只有它标需调整
    final item = (await svc.itemsOf(rep.versionId)).firstWhere((e) => e.code == '510300');
    await (db.update(db.suggestionItems)..where((t) => t.id.equals(item.id)))
        .write(SuggestionItemsCompanion(buyOrderQty: Value((item.buyOrderQty ?? 0) + 100)));
    await CalcPipeline(db).run(full: true);
    final after = await decisionsOn(date);
    expect(after['510300']!.adjustFlag, isTrue, reason: '与历史网格基准相比买入量变了 → 需调整');
    expect(after['510500']!.adjustFlag, isFalse, reason: '与历史网格一致 → 不标需调整');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('adoptDecision：同日的旧草稿被清理，与上一版对比的差异标记正确', () async {
    final db = await _seed();
    addTearDown(db.close);
    final svc = SuggestionService(db);
    final date = (await svc.latestDecisionDate())!;

    // 旧版本（迁移来的历史网格，生效日更早）：510300 数值不同；510159 本期不存在
    final baseId = await db.into(db.suggestionVersions).insert(SuggestionVersionsCompanion.insert(
          effectiveDate: '2025-01-03',
          generatedAt: '2025-01-03T00:00:00Z',
          status: const Value('migrated'),
        ));
    await db.into(db.suggestionItems).insert(SuggestionItemsCompanion.insert(
          versionId: baseId,
          code: '510300',
          upStep: const Value(999.0),
          downStep: const Value(0.1),
          buyOrderQty: const Value(100.0),
          sellOrderQty: const Value(100.0),
        ));

    // 旧流程留下的同日草稿
    final draft = await svc.generate(note: '旧草稿');
    expect(draft.versionId, isNot(baseId));

    final rep = await svc.adoptDecision(date: date);
    expect(rep.versionId, isNot(draft.versionId));
    expect(rep.previousVersionId, baseId);
    expect(rep.changed, 1); // 510300
    expect(rep.added, 1); // 510500
    expect(rep.removed, 0);
    // 同日草稿被删除，只剩迁移版本 + 新采纳版本
    final vs = await svc.versions();
    expect(vs.map((v) => v.status).toList(), ['adopted', 'migrated']);
    expect(rep.adjustRaised, 0);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('DecisionEngine.adjustFlag 基准：gridAsOf 取生效日不晚于当期的最近一条', () {
    final list = <GridRecordEntry>[
      (date: '2025-01-05', rec: const cc.GridRecord(buyQty: 100, sellQty: 0, upRatio: 0.1, downRatio: 0.1)),
      (date: '2025-02-01', rec: const cc.GridRecord(buyQty: 200, sellQty: 0, upRatio: 0.1, downRatio: 0.1)),
    ];
    expect(gridAsOf(list, '2025-01-04'), isNull);
    expect(gridAsOf(list, '2025-01-05')!.buyQty, 100);
    expect(gridAsOf(list, '2025-01-20')!.buyQty, 100);
    expect(gridAsOf(list, '2025-02-10')!.buyQty, 200);
  });
}
