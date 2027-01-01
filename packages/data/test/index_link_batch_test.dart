import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

IndexCandidate _cand(String code, String name, {String? valuationName}) =>
    IndexCandidate(code: code, name: name, valuationName: valuationName);

Future<void> _seedInstrument(
  AppDatabase db,
  String code,
  String name, {
  String investType = '基金',
  String? indexCode,
  String? indexName,
  double? refRatio,
}) async {
  await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
        code: code,
        name: Value(name),
        investType: Value(investType),
        investWay: const Value('场内'),
        indexCode: Value(indexCode),
        indexName: Value(indexName),
        refRatio: Value(refRatio),
      ));
}

Future<void> _seedHeld(AppDatabase db, String code, double qty) async {
  await db.into(db.factTrades).insert(FactTradesCompanion.insert(
        date: '2026-01-05',
        code: code,
        qty: qty,
        amount: qty * 1.0,
        tradeClass: 'buy',
        dedupKey: 'seed-$code-${qty.toStringAsFixed(0)}-${DateTime.now().microsecondsSinceEpoch}',
      ));
}

Future<void> _seedMaterialized(AppDatabase db) async {
  await db.into(db.factIndicatorDaily).insert(FactIndicatorDailyCompanion.insert(
        code: '510300',
        date: '2026-01-05',
        closeQfq: 4.0,
        payloadJson: const Value('{}'),
        calcVersion: const Value('t'),
      ));
  await db.into(db.factThresholdDaily).insert(FactThresholdDailyCompanion.insert(code: '510300', date: '2026-01-05'));
  await db.into(db.factDecisionDaily).insert(FactDecisionDailyCompanion.insert(code: '510300', date: '2026-01-05'));
  for (final l in ['L2', 'L3', 'L4', 'L5', 'L6']) {
    await db.into(db.calcStates).insert(
          CalcStatesCompanion.insert(layer: l, lastDate: const Value('2026-01-05')),
          mode: InsertMode.insertOrReplace,
        );
  }
  await db.into(db.factPositionDaily).insert(
        FactPositionDailyCompanion.insert(
          accountId: 9,
          date: '2026-01-05',
          holdingQty: Value(1),
          investCost: Value(100),
        ),
        mode: InsertMode.insertOrReplace,
      );
  await db.into(db.factAccountDaily).insert(
        FactAccountDailyCompanion.insert(accountId: 9, date: '2026-01-05'),
        mode: InsertMode.insertOrReplace,
      );
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('suggestLinkFor', () {
    test('归一化：去空白、去括号内容、大写、去后缀', () {
      expect(normalizeIndexName(' 沪深300ETF '), '沪深300');
      expect(normalizeIndexName('沪深300ETF（华泰柏瑞）'), '沪深300');
      expect(normalizeIndexName('中证500指数(LOF)'), '中证500');
      expect(normalizeIndexName('创业板ETF联接基金'), '创业板');
      expect(normalizeIndexName('cs三百'), 'CS三百');
    });

    test('high：名称包含指数名 / 去后缀后一致', () {
      final cands = [
        _cand('000300', '沪深300', valuationName: '沪深300'),
        _cand('399006', '创业板指', valuationName: '创业板指'),
      ];
      final r1 = suggestLinkFor('沪深300ETF华泰柏瑞', cands);
      expect(r1.confidence, IndexLinkConfidence.high);
      expect(r1.candidate!.code, '000300');
      expect(r1.reason, contains('沪深300'));

      final r2 = suggestLinkFor('沪深300ETF', [_cand('000300', '沪深300指数')]);
      expect(r2.confidence, IndexLinkConfidence.high);
      expect(r2.candidate!.code, '000300');
      expect(r2.reason, contains('去掉 ETF'));

      // 截断后的名称互含（「创业板」⊂「创业板指」）→ medium
      final r3 = suggestLinkFor('创业板ETF', [_cand('399006', '创业板指')]);
      expect(r3.confidence, IndexLinkConfidence.medium);
      expect(r3.candidate!.code, '399006');
    });

    test('medium：主干前缀一致 / 代码数字串命中', () {
      final r1 = suggestLinkFor('中证A500增强', [_cand('000510', '中证A500指数')]);
      expect(r1.confidence, IndexLinkConfidence.medium);
      expect(r1.candidate!.code, '000510');
      expect(r1.reason, contains('中证A500'));

      final r2 = suggestLinkFor('沪深300ETF', [_cand('000300', '沪深三百', valuationName: '沪深三百')]);
      expect(r2.confidence, IndexLinkConfidence.medium);
      expect(r2.candidate!.code, '000300');
      expect(r2.reason, contains('代码 000300'));
    });

    test('low：唯一最长公共片段 ≥ 2 汉字；并列最高分时不给候选', () {
      final r = suggestLinkFor('医药创新产业', [_cand('399441', '中证生物医药指数')]);
      expect(r.confidence, IndexLinkConfidence.low);
      expect(r.candidate!.code, '399441');
      expect(r.reason, contains('医药'));

      // 两只候选公共片段同为「医药」→ 并列，不给候选
      final tie = suggestLinkFor('医药创新产业', [
        _cand('399441', '中证生物医药指数'),
        _cand('000933', '中证医药卫生指数'),
      ]);
      expect(tie.confidence, IndexLinkConfidence.none);
      expect(tie.candidate, isNull);
    });

    test('none：无相近候选 / 空名称 / 空候选', () {
      final r1 = suggestLinkFor('贵州茅台', [_cand('000300', '沪深300')]);
      expect(r1.confidence, IndexLinkConfidence.none);
      expect(r1.candidate, isNull);
      expect(r1.reason, isNotEmpty);

      expect(suggestLinkFor('', [_cand('000300', '沪深300')]).confidence, IndexLinkConfidence.none);
      expect(suggestLinkFor('沪深300ETF', const []).confidence, IndexLinkConfidence.none);
    });
  });

  group('suggestIndexLinks（排序与持仓权重）', () {
    test('持仓优先 → 未绑定优先 → 置信度 → 权重 → 代码；已绑定给出「已绑定」理由', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);

      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(
            code: '000300',
            name: const Value('沪深300'),
            valuationName: const Value('沪深300'),
          ));
      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(
            code: '399006',
            name: const Value('创业板指'),
            valuationName: const Value('创业板指'),
          ));
      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(
            code: '000016',
            name: const Value('上证50'),
            valuationName: const Value('上证50'),
          ));

      await _seedInstrument(db, '510300', '沪深300ETF');
      await _seedInstrument(db, '159915', '创业板ETF');
      await _seedInstrument(db, '600519', '贵州茅台', investType: '股票');
      await _seedInstrument(db, '510050', '上证50ETF', indexCode: '000016', indexName: '上证50');
      await _seedInstrument(db, '512300', '沪深300ETF联接', indexName: '沪深300'); // 仅按名称匹配

      // 持仓：510300 / 159915 / 510050 / 512300 持有；600519 手动追踪不持有
      for (final c in ['510300', '159915', '510050', '512300']) {
        await _seedHeld(db, c, 100);
      }
      await db.into(db.trackedInstruments).insert(TrackedInstrumentsCompanion.insert(
            code: '600519',
            createdAt: '2026-01-05T00:00:00Z',
          ));

      // 最新持仓日市值：510300=600, 512300=200, 159915=150, 510050=50
      final mv = {'510300': 600.0, '512300': 200.0, '159915': 150.0, '510050': 50.0};
      var acct = 1;
      for (final e in mv.entries) {
        await db.into(db.dimAccounts).insert(DimAccountsCompanion.insert(
              id: Value(acct++),
              holder: 'h',
              channel: 'c',
              code: e.key,
            ));
        await db.into(db.factPositionDaily).insert(FactPositionDailyCompanion.insert(
              accountId: acct - 1,
              date: '2026-01-05',
              holdingQty: const Value(1),
              balance: Value(e.value),
            ));
      }

      final list = await InstrumentCatalogService(db).suggestIndexLinks();
      expect(list.map((e) => e.code).toList(), ['510300', '512300', '159915', '510050', '600519']);

      final byCode = {for (final s in list) s.code: s};
      // 仅按名称：不算已绑定，候选为 000300，high
      final byName = byCode['512300']!;
      expect(byName.indexCode, isNull);
      expect(byName.byNameOnly, isTrue);
      expect(byName.bound, isFalse);
      expect(byName.candidate!.code, '000300');
      expect(byName.confidence, IndexLinkConfidence.high);
      expect(byName.heldWeight, closeTo(0.2, 1e-9));

      // 未绑定高置信：权重更高排前
      expect(byCode['510300']!.candidate!.code, '000300');
      expect(byCode['510300']!.heldWeight, closeTo(0.6, 1e-9));
      expect(byCode['159915']!.candidate!.code, '399006');

      // 已绑定：排在同持仓未绑定之后，理由「已绑定」
      final bound = byCode['510050']!;
      expect(bound.bound, isTrue);
      expect(bound.confidence, IndexLinkConfidence.high);
      expect(bound.reason, '已绑定');
      expect(bound.candidate!.code, '000016');

      // 非持仓手动追踪排最后，无相近候选 → none
      final manual = byCode['600519']!;
      expect(manual.isHeld, isFalse);
      expect(manual.confidence, IndexLinkConfidence.none);
      expect(manual.heldWeight, isNull);
    });
  });

  group('batchUpdateIndexLinks', () {
    test('空 edits 直接返回全 0，不动任何数据', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await _seedInstrument(db, '510300', '沪深300ETF');
      await _seedMaterialized(db);

      final r = await InstrumentCatalogService(db).batchUpdateIndexLinks(const []);
      expect(r.changed, 0);
      expect(r.skipped, 0);
      expect(r.cleared, 0);
      expect(r.indexCodes, isEmpty);
      expect(r.needsIndexSync, isFalse);
      expect(await db.select(db.factIndicatorDaily).get(), isNotEmpty);
      expect(await db.select(db.recalcQueue).get(), isEmpty);
    });

    test('部分未变化跳过；整批只清一次 L4–L6、只入队一次；返回 indexCodes / needsIndexSync', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);

      await db.into(db.dimIndices).insert(DimIndicesCompanion.insert(
            code: '000300',
            name: const Value('沪深300'),
            valuationName: const Value('沪深300'),
          ));
      await _seedInstrument(db, '510300', '沪深300ETF');
      await _seedInstrument(db, '159915', '创业板ETF');
      // 399006 先以指数型标的出现在 dim_instruments（不在 dim_indices）→ 候选含名称，批量绑定后自动补建 dim_indices
      await _seedInstrument(db, '399006', '创业板指', investType: '指数');
      await _seedInstrument(db, '512300', '沪深300ETF联接', indexCode: '000300', indexName: '沪深300', refRatio: 0.5);
      await _seedMaterialized(db);

      final catalog = InstrumentCatalogService(db);
      final r = await catalog.batchUpdateIndexLinks(const [
        IndexLinkBatchEdit(code: '510300', indexCode: '000300', refRatio: 0.5),
        // 同批重复的一条：第一次写入后再读到已更新 → 跳过
        IndexLinkBatchEdit(code: '510300', indexCode: '000300', refRatio: 0.5),
        IndexLinkBatchEdit(code: '159915', indexCode: '399006', refRatio: 0.4),
        // 512300 现值相同 → 跳过
        IndexLinkBatchEdit(code: '512300', indexCode: '000300', refRatio: 0.5),
      ]);

      expect(r.changed, 2);
      expect(r.skipped, 2);
      expect(r.cleared, 0);
      expect(r.indexCodes, {'000300', '399006'});
      expect(r.needsIndexSync, isTrue);

      // dim_instruments 已更新
      final rows = await db.select(db.dimInstruments).get();
      final byCode = {for (final x in rows) x.code: x};
      expect(byCode['510300']!.indexCode, '000300');
      expect(byCode['510300']!.indexName, '沪深300');
      expect(byCode['510300']!.refRatio, 0.5);
      expect(byCode['159915']!.indexCode, '399006');
      expect(byCode['159915']!.indexName, '创业板指');
      expect(byCode['159915']!.refRatio, 0.4);
      // 新指数自动补建 dim_indices；已有指数不重复插入
      final idxRows = await db.select(db.dimIndices).get();
      final idxByCode = {for (final x in idxRows) x.code: x};
      expect(idxRows.length, 2);
      expect(idxByCode['399006']!.name, '创业板指');
      expect(idxByCode['000300']!.name, '沪深300');

      // L4–L6 物化与水位清空，L2/L3 保留；recalc_queue 仅入队一组（L4/L5/L6）
      expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
      expect(await db.select(db.factThresholdDaily).get(), isEmpty);
      expect(await db.select(db.factDecisionDaily).get(), isEmpty);
      final states = await db.select(db.calcStates).get();
      expect(states.map((e) => e.layer).toSet(), {'L2', 'L3'});
      final queue = await db.select(db.recalcQueue).get();
      expect(queue.map((q) => q.layer).toList(), ['L4', 'L5', 'L6']);
      expect(queue.every((q) => q.reason == kIndexLinkBatchReason && q.scope == 'all' && q.state == 'queued'), isTrue);

      // 再次提交相同 edits：全部 skipped，不再清物化、不再入队
      await _seedMaterialized(db);
      final r2 = await catalog.batchUpdateIndexLinks(const [
        IndexLinkBatchEdit(code: '510300', indexCode: '000300', refRatio: 0.5),
        IndexLinkBatchEdit(code: '159915', indexCode: '399006', refRatio: 0.4),
        IndexLinkBatchEdit(code: '512300', indexCode: '000300', refRatio: 0.5),
      ]);
      expect(r2.changed, 0);
      expect(r2.skipped, 3);
      expect(r2.needsIndexSync, isFalse);
      expect(await db.select(db.factIndicatorDaily).get(), isNotEmpty);
      expect((await db.select(db.recalcQueue).get()).length, 3);
    });

    test('清除绑定：cleared 计数、indexCodes 不含被清除指数、needsIndexSync 为假', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await _seedInstrument(db, '510300', '沪深300ETF', indexCode: '000300', indexName: '沪深300', refRatio: 0.5);
      await _seedMaterialized(db);

      final r = await InstrumentCatalogService(db).batchUpdateIndexLinks(const [
        IndexLinkBatchEdit(code: '510300'),
      ]);
      expect(r.changed, 1);
      expect(r.skipped, 0);
      expect(r.cleared, 1);
      expect(r.indexCodes, isEmpty);
      expect(r.needsIndexSync, isFalse);

      final row = await db.select(db.dimInstruments).getSingle();
      expect(row.indexCode, isNull);
      expect(row.indexName, isNull);
      expect(row.refRatio, isNull);
      expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
      expect((await db.select(db.recalcQueue).get()).length, 3);
    });

    test('非法输入整批回滚（参考比例越界），不留下半成品', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await _seedInstrument(db, '510300', '沪深300ETF');
      await _seedInstrument(db, '159915', '创业板ETF');
      await _seedMaterialized(db);

      await expectLater(
        InstrumentCatalogService(db).batchUpdateIndexLinks(const [
          IndexLinkBatchEdit(code: '510300', indexCode: '000300', refRatio: 0.5),
          IndexLinkBatchEdit(code: '159915', indexCode: '399006', refRatio: 99),
        ]),
        throwsA(isA<StateError>()),
      );

      final rows = await db.select(db.dimInstruments).get();
      final byCode = {for (final x in rows) x.code: x};
      expect(byCode['510300']!.indexCode, isNull, reason: '第一条也应随事务回滚');
      expect(byCode['159915']!.indexCode, isNull);
      expect(await db.select(db.factIndicatorDaily).get(), isNotEmpty);
      expect(await db.select(db.recalcQueue).get(), isEmpty);
    });

    test('单条 updateIndexLink 行为不变：改绑 / 清除 / 未变化', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await _seedInstrument(db, '510300', '沪深300ETF');
      await _seedMaterialized(db);
      final catalog = InstrumentCatalogService(db);

      final u1 = await catalog.updateIndexLink('510300', indexCode: '000300', refRatio: 0.5);
      expect(u1.changed, isTrue);
      expect(u1.indexChanged, isTrue);
      expect(u1.needsIndexSync, isTrue);
      expect(await db.select(db.factIndicatorDaily).get(), isEmpty);
      // 单条路径不入 recalc_queue（保持原行为）
      expect(await db.select(db.recalcQueue).get(), isEmpty);

      final u2 = await catalog.updateIndexLink('510300', indexCode: '000300', refRatio: 0.5);
      expect(u2.changed, isFalse);
      expect(u2.indexChanged, isFalse);

      final u3 = await catalog.updateIndexLink('510300');
      expect(u3.changed, isTrue);
      expect(u3.indexChanged, isTrue);
      final row = await db.select(db.dimInstruments).getSingle();
      expect(row.indexCode, isNull);
    });
  });
}
