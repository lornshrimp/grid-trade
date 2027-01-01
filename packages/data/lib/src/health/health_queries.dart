// 数据体检：六项只读判定（行情缺失 / 估值过期 / 复权告警 / 计算层过期 / 近 7 天同步失败 / 日历不完整）。
//
// 只读：不修复、不改表；每项给出「问题是什么 + 该点哪个修复入口」。
// 全部走轻量 SQL（单表聚合/MAX），实测在本机 8 万+行行情库上 < 200ms，满足 1 秒内出结论。

import 'package:drift/drift.dart';

import '../calc/tracking_service.dart';
import '../database.dart';
import '../security/sensitive_redactor.dart';

/// 体检项严重度；[ok] 表示该项通过。
enum HealthLevel { ok, warn, error }

extension HealthLevelX on HealthLevel {
  String get label => switch (this) {
        HealthLevel.ok => '通过',
        HealthLevel.warn => '需注意',
        HealthLevel.error => '需处理',
      };

  int get rank => switch (this) {
        HealthLevel.ok => 0,
        HealthLevel.warn => 1,
        HealthLevel.error => 2,
      };
}

/// 修复入口（界面据此决定按钮文案与跳转）。
enum HealthFix {
  none('无需操作'),
  sync('同步行情并计算'),
  recalc('重新计算'),
  calendar('补齐交易日历'),
  valuation('去填写/同步估值');

  const HealthFix(this.label);
  final String label;
}

class HealthItem {
  const HealthItem({
    required this.key,
    required this.title,
    required this.level,
    required this.message,
    required this.fix,
    this.detail,
  });

  final String key;
  final String title;
  final HealthLevel level;

  /// 一句话结论（界面直接显示，含数量与日期）。
  final String message;
  final HealthFix fix;

  /// 可选明细（如缺行情的代码列表，最多 8 个）。
  final String? detail;
}

class HealthReport {
  const HealthReport({required this.items, required this.checkedAt});

  final List<HealthItem> items;
  final DateTime checkedAt;

  HealthLevel get worst =>
      items.fold(HealthLevel.ok, (w, i) => i.level.rank > w.rank ? i.level : w);

  bool get hasError => items.any((i) => i.level == HealthLevel.error);

  /// 除「通过」外的问题项（简报页黄条只展示这些）。
  List<HealthItem> get issues => [for (final i in items) if (i.level != HealthLevel.ok) i];

  /// 需求 2.2 的三态结论：阻断 / 警告 / 可用。
  String get conclusion {
    if (hasError) return '⛔ 结果可能不可用';
    final warn = issues.length;
    return warn == 0 ? '✓ 数据可用' : '⚠ 有 $warn 项需处理';
  }

  /// 最需要先处理的一项（阻断优先，其次第一项警告）。
  HealthItem? get topIssue {
    if (issues.isEmpty) return null;
    return issues.reduce((a, b) => b.level.rank > a.level.rank ? b : a);
  }

  /// 「一键修复」的串行步骤：固定顺序 补日历 → 同步并计算 → 重新计算。
  ///
  /// 只收当前问题里能自动修的项（`valuation` 需要用户填估值、`none` 无需动作）；
  /// 顺序与枚举声明顺序无关，由这里的常量决定，避免以后调整枚举时悄悄改掉修复顺序。
  static const List<HealthFix> repairOrder = [HealthFix.calendar, HealthFix.sync, HealthFix.recalc];

  List<HealthFix> get repairSteps {
    final need = <HealthFix>{
      for (final i in issues)
        if (i.fix != HealthFix.none && i.fix != HealthFix.valuation) i.fix,
    };
    return [for (final f in repairOrder) if (need.contains(f)) f];
  }
}

class HealthQueries {
  HealthQueries(this.db, {TrackingService? tracking, DateTime Function()? clock})
      : _tracking = tracking ?? TrackingService(db),
        _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final TrackingService _tracking;
  final DateTime Function() _clock;

  /// 估值过期阈值（天）：全局常量，后续如需可按指数配置（见 spec 打开问题 3）。
  static const int valuationStaleDays = 30;

  /// 明细里最多列出的标的数（需求 2.1「最多 20 个 + 等共 N 只」）。
  static const int detailLimit = 20;

