import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

class _IndexProvider implements MarketDataProvider {
  _IndexProvider(this.bars);
  final List<RawBar> bars;

  @override
  String get name => 'fake';

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) async => const [];
  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async => const [];
  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async => const [];
  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) async => bars;
  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async => const [];
  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async => const [];
}

List<String> _weekdays(int n) {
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

RawBar _bar(String code, String date, double close) => RawBar(
      code: code,
      date: date,
      open: close,
      high: close,
      low: close,
      close: close,
      preClose: close,
      changePct: 0,
      volume: 1000,
      amount: 10000,
      turnover: 1,
      amplitude: 1,
    );

Future<void> _seedCalcRows(AppDatabase db) async {
  await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
        code: '510300', date: '2026-12-21', closeQfq: 4.0, payloadJson: const Value('{}'), calcVersion: const Value('t'),
      ));
  await db.into(db.factThresholdDaily).insert(FactThresholdDailyCompanion.insert(code: '510300', date: '2026-12-21'));
  await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(code: '510300', date: '2026-12-21'));
  await db.into(db.factPositionDaily).insert(FactPositionDailyCompanion.insert(accountId: 1, date: '2026-12-21'));
  for (final l in ['L2', 'L3', 'L4', 'L5', 'L6']) {
    await db.into(db.calcStates).insert(CalcStatesCompanion.insert(layer: l, lastDate: const Value('2026-12-21')));
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('updateIndexLink 绑定指数/参考比例：补 dim_indices、清 L4–L6 与水位、保留 L2/L3；重复保存无变化', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          investType: const Value('基金'),
          investWay: const Value('场内'),
        ));
    await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(code: '510300', createdAt: '2026-12-21T00:00:00Z'));
    await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(
          code: '000300',
          name: const Value('沪深300'),
          valuationName: const Value('沪深300'),
          investType: const Value('指数'),
        ));
    await _seedCalcRows(db);

    final svc = InstrumentCatalogService(db);
    final cands = await svc.indexCandidates();
    expect(cands.map((e) => e.code), contains('000300'));
    expect(cands.firstWhere((e) => e.code == '000300').name, '沪深300');

    final r = await svc.updateIndexLink('510300', indexCode: '000300', refRatio: 0.8);
    expect(r.changed, isTrue);
    expect(r.indexChanged, isTrue);
    expect(r.needsIndexSync, isTrue, reason: '尚无指数行情，需要先同步');

    final row = (await db.select(db.dimInstruments).get()).single;
    expect(row.indexCode, '000300');
    expect(row.indexName, '沪深300');
    expect(row.refRatio, 0.8);

    expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
    expect(await db.select(db.factThresholdDaily).get(), isEmpty);
    expect(await db.select(db.factDecisionDaily).get(), isEmpty);
    final layers = (await db.select(db.calcStates).get()).map((e) => e.layer).toSet();
    expect(layers, {'L2', 'L3'});
    expect(await db.select(db.factPositionDaily).get(), hasLength(1), reason: '账本 L2 保留');

    // 列表视图：显式 indexCode + 名称 + 参考比例
    final links = await svc.instrumentLinks();
    expect(links, hasLength(1));
    expect(links.single.effectiveIndexCode, '000300');
    expect(links.single.indexName, '沪深300');
    expect(links.single.refRatio, 0.8);
    expect(links.single.byNameOnly, isFalse);
  });

  test('updateIndexLink 仅改参考比例时无需同步指数；清除关联；新指数自动补 dim_indices', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          investType: const Value('基金'),
          investWay: const Value('场内'),
        ));
    // 手动追踪（进入追踪列表）
    await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(code: '510300', createdAt: '2026-12-21T00:00:00Z'));
    final svc = InstrumentCatalogService(db);
    final r1 = await svc.updateIndexLink('510300', indexCode: '000300', indexName: '沪深300', refRatio: 0.8);
    expect(r1.indexChanged, isTrue);
    final dimIdx = (await db.select(db.dimIndices).get()).single;
    expect(dimIdx.code, '000300');
    expect(dimIdx.name, '沪深300');
    expect(dimIdx.valuationName, '沪深300');
    expect(dimIdx.investType, '指数');

    // 补上指数行情后，仅改比例 → 无需同步指数
    await db.into(db.factQuoteRaw).insert(FactQuoteRawCompanion.insert(
          code: '000300', date: '2026-12-21', close: 4000, fetchedAt: 't', open: const Value(4000),
        ));
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '000300', date: '2026-12-21', qfqOpen: 4000, qfqHigh: 4000, qfqLow: 4000,
          qfqClose: 4000, hfqClose: 4000, rawClose: 4000, adjFactor: 1,
        ));
    final r2 = await svc.updateIndexLink('510300', indexCode: '000300', indexName: '沪深300', refRatio: 0.6);
    expect(r2.changed, isTrue);
    expect(r2.indexChanged, isFalse);
    expect(r2.needsIndexSync, isFalse);
    expect((await db.select(db.dimInstruments).get()).single.refRatio, 0.6);

    final r3 = await svc.updateIndexLink('510300', indexCode: '000300', indexName: '沪深300', refRatio: 0.6);
    expect(r3.changed, isFalse);

    final links = await svc.instrumentLinks();
    expect(links.single.code, '510300');
    expect(links.single.effectiveIndexCode, '000300');
    expect(links.single.byNameOnly, isFalse);

    final r4 = await svc.updateIndexLink('510300', indexCode: null, refRatio: null);
    expect(r4.changed, isTrue);
    expect(r4.indexChanged, isTrue);
    expect(r4.needsIndexSync, isFalse);
    final cleared = (await db.select(db.dimInstruments).get()).single;
    expect(cleared.indexCode, isNull);
    expect(cleared.indexName, isNull);
    expect(cleared.refRatio, isNull);

    // 非法参考比例
    expect(() => svc.updateIndexLink('510300', indexCode: '000300', refRatio: 11), throwsStateError);
  });

  test('新追踪标的绑定指数 + 参考比例后：L4–L6 重算，指数分位参与 U（估值修正项生效）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _weekdays(40);
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '600000',
          name: const Value('示例银行'),
          investType: const Value('股票'),
          investWay: const Value('场内'),
        ));
    await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(code: '600000', createdAt: '2025-01-01T00:00:00Z'));
    for (var i = 0; i < days.length; i++) {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
      final px = 10.0 + i * 0.02 + (i % 5) * 0.2;
      final idxPx = 3800.0 + i * 8.0 + (i % 7) * 4.0;
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '600000', date: days[i], qfqOpen: px, qfqHigh: px * 1.02, qfqLow: px * 0.98,
            qfqClose: px, hfqClose: px, rawClose: px, adjFactor: 1.0,
          ));
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '000300', date: days[i], qfqOpen: idxPx, qfqHigh: idxPx * 1.01, qfqLow: idxPx * 0.99,
            qfqClose: idxPx, hfqClose: idxPx, rawClose: idxPx, adjFactor: 1.0,
          ));
    }
    await CalcPipeline(db).run(full: true);
    final u0 = (await (db.select(db.factThresholdDaily)
              ..where((t) => t.code.equals('600000') & t.date.equals(days.last)))
            .getSingle())
        .priceAdjUndervalue;
    expect(u0, isNotNull);

    // 绑定对应指数与参考比例 → 清 L4–L6
    final up = await InstrumentCatalogService(db).updateIndexLink('600000', indexCode: '000300', indexName: '沪深300', refRatio: 0.8);
    expect(up.changed, isTrue);
    expect(up.indexChanged, isTrue, reason: '首次绑定指数');
    expect(up.needsIndexSync, isTrue, reason: '首次绑定指数会先同步/检查指数行情');
    await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
          indexName: '沪深300', date: days[5], undervalueRatio: const Value(0.4),
        ));
    expect(await db.select(db.factThresholdDaily).get(), isEmpty);

    // 增量计算（L4–L6 水位已清空 → 恢复重建全部指标/阈值/决策）
    await CalcPipeline(db).run();
    final indIndex = await (db.select(db.factIndicatorDaily)..where((t) => t.code.equals('000300'))).get();
    expect(indIndex, isNotEmpty, reason: '关联指数参与 L4');
    final u1 = (await (db.select(db.factThresholdDaily)
              ..where((t) => t.code.equals('600000') & t.date.equals(days.last)))
            .getSingle())
        .priceAdjUndervalue;
    expect(u1, isNotNull);
    expect(u1, isNot(equals(u0)), reason: '参考比例与指数分位应改变 U');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('syncSymbol(isIndex:true) 把指数 raw 同步写入 fact_quote_adj（qfq=raw、factor=1）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = MarketSyncService(db, _IndexProvider([
      _bar('000300', '2026-12-18', 3950),
      _bar('000300', '2026-12-21', 4000),
    ]));
    final sum = await svc.syncSymbol('000300', isIndex: true);
    expect(sum.ok, isTrue);
    expect(sum.barsWritten, 2);
    final raw = await (db.select(db.factQuoteRaw)..orderBy([(t) => OrderingTerm.asc(t.date)])).get();
    expect(raw.map((e) => e.close), [3950, 4000]);
    final adj = await (db.select(db.factQuoteAdj)..orderBy([(t) => OrderingTerm.asc(t.date)])).get();
    expect(adj, hasLength(2));
    expect(adj.map((e) => e.qfqClose), [3950, 4000]);
    expect(adj.every((e) => e.adjFactor == 1.0), isTrue);
    expect(adj.every((e) => e.hfqClose == e.rawClose), isTrue);
  });
}