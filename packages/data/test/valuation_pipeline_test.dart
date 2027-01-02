// v1.1 数据层集成：schema 3→4 迁移、代理共享估值、统一口径（auto_v2 / legacy / compat）、
// 自动关联绑定 → 自动估值 → L4–L6 端到端（全部内存库 / 假接口，零外网）。
import 'dart:convert';
import 'dart:io';

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sql;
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

int _cnTs(DateTime ymd) => DateTime.utc(ymd.year, ymd.month, ymd.day).subtract(const Duration(hours: 8)).millisecondsSinceEpoch;

class _FakeDanjuanApi implements DanjuanApi {
  _FakeDanjuanApi({required this.items, required this.peHist, required this.pbHist});
  final List<DanjuanIndexItem> items;
  final Map<String, List<({int ts, double value})>> peHist;
  final Map<String, List<({int ts, double value})>> pbHist;

  @override
  Future<List<DanjuanIndexItem>> fetchList() async => items;
  @override
  Future<List<({int ts, double value})>> fetchPeHistory(String djCode) async => peHist[djCode] ?? const [];
  @override
  Future<List<({int ts, double value})>> fetchPbHistory(String djCode) async => pbHist[djCode] ?? const [];
  @override
  void close() {}
}

List<({int ts, double value})> _weekly(DateTime start, int count, double base) => [
      for (var i = 0; i < count; i++)
        (
          ts: _cnTs(start.add(Duration(days: i * 7))),
          value: base * (1 + 0.5 * ((i % 10) / 10)) + i * 0.01,
        ),
    ];

