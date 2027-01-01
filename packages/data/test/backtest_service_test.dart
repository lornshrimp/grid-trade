import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:test/test.dart';

void main() {
  test('空库回测给出明确提示', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = BacktestService(db);
    expect(
      () => svc.run(const BacktestConfig(startDate: '2026-01-01', endDate: '2026-01-31', codes: ['510300'])),
      throwsA(isA<BacktestConfigException>()),
    );
  });

  test('服务装载数据 → 后台 isolate 计算 → 事务落库并可加载', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final dates = <String>[];
    var d = DateTime(2023, 1, 1);
    while (dates.length < 620) {
      if (d.weekday <= 5) dates.add('${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
      d = d.add(const Duration(days: 1));
    }
    for (final dt in dates) {
      await db.customStatement('INSERT INTO dim_calendar (date, is_trading_day) VALUES (?, 1)', [dt]);
    }
    await db.customStatement("INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, ref_ratio, is_active, is_invested) VALUES ('510300', '测试ETF', '基金', '场内', '510300', '测试指数', 0.8, 1, 1)");
    await db.customStatement("INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('510300', '测试指数', '测试指数', '指数')");
    await db.customStatement("INSERT INTO tracked_instruments (code, created_at) VALUES ('510300', '2023-01-01')");
    for (var i = 0; i < dates.length; i++) {
      final px = i < 540 ? 30 - i * 0.04 : 8.4 + (i % 12) * 0.15;
      await db.customStatement(
        'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor, volume) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1.0, 1000000)',
        ['510300', dates[i], px, px * 1.01, px * 0.99, px, px, px],
      );
      await db.customStatement(
        "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, pe_pb_pct, prosperity, source) VALUES ('测试指数', ?, 0.9, 0.2, 60, 'manual')",
        [dates[i]],
      );
    }
    final svc = BacktestService(db);
    final out = await svc.run(
      BacktestConfig(startDate: dates[560], endDate: dates.last, codes: const ['510300'], paramSetName: '默认参数', paramSetVersion: 1),
      name: '服务测试',
      inBackground: true,
    );
    expect(out.runId, greaterThan(0));
    expect(out.fingerprint.length, 64);
    expect(out.result.equity.length, dates.length - 560);
    final detail = await svc.repo.loadRun(out.runId);
    expect(detail, isNotNull);
    expect(detail!.summary.name, '服务测试');
    expect(detail.trades.length, out.result.trades.length);
    expect(detail.equity.length, out.result.equity.length);
  });

  test('后台回测回报阶段进度（加载数据→计算指标→逐日模拟→保存结果）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final dates = await _seed(db, days: 420);
    final svc = BacktestService(db);
    final stages = <BacktestStage>[];
    final sim = <(int, int)>[];
    final out = await svc.run(
      BacktestConfig(startDate: dates[380], endDate: dates[dates.length - 1], codes: const ['510300'], paramSetName: '默认参数', paramSetVersion: 1),
      name: '阶段进度',
      inBackground: true,
      onStage: (stage, done, total) {
        if (stages.isEmpty || stages.last != stage) stages.add(stage);
        if (stage == BacktestStage.simulate) sim.add((done, total));
      },
    );
    expect(stages.first, BacktestStage.load);
    expect(stages, containsAll([BacktestStage.indicators, BacktestStage.simulate, BacktestStage.save]));
    expect(stages.indexOf(BacktestStage.indicators), lessThan(stages.indexOf(BacktestStage.simulate)));
    expect(stages.last, BacktestStage.save);
    // 逐日模拟进度递增到最后一天
    expect(sim, isNotEmpty);
    expect(sim.last.$1, sim.last.$2);
    expect(sim.first.$1, 1);
    expect(out.runId, greaterThan(0));
  });

  test('取消回测：抛出 BacktestCancelledException 且不落任何回测结果', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final dates = await _seed(db, days: 420);
    final svc = BacktestService(db);
    var cancel = false;
    await expectLater(
      svc.run(
        BacktestConfig(startDate: dates[380], endDate: dates[dates.length - 1], codes: const ['510300'], paramSetName: '默认参数', paramSetVersion: 1),
        name: '取消测试',
        inBackground: true,
        isCancelled: () => cancel,
        onStage: (stage, done, total) {
          if (stage == BacktestStage.simulate && done >= 5) cancel = true;
        },
      ),
      throwsA(isA<BacktestCancelledException>()),
    );
    expect(await svc.repo.listRuns(), isEmpty);
  });

  test('主 isolate 执行也回报阶段进度', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final dates = await _seed(db, days: 420);
    final svc = BacktestService(db);
    final stages = <BacktestStage>[];
    await svc.run(
      BacktestConfig(startDate: dates[380], endDate: dates[dates.length - 1], codes: const ['510300'], paramSetName: '默认参数', paramSetVersion: 1),
      name: '主 isolate',
      onStage: (stage, done, total) => stages.add(stage),
    );
    expect(stages.first, BacktestStage.load);
    expect(stages.last, BacktestStage.save);
    expect(stages, contains(BacktestStage.simulate));
  });
}

/// 造一份最小可回测数据集：日历 + 品种 + 追踪 + 行情 + 估值。
Future<List<String>> _seed(AppDatabase db, {required int days}) async {
  final dates = <String>[];
  var d = DateTime(2023, 1, 1);
  while (dates.length < days) {
    if (d.weekday <= 5) dates.add('${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
    d = d.add(const Duration(days: 1));
  }
  for (final dt in dates) {
    await db.customStatement('INSERT INTO dim_calendar (date, is_trading_day) VALUES (?, 1)', [dt]);
  }
  await db.customStatement("INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, ref_ratio, is_active, is_invested) VALUES ('510300', '测试ETF', '基金', '场内', '510300', '测试指数', 0.8, 1, 1)");
  await db.customStatement("INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('510300', '测试指数', '测试指数', '指数')");
  await db.customStatement("INSERT INTO tracked_instruments (code, created_at) VALUES ('510300', '2023-01-01')");
  for (var i = 0; i < dates.length; i++) {
    final px = i < 340 ? 30 - i * 0.06 : 9.5 + (i % 10) * 0.12;
    await db.customStatement(
      'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor, volume) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1.0, 1000000)',
      ['510300', dates[i], px, px * 1.01, px * 0.99, px, px, px],
    );
    await db.customStatement(
      "INSERT INTO fact_valuations (index_name, date, undervalue_ratio, pe_pb_pct, prosperity, source) VALUES ('测试指数', ?, 0.9, 0.2, 60, 'manual')",
      [dates[i]],
    );
  }
  return dates;
}