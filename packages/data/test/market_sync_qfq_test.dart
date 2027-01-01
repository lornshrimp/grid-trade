import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

class _FakeProvider implements MarketDataProvider {
  _FakeProvider();

  List<RawBar> raw = [];
  List<RawBar> qfq = [];
  List<AdjFactorEvent> adj = [];

  @override
  String get name => 'fake';

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) async =>
      List.of(raw);

  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async => List.of(qfq);

  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async => List.of(adj);

  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) async => const [];

  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async => const [];

  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async => const [];
}

RawBar _bar(String d, double c) => RawBar(
      code: '510300',
      date: d,
      open: c,
      high: c,
      low: c,
      close: c,
      preClose: c,
      changePct: 0,
      volume: 1000,
      amount: 1000 * c,
      turnover: 0,
      amplitude: 0,
    );

const _dates = [
  '2026-11-02',
  '2026-11-03',
  '2026-11-04',
  '2026-11-05',
  '2026-11-06',
  '2026-11-09',
  '2026-11-10',
];

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late _FakeProvider provider;
  late MarketSyncService sync;

  setUp(() {
    db = AppDatabase.memory();
    provider = _FakeProvider();
    sync = MarketSyncService(db, provider, clock: () => DateTime(2026, 12, 20));
    final rawClose = [10.0, 10.2, 10.1, 9.6, 9.8, 9.9, 10.0];
    provider.raw = [for (var i = 0; i < _dates.length; i++) _bar(_dates[i], rawClose[i])];
    // 初始无分红：qfq == raw
    provider.qfq = [for (var i = 0; i < _dates.length; i++) _bar(_dates[i], rawClose[i])];
  });

  tearDown(() async {
    await db.close();
  });

  test('baseline → unchanged → appended → fullRefreshed（含 L1..L6 入队与物化表清理）', () async {
    // ---- 1) 首次基准 ----
    final s1 = await sync.syncSymbol('510300');
    expect(s1.ok, isTrue, reason: s1.message);
    expect(s1.qfqOutcome, QfqSyncOutcome.baseline);
    expect(s1.qfqRows, 7);
    expect(await db.factQuoteAdj.count().getSingle(), 7);
    expect(await db.recalcQueue.count().getSingle(), 0, reason: '基准不应入队重算');
    final fp1 = await (db.select(db.appMeta)..where((t) => t.key.equals('qfq_fp:510300'))).getSingle();
    expect(fp1.value, contains('"lastDate":"2026-11-10"'));

    // 预置物化行：本标的 + 另一标的
    await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
          code: '510300',
          date: '2026-11-10',
          closeQfq: 10.0,
          maShort: const Value(9.9),
          maLong: const Value(9.5),
          volatility: const Value(0.2),
          macd: const Value(0.1),
          macdPct: const Value(0.01),
          payloadJson: const Value('{}'),
          calcVersion: const Value('t'),
        ));
    await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
          code: '159915',
          date: '2026-11-10',
          closeQfq: 2.0,
          maShort: const Value(2.0),
          maLong: const Value(2.0),
          volatility: const Value(0.2),
          macd: const Value(0.1),
          macdPct: const Value(0.01),
          payloadJson: const Value('{}'),
          calcVersion: const Value('t'),
        ));
    await db.into(db.factThresholdDaily).insert(FactThresholdDailyCompanion.insert(
          code: '510300',
          date: '2026-11-10',
          undervalueRatio: const Value(0.5),
          priceAdjUndervalue: const Value(1.0),
          stopLossThreshold: const Value(1.0),
          takeProfitThreshold: const Value(1.0),
          baseProfitDiffThreshold: const Value(1.0),
          takeProfitProfitDiffThreshold: const Value(1.0),
          reduceThreshold: const Value(1.0),
          buildBasePriceThreshold: const Value(1.0),
          payloadJson: const Value('{}'),
        ));
    await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(
          code: '510300',
          date: '2026-11-10',
          payloadJson: const Value('{}'),
        ));

    // ---- 2) 指纹一致：unchanged ----
    final s2 = await sync.syncSymbol('510300');
    expect(s2.qfqOutcome, QfqSyncOutcome.unchanged);
    expect(s2.qfqRows, 0);
    expect(await db.recalcQueue.count().getSingle(), 0);

    // ---- 3) 新增交易日：appended（只插新行，不触发重算） ----
    provider.raw = [...provider.raw, _bar('2026-11-11', 10.1)];
    provider.qfq = [...provider.qfq, _bar('2026-11-11', 10.1)];
    final s3 = await sync.syncSymbol('510300');
    expect(s3.qfqOutcome, QfqSyncOutcome.appended);
    expect(s3.qfqRows, 1);
    expect(await db.factQuoteAdj.count().getSingle(), 8);
    expect(await db.recalcQueue.count().getSingle(), 0);

    // ---- 4) 除息：每股派 0.4（除息日 2026-11-05），历史 qfq 整体下移 0.4 ----
    final rawClose = [10.0, 10.2, 10.1, 9.6, 9.8, 9.9, 10.0, 10.1];
    final qfq2 = [for (final c in rawClose) c];
    for (var i = 0; i < 3; i++) {
      qfq2[i] = double.parse((rawClose[i] - 0.4).toStringAsFixed(3));
    }
    final dates2 = [..._dates, '2026-11-11'];
    provider.qfq = [for (var i = 0; i < dates2.length; i++) _bar(dates2[i], qfq2[i])];
    provider.adj = const [
      AdjFactorEvent(code: '510300', exDate: '2026-11-05', factor: 0.9583, cashDiv: 0.4, source: 'api'),
    ];
    final s4 = await sync.syncSymbol('510300');
    expect(s4.ok, isTrue, reason: s4.message);
    expect(s4.qfqOutcome, QfqSyncOutcome.fullRefreshed);
    expect(s4.qfqRows, 8);
    expect(s4.changedDates, ['2026-11-02', '2026-11-03', '2026-11-04']);
    // 台账：6 层入队，scope=code，fromDate 为空
    final q = await db.select(db.recalcQueue).get();
    expect(q.length, 6);
    expect(q.map((e) => e.layer).toList(), ['L1', 'L2', 'L3', 'L4', 'L5', 'L6']);
    expect(q.every((e) => e.scope == '510300' && e.state == 'queued' && e.fromDate == null), isTrue);
    // 物化行：本标的被清，另一标的保留
    final ind = await db.select(db.factIndicatorDaily).get();
    expect(ind.map((e) => e.code).toList(), ['159915']);
    expect(await db.select(db.factThresholdDaily).get(), isEmpty);
    expect(await db.select(db.factDecisionDaily).get(), isEmpty);
    // 数据已替换（历史 qfq 下移 0.4，adjFactor = qfq/raw < 1）
    final adjRows = await (db.select(db.factQuoteAdj)
          ..where((t) => t.code.equals('510300'))
          ..orderBy([(t) => OrderingTerm.asc(t.date)]))
        .get();
    expect(adjRows.length, 8);
    expect(adjRows.first.qfqClose, closeTo(9.6, 1e-9));
    expect(adjRows.first.adjFactor, closeTo(0.96, 1e-9));
    expect(adjRows.last.qfqClose, closeTo(10.1, 1e-9));
    expect(adjRows.last.adjFactor, closeTo(1.0, 1e-9));
    // 指纹：生效日 = 最后变化日的下一交易日 2026-11-05；且本次 fullRefreshed 不告警
    final fp = await (db.select(db.appMeta)..where((t) => t.key.equals('qfq_fp:510300'))).getSingle();
    expect(fp.value, contains('"lastChangedDate":"2026-11-05"'));
    expect(s4.alerts, isEmpty);
    expect(await db.select(db.syncLogs).get().then((r) => r.any((e) => e.kind == 'qfq_refresh' && e.ok)), isTrue);

    // ---- 5) 旁路告警：过了除权日但 qfq 未变（用一条更晚的“已发生”除权日模拟）----
    provider.adj = const [
      AdjFactorEvent(code: '510300', exDate: '2026-11-05', factor: 0.9583, cashDiv: 0.4, source: 'api'),
      AdjFactorEvent(code: '510300', exDate: '2026-11-10', factor: 0.99, cashDiv: 0.1, source: 'api'),
    ];
    final s5 = await sync.syncSymbol('510300');
    expect(s5.qfqOutcome, QfqSyncOutcome.unchanged);
    expect(s5.alerts, ['2026-11-10']);
    final alertLogs = await (db.select(db.syncLogs)..where((t) => t.kind.equals('qfq_alert'))).get();
    expect(alertLogs.length, 1);
    // 去重：再同步不再重复告警
    final s6 = await sync.syncSymbol('510300');
    expect(s6.alerts, isEmpty);
    expect(await (db.select(db.syncLogs)..where((t) => t.kind.equals('qfq_alert'))).get().then((r) => r.length), 1);
  });

  test('全量校验失败：旧数据与队列原封不动', () async {
    final s1 = await sync.syncSymbol('510300');
    expect(s1.qfqOutcome, QfqSyncOutcome.baseline);
    // 模拟数据源异常：只返回 2 根
    provider.qfq = [_bar('2026-11-02', 9.6), _bar('2026-11-03', 9.8)];
    final s2 = await sync.syncSymbol('510300');
    expect(s2.ok, isFalse);
    expect(s2.qfqOutcome, QfqSyncOutcome.failed);
    expect(s2.message, contains('校验未通过'));
    // 旧 qfq 原封不动
    final rows = await db.select(db.factQuoteAdj).get();
    expect(rows.length, 7);
    expect(rows.first.qfqClose, closeTo(10.0, 1e-9));
    expect(await db.recalcQueue.count().getSingle(), 0);
    final fp = await (db.select(db.appMeta)..where((t) => t.key.equals('qfq_fp:510300'))).getSingle();
    expect(fp.value, contains('"lastDate":"2026-11-10"'));
    expect(await db.syncLogs.count().getSingle().then((n) => n > 0), isTrue);
    // 网络异常型失败
    final broken = MarketSyncService(db, _ThrowingProvider(), clock: () => DateTime(2026, 12, 20));
    final s3 = await broken.syncSymbol('510300');
    expect(s3.qfqOutcome, QfqSyncOutcome.failed);
    expect(await db.select(db.factQuoteAdj).get().then((r) => r.length), 7);
  });

  test('小幅取整噪声（≤0.002）不触发全量替换', () async {
    final s1 = await sync.syncSymbol('510300');
    expect(s1.qfqOutcome, QfqSyncOutcome.baseline);
    final rawClose = [10.0, 10.2, 10.1, 9.6, 9.8, 9.9, 10.0];
    provider.qfq = [
      for (var i = 0; i < _dates.length; i++) _bar(_dates[i], double.parse((rawClose[i] - (i == 2 ? 0.002 : 0.0)).toStringAsFixed(3))),
    ];
    final s2 = await sync.syncSymbol('510300');
    expect(s2.qfqOutcome, QfqSyncOutcome.unchanged);
    expect(await db.recalcQueue.count().getSingle(), 0);
  });
}

class _ThrowingProvider extends _FakeProvider {
  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async {
    throw StateError('模拟网络中断');
  }
}