/// 两个本地指数（000300 / 000905）+ 两只各绑定其一追踪股票，30 个交易日行情。
Future<void> _seedProxyBase(AppDatabase db, List<String> days) async {
  await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(code: '000300', name: const Value('沪深300'), valuationName: const Value('沪深300')));
  await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(code: '000905', name: const Value('中证500'), valuationName: const Value('中证500')));
  await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '990001',
        name: const Value('示例甲'),
        investType: const Value('股票'),
        investWay: const Value('场内'),
        indexCode: const Value('000300'),
        indexName: const Value('沪深300'),
        refRatio: const Value(1.0),
        groupName: const Value('A股'),
      ));
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: '990002',
        name: const Value('示例乙'),
        investType: const Value('股票'),
        investWay: const Value('场内'),
        indexCode: const Value('000905'),
        indexName: const Value('中证500'),
        refRatio: const Value(1.0),
        groupName: const Value('A股'),
      ));
  for (final c in ['990001', '990002']) {
    await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(code: c, createdAt: '2025-01-01T00:00:00Z'));
  }
  for (var i = 0; i < days.length; i++) {
    final d = days[i];
    await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: d, isTradingDay: const Value(true)));
    for (final (code, base) in [('990001', 10.0), ('990002', 8.0), ('000300', 3800.0), ('000905', 5200.0)]) {
      final px = base + i * 0.02 + (i % 5) * (base * 0.004);
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: code,
            date: d,
            qfqOpen: px,
            qfqHigh: px * 1.01,
            qfqLow: px * 0.99,
            qfqClose: px,
            hfqClose: px,
            rawClose: px,
            adjFactor: 1.0,
          ));
    }
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('代理共享一行估值：CalcPipeline 两个本地指数拿到同一 lowRate；legacy/auto_v2 可切换；compat 恒旧口径', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(30);
    await _seedProxyBase(db, days);
    // 000905 代理共享 000300 的估值
    await appMetaSet(db, kValProxyMapKey, jsonEncode({'000905': 'SH000300'}));
    // 一笔同刻的旧手工/导入行：既带旧三列，也带新分位
    await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
          indexName: '沪深300',
          date: days.last,
          undervalueRatio: const Value(0.20),
          pePbPct: const Value(0.4),
          roe: const Value(0.15),
          prosperity: const Value(40.0),
          pePct: const Value(0.2),
          pbPct: const Value(0.4),
          source: const Value('manual'),
        ));
    // 代理表只存一份：不会出现「中证500」行
    expect(await db.select(db.factValuations).get(), hasLength(1));

    Future<Map<String, double?>> runThresholds({CalcMode mode = CalcMode.v2}) async {
      await TrackingService(db).invalidateCalc();
      await CalcPipeline(db, mode: mode).run(full: true);
      final rows = await (db.select(db.factThresholdDaily)..where((t) => t.date.equals(days.last))).get();
      return {for (final r in rows) r.code: r.undervalueRatio};
    }

    // 缺省 auto_v2：V_auto = 0.5625×(1−0.2) + 0.4375×(1−0.4) = 0.7125（divPct 缺项归一）
    var u = await runThresholds();
    expect(u['990001'], closeTo(0.7125, 1e-9));
    expect(u['990002'], closeTo(0.7125, 1e-9), reason: '代理 000905 与 000300 共享同一估值记录');

    // 切 legacy：旧公式 (0.6 + 0.5 + 0.4)/3 = 0.5（lowRate 0.20 优先于公式）
    await ValuationAlgoSetting.write(db, ValuationAlgo.legacy);
    u = await runThresholds();
    expect(u['990001'], closeTo(0.20, 1e-9));
    expect(u['990002'], closeTo(0.20, 1e-9));

    // 切回 auto_v2 但对账 compat：compat 恒忽略设置走旧口径，仍 0.20
    await ValuationAlgoSetting.write(db, ValuationAlgo.autoV2);
    u = await runThresholds(mode: CalcMode.compat);
    expect(u['990001'], closeTo(0.20, 1e-9));
    expect(u['990002'], closeTo(0.20, 1e-9));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('端到端：自动关联绑定 → 蛋卷自动估值写入（代理共享）→ 管线阈值 = V_auto', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(30);
    await _seedProxyBase(db, days);
    // 初始未绑定指数，模拟自动关联尚未落库
    await db.customStatement("UPDATE dim_instruments SET index_code=NULL, index_name=NULL WHERE code IN ('990001','990002')");
    // 自动关联结果（f10 来源）落到 990001 → 000300；990002 → 000905 同样自动
    final cat = InstrumentCatalogService(db);
    final r = await cat.batchUpdateIndexLinks(
      const [
        IndexLinkBatchEdit(code: '990001', indexCode: '000300', source: 'f10_benchmark'),
        IndexLinkBatchEdit(code: '990002', indexCode: '000905', source: 'industry_map'),
      ],
      automatic: true,
    );
    expect(r.changed, 2);
    await appMetaSet(db, kValProxyMapKey, jsonEncode({'000905': 'SH000300'}));

    final start = DateTime(2020, 1, 8);
    final api = _FakeDanjuanApi(
      items: [
        DanjuanIndexItem(
          djCode: 'SH000300',
          name: '沪深300',
          pePercentile: 0.30,
          pbPercentile: 0.40,
          dividendYield: 2.5,
          pbFlag: false,
          ts: _cnTs(DateTime.parse(days.last)),
        ),
      ],
      peHist: {'SH000300': _weekly(start, 250, 12.0)},
      pbHist: {'SH000300': _weekly(start, 250, 1.4)},
    );
    final svc = AutoValuationService(db, api: api, now: () => DateTime(2026, 6, 1, 10));
    final res = await svc.syncForIndices(localIndexCodes: {'000300', '000905'});
    expect(res.written, greaterThan(0));
    expect(res.failedIndices, isEmpty);
    final rows = await db.select(db.factValuations).get();
    expect(rows.map((e) => e.indexName).toSet(), {'沪深300'});

    await TrackingService(db).invalidateCalc();
    await CalcPipeline(db).run(upTo: days.last, full: true);
    final thr = await (db.select(db.factThresholdDaily)..where((t) => t.date.equals(days.last))).get();
    final latestV = rows.where((e) => e.date == days.last).single.undervalueRatio!;
    for (final code in ['990001', '990002']) {
      final row = thr.firstWhere((t) => t.code == code);
      expect(row.undervalueRatio, isNotNull);
      expect(row.undervalueRatio, closeTo(latestV, 1e-9), reason: '$code 的阈值 U 采用 V_auto');
    }
    // 决策不为空（每涨/每跌与买卖量可算）
    final dec = await (db.select(db.factDecisionDaily)..where((t) => t.date.equals(days.last))).get();
    expect(dec, isNotEmpty);
    expect(dec.any((e) => e.sellOrderQty != null || e.buyOrderQty != null), isTrue);

    // 第二只 990002 是行业映射来源；校验自动绑定没被加锁、refRatio 未被动
    final ins = await (db.select(db.dimInstruments)..where((t) => t.code.equals('990001'))).getSingle();
    expect(ins.indexLinkLocked, isFalse);
    expect(ins.indexLinkSource, 'f10_benchmark');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('schemaVersion 3→4 迁移：旧行不变、新列默认值正确、quick_check ok', () async {
    final tmp = Directory.systemTemp.createTempSync('grid_trade_v4_mig_');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final path = '${tmp.path}${Platform.pathSeparator}v3.sqlite';
    // v3 旧表（去掉 v4 新增的 5 列），并写入旧行
    final raw = sql.sqlite3.open(path);
    try {
      raw.execute('CREATE TABLE "dim_instruments" ("code" TEXT NOT NULL, "name" TEXT NULL, "invest_type" TEXT NULL, '
          '"invest_way" TEXT NULL, "index_code" TEXT NULL, "index_name" TEXT NULL, "ref_ratio" REAL NULL, '
          '"is_invested" INTEGER NOT NULL DEFAULT 0, "group_name" TEXT NULL, '
          '"is_active" INTEGER NOT NULL DEFAULT 1, PRIMARY KEY ("code"))');
      raw.execute('CREATE TABLE "fact_valuations" ("index_name" TEXT NOT NULL, "date" TEXT NOT NULL, '
          '"undervalue_ratio" REAL NULL, "pe_pb_pct" REAL NULL, "roe" REAL NULL, "prosperity" REAL NULL, '
          '"source" TEXT NOT NULL DEFAULT \'manual\', "batch_id" TEXT NULL, PRIMARY KEY ("index_name", "date"))');
      raw.execute("INSERT INTO dim_instruments (code, name, invest_type, index_code, ref_ratio, is_active) "
          "VALUES ('510300', '沪深300ETF', '基金', '000300', 0.8, 1)");
      raw.execute("INSERT INTO fact_valuations (index_name, date, undervalue_ratio, pe_pb_pct, roe, prosperity) "
          "VALUES ('沪深300', '2026-12-20', 0.66, 0.4, 0.15, 40)");
      raw.execute('PRAGMA user_version = 3');
    } finally {
      raw.close();
    }

    final db = AppDatabase(NativeDatabase(File(path)));
    addTearDown(db.close);
    final ins = await db.select(db.dimInstruments).getSingle();
    expect(ins.code, '510300');
    expect(ins.indexCode, '000300');
    expect(ins.refRatio, 0.8);
    expect(ins.indexLinkSource, isNull);
    expect(ins.indexLinkLocked, isFalse);
    final val = await db.select(db.factValuations).getSingle();
    expect(val.indexName, '沪深300');
    expect(val.date, '2026-12-20');
    expect(val.undervalueRatio, 0.66);
    expect(val.pePbPct, 0.4);
    expect(val.roe, 0.15);
    expect(val.prosperity, 40);
    expect(val.source, 'manual');
    expect(val.pePct, isNull);
    expect(val.pbPct, isNull);
    expect(val.divPct, isNull);
    final qc = await db.customSelect('PRAGMA quick_check').get();
    expect(qc.first.data.values.first.toString().toLowerCase(), 'ok');
    final uv = await db.customSelect('PRAGMA user_version').get();
    expect(uv.first.data.values.first, 4);
  });
}
