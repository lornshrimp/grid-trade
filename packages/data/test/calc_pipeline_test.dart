import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// 构造 40 个工作日交易日（2025-01-02 起）。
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

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('CalcPipeline：合成数据物化 L2–L6，水位增量正确', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(40);

    // 维度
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

    // 日历 + 行情（缓慢上行，加一点波动）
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

    // 交易流水：第 1 天买入 1000 份 @4.0，第 15 天卖出 500 份 @4.2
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

    // 估值
    await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
          indexName: '沪深300',
          date: days[5],
          undervalueRatio: const Value(0.30),
          prosperity: const Value(55.0),
          pePbPct: const Value(0.35),
        ));
    await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
          indexName: '沪深300',
          date: days[20],
          undervalueRatio: const Value(0.42),
          prosperity: const Value(60.0),
          pePbPct: const Value(0.38),
        ));

    final progressSeen = <String>[];
    final pipe = CalcPipeline(db, onProgress: (label, progress) async {
      progressSeen.add(label);
    });
    final r = await pipe.run(full: true);
    // ignore: avoid_print
    print(r.toString());

    expect(r.tradingDays, 40);
    expect(r.indicatorRows, 80); // 2 个代码 × 40 天
    expect(r.positionRows, 40);
    expect(r.accountDailyRows, 40);
    expect(r.decisionRows, 40); // 仅 510300（当前持仓 → 自动纳入追踪范围）
    expect(r.thresholdRows, 40); // 仅追踪标的 510300

    expect(await db.factIndicatorDaily.count().getSingle(), 80);
    expect(await db.factPositionDaily.count().getSingle(), 40);
    expect(await db.factAccountDaily.count().getSingle(), 40);
    expect(await db.factDecisionDaily.count().getSingle(), 40);
    expect(await db.factThresholdDaily.count().getSingle(), 40);

    // L2：买入后持仓 1000，第 15 天卖出后持仓 500
    final posDay1 = await (db.select(db.factPositionDaily)..where((t) => t.date.equals(days[0]))).getSingle();
    expect(posDay1.accountId, accId);
    expect(posDay1.holdingQty, 1000);
    expect(posDay1.investCost, 4000);
    final posDay16 = await (db.select(db.factPositionDaily)..where((t) => t.date.equals(days[16]))).getSingle();
    expect(posDay16.holdingQty, 500);

    // L3：profitDelta 在买入日 = -4000 附近（当日买入投入），有值
    final dDaily = await (db.select(db.factAccountDaily)..where((t) => t.date.equals(days[20]))).getSingle();
    expect(dDaily.balance, isNotNull);
    expect(dDaily.investCost, isNotNull);
    expect(dDaily.profit, isNotNull);

    // L4：payloadJson 是合法完整 JSON，含 ma84 等字段
    final ind = await (db.select(db.factIndicatorDaily)..where((t) => t.code.equals('510300') & t.date.equals(days[39]))).getSingle();
    expect(ind.payloadJson, contains('"ma84"'));
    expect(ind.payloadJson, contains('"macdPct"'));
    expect(ind.calcVersion, isNotNull);

    // L5：估值合成 → 估值日之后 undervalueRatio 生效（第 25 天应取 0.42 那一档的合成值）
    final thr = await (db.select(db.factThresholdDaily)..where((t) => t.code.equals('510300') & t.date.equals(days[25]))).getSingleOrNull();
    expect(thr, isNotNull);
    // 第 25 天只有两条估值（days[5]=0.30 / days[20]=0.42），合成值走加权或最新，至少非空
    expect(thr!.payloadJson, contains('computedLowRate'));
    expect(thr.undervalueRatio, isNotNull);
    // 第 25 天取最近一条估值记录的低估比例（days[20] = 0.42，经合成公式后应 > 0）
    expect(thr.undervalueRatio! > 0, isTrue);

    // L6：决策有投资金额与买/卖数量
    final dec = await (db.select(db.factDecisionDaily)..where((t) => t.code.equals('510300') & t.date.equals(days[25]))).getSingleOrNull();
    expect(dec, isNotNull);
    expect(dec!.payloadJson, contains('latestReturnRate'));

    // 水位线
    final st = await db.select(db.calcStates).get();
    final layers = {for (final s in st) s.layer: s.lastDate};
    for (final l in ['L2', 'L3', 'L4', 'L5', 'L6']) {
      expect(layers[l], days[39], reason: 'layer $l watermark');
    }

    // 再跑一次（增量）：全部 0 行
    final r2 = await pipe.run();
    expect(r2.indicatorRows, 0);
    expect(r2.positionRows, 0);
    expect(r2.accountDailyRows, 0);
    expect(r2.thresholdRows, 0);
    expect(r2.decisionRows, 0);

    // 追加第 41 天 → 增量只补 1 天
    final d41 = _tradingDays(41).last;
    await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: d41, isTradingDay: const Value(true)));
    final px41 = 4.5;
    final idx41 = 3900.0;
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '510300',
          date: d41,
          qfqOpen: px41,
          qfqHigh: px41,
          qfqLow: px41,
          qfqClose: px41,
          hfqClose: px41,
          rawClose: px41,
          adjFactor: 1.0,
        ));
    await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
          code: '000300',
          date: d41,
          qfqOpen: idx41,
          qfqHigh: idx41,
          qfqLow: idx41,
          qfqClose: idx41,
          hfqClose: idx41,
          rawClose: idx41,
          adjFactor: 1.0,
        ));
    final r3 = await pipe.run();
    // ignore: avoid_print
    print(r3.toString());
    expect(r3.indicatorRows, 2);
    expect(r3.positionRows, 1);
    expect(r3.accountDailyRows, 1);
    expect(r3.decisionRows, 1);
    expect(r3.thresholdRows, 1);
    expect(await db.factIndicatorDaily.count().getSingle(), 82);
    expect(await db.factDecisionDaily.count().getSingle(), 41);
    expect(await db.factThresholdDaily.count().getSingle(), 41);

    // 全量重跑：幂等（数量不变）
    final r4 = await pipe.run(full: true);
    expect(r4.indicatorRows, 82);
    expect(await db.factIndicatorDaily.count().getSingle(), 82);
    expect(await db.factDecisionDaily.count().getSingle(), 41);
    expect(await db.factThresholdDaily.count().getSingle(), 41);

    // 进度回调：各阶段均有上报
    expect(progressSeen.any((s) => s.contains('L4 指标')), isTrue);
    expect(progressSeen.any((s) => s.contains('L2/L3 账本')), isTrue);
    expect(progressSeen.any((s) => s.contains('L5/L6 阈值与决策')), isTrue);

    // 自愈：行情已存在但账户日级 balance 为空（例如行情是后来才补齐的）→ 增量计算自动重建账本与下游决策
    await (db.update(db.factAccountDaily)..where((t) => t.accountId.equals(accId) & t.date.equals(d41)))
        .write(const FactAccountDailyCompanion(balance: Value(null)));
    final r5 = await pipe.run();
    expect(r5.accountDailyRows, 41);
    expect(r5.decisionRows, 41);
    final d41Row = await (db.select(db.factAccountDaily)..where((t) => t.accountId.equals(accId) & t.date.equals(d41))).getSingle();
    expect(d41Row.balance, isNotNull);
    expect(d41Row.balance! > 0, isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('CalcPipeline：无对应指数/估值/参考比例的新追踪标的仍算出每涨每跌/买卖量', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(30);
    // 模拟新流程：在线搜索添加的场内股票——没有 indexCode/indexName/refRatio，库中无指数品种、无估值记录
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '990000',
          name: const Value('示例银行'),
          investType: const Value('股票'),
          investWay: const Value('场内'),
        ));
    await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(
          code: '990000',
          createdAt: '2025-01-01T00:00:00Z',
        ));
    for (var i = 0; i < days.length; i++) {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
      final px = 10.0 + (i % 5) * 0.2 + i * 0.02;
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '990000',
            date: days[i],
            qfqOpen: px,
            qfqHigh: px * 1.02,
            qfqLow: px * 0.98,
            qfqClose: px,
            hfqClose: px,
            rawClose: px,
            adjFactor: 1.0,
          ));
    }
    final r = await CalcPipeline(db).run(full: true);
    expect(r.decisionRows, days.length);
    for (final d in [days[3], days.last]) {
      final dec = await (db.select(db.factDecisionDaily)..where((t) => t.code.equals('990000') & t.date.equals(d))).getSingle();
      expect(dec.investAmount, isNotNull, reason: '$d investAmount');
      expect(dec.upStep, isNotNull, reason: '$d upStep');
      expect(dec.downStep, isNotNull, reason: '$d downStep');
      expect(dec.buyOrderQty, isNotNull, reason: '$d buyOrderQty');
      expect(dec.sellOrderQty, isNotNull, reason: '$d sellOrderQty');
      final thr = await (db.select(db.factThresholdDaily)..where((t) => t.code.equals('990000') & t.date.equals(d))).getSingle();
      expect(thr.priceAdjUndervalue, isNotNull, reason: '$d U');
      expect(thr.stopLossThreshold, isNotNull, reason: '$d 止损');
      expect(thr.takeProfitThreshold, isNotNull, reason: '$d 止盈');
      expect(thr.reduceThreshold, isNotNull, reason: '$d 减仓');
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('CalcPipeline：估值低估比例为空时按 PE/PB百分位、ROE、景气度合成', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(30);
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '990000',
          name: const Value('示例银行'),
          investType: const Value('股票'),
          investWay: const Value('场内'),
          indexName: const Value('沪深300'),
          refRatio: const Value(1.0),
        ));
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '000300',
          name: const Value('沪深300'),
          investType: const Value('指数'),
          investWay: const Value('指数'),
        ));
    await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(
          code: '990000',
          createdAt: '2025-01-01T00:00:00Z',
        ));
    // 估值记录：低估比例列留空（旧库导入的 Excel 公式列无缓存值），三项原始值齐全
    await db.into(db.factValuations).insert(FactValuationsCompanion.insert(
          indexName: '沪深300',
          date: days[0],
          pePbPct: const Value(0.4),
          roe: const Value(0.15),
          prosperity: const Value(40.0),
        ));
    for (var i = 0; i < days.length; i++) {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
      final px = 10.0 + (i % 5) * 0.2 + i * 0.02;
      final idxPx = 3800.0 + i * 8.0 + (i % 7) * 4.0;
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '990000',
            date: days[i],
            qfqOpen: px,
            qfqHigh: px * 1.02,
            qfqLow: px * 0.98,
            qfqClose: px,
            hfqClose: px,
            rawClose: px,
            adjFactor: 1.0,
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
    await CalcPipeline(db).run(full: true);
    final thr = await (db.select(db.factThresholdDaily)
          ..where((t) => t.code.equals('990000') & t.date.equals(days.last)))
        .getSingle();
    // ((1−0.4) + 0.15/0.3 + 40/100) / 3 = (0.6 + 0.5 + 0.4) / 3 = 0.5
    expect(thr.undervalueRatio, closeTo(0.5, 1e-9));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('SuggestionService：生成草稿版本并与上期对比（added/changed/removed）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(10);

    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          investType: const Value('指数基金'),
          investWay: const Value('场内'),
          indexCode: const Value('000300'),
          refRatio: const Value(1.0),
          isInvested: const Value(true),
          groupName: const Value('A股'),
        ));
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510500',
          name: const Value('中证500ETF'),
          investType: const Value('指数基金'),
          investWay: const Value('场内'),
          indexCode: const Value('000300'),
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
    await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(holder: '张三', channel: '证券', code: '510300'));

    for (var i = 0; i < days.length; i++) {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: days[i], isTradingDay: const Value(true)));
      for (final p in [('510300', 4.0 + i * 0.01), ('510500', 6.0 + i * 0.02), ('000300', 3800.0 + i * 8.0)]) {
        await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
              code: p.$1,
              date: days[i],
              qfqOpen: p.$2,
              qfqHigh: p.$2,
              qfqLow: p.$2,
              qfqClose: p.$2,
              hfqClose: p.$2,
              rawClose: p.$2,
              adjFactor: 1.0,
            ));
      }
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
    // 510500 无持仓，但历史上在追踪范围（手动添加），因此参与决策
    await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(
          code: '510500',
          createdAt: '2025-01-01T00:00:00Z',
        ));
    await CalcPipeline(db).run(full: true);

    // 上期（已采纳）版本：510300 的数值与本期不同；510159 本期已不存在
    final baseId = await db.into(db.suggestionVersions).insert(SuggestionVersionsCompanion.insert(
          effectiveDate: days[2],
          generatedAt: days[2],
          status: const Value('adopted'),
        ));
    await db.into(db.suggestionItems).insert(SuggestionItemsCompanion.insert(
          versionId: baseId,
          code: '510300',
          upStep: const Value(999.0),
          downStep: const Value(0.1),
          buyOrderQty: const Value(100.0),
          sellOrderQty: const Value(100.0),
        ));
    await db.into(db.suggestionItems).insert(SuggestionItemsCompanion.insert(
          versionId: baseId,
          code: '510159',
          upStep: const Value(0.2),
          downStep: const Value(0.1),
          buyOrderQty: const Value(100.0),
          sellOrderQty: const Value(100.0),
        ));

    final svc = SuggestionService(db);
    final rep = await svc.generate(note: '测试生成');
    // ignore: avoid_print
    print(rep.toString());
    expect(rep.effectiveDate, days.last);
    expect(rep.previousVersionId, baseId);
    expect(rep.previousDate, days[2]);
    expect(rep.added, 1); // 510500
    expect(rep.changed, 1); // 510300
    expect(rep.removed, 1); // 510159
    expect(rep.unchanged, 0);
    expect(rep.total, 3);

    final dec = await (db.select(db.factDecisionDaily)..where((t) => t.code.equals('510300') & t.date.equals(days.last))).getSingle();
    final items = await svc.itemsOf(rep.versionId);
    // 排序：changed → added → removed
    expect(items.map((e) => e.code).toList(), ['510300', '510500', '510159']);
    final it300 = items[0];
    expect(it300.changeFlag, 'changed');
    expect(it300.upStep, dec.upStep);
    expect(it300.downStep, dec.downStep);
    expect(it300.buyOrderQty, dec.buyOrderQty);
    expect(it300.sellOrderQty, dec.sellOrderQty);
    expect(it300.oldValuesJson, contains('999'));
    expect(it300.name, '沪深300ETF');
    expect(items[1].changeFlag, 'added');
    expect(items[2].changeFlag, 'removed');
    expect(items[2].upStep, isNull);
    expect(items[2].oldValuesJson, contains('100'));

    await svc.adopt(rep.versionId);
    final ver = await (db.select(db.suggestionVersions)..where((t) => t.id.equals(rep.versionId))).getSingle();
    expect(ver.status, 'adopted');

    // 同日再次生成：替换当天草稿，不产生重复版本；上期仍为 baseId
    final rep2 = await svc.generate();
    expect(rep2.versionId, isNot(rep.versionId));
    expect(rep2.previousVersionId, baseId);
    expect(rep2.added, 1);
    expect(rep2.changed, 1);
    expect(rep2.removed, 1);
    expect((await svc.versions()).length, 3); // base + 已采纳的 rep + 新草稿 rep2
    final rep3 = await svc.generate();
    expect((await svc.versions()).length, 3);
    expect(rep3.total, 3);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('CalcPipeline：默认只计算 2019-05-01 之后（窗口前的日历与行情被忽略）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final oldDays = <String>[];
    var d = DateTime(2018, 12, 3);
    while (oldDays.length < 10) {
      if (d.weekday <= 5) {
        oldDays.add('${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
      }
      d = d.add(const Duration(days: 1));
    }
    final days = _tradingDays(40);

    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '510300',
          name: const Value('沪深300ETF'),
          investType: const Value('指数基金'),
          investWay: const Value('场内'),
          isInvested: const Value(true),
          groupName: const Value('A股'),
        ));
    await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));
    await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(
          holder: '张三',
          channel: '证券',
          code: '510300',
        ));
    Future<void> addQuote(String date, double px) async {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: date, isTradingDay: const Value(true)));
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '510300',
            date: date,
            qfqOpen: px,
            qfqHigh: px,
            qfqLow: px,
            qfqClose: px,
            hfqClose: px,
            rawClose: px,
            adjFactor: 1.0,
          ));
    }

    for (var i = 0; i < oldDays.length; i++) {
      await addQuote(oldDays[i], 3.0 + i * 0.01);
    }
    for (var i = 0; i < days.length; i++) {
      await addQuote(days[i], 4.0 + i * 0.01);
    }
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: days.first,
          code: '510300',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: 1000,
          price: const Value(4.0),
          amount: -4000,
          tradeClass: 'buy',
          dedupKey: 'k1',
        ));

    final rep = await CalcPipeline(db).run();
    expect(rep.tradingDays, 40);
    expect(rep.fromDate, days.first);
    expect(rep.upToDate, days.last);
    final indDates = await db.select(db.factIndicatorDaily).map((r) => r.date).get();
    expect(indDates.toSet(), days.toSet());
    final decDates = await db.select(db.factDecisionDaily).map((r) => r.date).get();
    expect(decDates.toSet(), days.toSet());
    expect(decDates.any((x) => oldDays.contains(x)), isFalse);
  });

  test('CalcPipeline：空库安全返回 0', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final r = await CalcPipeline(db).run();
    expect(r.tradingDays, 0);
    expect(r.decisionRows, 0);
  });

  test('CalcPipeline：份额拆分行（方向=买入、amount=0）→ 只增数量、成本不变，不按 数量×价格 补成本', () async {
    // 示例：某 ETF 拆分 1:4，券商流水在拆分前一日记「证券买入 300、金额空」。
    // 这类行是拆分新增份额，账本按公司行为处理（数量 100 → 400、成本价 20.00 → 5.00）。
    // 若按 数量 × 价格 补成本，成本价会被显著抬高，属误算。
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(5);
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '990036',
          name: const Value('示例银行'),
          investType: const Value('股票'),
          investWay: const Value('场内'),
          isInvested: const Value(true),
        ));
    await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));
    await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(
          holder: '张三',
          channel: '证券',
          code: '990036',
        ));
    for (final d in days) {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: d, isTradingDay: const Value(true)));
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '990036',
            date: d,
            qfqOpen: 9.7,
            qfqHigh: 10.0,
            qfqLow: 9.6,
            qfqClose: 9.8,
            hfqClose: 9.8,
            rawClose: 9.8,
            adjFactor: 1.0,
          ));
    }
    // 第 1 天：买入 100 股，发生金额 -2000（资金视角）
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: days[0],
          code: '990036',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: 100,
          price: const Value(20.00),
          amount: -2000,
          tradeClass: 'buy',
          dedupKey: 'k-split-1',
        ));
    // 第 3 天：拆分 1:4 的新增份额（源表记作「证券买入」，数量 300 = 100 × 3，金额为空 → 0）
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: days[2],
          code: '990036',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: 300,
          price: const Value(20.00),
          amount: 0,
          tradeClass: 'buy',
          dedupKey: 'k-split-2',
        ));

    await CalcPipeline(db).run(full: true);
    final rows = await (db.select(db.factPositionDaily)..orderBy([(t) => OrderingTerm.asc(t.date)])).get();
    final before = rows.firstWhere((r) => r.date == days[1]);
    final onSplit = rows.firstWhere((r) => r.date == days[2]);
    final last = rows.last;
    expect(before.holdingQty, 100);
    expect(before.investCost, closeTo(2000, 0.01));
    // 拆分日：数量 ×4（100 → 400），成本仍是 2000 → 均价 5.00
    expect(onSplit.holdingQty, 400);
    expect(onSplit.investCost, closeTo(2000, 0.01));
    expect(onSplit.openAvgCost, closeTo(5.0, 0.0001));
    expect(last.holdingQty, 400);
    expect(last.openAvgCost, closeTo(5.0, 0.0001));
  });

  test('CalcPipeline：买入行金额符号写反（资金视角为正）→ 按方向归一后照常计入持仓与成本', () async {
    // 源表笔误：某行「证券买入 100 @8.40」金额记成 +845.00（其余买入都是负数）。
    // 不归一的话账本把这笔当不成买也当不成卖 → 直接跳过，等于凭空少 100 股。
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final days = _tradingDays(4);
    await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
          code: '990045',
          name: const Value('示例电器'),
          investType: const Value('股票'),
          investWay: const Value('场内'),
          isInvested: const Value(true),
        ));
    await db.into(db.dimGroupCoefs).insert(DimGroupCoefsCompanion.insert(groupName: 'A股', coef: 1.0));
    await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(holder: '张三', channel: '证券', code: '990045'));
    for (final d in days) {
      await db.into(db.dimCalendar).insert(DimCalendarCompanion.insert(date: d, isTradingDay: const Value(true)));
      await db.into(db.factQuoteAdj).insert(FactQuoteAdjCompanion.insert(
            code: '990045',
            date: d,
            qfqOpen: 9.0,
            qfqHigh: 9.2,
            qfqLow: 8.9,
            qfqClose: 9.1,
            hfqClose: 9.1,
            rawClose: 9.1,
            adjFactor: 1.0,
          ));
    }
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: days[0],
          code: '990045',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: 100,
          price: const Value(8.50),
          amount: -855.00,
          tradeClass: 'buy',
          dedupKey: 'k-sign-1',
        ));
    await db.into(db.factTrades).insert(FactTradesCompanion.insert(
          date: days[1],
          code: '990045',
          holder: const Value('张三'),
          channel: const Value('证券'),
          qty: 100,
          price: const Value(8.40),
          amount: 845.00, // 符号写反（应为 -845.00）
          tradeClass: 'buy',
          dedupKey: 'k-sign-2',
        ));

    await CalcPipeline(db).run(full: true);
    final rows = await (db.select(db.factPositionDaily)..orderBy([(t) => OrderingTerm.asc(t.date)])).get();
    final last = rows.last;
    expect(last.holdingQty, 200);
    expect(last.investCost, closeTo(855.00 + 845.00, 0.01));
    expect(last.openAvgCost, closeTo((855.00 + 845.00) / 200, 0.0001));
    // 落库金额已被归一为资金视角（买负）
    final fixed = await (db.select(db.factTrades)..where((t) => t.dedupKey.equals('k-sign-2'))).getSingle();
    expect(fixed.amount, closeTo(-845.00, 1e-9));
  });
}