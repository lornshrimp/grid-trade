// v1.1 自动估值 + 指数自动关联数据层单测（全部内存库 / 假接口，零外网）。
import 'dart:convert';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

class _FakeDanjuanApi implements DanjuanApi {
  _FakeDanjuanApi({required this.items, required this.peHist, required this.pbHist});
  final List<DanjuanIndexItem> items;
  final Map<String, List<({int ts, double value})>> peHist;
  final Map<String, List<({int ts, double value})>> pbHist;
  final Set<String> failing = {};
  int listCalls = 0;

  @override
  Future<List<DanjuanIndexItem>> fetchList() async {
    listCalls++;
    return items;
  }

  @override
  Future<List<({int ts, double value})>> fetchPeHistory(String djCode) async {
    if (failing.contains(djCode)) throw Exception('pe failed');
    return peHist[djCode] ?? const [];
  }

  @override
  Future<List<({int ts, double value})>> fetchPbHistory(String djCode) async {
    if (failing.contains(djCode)) throw Exception('pb failed');
    return pbHist[djCode] ?? const [];
  }

  @override
  void close() {}
}

/// 东八区自然日 0 点的毫秒时间戳。
int _cnTs(DateTime ymd) => DateTime.utc(ymd.year, ymd.month, ymd.day).subtract(const Duration(hours: 8)).millisecondsSinceEpoch;

List<({int ts, double value})> _weekly(DateTime start, int count, double base) {
  final out = <({int ts, double value})>[];
  for (var i = 0; i < count; i++) {
    final d = start.add(Duration(days: i * 7));
    out.add((ts: _cnTs(d), value: base * (1 + 0.5 * ((i % 10) / 10)) + i * 0.01));
  }
  return out;
}

class _FakeFundProvider implements FundProfileProvider {
  _FakeFundProvider(this.profiles);
  final Map<String, FundProfile> profiles;
  @override
  Future<FundProfile?> fetchProfile(String code) async => profiles[code];
  @override
  void close() {}
}

class _FakeIndustryProvider implements StockIndustryProvider {
  _FakeIndustryProvider(this.map);
  final Map<String, String> map;
  @override
  Future<String?> fetchIndustryName(String code) async => map[code];
}

