// v0.9.2 分类与目标（classification-targets）：赛道标签、目标占比与偏离的数据层单测。
//
// 覆盖 tasks 1.1 / 1.2 / 1.3：JSON 往返、校验错误与边界、悬空归属清理、
// TaxonomyService（load/save/assignMany/deleteTag/removeOrphanAssignments/suggestFromIndex）、
// 聚合与偏离分档（全未分类、目标 0 实际 0、边界等号、总和守恒 ±0.01、文案无买卖指令）。
//
// 全部代码、名称、金额均为合成示例值。
import 'dart:convert';

import 'package:data/data.dart';
import 'package:test/test.dart';

HoldingRow _holding(
  String code, {
  String name = '示例标的',
  double marketValue = 10000,
  String indexName = '',
}) =>
    HoldingRow(
      code: code,
      name: name,
      type: '股票',
      way: '场内',
      indexName: indexName,
      qty: 100,
      marketValue: marketValue,
      investCost: marketValue * 0.9,
      weight: 0,
      todayPct: 0,
      lastTradeDate: null,
      accountCount: 1,
      unpriced: false,
    );

TaxonomySettings _settings({
  List<TaxonomyTag>? tags,
  Map<String, String>? assignments,
  double tolerancePp = 5.0,
}) =>
    TaxonomySettings(
      tags: tags ??
          const [
            TaxonomyTag(id: 'tag-wide', name: '宽基', targetPct: 40),
            TaxonomyTag(id: 'tag-med', name: '医药', targetPct: 20),
            TaxonomyTag(id: 'tag-cons', name: '消费'),
          ],
      assignments: assignments ?? const {'510300': 'tag-wide', '600000': 'tag-wide', '512010': 'tag-med'},
      tolerancePp: tolerancePp,
    );

