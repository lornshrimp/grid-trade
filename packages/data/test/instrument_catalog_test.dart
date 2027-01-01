import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

class _FakeSearchProvider implements MarketDataProvider {
  _FakeSearchProvider(this.byKeyword);

  final Map<String, List<SymbolSuggestion>> byKeyword;
  final List<String> queries = [];

  @override
  String get name => 'fake';

  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async {
    queries.add(keyword);
    return byKeyword[keyword] ?? const [];
  }

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) async => const [];

  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async => const [];

  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async => const [];

  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) async => const [];

  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async => const [];
}

SymbolSuggestion _sug(
  String code,
  String name, {
  String classify = 'AStock',
  String marketType = '1',
  String securityTypeName = '沪A',
}) =>
    SymbolSuggestion(
      code: code,
      name: name,
      classify: classify,
      securityTypeName: securityTypeName,
      marketType: marketType,
      quoteId: '$marketType.$code',
    );

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('SymbolSuggestion：场内可交易筛选与类型映射', () {
    expect(_sug('600519', '贵州茅台').isOnExchange, isTrue);
    expect(_sug('600519', '贵州茅台').investType, '股票');
    expect(_sug('510300', '沪深300ETF', classify: 'Fund', securityTypeName: '基金').isOnExchange, isTrue);
    expect(_sug('510300', '沪深300ETF', classify: 'Fund', securityTypeName: '基金').investType, '基金');
    // 科创板（classify=23）与北交所（classify=NEEQ，type=京A）也是场内 A 股
    expect(_sug('688999', '示例科技', classify: '23', securityTypeName: '科创板').isOnExchange, isTrue);
    expect(_sug('688999', '示例科技', classify: '23', securityTypeName: '科创板').investType, '股票');
    expect(_sug('920002', '万达轴承', classify: 'NEEQ', marketType: '_TB', securityTypeName: '京A').isOnExchange, isTrue);
    expect(_sug('920002', '万达轴承', classify: 'NEEQ', marketType: '_TB', securityTypeName: '京A').investType, '股票');
    // 债券 / B 股 / 板块不可追踪
    // 场外基金 / 指数 / 港股 / 美股 / 板块 → 不可在场内追踪
    expect(_sug('001051', '华夏上证50ETF联接A', classify: 'OTCFUND', marketType: '6', securityTypeName: '基金').isOnExchange, isFalse);
    expect(_sug('000300', '沪深300', classify: 'Index', securityTypeName: '指数').isOnExchange, isFalse);
    expect(_sug('82846', '安硕沪深三百-R', classify: 'HK', marketType: '5', securityTypeName: '港股').isOnExchange, isFalse);
    expect(_sug('BK0896', '白酒', classify: 'BK', securityTypeName: '板块').isOnExchange, isFalse);
  });

  test('InstrumentCatalogService：upsert 新增/补全不覆盖既有字段；resolveMissing 按代码补齐类型与方式', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final catalog = InstrumentCatalogService(db);

    // 1) 搜索结果新增品种
    expect(await catalog.upsertFromSuggestion(_sug('600519', '贵州茅台')), isTrue);
    var rows = await db.select(db.dimInstruments).get();
    expect(rows.single.code, '600519');
    expect(rows.single.name, '贵州茅台');
    expect(rows.single.investType, '股票');
    expect(rows.single.investWay, '场内');

    // 2) 非场内品种不写入
    expect(
      await catalog.upsertFromSuggestion(_sug('001051', '华夏上证50ETF联接A', classify: 'OTCFUND', marketType: '6', securityTypeName: '基金')),
      isFalse,
    );

    // 3) 导入流水生成的占位行（只有 code+name）：补齐类型/方式，保留既有 indexName
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          indexName: const Value('沪深300'),
        ));
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '000300',
          name: const Value('沪深300'),
          investType: const Value('指数'),
          investWay: const Value('指数'),
        ));
    final provider = _FakeSearchProvider({
      '510300': [
        _sug('510300', '沪深300ETF华泰柏瑞', classify: 'Fund', securityTypeName: '基金'),
      ],
      // 000001 同时有股票与指数：应选 AStock 且代码精确匹配
      '000001': [
        _sug('000001', '上证指数', classify: 'Index', securityTypeName: '指数'),
        _sug('000001', '平安银行', classify: 'AStock', marketType: '2', securityTypeName: '深A'),
      ],
      '999999': [
        _sug('999999', '某场外基金', classify: 'OTCFUND', marketType: '6', securityTypeName: '基金'),
      ],
    });
    // 再建几行缺类型的占位行
    for (final c in ['000001', '999999']) {
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(code: c, name: Value('占位$c')));
    }

    final progress = <String>[];
    final r = await catalog.resolveMissing(provider, onProgress: (_, _, code) => progress.add(code));
    // 指数行 000300 不参与解析
    expect(provider.queries.toSet(), {'000001', '510300', '999999'});
    expect(progress.length, 3);
    expect(r.resolved, 2); // 510300 与 000001
    expect(r.unresolved, ['999999']);

    rows = await db.select(db.dimInstruments).get();
    final byCode = {for (final x in rows) x.code: x};
    expect(byCode['510300']!.investType, '基金');
    expect(byCode['510300']!.investWay, '场内');
    expect(byCode['510300']!.indexName, '沪深300', reason: '不覆盖既有对应指数');
    expect(byCode['510300']!.name, '沪深300ETF', reason: '已有名称不覆盖');
    expect(byCode['000001']!.investType, '股票');
    expect(byCode['000001']!.name, '占位000001', reason: '已有名称不覆盖');
    expect(byCode['999999']!.investType, isNull, reason: '场外基金不写入');
    expect(byCode['000300']!.investType, '指数');
  });

  test('TrackingService.invalidateLedgerAndCalc：清空 L2–L6 物化行与水位', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: '2026-01-05', isTradingDay: const Value(true)));
    await db.into(db.factPositionDaily).insert(FactPositionDailyCompanion.insert(accountId: 1, date: '2026-01-05'));
    await db.into(db.factAccountDaily).insert(FactAccountDailyCompanion.insert(accountId: 1, date: '2026-01-05'));
    await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
          code: '510300', date: '2026-01-05', closeQfq: 4.0, payloadJson: const Value('{}'), calcVersion: const Value('t'),
        ));
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(code: '510300', date: '2026-01-05'));
    for (final l in ['L2', 'L3', 'L4', 'L5', 'L6']) {
      await db.into(db.calcStates).insert(CalcStatesCompanion.insert(layer: l, lastDate: const Value('2026-01-05')));
    }

    await TrackingService(db).invalidateLedgerAndCalc();

    expect(await db.select(db.factPositionDaily).get(), isEmpty);
    expect(await db.select(db.factAccountDaily).get(), isEmpty);
    expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
    expect(await db.select(db.factDecisionDaily).get(), isEmpty);
    expect(await db.select(db.calcStates).get(), isEmpty);
  });
}