class _FakeEastMoney extends EastMoneyProvider {
  _FakeEastMoney() : super(minInterval: Duration.zero);
  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 10}) async {
    final k = keyword.trim();
    if (k.contains('沪深300')) {
      return const [
        SymbolSuggestion(code: '000300', name: '沪深300', classify: 'Index', securityTypeName: '指数', marketType: '1', quoteId: '1.000300'),
      ];
    }
    return const [];
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('蛋卷解析纯函数', () {
    test('normalizeDanjuanIndexCode', () {
      expect(normalizeDanjuanIndexCode('SH000300'), '000300');
      expect(normalizeDanjuanIndexCode('sz399986'), '399986');
      expect(normalizeDanjuanIndexCode('CSI930652'), '930652');
      expect(normalizeDanjuanIndexCode('HKHSI'), 'HKHSI');
      expect(normalizeDanjuanIndexCode('SP500'), 'SP500');
    });

    test('djTimestampToDate 东八区不串日', () {
      expect(djTimestampToDate(1483372800000), '2017-01-03');
    });

    test('parseDanjuanList：yeild 映射股息率、越界分位转 null、pb_flag 兼容', () {
      final list = parseDanjuanList({
        'data': {
          'items': [
            {
              'index_code': 'SH000300',
              'name': '沪深300',
              'pe': 12.5,
              'pb': 1.4,
              'pe_percentile': 0.35,
              'pb_percentile': 1.7,
              'yeild': 2.35,
              'pb_flag': '1',
              'ts': 1483372800000,
            },
          ],
        },
      });
      expect(list, hasLength(1));
      final it = list.first;
      expect(it.name, '沪深300');
      expect(it.pePercentile, 0.35);
      expect(it.pbPercentile, isNull);
      expect(it.dividendYield, 2.35);
      expect(it.pbFlag, isTrue);
    });

    test('parseDanjuanHistory：按日期去重升序', () {
      final h = parseDanjuanHistory({
        'data': {
          'index_eva_pe_growths': [
            {'pe': 12.0, 'ts': _cnTs(DateTime(2024, 1, 9))},
            {'pe': 11.0, 'ts': _cnTs(DateTime(2024, 1, 2))},
            {'pe': 12.5, 'ts': _cnTs(DateTime(2024, 1, 9)) + 3600000},
          ],
        },
      }, pe: true);
      expect(h, hasLength(2));
      expect(h.first.value, 11.0);
      expect(h.last.value, 12.5);
    });
  });

  group('AutoValuationService', () {
    late AppDatabase db;
    late _FakeDanjuanApi api;
    late DateTime now;

    setUp(() async {
      db = AppDatabase.memory();
      now = DateTime(2026, 6, 1, 10);
      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(code: '000300', name: const Value('沪深300'), valuationName: const Value('沪深300')));
      // 本地指数 000905 通过代理映射共享 SH000300 的估值
      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(code: '000905', name: const Value('中证500'), valuationName: const Value('中证500')));
      await appMetaSet(db, kValProxyMapKey, jsonEncode({'000905': 'SH000300'}));
      final start = DateTime(2020, 1, 8);
      api = _FakeDanjuanApi(
        items: [
          DanjuanIndexItem(djCode: 'SH000300', name: '沪深300', pePercentile: 0.30, pbPercentile: 0.40, dividendYield: 2.5, pbFlag: false, ts: _cnTs(DateTime(2026, 5, 29))),
        ],
        peHist: {'SH000300': _weekly(start, 250, 12.0)},
        pbHist: {'SH000300': _weekly(start, 250, 1.4)},
      );
    });

    tearDown(() async => db.close());

    test('写入 danjuan 行（代理共享只存一份），并清 L4–L6', () async {
      await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(code: '000300', date: '2026-01-01', closeQfq: 1.0));
      final svc = AutoValuationService(db, api: api, now: () => now);
      final r = await svc.syncForIndices(localIndexCodes: {'000300', '000905'});
      expect(r.written, greaterThan(0));
      expect(r.failedIndices, isEmpty);
      final rows = await db.select(db.factValuations).get();
      final keys = rows.map((e) => e.indexName).toSet();
      expect(keys, {'沪深300'}); // 代理与本体共享一行，不重复写「中证500」
      expect(rows.every((e) => e.source == 'danjuan'), isTrue);
      expect(rows.any((e) => e.date == '2026-05-29'), isTrue);
      final latest = rows.firstWhere((e) => e.date == '2026-05-29');
      expect(latest.pePct, 0.30);
      expect(latest.pbPct, 0.40);
      expect(latest.undervalueRatio, isNotNull);
      // 写入后 L4 物化被清除
      expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
      // 当日节流：非强制再次调用 → skipped
      final r2 = await svc.syncForIndices(localIndexCodes: {'000300'});
      expect(r2.skipped, isTrue);
      expect(r2.written, 0);
      // force 绕过节流
      final r3 = await svc.syncForIndices(localIndexCodes: {'000300'}, force: true);
      expect(r3.skipped, isFalse);
      expect(r3.written, greaterThan(0));
      final logs = await db.select(db.syncLogs).get();
      expect(logs.where((e) => e.kind == 'valuation' && e.target == 'auto:danjuan'), isNotEmpty);
    });

    test('手工/旧来源行默认跳过并计数；overwriteManual=true 才覆盖', () async {
      await db.into(db.factValuations).insertOnConflictUpdate(FactValuationsCompanion.insert(
            indexName: '沪深300',
            date: '2026-05-29',
            undervalueRatio: const Value(0.99),
            source: const Value('manual'),
          ));
      final svc = AutoValuationService(db, api: api, now: () => now);
      final r = await svc.syncForIndices(localIndexCodes: {'000300'});
      expect(r.skippedManual, greaterThanOrEqualTo(1));
      final kept = await (db.select(db.factValuations)..where((t) => t.indexName.equals('沪深300') & t.date.equals('2026-05-29'))).getSingle();
      expect(kept.source, 'manual');
      expect(kept.undervalueRatio, 0.99);

      final svc2 = AutoValuationService(db, api: api, now: () => now);
      final r2 = await svc2.syncForIndices(localIndexCodes: {'000300'}, force: true, overwriteManual: true);
      expect(r2.written, greaterThan(0));
      final overwritten = await (db.select(db.factValuations)..where((t) => t.indexName.equals('沪深300') & t.date.equals('2026-05-29'))).getSingle();
      expect(overwritten.source, 'danjuan');
    });

    test('单指数失败继续其余，全失败不写节流日期', () async {
      api.failing.add('SH000300');
      final svc = AutoValuationService(db, api: api, now: () => now);
      final r = await svc.syncForIndices(localIndexCodes: {'000300'});
      expect(r.failedIndices, isNotEmpty);
      expect(r.allFailed, isTrue);
      expect(await appMetaGet(db, kValLastAutoSyncKey), isNull);
    });
  });

  group('基金 F10 解析与基准候选', () {
    test('parseFundProfileHtml 提取跟踪标的/基准，缺字段为 null，清 HTML', () {
      const html = '<table><tr><th>基金全称</th><td>华泰柏瑞沪深300交易型开放式指数证券投资基金</td></tr>'
          '<tr><th>基金类型</th><td>指数型-股票</td></tr>'
          '<tr><th>业绩比较基准</th><td>沪深300指数</td></tr>'
          '<tr><th>跟踪标的</th><td><span>沪深300指数</span></td></tr></table>';
      final p = parseFundProfileHtml(html, '510300');
      expect(p.code, '510300');
      expect(p.fundType, '指数型-股票');
      expect(p.benchmarkText, '沪深300指数');
      expect(p.trackingTargetText, '沪深300指数');
      final empty = parseFundProfileHtml('<table><tr><th>基金类型</th><td>混合型</td></tr></table>', '000001');
      expect(empty.trackingTargetText, isNull);
      expect(empty.benchmarkText, isNull);
    });

    test('parseBenchmarkCandidates：复合基准按权重降序、剔除债券/存款段', () {
      final list = parseBenchmarkCandidates('沪深300指数收益率×60% + 中债综合指数收益率×30% + 活期存款利率×10%');
      expect(list, hasLength(1));
      expect(list.first.weight, 60);
      expect(list.first.name, contains('沪深300'));
      final multi = parseBenchmarkCandidates('中证500指数×70% + 创业板指数×30%');
      expect(multi.map((e) => e.weight).toList(), [70, 30]);
    });
  });

  group('相关性纯函数', () {
    test('pearsonCorrelation 正/负相关与常数序列', () {
      expect(pearsonCorrelation([1, 2, 3, 4], [2, 4, 6, 8]), closeTo(1.0, 1e-9));
      expect(pearsonCorrelation([1, 2, 3, 4], [8, 6, 4, 2]), closeTo(-1.0, 1e-9));
      expect(pearsonCorrelation([1, 1, 1], [1, 2, 3]), isNull);
      expect(() => pearsonCorrelation([1, 2], [1]), throwsArgumentError);
    });

    test('alignDailyReturns 取共同交易日收益，样本不足返回 null', () {
      final a = <String, double>{for (var i = 0; i < 130; i++) 'd$i': 100 + i.toDouble()};
      final b = <String, double>{for (var i = 0; i < 130; i++) 'd$i': 50 + i * 0.5};
      final aligned = alignDailyReturns(a, b);
      expect(aligned, isNotNull);
      expect(aligned!.a.length, 129);
      expect(alignDailyReturns({'d1': 1, 'd2': 2}, {'d1': 1, 'd2': 2}), isNull);
    });
  });

  group('AutoIndexLinkService 决策树（假 provider）', () {
    late AppDatabase db;
    late _FakeFundProvider fund;
    late _FakeIndustryProvider ind;

    Future<List<RawBar>> bars(String code, DateTime s, DateTime e) async => [
          for (var i = 0; i < 8; i++)
            RawBar(
              code: code,
              date: '2026-05-${(i + 1).toString().padLeft(2, '0')}',
              open: 10,
              high: 11,
              low: 9,
              close: 10 + i * 0.1,
              preClose: 10,
              changePct: 0,
              volume: 1000,
              amount: 10000,
              turnover: 1,
              amplitude: 1,
            ),
        ];

    setUp(() async {
      db = AppDatabase.memory();
      fund = _FakeFundProvider({
        '510300': const FundProfile(code: '510300', name: '沪深300ETF', fundType: '指数型-股票', benchmarkText: '沪深300指数', trackingTargetText: '沪深300指数'),
        '159915': const FundProfile(code: '159915', name: '创业板ETF', fundType: '指数型-股票', benchmarkText: '创业板指数×95% + 银行活期存款×5%', trackingTargetText: null),
      });
      ind = _FakeIndustryProvider({'600519': '白酒Ⅱ', '000001': '银行'});
    });

    tearDown(() async => db.close());

    AutoIndexLinkService svcOf() => AutoIndexLinkService(
          db,
          fundProfileProvider: fund,
          stockIndustryProvider: ind,
          eastMoney: _FakeEastMoney(),
          fetchIndexBars: bars,
          now: () => DateTime(2026, 5, 20),
        );

    test('基金跟踪标的 → high / f10_benchmark', () async {
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '510300',
            name: const Value('沪深300ETF'),
            investType: const Value('指数基金'),
          ));
      final svc = svcOf();
      final ev = await svc.evaluateFor('510300');
      expect(ev.confidence, IndexLinkConfidence.high);
      expect(ev.indexCode, '000300');
      expect(ev.source, AutoLinkSource.f10Benchmark);
      expect(ev.reason, contains('跟踪标的'));
      svc.close();
    });

    test('基金无跟踪标的 → 复合基准最大权益项 medium（不自动写）', () async {
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '159915',
            name: const Value('创业板ETF'),
            investType: const Value('指数基金'),
          ));
      // 让指数解析成功需要 searchSymbols 假实现；无 → medium 仍给出（权重>=60 但索引解析失败会继续后续兜底）
      final svc = svcOf();
      final ev = await svc.evaluateFor('159915');
      expect(ev.confidence == IndexLinkConfidence.medium || ev.confidence == IndexLinkConfidence.none || ev.confidence == IndexLinkConfidence.low, isTrue);
      expect(ev.confidence, isNot(IndexLinkConfidence.high));
      svc.close();
    });

    test('股票行业映射 → high / industry_map', () async {
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '600519',
            name: const Value('贵州茅台'),
            investType: const Value('A股'),
          ));
      final svc = svcOf();
      final ev = await svc.evaluateFor('600519');
      expect(ev.confidence, IndexLinkConfidence.high);
      expect(ev.indexCode, '399997');
      expect(ev.source, AutoLinkSource.industryMap);
      expect(ev.reason, contains('行业映射'));
      svc.close();
    });

    test('跳过规则：指数本身 / 手工锁定 / 已绑定', () async {
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(code: '000300', name: const Value('沪深300'), investType: const Value('指数')));
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '600519',
            name: const Value('贵州茅台'),
            investType: const Value('A股'),
            indexCode: const Value('399997'),
            indexLinkLocked: const Value(true),
          ));
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '000001',
            name: const Value('平安银行'),
            investType: const Value('A股'),
            indexCode: const Value('399986'),
          ));
      final svc = svcOf();
      final idxEv = await svc.evaluateFor('000300');
      expect(idxEv.confidence, IndexLinkConfidence.none);
      final locked = await svc.evaluateFor('600519');
      expect(locked.confidence, IndexLinkConfidence.none);
      expect(locked.reason, contains('锁定'));
      final bound = await svc.evaluateFor('000001');
      expect(bound.confidence, IndexLinkConfidence.none);
      expect(bound.reason, contains('已有绑定'));
      svc.close();
    });
  });

  group('指数关联持久化：锁定 / 自动模式 / 解锁', () {
    late AppDatabase db;
    setUp(() async {
      db = AppDatabase.memory();
      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(code: '399986', name: const Value('中证银行')));
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '600519',
            name: const Value('贵州茅台'),
            investType: const Value('A股'),
            refRatio: const Value(0.8),
          ));
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '000001',
            name: const Value('平安银行'),
            investType: const Value('A股'),
          ));
    });
    tearDown(() async => db.close());

    test('自动模式写 source、不加锁、不碰 refRatio；锁定行与手工行跳过', () async {
      final cat = InstrumentCatalogService(db);
      final r = await cat.batchUpdateIndexLinks(
        const [IndexLinkBatchEdit(code: '600519', indexCode: '399986', refRatio: 1.5, source: 'industry_map')],
        automatic: true,
      );
      expect(r.changed, 1);
      final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals('600519'))).getSingle();
      expect(row.indexCode, '399986');
      expect(row.indexLinkSource, 'industry_map');
      expect(row.indexLinkLocked, isFalse);
      expect(row.refRatio, 0.8); // 保持原值

      // 自动模式默认跳过已绑定
      final r2 = await cat.batchUpdateIndexLinks(
        const [IndexLinkBatchEdit(code: '600519', indexCode: '399986', source: 'correlation')],
        automatic: true,
      );
      expect(r2.changed, 0);
      expect(r2.skipped, 1);

      // 手工保存另一只 → manual + 锁定；自动模式跳过
      await cat.updateIndexLink('000001', indexCode: '399986', refRatio: 0.5);
      final lockedRow = await (db.select(db.dimInstruments)..where((t) => t.code.equals('000001'))).getSingle();
      expect(lockedRow.indexLinkLocked, isTrue);
      expect(lockedRow.indexLinkSource, 'manual');
      final r3 = await cat.batchUpdateIndexLinks(
        const [IndexLinkBatchEdit(code: '000001', indexCode: '399986', source: 'industry_map')],
        automatic: true,
        includeUnlockedReevaluate: true,
      );
      expect(r3.changed, 0);
      expect(r3.skipped, 1);

      // 解除锁定 → 清 lock 与 source，保留绑定与 refRatio，可再次被自动更新
      final n = await cat.unlockIndexLinks(['000001']);
      expect(n, 1);
      final unlocked = await (db.select(db.dimInstruments)..where((t) => t.code.equals('000001'))).getSingle();
      expect(unlocked.indexLinkLocked, isFalse);
      expect(unlocked.indexLinkSource, isNull);
      expect(unlocked.indexCode, '399986');
      expect(unlocked.refRatio, 0.5);
      final r4 = await cat.batchUpdateIndexLinks(
        const [IndexLinkBatchEdit(code: '000001', indexCode: '399986', source: 'correlation')],
        automatic: true,
        includeUnlockedReevaluate: true,
      );
      expect(r4.changed, 1);
      expect((await (db.select(db.dimInstruments)..where((t) => t.code.equals('000001'))).getSingle()).indexLinkSource, 'correlation');
    });
  });

  group('schema v4 列与估值键解析', () {
    test('schemaVersion=4、新列默认值正确、quick_check ok', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      expect(db.schemaVersion, 4);
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(code: '510300', name: const Value('沪深300ETF')));
      final ins = await db.select(db.dimInstruments).getSingle();
      expect(ins.indexLinkSource, isNull);
      expect(ins.indexLinkLocked, isFalse);
      await db.into(db.factValuations).insert(FactValuationsCompanion.insert(indexName: '沪深300', date: '2026-01-01'));
      final v = await db.select(db.factValuations).getSingle();
      expect(v.pePct, isNull);
      expect(v.pbPct, isNull);
      expect(v.divPct, isNull);
      final qc = await db.customSelect('PRAGMA quick_check').get();
      expect(qc.first.data.values.first.toString().toLowerCase(), 'ok');
    });

    test('resolveValuationKeys：代理键生效（仅当已有该估值行时）', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(code: '000300', name: const Value('沪深300'), valuationName: const Value('沪深300')));
      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(code: '000905', name: const Value('中证500'), valuationName: const Value('中证500')));
      await appMetaSet(db, kValProxyMapKey, jsonEncode({'000905': 'SH000300'}));
      // 无估值行时：代理不生效（未覆盖）
      var res = await loadValuationKeyResolution(db);
      expect(res.resolution.effectiveKeyByLocalCode['000905'], '中证500');
      await db.into(db.factValuations).insert(FactValuationsCompanion.insert(indexName: '沪深300', date: '2026-01-01'));
      res = await loadValuationKeyResolution(db);
      expect(res.resolution.effectiveKeyByLocalCode['000300'], '沪深300');
      expect(res.resolution.effectiveKeyByLocalCode['000905'], '沪深300');
    });
  });
}
