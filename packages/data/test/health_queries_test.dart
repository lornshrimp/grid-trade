import 'package:data/data.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;
  late HealthQueries q;

  // 固定时钟：2026-01-10 20:00（已收盘）
  final now = DateTime(2026, 1, 10, 20);

  setUp(() async {
    db = AppDatabase.memory();
    q = HealthQueries(db, clock: () => now);
    await db.customStatement(
        "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('510300', '沪深300ETF', '基金', '场内', 1, 1)");
    await db.customStatement(
        "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('510500', '中证500ETF', '基金', '场内', 1, 0)");
    await db.customStatement("INSERT INTO tracked_instruments (code, created_at) VALUES ('510500', '2026-01-01')");
    await db.customStatement(
        "INSERT INTO fact_trades (code, date, trade_class, qty, price, amount, dedup_key) VALUES ('510300', '2026-01-02', '买入', 1000, 4.0, -4000, 'h1')");
    await db.customStatement(
        "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000300', '沪深300指数', '沪深300', '指数')");
    await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-01-08', 1)");
    await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-01-09', 1)");
  });

  tearDown(() async => db.close());

  test('全部健康：六项通过', () async {
    for (final c in ['510300', '510500']) {
      await db.customStatement(
          "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('$c', '2026-01-10', 4, 4, 4, 4, 4, 4, 1)");
    }
    await db.customStatement(
        "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, source) VALUES ('沪深300', '2026-01-05', 0.5, 'manual')");
    await db.customStatement("INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-01-10', 1)");
    // 最近一个已收盘工作日（2026-01-09 周五）15:30 之后成功同步过交易日历
    await db.customStatement(
        "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('calendar', '2019-05-01', '2026-01-10T00:00:00Z', 1)");
    for (final l in ['L4', 'L5', 'L6']) {
      await db.customStatement(
          "INSERT INTO calc_states (layer, last_date, status) VALUES ('$l', '2026-01-10', 'idle')");
    }
    final r = await q.check();
    expect(r.items.length, 6);
    expect(r.worst, HealthLevel.ok);
    expect(r.issues, isEmpty);
  });

  test('坏数据：缺行情 / 估值过期 / 复权告警 / 计算层落后 / 同步失败 / 日历不完整', () async {
    await db.customStatement(
        "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('510300', '2026-01-09', 4, 4, 4, 4, 4, 4, 1)");
    await db.customStatement(
        "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, source) VALUES ('沪深300', '2025-11-01', 0.5, 'manual')");
    await db.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('qfq_alert:510300:2026-01-05', '{}')");
    await db.customStatement(
        "INSERT INTO calc_states (layer, last_date, status) VALUES ('L4', '2026-01-08', 'idle')");
    await db.customStatement(
        "INSERT INTO calc_states (layer, last_date, status) VALUES ('L5', '2026-01-08', 'idle')");
    await db.customStatement(
        "INSERT INTO calc_states (layer, last_date, status) VALUES ('L6', '2026-01-08', 'idle')");
    await db.customStatement(
        "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('quote', '510300', '2026-01-09T10:00:00Z', 0)");

    final r = await q.check();
    final byKey = {for (final i in r.items) i.key: i};

    expect(byKey['quote_missing']!.level, HealthLevel.warn);
    expect(byKey['quote_missing']!.message, contains('1/2'));
    expect(byKey['quote_missing']!.fix, HealthFix.sync);

    expect(byKey['valuation_stale']!.level, HealthLevel.warn);
    expect(byKey['valuation_stale']!.fix, HealthFix.valuation);

    expect(byKey['qfq_alert']!.level, HealthLevel.warn);

    expect(byKey['calc_stale']!.level, HealthLevel.warn);
    expect(byKey['calc_stale']!.message, contains('2026-01-08'));

    expect(byKey['sync_failures']!.level, HealthLevel.warn);

    expect(byKey['calendar_incomplete']!.level, HealthLevel.warn);

    expect(r.worst, HealthLevel.warn);
    expect(r.hasError, isFalse);
    expect(r.issues.length, 6);
  });

  test('盘中回退：15:30 前目标行情日回退到上一交易日', () async {
    final q2 = HealthQueries(db, clock: () => DateTime(2026, 1, 10, 10));
    await db.customStatement(
        "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('510300', '2026-01-09', 4, 4, 4, 4, 4, 4, 1)");
    await db.customStatement(
        "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('510500', '2026-01-09', 4, 4, 4, 4, 4, 4, 1)");
    final r = await q2.check();
    final quote = r.items.firstWhere((i) => i.key == 'quote_missing');
    // 日历最新到 01-09，目标是 01-09（盘中不算 01-10 缺行情）
    expect(quote.message, contains('2026-01-09'));
  });

  test('计算层报错优先于落后判定', () async {
    await db.customStatement(
        "INSERT INTO calc_states (layer, last_date, status, note) VALUES ('L6', '2026-01-09', 'error', '除零')");
    final r = await q.check();
    final calc = r.items.firstWhere((i) => i.key == 'calc_stale');
    expect(calc.level, HealthLevel.error);
    expect(calc.message, contains('L6'));
    expect(calc.fix, HealthFix.recalc);
  });

  test('估值阈值边界：正好 30 天通过，31 天告警', () async {
    await db.customStatement(
        "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, source) VALUES ('沪深300', '2025-12-11', 0.5, 'manual')");
    var r = await q.check();
    expect(r.items.firstWhere((i) => i.key == 'valuation_stale').level, HealthLevel.ok, reason: '2025-12-11 → 2026-01-10 正好 30 天');
    await db.customStatement("DELETE FROM fact_valuations");
    await db.customStatement(
        "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, source) VALUES ('沪深300', '2025-12-10', 0.5, 'manual')");
    r = await q.check();
    expect(r.items.firstWhere((i) => i.key == 'valuation_stale').level, HealthLevel.warn);
  });

  test('复权告警明细列出代码与除权日；同步日志可查最近记录并脱敏', () async {
    await db.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('qfq_alert:510300:2026-01-05', '{}')");
    await db.customStatement(
        "INSERT INTO sync_logs (kind, target, started_at, ok, message) VALUES ('quote', '510300', '2026-01-09T10:00:00Z', 0, '账号 123456 金额 8888 同步失败')");
    final r = await q.check();
    final qfq = r.items.firstWhere((i) => i.key == 'qfq_alert');
    expect(qfq.detail, contains('510300'));
    expect(qfq.detail, contains('2026-01-05'));

    final logs = await q.recentSyncLogs();
    expect(logs.length, 1);
    expect(logs.single.kind, 'quote');
    expect(logs.single.message, isNot(contains('123456')));
    expect(logs.single.message, contains('***'));
  });

  test('三态结论文案：可用 / 需处理 / 可能不可用', () async {
    var r = await q.check();
    expect(r.conclusion, contains('需处理')); // 日历只到 01-09、无行情/估值 → 警告
    await db.customStatement(
        "INSERT INTO calc_states (layer, last_date, status, note) VALUES ('L5', '2026-01-09', 'error', '失败')");
    r = await q.check();
    expect(r.conclusion, contains('可能不可用'));
    expect(r.topIssue?.key, 'calc_stale');
  });

  test('一键修复步骤：按 补日历 → 同步并计算 → 重新计算 的固定顺序，跳过需人工的项', () async {
    final r = await q.check();
    // 当前坏数据里同时有日历不完整与行情/计算层落后
    final steps = r.repairSteps;
    expect(steps, isNotEmpty);
    // 顺序必须是 repairOrder 的子序列：补日历在同步之前，不会出现「先同步再补日历」
    expect(steps.first, HealthFix.calendar);
    expect(steps, contains(HealthFix.sync));
    var last = -1;
    for (final s in steps) {
      final idx = HealthReport.repairOrder.indexOf(s);
      expect(idx, greaterThan(last), reason: '步骤顺序必须与 repairOrder 一致：$steps');
      last = idx;
    }
    expect(steps, isNot(contains(HealthFix.valuation)), reason: '估值要用户填，不能自动修');
    expect(steps, isNot(contains(HealthFix.none)));
    // 顺序由常量决定，与枚举声明顺序无关
    expect(HealthReport.repairOrder, [HealthFix.calendar, HealthFix.sync, HealthFix.recalc]);
  });

  group('v1.0.2 误报修复：近 7 天同步失败只算未恢复的', () {
    test('同一代码失败后同步成功 → 不再报「有 N 次失败」', () async {
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('quote', '510300', '2026-01-09T10:00:00Z', 0)");
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('quote', '510300', '2026-01-09T11:00:00Z', 1)");
      final r = await q.check();
      final it = r.items.firstWhere((i) => i.key == 'sync_failures');
      expect(it.level, HealthLevel.ok);
      expect(it.message, contains('已由后续同步恢复'));
    });

    test('失败代码已不在同步范围（如被忽略且未手动添加）→ 不再报失败', () async {
      // 940018 有持仓但在忽略清单里、没被手动添加 → 不取行情，不会再重试
      await db.customStatement(
          "INSERT INTO fact_trades (code, date, trade_class, qty, price, amount, dedup_key) VALUES ('940018', '2026-01-05', '买入', 100, 1.0, -100, 'h940018')");
      await TradeAutoSyncService(db).saveSettings(const TradeAutoSyncSettings(excludedCodes: {'940018'}));
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('quote', '940018', '2026-01-09T10:00:00Z', 0)");
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('qfq_refresh', '940018', '2026-01-09T10:00:00Z', 0)");
      final r = await q.check();
      final it = r.items.firstWhere((i) => i.key == 'sync_failures');
      expect(it.level, HealthLevel.ok, reason: it.message);
    });

    test('仍在追踪范围内的代码失败且没有后续成功 → 仍报 warn', () async {
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('quote', '510500', '2026-01-09T10:00:00Z', 0)");
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('quote', '510300', '2026-01-09T10:00:00Z', 0)");
      // 只有 510300 后来成功了，510500 没有
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('quote', '510300', '2026-01-09T11:00:00Z', 1)");
      final r = await q.check();
      final it = r.items.firstWhere((i) => i.key == 'sync_failures');
      expect(it.level, HealthLevel.warn);
      expect(it.message, contains('1 次'));
      expect(it.detail, contains('510500'));
    });

    test('非行情类失败（如 calendar）不会被「不在同步范围」豁免', () async {
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('calendar', '2019-05-01', '2026-01-09T10:00:00Z', 0)");
      final r = await q.check();
      final it = r.items.firstWhere((i) => i.key == 'sync_failures');
      expect(it.level, HealthLevel.warn);
      expect(it.detail, contains('calendar'));
    });
  });

  group('v1.0.2 误报修复：交易日历只在该校验而没校验时报', () {
    // 2026-01-10 是周六：非交易日，日历停在周五 01-09 是正常状态
    Future<void> quoteOn(String code, String date) => db.customStatement(
        "INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) VALUES ('$code', '$date', 4, 4, 4, 4, 4, 4, 1)");

    test('周六：周五收盘后同步过日历 → 通过（不再要求补齐到「今天」）', () async {
      await quoteOn('510300', '2026-01-09');
      await quoteOn('510500', '2026-01-09');
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('calendar', '2019-05-01', '2026-01-09T08:00:00Z', 1)");
      final r = await q.check();
      final it = r.items.firstWhere((i) => i.key == 'calendar_incomplete');
      expect(it.level, HealthLevel.ok, reason: it.message);
      expect(it.message, contains('2026-01-09'));
    });

    test('周一 & 周二上午：最近一个已收盘工作日是上周五，不用重收', () async {
      await quoteOn('510300', '2026-01-09');
      await quoteOn('510500', '2026-01-09');
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('calendar', '2019-05-01', '2026-01-09T08:00:00Z', 1)");
      final qMon = HealthQueries(db, clock: () => DateTime(2026, 1, 12, 10)); // 周一 10:00（盘中）
      final r = await qMon.check();
      expect(r.items.firstWhere((i) => i.key == 'calendar_incomplete').level, HealthLevel.ok);
    });

    test('交易日收盘后还没同步过日历 → warn（提示去校验，而不是断言「需补齐到今天」）', () async {
      await quoteOn('510300', '2026-01-09');
      await quoteOn('510500', '2026-01-09');
      // 上次成功同步在周五 10:00（收盘前）→ 周五收盘后没校验过
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('calendar', '2019-05-01', '2026-01-09T02:00:00Z', 1)");
      final qFri = HealthQueries(db, clock: () => DateTime(2026, 1, 9, 18)); // 周五 18:00（已收盘）
      final r = await qFri.check();
      final it = r.items.firstWhere((i) => i.key == 'calendar_incomplete');
      expect(it.level, HealthLevel.warn);
      expect(it.message, contains('2026-01-09'));
      expect(it.message, contains('收盘后还没校验过交易日历'));
      expect(it.fix, HealthFix.calendar);
    });

    test('收盘后同步过（哪怕当天是节假日、日历没变）→ 通过', () async {
      await quoteOn('510300', '2026-01-09');
      await quoteOn('510500', '2026-01-09');
      // 2026-01-10 18:00 本地（=10:00Z）同步过日历，源端只返回到 01-09（周六休市）
      await db.customStatement(
          "INSERT INTO sync_logs (kind, target, started_at, ok) VALUES ('calendar', '2019-05-01', '2026-01-10T10:00:00Z', 1)");
      final r = await q.check();
      final it = r.items.firstWhere((i) => i.key == 'calendar_incomplete');
      expect(it.level, HealthLevel.ok, reason: it.message);
    });

    test('lastSettledBoundary：周末回退到周五 15:30', () {
      expect(lastSettledBoundary(DateTime(2026, 1, 10, 20)).toString(), DateTime(2026, 1, 9, 15, 30).toString());
      expect(lastSettledBoundary(DateTime(2026, 1, 11, 9)).toString(), DateTime(2026, 1, 9, 15, 30).toString());
      expect(lastSettledBoundary(DateTime(2026, 1, 12, 10)).toString(), DateTime(2026, 1, 9, 15, 30).toString());
      expect(lastSettledBoundary(DateTime(2026, 1, 12, 16)).toString(), DateTime(2026, 1, 12, 15, 30).toString());
    });
  });
}
