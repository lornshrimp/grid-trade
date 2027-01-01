// v1.0 需求 3：数据新鲜度（交易流水 / 行情 / 决策三级）。
//
// 依据（详见 .kiro/specs/v1.0-ux-craft/design.md §3）：
// - 三条 MAX(date) 聚合（fact_trades / fact_quote_raw / fact_decision_daily）
//   + `import_batches` 最近一次成功的 trades 批次（`finished_at` / `inserted_rows`）
//   + `dim_calendar` 落后交易日计数；
// - 「最新交易日」取 `dim_calendar` 中 `is_trading_day = 1` 且 `<= today`（注入）的最大日期，
//   避免交易日历里预排的未来日期把行情 / 决策永远判成落后；
// - 判定：date 为空 → missing；落后 0 个交易日 → fresh；否则 stale；
// - 流水用「上一个已结束的交易日」比较（交割单通常次日才出，落后最新交易日 1 天属正常，不标黄）；
// - 全部只读，不改表结构。

import 'dart:convert';

import 'package:drift/drift.dart';

import '../database.dart';

enum FreshnessStatus { fresh, stale, missing }

class FreshnessItem {
  const FreshnessItem({
    required this.key,
    required this.label,
    this.date,
    required this.status,
    this.staleTradingDays = 0,
    this.lastSyncedAt,
    this.lastInsertedRows,
    required this.summary,
  });

  /// 'trades' | 'quotes' | 'decisions'。
  final String key;

  /// 「交易流水」「行情」「决策」。
  final String label;

  /// 数据自身的最后日期（yyyy-MM-dd）。
  final String? date;

  final FreshnessStatus status;

  /// 落后交易日数（0 = 最新）。
  final int staleTradingDays;

  /// 仅 trades：最近一次成功批次 finished_at（UTC ISO8601）。
  final String? lastSyncedAt;

  final int? lastInsertedRows;

  /// 一句中文摘要。
  final String summary;

  bool get isFresh => status == FreshnessStatus.fresh;

  bool get isMissing => status == FreshnessStatus.missing;

  Map<String, dynamic> toJson() => {
        'key': key,
        'label': label,
        'date': date,
        'status': status.name,
        'staleTradingDays': staleTradingDays,
        'lastSyncedAt': lastSyncedAt,
        'lastInsertedRows': lastInsertedRows,
        'summary': summary,
      };

  static FreshnessItem? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['key'];
    final label = raw['label'];
    final summary = raw['summary'];
    if (key is! String || label is! String || summary is! String) return null;
    final statusName = raw['status'];
    return FreshnessItem(
      key: key,
      label: label,
      date: raw['date'] is String ? raw['date'] as String : null,
      status: FreshnessStatus.values.firstWhere((s) => s.name == statusName, orElse: () => FreshnessStatus.missing),
      staleTradingDays: raw['staleTradingDays'] is num ? (raw['staleTradingDays'] as num).toInt() : 0,
      lastSyncedAt: raw['lastSyncedAt'] is String ? raw['lastSyncedAt'] as String : null,
      lastInsertedRows: raw['lastInsertedRows'] is num ? (raw['lastInsertedRows'] as num).toInt() : null,
      summary: summary,
    );
  }
}

class Freshness {
  const Freshness({
    required this.trades,
    required this.quotes,
    required this.decisions,
    required this.tradingDate,
  });

  final FreshnessItem trades;
  final FreshnessItem quotes;
  final FreshnessItem decisions;

  /// 最新交易日（yyyy-MM-dd，可能为空串：交易日历还没同步）。
  final String tradingDate;

  bool get allFresh => trades.isFresh && quotes.isFresh && decisions.isFresh;

  bool get anyMissing => trades.isMissing || quotes.isMissing || decisions.isMissing;

  Map<String, dynamic> toJson() => {
        'tradingDate': tradingDate,
        'trades': trades.toJson(),
        'quotes': quotes.toJson(),
        'decisions': decisions.toJson(),
      };

  static Freshness? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final trades = FreshnessItem.tryParse(raw['trades']);
    final quotes = FreshnessItem.tryParse(raw['quotes']);
    final decisions = FreshnessItem.tryParse(raw['decisions']);
    if (trades == null || quotes == null || decisions == null) return null;
    return Freshness(
      trades: trades,
      quotes: quotes,
      decisions: decisions,
      tradingDate: raw['tradingDate'] is String ? raw['tradingDate'] as String : '',
    );
  }

  /// 序列化为 `app_meta['ops.freshness_cache']` 的 JSON 文本。
  String encode() => jsonEncode(toJson());

  /// 解码缓存；坏 JSON / 字段缺失一律返回 null（调用方当作「还没有缓存」）。
  static Freshness? decode(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    try {
      return tryParse(jsonDecode(text));
    } catch (_) {
      return null;
    }
  }
}

String _dateOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 「12-30」：只取 MM-DD。
String _md(String? date) => date == null || date.length < 10 ? (date ?? '—') : date.substring(5, 10);

