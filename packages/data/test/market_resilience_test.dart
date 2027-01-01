import 'dart:convert';
import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

String _d(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

RawBar _bar(String date, double close) => RawBar(
      code: '510300',
      date: date,
      open: close,
      high: close,
      low: close,
      close: close,
      preClose: close,
      changePct: 0,
      volume: 1000,
      amount: 1000 * close,
      turnover: 0,
      amplitude: 0,
    );

List<RawBar> _weekdays(DateTime start, int n, {double base = 4.0}) {
  final out = <RawBar>[];
  var d = start;
  var i = 0;
  while (out.length < n) {
    if (d.weekday <= 5) {
      out.add(_bar(_d(d), double.parse((base + i * 0.01).toStringAsFixed(3))));
      i++;
    }
    d = d.add(const Duration(days: 1));
  }
  return out;
}

/// 按 start 过滤返回数据的假行情源（验证窗口起点与尾段抓取）。
class _WindowFake implements MarketDataProvider {
  _WindowFake(this.series, {this.qfqSeries});

  List<RawBar> series;
  List<RawBar>? qfqSeries;
  final List<DateTime?> rawStarts = [];
  final List<DateTime?> qfqStarts = [];
  final List<DateTime?> indexStarts = [];

  @override
  String get name => 'fake';

  List<RawBar> _slice(List<RawBar> src, DateTime? start) {
    if (start == null) return List.of(src);
    final s = _d(start);
    return src.where((b) => b.date.compareTo(s) >= 0).toList();
  }

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) async {
    rawStarts.add(start);
    return _slice(series, start);
  }

  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async {
    qfqStarts.add(start);
    return _slice(qfqSeries ?? series, start);
  }

  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async => const [];

  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) async {
    indexStarts.add(start);
    return _slice(series, start);
  }

  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async => [for (final b in series) b.date];

  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async => const [];
}

