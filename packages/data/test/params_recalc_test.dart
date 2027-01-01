import 'dart:io';

import 'package:core_models/core_models.dart';
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

List<String> _tradingDays(int n) {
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

Future<AppDatabase> _seedDb() async {
  final db = AppDatabase.memory();
  final days = _tradingDays(40);
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '510300',
        name: const Value('沪深300ETF'),
        investType: const Value('指数基金'),
        investWay: const Value('场内'),
        indexName: const Value('沪深300'),
        refRatio: const Value(1.0),
        isInvested: const Value(true),
        groupName: const Value('A股'),
      ));
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '000300',
        name: const Value('沪深300'),
        investType: const Value('指数'),
        investWay: const Value('指数'),
        isInvested: const Value(false),
      ));
  await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));
  final accId = await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(
        holder: '张三',
        channel: '证券',
        code: '510300',
      ));
  for (var i = 0; i < days.length; i++) {
    await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
    final px = 4.0 + i * 0.01 + (i % 5) * 0.005;
    final idxPx = 3800.0 + i * 8.0 + (i % 7) * 4.0;
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '510300',
          date: days[i],
          qfqOpen: px,
          qfqHigh: px * 1.01,
          qfqLow: px * 0.99,
          qfqClose: px,
          hfqClose: px,
          rawClose: px,
          adjFactor: 1.0,
          volume: const Value(1000000),
        ));
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '000300',
          date: days[i],
          qfqOpen: idxPx,
          qfqHigh: idxPx * 1.01,
          qfqLow: idxPx * 0.99,
          qfqClose: idxPx,
          hfqClose: idxPx,
          rawClose: idxPx,
          adjFactor: 1.0,
        ));
  }
  await db.into(db.factTrades).insert(FactTradesCompanion.insert(
        date: days[0],
        code: '510300',
        holder: const Value('张三'),
        channel: const Value('证券'),
        qty: 1000,
        price: const Value(4.0),
        amount: -4000,
        tradeClass: 'buy',
        dedupKey: 'k1',
      ));
  await db.into(db.factTrades).insert(FactTradesCompanion.insert(
        date: days[15],
        code: '510300',
        holder: const Value('张三'),
        channel: const Value('证券'),
        qty: -500,
        price: const Value(4.2),
        amount: 2100,
        tradeClass: 'sell',
        dedupKey: 'k2',
      ));
  expect(accId, greaterThan(0));
  return db;
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('CalcParams：值相等判断', () {
    expect(const CalcParams() == const CalcParams(), isTrue);
    expect(const CalcParams().hashCode, const CalcParams().hashCode);
    expect(const CalcParams() == const CalcParams(ma7Days: 10), isFalse);
  });

  test('参数变更自动失效：事务内保存参数 + 清空 L4–L6 + recalc_queue 入队，且可自动重算，参数未变时幂等', () async {
    final db = await _seedDb();
    addTearDown(db.close);
    final svc = ParamSetService(db);

    final base = await CalcPipeline(db).run(full: true);
    expect(base.indicatorRows, 80);
    expect(base.thresholdRows, 40);
    expect(base.decisionRows, 40);
    final beforeIndicator = await (db.select(db.factIndicatorDaily)
          ..where((t) => t.code.equals('510300'))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .getSingle();

    // 参数未变化：不重写、不清空、不入队
    final same = await svc.saveDefaultAndInvalidate(const CalcParams());
    expect(same.changed, isFalse);
    expect(same.queueIds, isEmpty);
    expect(await db.factThresholdDaily.count().getSingle(), 40);

    // 修改参数（短均线窗口 + 收益率下跌阈值 + 最小步长）
    final changed = const CalcParams().copyWith(patch: {
      'ma7Days': 10,
      'minStepRatio': 0.05,
      'lossRateThreshold': -0.2,
    });
    final res = await svc.saveDefaultAndInvalidate(changed, note: '测试调参');
    expect(res.changed, isTrue);
    expect(res.version, 1);
    expect(res.queueIds.length, 3);

    // L4–L6 已清空、水位已清除，L2/L3 账本保留
    expect(await db.factIndicatorDaily.count().getSingle(), 0);
    expect(await db.factThresholdDaily.count().getSingle(), 0);
    expect(await db.factDecisionDaily.count().getSingle(), 0);
    final states = await (db.select(db.calcStates)..where((t) => t.layer.isIn(const ['L4', 'L5', 'L6']))).get();
    expect(states, isEmpty);
    expect(await db.factPositionDaily.count().getSingle(), 40);
    expect(await db.factAccountDaily.count().getSingle(), 40);

    final queued = await db.select(db.recalcQueue).get();
    expect(queued.length, 3);
    expect(queued.map((e) => e.layer).toSet(), {'L4', 'L5', 'L6'});
    expect(queued.every((e) => e.state == 'queued' && e.scope == 'all' && e.reason == ParamSetService.paramChangeReason), isTrue);

    // 按新参数重算（与 runParamsRecalcJob 相同路径）
    final fresh = await CalcPipeline(db, params: await svc.loadDefault()).run();
    expect(fresh.indicatorRows, 80);
    expect(fresh.thresholdRows, 40);
    expect(fresh.decisionRows, 40);
    final afterIndicator = await (db.select(db.factIndicatorDaily)
          ..where((t) => t.code.equals('510300'))
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(1))
        .getSingle();
    expect(afterIndicator.maShort, isNot(beforeIndicator.maShort));
    // 阈值按新参数重建（数据保留）
    expect(await db.factThresholdDaily.count().getSingle(), 40);
    await svc.completeParamRecalc(res.queueIds);
    final done = await db.select(db.recalcQueue).get();
    expect(done.every((e) => e.state == 'done' && e.updatedAt != null), isTrue);
  });

  test('参数集保存后再次保存同一参数不会重复重算', () async {
    final db = await _seedDb();
    addTearDown(db.close);
    final svc = ParamSetService(db);
    final p = const CalcParams().copyWith(patch: {'ma7Days': 10});
    final r1 = await svc.saveDefaultAndInvalidate(p);
    expect(r1.changed, isTrue);
    final r2 = await svc.saveDefaultAndInvalidate(p);
    expect(r2.changed, isFalse);
    expect(await db.select(db.recalcQueue).get(), hasLength(3));
    final r3 = await svc.saveDefaultAndInvalidate(p.copyWith(patch: {'ma7Days': 12}));
    expect(r3.changed, isTrue);
    expect(r3.version, 2);
    expect(await db.select(db.recalcQueue).get(), hasLength(6));
  });

  test('备份大小写/临时目录清理安全（备份文件名唯一）', () async {
    final db = await _seedDb();
    addTearDown(db.close);
    final dir = await Directory.systemTemp.createTemp('grid_trade_backup_test_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final svc = BackupService(db);
    final a = await svc.createBackup(password: 'abc12345', backupDir: dir.path);
    final b = await svc.createBackup(password: 'abc12345', backupDir: dir.path);
    expect(a.name, isNot(b.name));
    final list = await BackupService.listBackups(dir.path);
    expect(list.length, 2);
    expect(list.every((e) => e.name.endsWith('.gtbackup')), isTrue);
  });
}