/// ISO8601（UTC）→ 本机 `MM-DD HH:mm`。
String _localStamp(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final t = DateTime.tryParse(iso);
  if (t == null) return iso;
  final l = t.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

Future<String?> _singleDate(AppDatabase db, String sql, [List<Variable> vars = const []]) async {
  final rows = await db.customSelect(sql, variables: vars).get();
  final v = rows.isEmpty ? null : rows.first.data.values.first;
  return v is String && v.isNotEmpty ? v : null;
}

Future<int> _count(AppDatabase db, String sql, [List<Variable> vars = const []]) async {
  final rows = await db.customSelect(sql, variables: vars).get();
  final v = rows.isEmpty ? null : rows.first.data.values.first;
  return v is num ? v.toInt() : 0;
}

/// 读三级新鲜度。只读；[today] 为注入的「今天」（yyyy-MM-dd，默认本机日期），便于测试。
Future<Freshness> loadFreshness(AppDatabase db, {String? today}) async {
  final day = today ?? _dateOnly(DateTime.now());

  // 最新交易日 ≤ 今天（交易日历可能预排了未来日期）。
  final latest = await _singleDate(
        db,
        'SELECT MAX(date) AS d FROM dim_calendar WHERE is_trading_day = 1 AND date <= ?',
        [Variable<String>(day)],
      ) ??
      '';

  Future<int> staleDaysSince(String? dataDate) async {
    if (dataDate == null || latest.isEmpty) return 0;
    return _count(
      db,
      'SELECT COUNT(*) AS c FROM dim_calendar WHERE is_trading_day = 1 AND date > ? AND date <= ?',
      [Variable<String>(dataDate), Variable<String>(latest)],
    );
  }

  // ── 交易流水 ──
  final tradesDate = await _singleDate(db, 'SELECT MAX(date) AS d FROM fact_trades');
  final batchRes = await db.customSelect(
    'SELECT finished_at, started_at, inserted_rows FROM import_batches '
    "WHERE ok = 1 AND kind = 'trades' ORDER BY COALESCE(finished_at, started_at) DESC LIMIT 1",
  ).get();
  String? batchAt;
  int? batchRows;
  if (batchRes.isNotEmpty) {
    final m = batchRes.first.data;
    batchAt = (m['finished_at'] as String?) ?? (m['started_at'] as String?);
    batchRows = m['inserted_rows'] is num ? (m['inserted_rows'] as num).toInt() : null;
  }
  // 流水基准 = 上一个已结束的交易日（落后 1 天属正常，不标黄）。
  final prevTradingDay = latest.isEmpty
      ? null
      : await _singleDate(
          db,
          'SELECT MAX(date) AS d FROM dim_calendar WHERE is_trading_day = 1 AND date < ?',
          [Variable<String>(latest)],
        );
  final tradesBase = prevTradingDay ?? (latest.isEmpty ? null : latest);
  int tradesStale = 0;
  if (tradesDate != null && tradesBase != null && tradesDate.compareTo(tradesBase) < 0) {
    tradesStale = await _count(
      db,
      'SELECT COUNT(*) AS c FROM dim_calendar WHERE is_trading_day = 1 AND date > ? AND date <= ?',
      [Variable<String>(tradesDate), Variable<String>(tradesBase)],
    );
  }
  final trades = FreshnessItem(
    key: 'trades',
    label: '交易流水',
    date: tradesDate,
    status: tradesDate == null ? FreshnessStatus.missing : (tradesStale == 0 ? FreshnessStatus.fresh : FreshnessStatus.stale),
    staleTradingDays: tradesStale,
    lastSyncedAt: batchAt,
    lastInsertedRows: batchRows,
    summary: tradesDate == null
        ? '尚无交易流水'
        : '流水 ${_md(tradesDate)} · '
            '${batchAt == null ? '尚未记录同步批次' : '上次同步 ${_localStamp(batchAt)}（+${batchRows ?? 0} 笔）'}'
            '${tradesStale > 0 ? ' · 落后 $tradesStale 个交易日' : ''}',
  );

  // ── 行情 ──
  final quotesDate = await _singleDate(db, 'SELECT MAX(date) AS d FROM fact_quote_raw');
  final quotesStale = await staleDaysSince(quotesDate);
  final quotes = FreshnessItem(
    key: 'quotes',
    label: '行情',
    date: quotesDate,
    status: quotesDate == null ? FreshnessStatus.missing : (quotesStale == 0 ? FreshnessStatus.fresh : FreshnessStatus.stale),
    staleTradingDays: quotesStale,
    summary: quotesDate == null
        ? '尚无行情'
        : '行情 ${_md(quotesDate)}${quotesStale > 0 ? ' · 落后 $quotesStale 个交易日' : ''}',
  );

  // ── 决策 ──
  final decisionsDate = await _singleDate(db, 'SELECT MAX(date) AS d FROM fact_decision_daily');
  final decisionsStale = await staleDaysSince(decisionsDate);
  final decisions = FreshnessItem(
    key: 'decisions',
    label: '决策',
    date: decisionsDate,
    status: decisionsDate == null ? FreshnessStatus.missing : (decisionsStale == 0 ? FreshnessStatus.fresh : FreshnessStatus.stale),
    staleTradingDays: decisionsStale,
    summary: decisionsDate == null
        ? '尚无决策'
        : '决策 ${_md(decisionsDate)}${decisionsStale > 0 ? ' · 落后 $decisionsStale 个交易日' : ''}',
  );

  return Freshness(trades: trades, quotes: quotes, decisions: decisions, tradingDate: latest);
}