class _StubProvider implements MarketDataProvider {
  _StubProvider(this.name, {this.failBars = false, this.bars = const []});
  @override
  final String name;
  final bool failBars;
  final List<RawBar> bars;
  int barCalls = 0;

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) async {
    barCalls++;
    if (failBars) throw http.ClientException('Connection closed before full header was received');
    return bars;
  }

  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async => bars;
  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async => const [];
  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) async => bars;
  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async => const [];
  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async => const [];
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('东财：连接被重置（ClientException）自动重试，成功结果按参数缓存', () async {
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      if (calls <= 2) {
        throw http.ClientException('Connection closed before full header was received', req.url);
      }
      final body = {
        'data': {
          'klines': ['2025-01-02,10.00,10.10,10.20,9.90,1000,10100.00,3.00,1.00,0.10,1.00'],
        },
      };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final p = EastMoneyProvider(
      client: client,
      retryPolicy: const RetryPolicy(
        maxAttempts: 3,
        baseDelay: Duration(milliseconds: 1),
        maxDelay: Duration(milliseconds: 2),
      ),
    );
    final bars = await p.fetchDailyBars('510300', start: DateTime(2025, 1, 1));
    expect(calls, 3);
    expect(bars.single.close, closeTo(10.10, 1e-9));
    // 相同参数再次调用命中缓存，不再请求
    final again = await p.fetchQfqBars('510300', start: DateTime(2025, 1, 1)); // fqt 不同，需要 1 次新请求
    expect(calls, 4);
    expect(again.single.close, closeTo(10.10, 1e-9));
    await p.fetchDailyBars('510300', start: DateTime(2025, 1, 1));
    expect(calls, 4);
  });

  test('数据源选择：整批探测一次，首选不可用切到备用并粘住，后续请求不再打首选', () async {
    final primary = _StubProvider('eastmoney', failBars: true);
    final backup = _StubProvider('tencent', bars: [_bar('2025-01-02', 4.0)]);
    final probeCalls = <String>[];
    final p = FallbackMarketDataProvider(
      [primary, backup],
      probe: (src) async {
        probeCalls.add(src.name);
        return src.name == 'tencent';
      },
    );
    final bars = await p.fetchDailyBars('510300', start: DateTime(2025, 1, 1));
    expect(bars.length, 1);
    expect(p.name, 'tencent');
    expect(probeCalls, ['eastmoney', 'tencent']);
    expect(primary.barCalls, 0);
    expect(backup.barCalls, 1);
    // 粘住备用源：第二次直接走备用，不再探测
    await p.fetchDailyBars('510300', start: DateTime(2025, 1, 1));
    expect(probeCalls.length, 2);
    expect(backup.barCalls, 2);
  });

  test('数据源选择：探测通过后批量请求才失败时，自动切换到备用源并粘住', () async {
    final primary = _StubProvider('eastmoney', failBars: true);
    final backup = _StubProvider('tencent', bars: [_bar('2025-01-02', 4.0)]);
    final p = FallbackMarketDataProvider(
      [primary, backup],
      probe: (src) async => true, // 模拟“探测通过，但批量请求被重置”的伪可用源
    );
    final bars = await p.fetchDailyBars('510300', start: DateTime(2025, 1, 1));
    expect(bars.length, 1);
    expect(p.name, 'tencent');
    expect(primary.barCalls, 1);
    expect(backup.barCalls, 1);
    // 切换后整批固定走备用源，不再先打已失败的源
    await p.fetchDailyBars('510300', start: DateTime(2025, 1, 1));
    expect(primary.barCalls, 1);
    expect(backup.barCalls, 2);
  });

  test('数据源选择：所有源都失败时抛出原始错误', () async {
    final primary = _StubProvider('eastmoney', failBars: true);
    final backup = _StubProvider('tencent', failBars: true);
    final p = FallbackMarketDataProvider(
      [primary, backup],
      probe: (src) async => true,
    );
    await expectLater(
      p.fetchDailyBars('510300', start: DateTime(2025, 1, 1)),
      throwsA(isA<http.ClientException>()),
    );
    expect(primary.barCalls, 1);
    expect(backup.barCalls, 1);
    expect(p.name, 'eastmoney');
  });

  test('数据源选择：所有源探测都失败时抛出明确错误，且不发起业务请求', () async {
    final a = _StubProvider('eastmoney');
    final b = _StubProvider('tencent');
    final p = FallbackMarketDataProvider([a, b], probe: (_) async => false);
    await expectLater(p.fetchDailyBars('510300'), throwsA(isA<MarketException>()));
    expect(a.barCalls, 0);
    expect(b.barCalls, 0);
  });

  test('历史窗口：首次从 2019-05-01 全量、之后只抓尾段；旧库全历史 qfq 自动裁剪', () async {
    final pre = _weekdays(DateTime(2018, 6, 1), 20, base: 3.0);
    final win = _weekdays(DateTime(2025, 1, 2), 130, base: 4.0);
    final fake = _WindowFake([...pre, ...win]);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final sync = MarketSyncService(db, fake, clock: () => DateTime(2025, 7, 10));
    await sync.syncCalendar(); // 先建立交易日历，最新交易日 = win.last.date

    // 1) 首次基准：起点 = 窗口起点，2018 年数据不下载不入库
    final s1 = await sync.syncSymbol('510300');
    expect(s1.ok, isTrue, reason: s1.message);
    expect(fake.rawStarts.first, DateTime(2019, 5, 1));
    expect(fake.qfqStarts.first, DateTime(2019, 5, 1));
    expect(s1.qfqOutcome, QfqSyncOutcome.baseline);
    expect(s1.barsWritten, 130);
    expect(s1.qfqRows, 130);
    final storedFirst = await (db.select(db.factQuoteAdj)..orderBy([(t) => OrderingTerm.asc(t.date)])..limit(1)).getSingle();
    expect(storedFirst.date.compareTo('2019-05-01'), greaterThanOrEqualTo(0));

    // 2) 清除同一天“已检查”标记后再次同步：只回溯 10 天尾段，序列一致 → unchanged
    await (db.delete(db.appMeta)..where((t) => t.key.equals('quote_checked:510300'))).go();
    final lastDate = DateTime.parse(win.last.date);
    final s2 = await sync.syncSymbol('510300');
    expect(s2.qfqOutcome, QfqSyncOutcome.unchanged);
    expect(fake.rawStarts.last, lastDate.subtract(const Duration(days: 10)));
    expect(fake.qfqStarts.last, lastDate.subtract(const Duration(days: 10)));
    expect(await db.factQuoteAdj.count().getSingle(), 130);

    // 2.5) 同一最新交易日已完整同步过：再次点击直接跳过，不发任何网络请求
    final rawCalls = fake.rawStarts.length;
    final qfqCalls = fake.qfqStarts.length;
    final indexCalls = fake.indexStarts.length;
    final s2b = await sync.syncSymbol('510300');
    expect(s2b.ok, isTrue);
    expect(s2b.message, '已是最新，跳过');
    expect(fake.rawStarts.length, rawCalls);
    expect(fake.qfqStarts.length, qfqCalls);
    expect(fake.indexStarts.length, indexCalls);

    // 3) 新增一个交易日 → appended
    var next = lastDate.add(const Duration(days: 1));
    while (next.weekday > 5) {
      next = next.add(const Duration(days: 1));
    }
    fake.series = [...fake.series, _bar(_d(next), 5.5)];
    await sync.syncCalendar(); // 新交易日：日历先更新出新的最新交易日
    final s3 = await sync.syncSymbol('510300');
    expect(s3.qfqOutcome, QfqSyncOutcome.appended);
    expect(s3.qfqRows, 1);
    expect(await db.factQuoteAdj.count().getSingle(), 131);

    // 4) 旧库遗留：插入 2018 年全历史行 → 下次同步触发窗口裁剪（fullRefreshed）
    await db.into(db.factQuoteRaw).insert(FactQuoteRawCompanion.insert(
          code: '510300',
          date: '2018-06-01',
          close: 3.0,
          fetchedAt: '2026-12-21T00:00:00Z',
        ));
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '510300',
          date: '2018-06-01',
          qfqOpen: 3.0,
          qfqHigh: 3.0,
          qfqLow: 3.0,
          qfqClose: 3.0,
          hfqClose: 3.0,
          rawClose: 3.0,
          adjFactor: 1.0,
        ));
    await (db.delete(db.appMeta)..where((t) => t.key.equals('quote_checked:510300'))).go();
    final s4b = await sync.syncSymbol('510300');
    expect(s4b.ok, isTrue, reason: s4b.message);
    expect(s4b.qfqOutcome, QfqSyncOutcome.fullRefreshed);
    final rows = await db.select(db.factQuoteAdj).get();
    expect(rows.any((r) => r.date == '2018-06-01'), isFalse);
    expect(rows.length, 131);
  });

  test('完整交易日边界：盘中不写入当日，收盘后才纳入；旧版盘中半成品会被清理重拉', () async {
    final days = _weekdays(DateTime(2025, 7, 1), 8, base: 4.0); // 7/1..7/10（8 个交易日）
    final fake = _WindowFake(days, qfqSeries: days);
    final db = AppDatabase.memory();
    addTearDown(db.close);

    // 1) 盘中 10:00 同步：截止日 = 昨天 7/9，7/10 的盘中 bar 不写入
    final intraday = MarketSyncService(db, fake, clock: () => DateTime(2025, 7, 10, 10, 0));
    expect(intraday.completeEndDate(), '2025-07-09');
    await intraday.syncCalendar();
    final s1 = await intraday.syncSymbol('510300');
    expect(s1.ok, isTrue, reason: s1.message);
    expect(s1.lastDate, '2025-07-09');
    expect(await db.dimCalendar.count().getSingle(), 7);
    expect(await db.factQuoteRaw.count().getSingle(), 7);
    expect(await db.factQuoteAdj.count().getSingle(), 7);
    final lastStored = await (db.select(db.factQuoteAdj)
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .getSingle();
    expect(lastStored.date, '2025-07-09');

    // 2) 模拟旧版本在盘中写入的 7/10 半成品 + 计算水位：收盘后首次同步应整日清理并按最终数据重拉
    await db.into(db.factQuoteRaw).insert(FactQuoteRawCompanion.insert(
          code: '510300',
          date: '2025-07-10',
          close: 99.0,
          fetchedAt: '2026-12-22T06:00:00Z',
        ));
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '510300',
          date: '2025-07-10',
          qfqOpen: 99.0,
          qfqHigh: 99.0,
          qfqLow: 99.0,
          qfqClose: 99.0,
          hfqClose: 99.0,
          rawClose: 99.0,
          adjFactor: 1.0,
        ));
    await db.into(db.calcStates).insert(CalcStatesCompanion.insert(
          layer: 'L4',
          lastDate: const Value('2025-07-10'),
          lastRunAt: Value('2026-12-22T06:00:00Z'),
        ));

    final afterClose = MarketSyncService(db, fake, clock: () => DateTime(2025, 7, 10, 16, 0));
    expect(afterClose.completeEndDate(), '2025-07-10');
    await afterClose.syncCalendar();
    expect(await db.dimCalendar.count().getSingle(), 8);
    final s2 = await afterClose.syncSymbol('510300');
    expect(s2.ok, isTrue, reason: s2.message);
    expect(s2.lastDate, '2025-07-10');
    expect(s2.qfqOutcome, QfqSyncOutcome.appended);
    final adj = await (db.select(db.factQuoteAdj)..orderBy([(t) => OrderingTerm.asc(t.date)])).get();
    expect(adj.length, 8);
    expect(adj.first.qfqClose, closeTo(days.first.close, 1e-9));
    expect(adj.last.qfqClose, closeTo(days.last.close, 1e-9));
    expect(adj.last.qfqClose, isNot(99.0));
    // 水位被回滚到 7/9，等下一次增量计算重算 7/10（不会因为旧盘中数据被误判为已同步）
    final st = await (db.select(db.calcStates)..where((t) => t.layer.equals('L4'))).getSingle();
    expect(st.lastDate, '2025-07-09');
    final marker = await (db.select(db.appMeta)..where((t) => t.key.equals('quote_checked:510300'))).getSingleOrNull();
    expect(marker?.value.startsWith('2025-07-10|'), isTrue);
  });