  Future<HealthReport> check() async {
    final now = _clock();
    final items = await Future.wait([
      _quoteMissing(now),
      _valuationStale(now),
      _qfqAlerts(),
      _calcStale(),
      _syncFailures(now),
      _calendarIncomplete(now),
    ]);
    return HealthReport(items: items, checkedAt: now);
  }

  /// 最近 [limit] 条同步日志（修复入口「查看同步日志」，message 已脱敏、截断）。
  Future<List<({String kind, String? target, String startedAt, bool ok, String? message})>>
      recentSyncLogs({int limit = 5}) async {
    final rows = await db.customSelect(
      'SELECT kind, target, started_at, ok, message FROM sync_logs ORDER BY started_at DESC, id DESC LIMIT ?',
      variables: [Variable<int>(limit)],
      readsFrom: {db.syncLogs},
    ).get();
    return [
      for (final r in rows)
        (
          kind: r.read<String>('kind'),
          target: r.data['target'] as String?,
          startedAt: r.read<String>('started_at'),
          ok: (r.data['ok'] as int?) == 1 || r.data['ok'] == true,
          message: r.data['message'] == null ? null : redactSensitiveText((r.data['message'] as String)),
        ),
    ];
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 目标行情日：最近一个「已收盘」的交易日（盘中/15:30 前回退到上一交易日）。
  Future<String?> _targetTradingDay(DateTime now) async {
    final today = _fmt(now);
    final cutoff = now.hour * 60 + now.minute < 15 * 60 + 30;
    final maxDay = cutoff
        ? _fmt(now.subtract(const Duration(days: 1)))
        : today;
    final rows = await db.customSelect(
      'SELECT MAX(date) AS d FROM dim_calendar WHERE is_trading_day = 1 AND date <= ?',
      variables: [Variable<String>(maxDay)],
      readsFrom: {db.dimCalendar},
    ).get();
    final v = rows.isEmpty ? null : rows.first.data['d'];
    return v is String && v.isNotEmpty ? v : null;
  }

  Future<HealthItem> _quoteMissing(DateTime now) async {
    final target = await _targetTradingDay(now);
    if (target == null) {
      return const HealthItem(
        key: 'quote_missing',
        title: '行情完整性',
        level: HealthLevel.error,
        message: '交易日历为空，无法判断行情是否齐全',
        fix: HealthFix.calendar,
      );
    }
    final tracked = await _tracking.trackedCodes();
    if (tracked.isEmpty) {
      return HealthItem(
        key: 'quote_missing',
        title: '行情完整性',
        level: HealthLevel.ok,
        message: '尚无追踪标的（添加标的后开始检查）',
        fix: HealthFix.none,
      );
    }
    final rows = await db.customSelect(
      'SELECT code, MAX(date) AS d FROM fact_quote_adj GROUP BY code',
      readsFrom: {db.factQuoteAdj},
    ).get();
    final latest = <String, String>{};
    for (final r in rows) {
      final d = r.data['d'];
      if (d is String) latest[r.read<String>('code')] = d;
    }
    final missing = [
      for (final c in tracked)
        if ((latest[c] ?? '').compareTo(target) < 0) c,
    ]..sort();
    if (missing.isEmpty) {
      return HealthItem(
        key: 'quote_missing',
        title: '行情完整性',
        level: HealthLevel.ok,
        message: '${tracked.length} 只追踪标的均已更新到 $target',
        fix: HealthFix.none,
      );
    }
    return HealthItem(
      key: 'quote_missing',
      title: '行情完整性',
      level: HealthLevel.warn,
      message: '${missing.length}/${tracked.length} 只追踪标的缺 $target 行情',
      fix: HealthFix.sync,
      detail: _shortList(missing),
    );
  }

  Future<HealthItem> _valuationStale(DateTime now) async {
    final idx = await db.customSelect(
      'SELECT code, name, valuation_name FROM dim_indices',
      readsFrom: {db.dimIndices},
    ).get();
    final rows = await db.customSelect(
      'SELECT index_name, MAX(date) AS d FROM fact_valuations GROUP BY index_name',
      readsFrom: {db.factValuations},
    ).get();
    final latest = <String, String>{};
    for (final r in rows) {
      final d = r.data['d'];
      if (d is String) latest[r.read<String>('index_name')] = d;
    }
    final noData = <String>[];
    final stale = <String>[];
    for (final r in idx) {
      final name = (r.data['valuation_name'] as String?) ?? (r.data['name'] as String?) ?? r.read<String>('code');
      final d = latest[name] ?? latest[r.read<String>('code')];
      if (d == null) {
        noData.add(name);
        continue;
      }
      final parsed = DateTime.tryParse(d);
      if (parsed == null) continue;
      if (now.difference(parsed).inDays > valuationStaleDays) stale.add('$name（$d）');
    }
    if (stale.isNotEmpty) {
      return HealthItem(
        key: 'valuation_stale',
        title: '指数估值新鲜度',
        level: HealthLevel.warn,
        message: '${stale.length} 个指数估值已超过 $valuationStaleDays 天',
        fix: HealthFix.valuation,
        detail: _shortList(stale),
      );
    }
    if (noData.isNotEmpty) {
      return HealthItem(
        key: 'valuation_stale',
        title: '指数估值新鲜度',
        level: HealthLevel.warn,
        message: '${noData.length} 个指数还没有估值记录（低估比例会按缺失口径处理）',
        fix: HealthFix.valuation,
        detail: _shortList(noData),
      );
    }
    return HealthItem(
      key: 'valuation_stale',
      title: '指数估值新鲜度',
      level: HealthLevel.ok,
      message: '${idx.length} 个指数估值均在 $valuationStaleDays 天内',
      fix: HealthFix.none,
    );
  }

  Future<HealthItem> _qfqAlerts() async {
    final keys = await db.customSelect(
      "SELECT key FROM app_meta WHERE key LIKE 'qfq_alert:%' ORDER BY key",
      readsFrom: {db.appMeta},
    ).get();
    final n = keys.length;
    if (n == 0) {
      return const HealthItem(
        key: 'qfq_alert',
        title: '复权一致性',
        level: HealthLevel.ok,
        message: '无复权指纹告警',
        fix: HealthFix.none,
      );
    }
    final labels = [
      for (final r in keys)
        () {
          final k = r.read<String>('key');
          final rest = k.substring('qfq_alert:'.length);
          final i = rest.indexOf(':');
          return i < 0 ? rest : '${rest.substring(0, i)}（除权日 ${rest.substring(i + 1)}）';
        }(),
    ];
    return HealthItem(
      key: 'qfq_alert',
      title: '复权一致性',
      level: HealthLevel.warn,
      message: '$n 条复权告警未确认（除权除息后已清空该标的历史并全量重下）',
      fix: HealthFix.sync,
      detail: _shortList(labels),
    );
  }

  Future<HealthItem> _calcStale() async {
    final states = await db.select(db.calcStates).get();
    final byLayer = {for (final s in states) s.layer: s};
    final bad = [
      for (final l in const ['L4', 'L5', 'L6'])
        if ((byLayer[l]?.status ?? 'idle') == 'error') l,
    ];
    if (bad.isNotEmpty) {
      return HealthItem(
        key: 'calc_stale',
        title: '计算结果状态',
        level: HealthLevel.error,
        message: '${bad.join('/')} 上次计算失败',
        fix: HealthFix.recalc,
        detail: _shortList([for (final l in bad) byLayer[l]?.note ?? l]),
      );
    }
    final rows = await db.customSelect(
      'SELECT MAX(date) AS d FROM fact_quote_adj',
      readsFrom: {db.factQuoteAdj},
    ).get();
    final quoteMax = rows.isEmpty ? null : rows.first.data['d'] as String?;
    final calcMax = [
      for (final l in const ['L4', 'L5', 'L6']) byLayer[l]?.lastDate,
    ].whereType<String>().fold<String?>(
          null,
          (m, v) => m == null || v.compareTo(m) < 0 ? v : m,
        );
    if (quoteMax == null) {
      return const HealthItem(
        key: 'calc_stale',
        title: '计算结果状态',
        level: HealthLevel.warn,
        message: '还没有行情数据，未开始计算',
        fix: HealthFix.sync,
      );
    }
    if (calcMax != null && calcMax.compareTo(quoteMax) < 0) {
      return HealthItem(
        key: 'calc_stale',
        title: '计算结果状态',
        level: HealthLevel.warn,
        message: '计算结果只更新到 $calcMax，行情已到 $quoteMax',
        fix: HealthFix.recalc,
      );
    }
    return HealthItem(
      key: 'calc_stale',
      title: '计算结果状态',
      level: HealthLevel.ok,
      message: '指标 / 阈值 / 决策已算到 ${calcMax ?? quoteMax}',
      fix: HealthFix.none,
    );
  }

  Future<HealthItem> _syncFailures(DateTime now) async {
    final since = now.subtract(const Duration(days: 7)).toUtc().toIso8601String();
    final rows = await db.customSelect(
      "SELECT COUNT(*) AS c, MAX(started_at) AS last FROM sync_logs WHERE ok = 0 AND kind <> 'qfq_alert' AND started_at >= ?",
      variables: [Variable<String>(since)],
      readsFrom: {db.syncLogs},
    ).get();
    final n = (rows.isEmpty ? 0 : (rows.first.data['c'] as num?)?.toInt()) ?? 0;
    if (n == 0) {
      return const HealthItem(
        key: 'sync_failures',
        title: '近 7 天同步',
        level: HealthLevel.ok,
        message: '近 7 天无同步失败记录',
        fix: HealthFix.none,
      );
    }
    final last = await db.customSelect(
      "SELECT kind, target, started_at FROM sync_logs WHERE ok = 0 AND kind <> 'qfq_alert' AND started_at >= ? ORDER BY started_at DESC LIMIT 1",
      variables: [Variable<String>(since)],
      readsFrom: {db.syncLogs},
    ).get();
    final kind = last.isEmpty ? null : last.first.data['kind'] as String?;
    final target = last.isEmpty ? null : last.first.data['target'] as String?;
    final when = last.isEmpty ? null : last.first.data['started_at'] as String?;
    return HealthItem(
      key: 'sync_failures',
      title: '近 7 天同步',
      level: HealthLevel.warn,
      message: '近 7 天有 $n 次同步失败',
      fix: HealthFix.sync,
      detail: when == null ? null : '最近一条：$when · ${kind ?? '未知类型'}${target == null ? '' : ' · $target'}',
    );
  }

  Future<HealthItem> _calendarIncomplete(DateTime now) async {
    // 需求 2.1：行情里出现日历未标为交易日的日期，或最新行情日不在日历中；
    // 另外把「日历只到今天之前」也作为提示（否则无法判断当天是否已收盘）。
    final rows = await db.customSelect(
      '''SELECT q.date AS d, c.is_trading_day AS t FROM fact_quote_adj q
         LEFT JOIN dim_calendar c ON c.date = q.date
         GROUP BY q.date ORDER BY q.date''',
      readsFrom: {db.factQuoteAdj, db.dimCalendar},
    ).get();
    if (rows.isEmpty) {
      return const HealthItem(
        key: 'calendar_incomplete',
        title: '交易日历',
        level: HealthLevel.warn,
        message: '还没有行情数据，无法校验交易日历',
        fix: HealthFix.calendar,
      );
    }
    final notTrading = [for (final r in rows) if (r.data['t'] == null || r.data['t'] == 0) r.read<String>('d')];
    final quoteMax = rows.last.read<String>('d');
    final calRows = await db.customSelect(
      'SELECT MAX(date) AS d FROM dim_calendar',
      readsFrom: {db.dimCalendar},
    ).get();
    final calMax = calRows.isEmpty ? null : calRows.first.data['d'] as String?;
    final today = _fmt(now);
    if (notTrading.isNotEmpty) {
      return HealthItem(
        key: 'calendar_incomplete',
        title: '交易日历',
        level: HealthLevel.warn,
        message: '${notTrading.length} 个行情日期在交易日历里不是交易日（含最新 $quoteMax）',
        fix: HealthFix.calendar,
        detail: _shortList(notTrading),
      );
    }
    if (calMax == null || calMax.compareTo(today) < 0) {
      return HealthItem(
        key: 'calendar_incomplete',
        title: '交易日历',
        level: HealthLevel.warn,
        message: '交易日历只到 ${calMax ?? '—'}，需补齐到 $today',
        fix: HealthFix.calendar,
      );
    }
    return HealthItem(
      key: 'calendar_incomplete',
      title: '交易日历',
      level: HealthLevel.ok,
      message: '交易日历已覆盖到 $calMax（行情最新 $quoteMax）',
      fix: HealthFix.none,
    );
  }

  static String _shortList(List<String> xs) {
    if (xs.isEmpty) return '';
    final head = xs.take(detailLimit).join('、');
    return xs.length > detailLimit ? '$head 等 ${xs.length} 项' : head;
  }
}
