// v1.0 需求 3.1：数据新鲜度三级（流水 / 行情 / 决策）—— fresh / stale(n) / missing 与批次缺失。
import 'package:data/data.dart';
import 'package:test/test.dart';

/// 交易日历：2026-12-28..12-31 四个交易日 + 2027-01-04（未来预排，不应被当作「最新交易日」）。
Future<void> _calendar(AppDatabase db) async {
  await db.customStatement(
    'INSERT INTO dim_calendar (date, is_trading_day) VALUES '
    "('2026-12-27', 0), ('2026-12-28', 1), ('2026-12-29', 1), ('2026-12-30', 1), ('2026-12-31', 1), ('2027-01-04', 1)",
  );
}

int _id = 0;

Future<void> _trade(AppDatabase db, String date) async {
  _id++;
  await db.customStatement(
    'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
    "VALUES ('600001', ?, 'buy', 100, -1000, ?, 'jt-1')",
    [date, 'k-$_id'],
  );
}

Future<void> _quote(AppDatabase db, String date) => db.customStatement(
      'INSERT INTO fact_quote_raw (code, date, close, fetched_at) VALUES (?, ?, 10, ?)',
      ['600001', date, '2026-12-31T07:00:00.000Z'],
    );

Future<void> _decision(AppDatabase db, String date, String code) => db.customStatement(
      'INSERT INTO fact_decision_daily (code, date) VALUES (?, ?)',
      [code, date],
    );

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.memory());
  tearDown(() => db.close());

  test('新鲜：流水到上一交易日、行情与决策到最新交易日 → 全部 fresh；预排的未来交易日被忽略', () async {
    await _calendar(db);
    await _trade(db, '2026-12-30');
    await _quote(db, '2026-12-31');
    await _decision(db, '2026-12-31', '600001');
    await db.customStatement(
      "INSERT INTO import_batches (id, kind, started_at, finished_at, inserted_rows, ok) "
      "VALUES ('tr-2', 'trades', '2026-12-30T12:00:00.000Z', '2026-12-30T12:00:05.000Z', 3, 1)",
    );
    // 失败的批次不算「上次同步」，也不能覆盖已成功的批次。
    await db.customStatement(
      "INSERT INTO import_batches (id, kind, started_at, finished_at, inserted_rows, ok) "
      "VALUES ('tr-3', 'trades', '2026-12-31T01:00:00.000Z', '2026-12-31T01:00:01.000Z', 0, 0)",
    );

    final f = await PortfolioQueries(db).freshness(today: '2026-12-31');
    expect(f.tradingDate, '2026-12-31', reason: '最新交易日 ≤ today，未来预排的 2027-01-04 不算');
    expect(f.trades.status, FreshnessStatus.fresh, reason: '流水落后最新交易日 1 天属正常（交割单次日才出）');
    expect(f.trades.staleTradingDays, 0);
    expect(f.trades.date, '2026-12-30');
    expect(f.trades.lastSyncedAt, '2026-12-30T12:00:05.000Z');
    expect(f.trades.lastInsertedRows, 3);
    expect(f.trades.summary, contains('流水 12-30'));
    expect(f.trades.summary, contains('上次同步'));
    expect(f.trades.summary, contains('+3 笔'));

    expect(f.quotes.status, FreshnessStatus.fresh);
    expect(f.quotes.summary, '行情 12-31');
    expect(f.decisions.status, FreshnessStatus.fresh);
    expect(f.decisions.summary, '决策 12-31');
    expect(f.allFresh, isTrue);
    expect(f.anyMissing, isFalse);
  });

  test('落后 n 个交易日：行情感 2 天、决策 3 天、流水 2 天 → stale 且计数正确', () async {
    await _calendar(db);
    await _trade(db, '2026-12-28'); // 基准 12-30 → 落后 12-29、12-30 = 2
    await _quote(db, '2026-12-29'); // 落后 12-30、12-31 = 2
    await _decision(db, '2026-12-28', '600001'); // 落后 12-29、12-30、12-31 = 3

    final f = await PortfolioQueries(db).freshness(today: '2026-12-31');
    expect(f.trades.status, FreshnessStatus.stale);
    expect(f.trades.staleTradingDays, 2);
    expect(f.trades.summary, contains('落后 2 个交易日'));
    expect(f.quotes.status, FreshnessStatus.stale);
    expect(f.quotes.staleTradingDays, 2);
    expect(f.quotes.summary, '行情 12-29 · 落后 2 个交易日');
    expect(f.decisions.status, FreshnessStatus.stale);
    expect(f.decisions.staleTradingDays, 3);
    expect(f.decisions.summary, '决策 12-28 · 落后 3 个交易日');
    expect(f.allFresh, isFalse);
  });

  test('缺失：空库三项全 missing；有数据但没有成功批次时 lastSyncedAt 为空、摘要说明未记录批次', () async {
    final empty = await PortfolioQueries(db).freshness(today: '2026-12-31');
    expect(empty.tradingDate, '');
    expect(empty.trades.status, FreshnessStatus.missing);
    expect(empty.quotes.status, FreshnessStatus.missing);
    expect(empty.decisions.status, FreshnessStatus.missing);
    expect(empty.anyMissing, isTrue);
    expect(empty.trades.summary, '尚无交易流水');
    expect(empty.quotes.summary, '尚无行情');
    expect(empty.decisions.summary, '尚无决策');

    await _calendar(db);
    await _trade(db, '2026-12-31');
    await _quote(db, '2026-12-31');
    await _decision(db, '2026-12-31', '600001');
    final f = await PortfolioQueries(db).freshness(today: '2026-12-31');
    expect(f.trades.status, FreshnessStatus.fresh);
    expect(f.trades.lastSyncedAt, isNull);
    expect(f.trades.lastInsertedRows, isNull);
    expect(f.trades.summary, contains('尚未记录同步批次'));
  });

  test('缓存 JSON 往返与坏值回落', () async {
    await _calendar(db);
    await _trade(db, '2026-12-30');
    await _quote(db, '2026-12-29');
    final f = await loadFreshness(db, today: '2026-12-31');

    final decoded = Freshness.decode(f.encode());
    expect(decoded, isNotNull);
    expect(decoded!.tradingDate, f.tradingDate);
    expect(decoded.trades.status, f.trades.status);
    expect(decoded.trades.summary, f.trades.summary);
    expect(decoded.quotes.status, FreshnessStatus.stale);
    expect(decoded.quotes.staleTradingDays, 2);
    expect(decoded.quotes.summary, '行情 12-29 · 落后 2 个交易日');
    expect(decoded.decisions.status, FreshnessStatus.missing);

    expect(Freshness.decode(null), isNull);
    expect(Freshness.decode(''), isNull);
    expect(Freshness.decode('{oops'), isNull, reason: '坏 JSON 不抛错');
    expect(Freshness.decode('{"trades":{"key":"trades"}}'), isNull, reason: '字段不全当没有缓存');
  });
}