test('除权除息：尾段比对发现 qfq 变化 → 全量重下该标的窗口 qfq、替换并触发重算入队', () async {
    final win = _weekdays(DateTime(2025, 1, 2), 130, base: 4.0);
    final fake = _WindowFake(win, qfqSeries: win);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final sync = MarketSyncService(db, fake, clock: () => DateTime(2025, 7, 10));
    await sync.syncCalendar();
    final s1 = await sync.syncSymbol('510300');
    expect(s1.qfqOutcome, QfqSyncOutcome.baseline);

    // 模拟除权除息：生效日 E 之前的前复权价整体下移 0.10（减法前复权），E 及之后不变
    final exDate = win[124].date; // 距最后一天约 5 个交易日，落在 10 天尾段重叠内
    fake.qfqSeries = [
      for (final b in win)
        b.date.compareTo(exDate) < 0 ? _bar(b.date, b.close - 0.10) : b,
    ];
    // 清掉同日“已检查”标记，强制重新走尾段对账
    await (db.delete(db.appMeta)..where((t) => t.key.equals('quote_checked:510300'))).go();

    final s2 = await sync.syncSymbol('510300');
    expect(s2.ok, isTrue, reason: s2.message);
    expect(s2.qfqOutcome, QfqSyncOutcome.fullRefreshed);
    expect(s2.changedDates, isNotEmpty);
    expect(s2.qfqRows, 130);

    // 旧 qfq 被整体替换为调整后的值
    final adj = await (db.select(db.factQuoteAdj)..orderBy([(t) => OrderingTerm.asc(t.date)])).get();
    expect(adj.length, 130);
    expect(adj.first.qfqClose, closeTo(win.first.close - 0.10, 1e-9));
    expect(adj.last.qfqClose, closeTo(win.last.close, 1e-9));

    // 该标的下游物化全部清除，并向 recalc_queue 入队 L1..L6
    expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
    expect(await db.select(db.factThresholdDaily).get(), isEmpty);
    expect(await db.select(db.factDecisionDaily).get(), isEmpty);
    final queued = await db.select(db.recalcQueue).get();
    expect(queued.map((q) => q.layer).toSet(), {'L1', 'L2', 'L3', 'L4', 'L5', 'L6'});
    expect(queued.every((q) => q.scope == '510300' && q.reason == 'qfq_refresh'), isTrue);
  });

  test('交易日历：默认只同步 2019-05-01 起的交易日；再次同步只拉尾段并保留总天数', () async {
    final fake = _WindowFake([
      ..._weekdays(DateTime(2018, 6, 1), 10, base: 3.0),
      ..._weekdays(DateTime(2025, 1, 2), 10, base: 3000),
    ]);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final sync = MarketSyncService(db, fake);
    final n = await sync.syncCalendar();
    expect(fake.indexStarts.single, DateTime(2019, 5, 1));
    expect(n, 10);
    expect(await db.dimCalendar.count().getSingle(), 10);

    // 第二次：只从最后一天前 10 天起拉取，返回的仍是窗口内总天数
    final n2 = await sync.syncCalendar();
    expect(fake.indexStarts.length, 2);
    expect(fake.indexStarts.last, DateTime(2025, 1, 5));
    expect(n2, 10);
    expect(await db.dimCalendar.count().getSingle(), 10);
  });

  test('真实网络探测（可选，LIVE_MARKET=1）：腾讯源可拉取 510300 窗口行情', () async {
    if (Platform.environment['LIVE_MARKET'] != '1') {
      markTestSkipped('设置 LIVE_MARKET=1 开启实盘测试');
      return;
    }
    final p = TencentProvider();
    addTearDown(p.close);
    final raw = await p.fetchDailyBars('510300', start: kQuoteHistoryStart);
    final qfq = await p.fetchQfqBars('510300', start: kQuoteHistoryStart);
    // ignore: avoid_print
    print('腾讯 510300 raw=${raw.length}(${raw.first.date}..${raw.last.date}) qfq=${qfq.length} 最新 qfq=${qfq.last.close}');
    expect(raw.length, greaterThan(1000));
    // 盘中 raw 可能已含当日、qfq 要等收盘后才更新，允许滞后 1 天
    expect((raw.length - qfq.length).abs(), lessThanOrEqualTo(1));
    final ev = await p.fetchAdjFactors('510300', start: DateTime(2025, 6, 1));
    // ignore: avoid_print
    print('腾讯 510300 近期复权事件: ${ev.map((e) => '${e.exDate}:${e.factor.toStringAsFixed(4)}').join(', ')}');
  }, timeout: const Timeout(Duration(minutes: 2)));
}