void main() {
  group('JSON 往返与宽松解析', () {
    test('完整设置 toJson → jsonEncode → tryDecode 往返相等', () {
      final s = TaxonomySettings(
        tolerancePp: 4.0,
        tags: const [
          TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: 40.0, tolerancePp: 3.0),
          TaxonomyTag(id: 'tag-b', name: '医药', targetPct: 20.0),
          TaxonomyTag(id: 'tag-c', name: '消费'),
        ],
        assignments: const {'510300': 'tag-a', '600000': 'tag-b'},
      );
      final raw = jsonEncode(s.toJson());
      final back = TaxonomySettings.tryDecode(raw);
      expect(back, isNotNull);
      expect(back!.version, 1);
      expect(back.tolerancePp, 4.0);
      expect(back.tags.length, 3);
      expect(back.tags[0].id, 'tag-a');
      expect(back.tags[0].targetPct, 40.0);
      expect(back.tags[0].tolerancePp, 3.0);
      expect(back.tags[2].targetPct, isNull);
      expect(back.assignments, {'510300': 'tag-a', '600000': 'tag-b'});
    });

    test('缺省字段回落默认：version=1、tolerancePp=5.0、空 tags/assignments', () {
      final s = TaxonomySettings.fromJson(const {});
      expect(s.version, 1);
      expect(s.tolerancePp, 5.0);
      expect(s.tags, isEmpty);
      expect(s.assignments, isEmpty);
    });

    test('int 数值按 num 读取（targetPct 40 读成 40.0）', () {
      final s = TaxonomySettings.fromJson(const {
        'version': 1,
        'tolerancePp': 5,
        'tags': [
          {'id': 'tag-a', 'name': '宽基', 'targetPct': 40}
        ],
        'assignments': {'510300': 'tag-a'},
      });
      expect(s.tags.single.targetPct, 40.0);
      expect(s.tolerancePp, 5.0);
    });

    test('坏 JSON / 顶层非对象 / null / 空串 → tryDecode 返回 null（不抛）', () {
      expect(TaxonomySettings.tryDecode('{bad'), isNull);
      expect(TaxonomySettings.tryDecode('[1,2]'), isNull);
      expect(TaxonomySettings.tryDecode('123'), isNull);
      expect(TaxonomySettings.tryDecode('null'), isNull);
      expect(TaxonomySettings.tryDecode(''), isNull);
      expect(TaxonomySettings.tryDecode(null), isNull);
    });

    test('字段类型异常时宽松解析：tags 非 List 忽略、非 Map 元素跳过、缺 id 用 slugify 名称', () {
      final s = TaxonomySettings.fromJson(const {
        'tags': [
          'not-a-map',
          {'name': '科技'},
        ],
        'assignments': {'510300': 123},
      });
      expect(s.tags.length, 1);
      expect(s.tags.single.name, '科技');
      expect(s.tags.single.id, isNotEmpty);
      expect(s.assignments, isEmpty);
    });
  });

  group('validate 校验错误与边界', () {
    test('合法：默认设置、完整设置（合计 100 以内）→ 空错误列表', () {
      expect(TaxonomySettings.empty.validate(), isEmpty);
      expect(_settings().validate(), isEmpty);
    });

    test('名称：空名 / 超 20 字报错', () {
      final errs = const TaxonomySettings(tags: [
        TaxonomyTag(id: 'tag-a', name: '   '),
        TaxonomyTag(id: 'tag-b', name: '一二三四五六七八九十一二三四五六七八九十一'),
      ]).validate();
      expect(errs.any((e) => e.contains('名称不能为空')), isTrue);
      expect(errs.any((e) => e.contains('超过 20 字')), isTrue);
    });

    test('名称：重名不区分大小写', () {
      final errs = const TaxonomySettings(tags: [
        TaxonomyTag(id: 'tag-a', name: 'AI'),
        TaxonomyTag(id: 'tag-b', name: 'ai'),
      ]).validate();
      expect(errs.any((e) => e.contains('标签名称重复')), isTrue);
    });

    test('id 非法或重复报错', () {
      final errs = const TaxonomySettings(tags: [
        TaxonomyTag(id: 'Tag-A', name: '宽基'),
        TaxonomyTag(id: 'tag-a', name: '医药'),
      ]).validate();
      expect(errs.where((e) => e.contains('标签 id 非法或重复')), isNotEmpty);
    });

    test('目标占比越界 / 负数报错；合计 100.01 报错、99.99 通过', () {
      expect(
        const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: 101)]).validate(),
        isNotEmpty,
      );
      expect(
        const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: -1)]).validate(),
        isNotEmpty,
      );
      final over = const TaxonomySettings(tags: [
        TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: 50.02),
        TaxonomyTag(id: 'tag-b', name: '医药', targetPct: 50.0),
      ]).validate();
      expect(over.any((e) => e.contains('目标占比合计')), isTrue);
      final ok = const TaxonomySettings(tags: [
        TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: 99.99),
        TaxonomyTag(id: 'tag-b', name: '医药', targetPct: 0.01),
      ]).validate();
      expect(ok, isEmpty);
      // 100.01 恰好等于容差边界：按 > 100.01 判，视为通过。
      final edge = const TaxonomySettings(tags: [
        TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: 50.01),
        TaxonomyTag(id: 'tag-b', name: '医药', targetPct: 50.0),
      ]).validate();
      expect(edge, isEmpty);
    });

    test('容差：0.5 与 50 通过，0.49 / 50.1 报错；设置级默认容差越界报错', () {
      expect(
        const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '宽基', tolerancePp: 0.5)]).validate(),
        isEmpty,
      );
      expect(
        const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '宽基', tolerancePp: 50)]).validate(),
        isEmpty,
      );
      expect(
        const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '宽基', tolerancePp: 0.49)]).validate(),
        isNotEmpty,
      );
      expect(
        const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '宽基', tolerancePp: 50.1)]).validate(),
        isNotEmpty,
      );
      expect(const TaxonomySettings(tolerancePp: 0.1).validate(), isNotEmpty);
      expect(const TaxonomySettings(tolerancePp: 60).validate(), isNotEmpty);
    });
  });

  group('normalized 与 sanitized', () {
    test('normalized：名称/id 去空白、code 大写去空值映射', () {
      final s = const TaxonomySettings(
        tags: [TaxonomyTag(id: ' tag-a ', name: ' 宽基 ', targetPct: 10)],
        assignments: {' 510300 ': 'tag-a', '600000': '  ', '': 'tag-a'},
      ).normalized();
      expect(s.tags.single.id, 'tag-a');
      expect(s.tags.single.name, '宽基');
      expect(s.assignments, {'510300': 'tag-a'});
    });

    test('sanitized：丢弃指向未知标签的归属并计数，保留非持仓代码归属', () {
      final s = const TaxonomySettings(
        tags: [TaxonomyTag(id: 'tag-a', name: '宽基')],
        assignments: {'510300': 'tag-a', '600000': 'tag-missing', '000001': 'tag-a'},
      ).sanitized();
      expect(s.droppedAssignments, 1);
      expect(s.settings.assignments, {'510300': 'tag-a', '000001': 'tag-a'});
    });

    test('tagIdFor / tagNameFor 命中与悬空', () {
      final s = _settings(assignments: const {'510300': 'tag-wide', '600000': 'tag-unknown'});
      expect(s.tagIdFor('510300'), 'tag-wide');
      expect(s.tagNameFor('510300'), '宽基');
      expect(s.tagIdFor('600000'), isNull);
      expect(s.tagNameFor('600000'), isNull);
      expect(s.tagIdFor('999999'), isNull);
    });
  });

  group('TaxonomyService', () {
    Future<String?> rawMeta(AppDatabase db) async {
      final rows = await db
          .customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.taxonomy'")
          .get();
      return rows.isEmpty ? null : rows.first.data['value'] as String?;
    }

    Future<void> writeRaw(AppDatabase db, String raw) async {
      await db.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('portfolio.taxonomy', ?) "
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        [raw],
      );
    }

    test('缺失时 load 返回空设置且不写库，loadError 为 null', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      final s = await svc.load();
      expect(s.tags, isEmpty);
      expect(s.hasTargets, isFalse);
      expect(await svc.loadError(), isNull);
      expect(await rawMeta(db), isNull);
    });

    test('save → load 往返，version=1 落库，规范化后写入', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      final saved = await svc.save(TaxonomySettings(
        tolerancePp: 4.0,
        tags: const [TaxonomyTag(id: 'tag-wide', name: ' 宽基 ', targetPct: 40)],
        assignments: const {' 510300 ': 'tag-wide'},
      ));
      expect(saved.version, 1);
      expect(saved.tags.single.name, '宽基');
      final back = await svc.load();
      expect(back.tags.single.name, '宽基');
      expect(back.assignments, {'510300': 'tag-wide'});
      expect(back.tolerancePp, 4.0);
      final raw = await rawMeta(db);
      expect(raw, isNotNull);
      expect((jsonDecode(raw!) as Map)['version'], 1);
    });

    test('非法保存抛 ArgumentError（中文消息）且不写库：空库无键，已有值保持不变', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await expectLater(
        svc.save(const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '')])),
        throwsA(isA<ArgumentError>()),
      );
      expect(await rawMeta(db), isNull);
      final ok = await svc.save(_settings());
      await expectLater(
        svc.save(const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '宽基', targetPct: 120)])),
        throwsA(isA<ArgumentError>()),
      );
      final back = await svc.load();
      expect(back.tags.length, ok.tags.length);
      expect(back.tags.first.name, '宽基');
    });

    test('损坏 JSON：load 回落空设置、原值保留、loadError 非 null；save 后恢复', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await writeRaw(db, '{not json');
      final s = await svc.load();
      expect(s.tags, isEmpty);
      expect(await svc.loadError(), isNotNull);
      expect(await rawMeta(db), '{not json');
      await svc.save(_settings());
      expect(await svc.loadError(), isNull);
      expect((await svc.load()).tags, isNotEmpty);
    });

    test('顶层非对象 / 空串回落空设置且不覆盖原值', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await writeRaw(db, '[1,2,3]');
      expect((await svc.load()).tags, isEmpty);
      expect(await rawMeta(db), '[1,2,3]');
      await writeRaw(db, '   ');
      expect((await svc.load()).tags, isEmpty);
    });

    test('读取时忽略悬空归属（sanitized 视图），不写回', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await writeRaw(
        db,
        jsonEncode({
          'version': 1,
          'tags': [
            {'id': 'tag-a', 'name': '宽基', 'targetPct': 40}
          ],
          'assignments': {'510300': 'tag-a', '600000': 'tag-gone'},
        }),
      );
      final s = await svc.load();
      expect(s.assignments, {'510300': 'tag-a'});
    });

    test('assignMany：批量设置与清除（null/空串），未知 tagId 抛中文错误不写库', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await svc.save(_settings(assignments: const {}));
      final s = await svc.assignMany({'510300': 'tag-wide', '600000': 'tag-med', '000001': null});
      expect(s.assignments, {'510300': 'tag-wide', '600000': 'tag-med'});
      final s2 = await svc.assignMany({'510300': null, '600000': ''});
      expect(s2.assignments, isEmpty);
      await expectLater(
        svc.assignMany({'510300': 'tag-nope'}),
        throwsA(isA<ArgumentError>()),
      );
      expect((await svc.load()).assignments, isEmpty);
    });

    test('deleteTag 同事务清归属并返回受影响只数', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await svc.save(_settings());
      final r = await svc.deleteTag('tag-wide');
      expect(r.cleared, 2);
      expect(r.settings.tags.any((t) => t.id == 'tag-wide'), isFalse);
      expect(r.settings.assignments, {'512010': 'tag-med'});
      final again = await svc.deleteTag('tag-wide');
      expect(again.cleared, 0);
    });

    test('removeOrphanAssignments：只保留当前持仓，返回清理数量', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await svc.save(_settings());
      final r = await svc.removeOrphanAssignments(const {'510300', '512010'});
      expect(r.cleared, 1);
      expect(r.settings.assignments, {'510300': 'tag-wide', '512010': 'tag-med'});
      final r2 = await svc.removeOrphanAssignments(const {'510300', '512010'});
      expect(r2.cleared, 0);
    });

    test('suggestFromIndex：从已绑定指数生成候选，同名合并且不覆盖已有归属，不写库', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      // 先写入一个同名标签与一个已有归属。
      await svc.save(const TaxonomySettings(
        tags: [TaxonomyTag(id: 'tag-wide', name: '宽基')],
        assignments: {'510300': 'tag-wide'},
      ));
      // 造一份持仓：dim_accounts 每只标的一条账户，最新持仓日 2027-01-04。
      for (final code in ['510300', '600000', '512010']) {
        await db.customStatement(
          "INSERT INTO dim_accounts (holder, channel, code) VALUES ('示例持有人', '示例渠道', ?)",
          [code],
        );
      }
      await db.customStatement(
        "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name) "
        "VALUES ('510300', '示例沪深300', '基金', '场内', '沪深300')",
      );
      await db.customStatement(
        "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name) "
        "VALUES ('600000', '示例银行', '股票', '场内', '沪深300')",
      );
      await db.customStatement(
        "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name) "
        "VALUES ('512010', '示例医药', '基金', '场内', '中证医药')",
      );
      final accRows = await db.customSelect('SELECT id FROM dim_accounts ORDER BY id').get();
      for (final r in accRows) {
        await db.customStatement(
          "INSERT INTO fact_position_daily "
          "(account_id, date, holding_qty, balance, invest_cost) "
          "VALUES (?, '2027-01-04', 100, 10000, 9000)",
          [r.data['id']],
        );
      }
      await writeRaw(
        db,
        jsonEncode({
          'version': 1,
          'tags': [
            {'id': 'tag-wide', 'name': '宽基'}
          ],
          'assignments': {'510300': 'tag-wide'},
        }),
      );
      final s = await svc.suggestFromIndex();
      // 已有标签「宽基」保留；指数「沪深300」「中证医药」各生成一条候选，正好三条。
      expect(s.tags.map((t) => t.name).toSet(), {'宽基', '沪深300', '中证医药'});
      final hs = s.tags.firstWhere((t) => t.name == '沪深300');
      final med = s.tags.firstWhere((t) => t.name == '中证医药');
      expect(hs.targetPct, isNull);
      expect(med.targetPct, isNull);
      // 已有归属 510300 不覆盖；600000 补沪深300；512010 补中证医药。
      expect(s.assignments['510300'], 'tag-wide');
      expect(s.assignments['600000'], hs.id);
      expect(s.assignments['512010'], med.id);
      // 不写库：库内的 tags 仍只有 1 个。
      expect((await svc.load()).tags.length, 1);
    });

    test('suggestFromIndex：存在同名标签时复用其 id，不为同名新建', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final svc = TaxonomyService(db);
      await svc.save(const TaxonomySettings(
        tags: [TaxonomyTag(id: 'tag-hs300', name: '沪深300')],
        assignments: {},
      ));
      await db.customStatement(
        "INSERT INTO dim_accounts (holder, channel, code) VALUES ('示例持有人', '示例渠道', '510300')",
      );
      await db.customStatement(
        "INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name) "
        "VALUES ('510300', '示例沪深300', '基金', '场内', '沪深300')",
      );
      final accRows = await db.customSelect('SELECT id FROM dim_accounts ORDER BY id').get();
      await db.customStatement(
        "INSERT INTO fact_position_daily (account_id, date, holding_qty, balance, invest_cost) "
        "VALUES (?, '2027-01-04', 100, 10000, 9000)",
        [accRows.first.data['id']],
      );
      final s = await svc.suggestFromIndex();
      expect(s.tags.length, 1);
      expect(s.tags.single.id, 'tag-hs300');
      expect(s.assignments['510300'], 'tag-hs300');
    });
  });

  group('buildTagAllocations 聚合与总和守恒', () {
    test('空持仓返回空列表', () {
      final out = buildTagAllocations(const [], totalMarketValue: 0, settings: _settings());
      expect(out, isEmpty);
    });

    test('无标签（空设置）返回空列表', () {
      final out = buildTagAllocations(
        [_holding('510300')],
        totalMarketValue: 10000,
        settings: const TaxonomySettings(),
      );
      expect(out, isEmpty);
    });

    test('有标签但全部未分类：只有未分类一项，权重 100%', () {
      final out = buildTagAllocations(
        [_holding('000001', marketValue: 10000)],
        totalMarketValue: 10000,
        settings: _settings(assignments: const {}),
      );
      // 标签各 0 值项 + 未分类一项（按市值降序，未分类排最前）。
      expect(out.length, 4);
      expect(out.first.tagId, kUnclassifiedTagId);
      expect(out.first.weight, closeTo(1.0, 1e-9));
      expect(out.first.count, 1);
      expect(out.first.level, TargetDeviationLevel.missing);
      expect(out.first.deviationPp, isNull);
      final unclassified = out.where((e) => e.tagId == kUnclassifiedTagId);
      expect(unclassified.length, 1);
      // 有目标（宽基 40 / 医药 20）且实际 0 → 预警（当前无持仓）；无目标 → missing。
      expect(out.firstWhere((e) => e.tagId == 'tag-wide').level, TargetDeviationLevel.alert);
      expect(out.firstWhere((e) => e.tagId == 'tag-wide').deviationText, contains('当前无持仓'));
      expect(out.firstWhere((e) => e.tagId == 'tag-cons').level, TargetDeviationLevel.missing);
    });

    test('按市值降序、权重正确、市值与总市值守恒 ±0.01', () {
      final holdings = [
        _holding('510300', marketValue: 40000),
        _holding('600000', marketValue: 20000),
        _holding('512010', marketValue: 20000),
        _holding('000001', marketValue: 20000),
      ];
      const total = 100000.0;
      final out = buildTagAllocations(holdings, totalMarketValue: total, settings: _settings());
      // 宽基 40% / 医药 20% / 消费 0 / 未分类 20% → 按市值降序。
      expect(out.map((e) => e.tagId).toList().first, 'tag-wide');
      final byId = {for (final e in out) e.tagId: e};
      expect(byId['tag-wide']!.marketValue, 60000);
      expect(byId['tag-wide']!.weight, closeTo(0.6, 1e-9));
      expect(byId['tag-med']!.marketValue, 20000);
      expect(byId['tag-cons']!.marketValue, 0);
      expect(byId['tag-cons']!.count, 0);
      expect(byId[kUnclassifiedTagId]!.marketValue, 20000);
      final sum = out.fold<double>(0, (s, e) => s + e.marketValue);
      expect((sum - total).abs(), lessThanOrEqualTo(0.01));
      final wsum = out.fold<double>(0, (s, e) => s + e.weight);
      expect(wsum, closeTo(1.0, 1e-9));
    });

    test('目标偏离：超配/低配文案只陈述事实，不含买卖指令', () {
      final holdings = [
        _holding('510300', marketValue: 70000),
        _holding('600000', marketValue: 10000),
        _holding('512010', marketValue: 10000),
        _holding('000001', marketValue: 10000),
      ];
      final out = buildTagAllocations(holdings, totalMarketValue: 100000, settings: _settings());
      final wide = out.firstWhere((e) => e.tagId == 'tag-wide');
      // 实际 80% − 目标 40% = +40 → 预警。
      expect(wide.level, TargetDeviationLevel.alert);
      expect(wide.deviationPp, closeTo(40.0, 1e-9));
      expect(wide.deviationText, contains('超配 +40.0 个百分点'));
      for (final b in ['买入', '卖出', '加仓', '减仓', '建议']) {
        expect(wide.deviationText.contains(b), isFalse);
      }
    });

    test('目标 > 0 实际为 0 → 预警且文案写「当前无持仓」', () {
      final holdings = [
        _holding('510300', marketValue: 50000),
        _holding('000001', marketValue: 50000),
      ];
      final out = buildTagAllocations(holdings, totalMarketValue: 100000, settings: _settings());
      final med = out.firstWhere((e) => e.tagId == 'tag-med');
      expect(med.level, TargetDeviationLevel.alert);
      expect(med.deviationText, contains('当前无持仓'));
    });

    test('未设目标的标签不参与偏离（missing）', () {
      final out = buildTagAllocations(
        [_holding('510300', marketValue: 100000)],
        totalMarketValue: 100000,
        settings: _settings(assignments: const {'510300': 'tag-cons'}),
      );
      final cons = out.firstWhere((e) => e.tagId == 'tag-cons');
      expect(cons.level, TargetDeviationLevel.missing);
      expect(cons.deviationPp, isNull);
      expect(cons.deviationText, '未设目标');
    });

    test('总市值 0 时权重全 0 且不产生 NaN', () {
      final out = buildTagAllocations(
        [_holding('510300', marketValue: 0)],
        totalMarketValue: 0,
        settings: _settings(),
      );
      for (final e in out) {
        expect(e.weight.isNaN, isFalse);
        expect(e.weight, 0);
      }
    });

    test('全部持仓已归类：未分类项恒列（0 值、排末尾、不参与偏离）', () {
      final out = buildTagAllocations(
        [
          _holding('510300', marketValue: 60000),
          _holding('600000', marketValue: 40000),
        ],
        totalMarketValue: 100000,
        settings: _settings(),
      );
      // 3 个标签 + 未分类项恒列。
      expect(out.length, 4);
      final un = out.firstWhere((e) => e.tagId == kUnclassifiedTagId);
      expect(un.count, 0);
      expect(un.weight, 0);
      expect(un.level, TargetDeviationLevel.missing);
      expect(un.deviationPp, isNull);
      expect(out.last.tagId, kUnclassifiedTagId);
      // 守恒：所有项（含 0 值未分类）之和仍等于总市值。
      final sum = out.fold<double>(0, (s, e) => s + e.marketValue);
      expect((sum - 100000).abs(), lessThanOrEqualTo(0.01));
    });
  });

  group('classifyTargetDeviation 分档边界', () {
    test('targetPct 为 null → missing', () {
      expect(
        classifyTargetDeviation(targetPct: null, actualWeight: 0.5, tolerancePp: 5),
        TargetDeviationLevel.missing,
      );
    });

    test('|Δ| 恰好等于容差 → 良好；恰好 2× → 留意；超过 → 预警', () {
      // 目标 40%，容差 5 → 实际 45%（Δ=5）良好，45.01% 留意，50%（Δ=10）留意，50.01 预警。
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.45, tolerancePp: 5),
        TargetDeviationLevel.good,
      );
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.4501, tolerancePp: 5),
        TargetDeviationLevel.watch,
      );
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.50, tolerancePp: 5),
        TargetDeviationLevel.watch,
      );
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.5001, tolerancePp: 5),
        TargetDeviationLevel.alert,
      );
    });

    test('低配侧对称：|Δ| 判定不区分方向', () {
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.35, tolerancePp: 5),
        TargetDeviationLevel.good,
      );
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.30, tolerancePp: 5),
        TargetDeviationLevel.watch,
      );
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.29, tolerancePp: 5),
        TargetDeviationLevel.alert,
      );
    });

    test('目标 > 0 且实际 0 → 预警（当前无持仓）', () {
      expect(
        classifyTargetDeviation(targetPct: 10, actualWeight: 0, tolerancePp: 5),
        TargetDeviationLevel.alert,
      );
    });

    test('目标 0 且实际 0 → 良好（偏离为 0）', () {
      expect(
        classifyTargetDeviation(targetPct: 0, actualWeight: 0, tolerancePp: 5),
        TargetDeviationLevel.good,
      );
    });

    test('非法容差回落默认 5.0', () {
      expect(
        classifyTargetDeviation(targetPct: 40, actualWeight: 0.45, tolerancePp: 0),
        TargetDeviationLevel.good,
      );
    });
  });

  group('worstTargetLevel 最差等级聚合', () {
    test('全良好 → good；有留意 → watch；有预警 → alert；无目标 → missing', () {
      const good = TagAllocation(
        tagId: 'a',
        name: 'A',
        count: 1,
        marketValue: 1,
        weight: 1,
        targetPct: 40,
        tolerancePp: 5,
        deviationPp: 1,
        level: TargetDeviationLevel.good,
      );
      expect(worstTargetLevel(const [good]), TargetDeviationLevel.good);
      const watch = TagAllocation(
        tagId: 'b',
        name: 'B',
        count: 1,
        marketValue: 1,
        weight: 1,
        targetPct: 40,
        tolerancePp: 5,
        deviationPp: 7,
        level: TargetDeviationLevel.watch,
      );
      expect(worstTargetLevel(const [good, watch]), TargetDeviationLevel.watch);
      const alert = TagAllocation(
        tagId: 'c',
        name: 'C',
        count: 0,
        marketValue: 0,
        weight: 0,
        targetPct: 10,
        tolerancePp: 5,
        deviationPp: -10,
        level: TargetDeviationLevel.alert,
      );
      expect(worstTargetLevel(const [good, watch, alert]), TargetDeviationLevel.alert);
      const noTarget = TagAllocation(
        tagId: 'd',
        name: 'D',
        count: 1,
        marketValue: 1,
        weight: 1,
        targetPct: null,
        tolerancePp: 5,
        deviationPp: null,
        level: TargetDeviationLevel.missing,
      );
      expect(worstTargetLevel(const [noTarget]), TargetDeviationLevel.missing);
      expect(worstTargetLevel(const []), TargetDeviationLevel.missing);
    });
  });

  group('suggestTaxonomyFromIndexes 纯函数', () {
    test('从 indexName 去空白去重生成候选，已存在同名标签复用', () {
      final holdings = [
        _holding('510300', indexName: ' 沪深300 '),
        _holding('600000', indexName: '沪深300'),
        _holding('512010', indexName: '中证医药'),
        _holding('000001', indexName: ''),
      ];
      final s = suggestTaxonomyFromIndexes(holdings, const TaxonomySettings(), slugify: taxonomySlugify);
      expect(s.tags.map((t) => t.name).toList(), ['中证医药', '沪深300'].toList()..sort());
      expect(s.tags.every((t) => t.targetPct == null), isTrue);
      expect(s.assignments.length, 3);
      expect(s.assignments['510300'], s.assignments['600000']);
      expect(s.assignments.containsKey('000001'), isFalse);
    });

    test('同名标签（不区分大小写）复用已有 id，不新增也不覆盖已有归属', () {
      final holdings = [
        _holding('510300', indexName: '沪深300'),
        _holding('600000', indexName: '中证医药'),
      ];
      final existing = const TaxonomySettings(
        tags: [TaxonomyTag(id: 'tag-wide', name: '沪深300')],
        assignments: {'510300': 'tag-wide', '600000': 'tag-other'},
      );
      final s = suggestTaxonomyFromIndexes(holdings, existing, slugify: taxonomySlugify);
      expect(s.tags.where((t) => t.name == '沪深300').length, 1);
      expect(s.assignments['510300'], 'tag-wide');
      expect(s.assignments['600000'], 'tag-other');
    });
  });
}
