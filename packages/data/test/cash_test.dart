// v0.10 现金与仓位比例（cash-position）：现金快照模型 / JSON / 校验 / 合计 / 过期判定（任务 1.1）
// 与 CashService 读写（任务 1.2）。
//
// 全部金额、名称均为合成示例值。
import 'dart:convert';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

CashItem _item(
  String label, {
  CashKind kind = CashKind.bank,
  double amount = 10000,
  String? note,
  String? id,
}) =>
    CashItem(
      id: id ?? makeCashId(label, 0),
      label: label,
      kind: kind,
      amount: amount,
      note: note,
    );

CashSettings _settings({
  String? asOf = '2026-12-31',
  List<CashItem>? items,
  String? note,
  String? updatedAt,
}) =>
    CashSettings(
      asOf: asOf,
      items: items ?? [_item('活期存款', amount: 50000), _item('货币基金', kind: CashKind.moneyFund, amount: 30000)],
      note: note,
      updatedAt: updatedAt,
    );

void main() {
  group('JSON 往返与宽松解析', () {
    test('完整设置 toJson → jsonEncode → tryDecode 往返相等', () {
      final s = _settings(
        items: [
          _item('活期存款', amount: 50000, note: '工资卡'),
          _item('货币基金', kind: CashKind.moneyFund, amount: 30000, note: 'T+0 可取'),
          _item('手头现金', kind: CashKind.cash, amount: 2000),
          _item('其他理财', kind: CashKind.other, amount: 18000.5),
        ],
        note: '年末盘点',
        updatedAt: '2027-01-02T09:30:00.000',
      );
      final raw = jsonEncode(s.toJson());
      final back = CashSettings.tryDecode(raw);
      expect(back, isNotNull);
      expect(back!.version, 1);
      expect(back.asOf, '2026-12-31');
      expect(back.items.length, 4);
      expect(back.items[0].label, '活期存款');
      expect(back.items[0].kind, CashKind.bank);
      expect(back.items[0].amount, 50000);
      expect(back.items[0].note, '工资卡');
      expect(back.items[1].kind, CashKind.moneyFund);
      expect(back.items[2].kind, CashKind.cash);
      expect(back.items[3].kind, CashKind.other);
      expect(back.items[3].amount, closeTo(18000.5, 1e-9));
      expect(back.note, '年末盘点');
      expect(back.updatedAt, '2027-01-02T09:30:00.000');
      expect(jsonEncode(back.toJson()), raw);
    });

    test('缺省字段 / 空串 / 只有部分字段 不抛异常', () {
      final s = CashSettings.tryDecode('{}');
      expect(s, isNotNull);
      expect(s!.version, 1);
      expect(s.asOf, isNull);
      expect(s.items, isEmpty);
      expect(s.note, isNull);
      expect(s.updatedAt, isNull);
      expect(s.hasCash, isFalse);

      final onlyItems = CashSettings.tryDecode('{"items":[{"label":"活期","kind":"bank","amount":100}]}');
      expect(onlyItems!.items.length, 1);
      // 缺 id 时补稳定短 id
      expect(onlyItems.items.first.id, startsWith('cash-'));
      expect(onlyItems.items.first.id.length, 'cash-'.length + 8);
      expect(onlyItems.items.first.note, isNull);
    });

    test('未知 kind 回退 other；非字符串 kind 也回退 other', () {
      final s = CashSettings.tryDecode(
        '{"version":1,"asOf":"2026-12-31","items":['
        '{"id":"a1","label":"甲","kind":"crypto","amount":1},'
        '{"id":"a2","label":"乙","kind":123,"amount":2},'
        '{"id":"a3","label":"丙","amount":3}]}',
      );
      expect(s!.items.map((e) => e.kind), [CashKind.other, CashKind.other, CashKind.other]);

      expect(CashKind.parse('moneyFund'), CashKind.moneyFund);
      expect(CashKind.parse(' bank '), CashKind.bank);
      expect(CashKind.parse(null), CashKind.other);
    });

    test('4 个 kind 的中文标签齐全且互不相同', () {
      final labels = CashKind.values.map((k) => k.label).toList();
      expect(labels.length, 4);
      expect(labels.toSet().length, 4);
      expect(labels, ['银行存款/活期', '货币基金/理财', '现金', '其他']);
    });

    test('坏 JSON / 顶层非对象 / null / 空串 → tryDecode 返回 null（不抛）', () {
      expect(CashSettings.tryDecode(null), isNull);
      expect(CashSettings.tryDecode(''), isNull);
      expect(CashSettings.tryDecode('   '), isNull);
      expect(CashSettings.tryDecode('{bad'), isNull);
      expect(CashSettings.tryDecode('[1,2,3]'), isNull);
      expect(CashSettings.tryDecode('"text"'), isNull);
      expect(CashSettings.tryDecode('42'), isNull);
    });

    test('字段类型错误时宽松解析：金额坏了保持 NaN 由校验拦截，不缺字段崩溃', () {
      final s = CashSettings.tryDecode(
        '{"version":"x","asOf":123,"items":[{"id":"a","label":null,"kind":true,"amount":"abc"}],"note":5}',
      );
      expect(s, isNotNull);
      expect(s!.items.length, 1);
      expect(s.items.first.label, '');
      expect(s.items.first.kind, CashKind.other);
      expect(s.items.first.amount.isNaN, isTrue);
      final errs = s.validate(today: '2027-01-02');
      expect(errs, isNotEmpty);
      expect(errs.any((e) => e.contains('名称')), isTrue);
      expect(errs.any((e) => e.contains('金额')), isTrue);
    });
  });

  group('validate 校验错误与边界（today = 2027-01-02）', () {
    const today = '2027-01-02';

    test('合法：今天、0 金额、50 条、24 字名称、120 字备注 → 空列表', () {
      final fifty = [
        for (var i = 0; i < 50; i++) _item('现金${i + 1}', amount: i == 0 ? 0 : 100.0),
      ];
      final s = _settings(
        asOf: today,
        items: fifty,
        note: '盘' * 120,
      );
      expect(s.validate(today: today), isEmpty);
      expect(s.items.first.label.length, 3);
      expect(const CashSettings(asOf: '2026-12-31', items: []).validate(today: today), isEmpty);
    });

    test('非法日期：格式错误 / 非法日历日 / 空日期', () {
      for (final bad in ['2027/01/02', '20270102', '2026-2-30', '2026-02-30', '', 'abc', '2026-13-01', '2026-00-10']) {
        final errs = _settings(asOf: bad).validate(today: today);
        expect(errs, contains('现金数据日期格式应为 YYYY-MM-DD'), reason: bad);
      }
      final noDate = CashSettings(
        asOf: null,
        items: [_item('活期', amount: 1)],
      ).validate(today: today);
      expect(noDate, contains('现金数据日期格式应为 YYYY-MM-DD'));
    });

    test('未来日期报错；今天与昨天通过', () {
      expect(_settings(asOf: '2027-01-03').validate(today: today), contains('现金数据日期不能晚于今天'));
      expect(_settings(asOf: '2027-01-02').validate(today: today), isEmpty);
      expect(_settings(asOf: '2027-01-01').validate(today: today), isEmpty);
    });

    test('名称：空名 / 超长 / 重名（不区分大小写）', () {
      final empty = CashSettings(asOf: '2026-12-31', items: [_item('   ', amount: 1), _item('正常', amount: 2)])
          .validate(today: today);
      expect(empty, contains('第 1 条现金明细的名称不能为空'));

      final tooLong = CashSettings(asOf: '2026-12-31', items: [_item('现' * 25, amount: 1)]).validate(today: today);
      expect(tooLong, contains('第 1 条现金明细的名称超过 24 字'));
      final maxOk = CashSettings(asOf: '2026-12-31', items: [_item('现' * 24, amount: 1)]).validate(today: today);
      expect(maxOk, isEmpty);

      final dup = CashSettings(asOf: '2026-12-31', items: [
        _item('ABC', amount: 1),
        _item('活期', amount: 2),
        _item(' abc ', amount: 3),
        _item('abc', amount: 4),
      ]).validate(today: today);
      // 重复只报一次（以首次出现后的那一条为准，带其去空白名称）
      expect(dup.length, 1);
      expect(dup.single, startsWith('现金明细名称重复：'));
      expect(dup.single.toLowerCase(), '现金明细名称重复：abc');
    });

    test('金额：负数 / 非有限 / 超过上限报错，0 与 1e12 通过', () {
      for (final bad in [-0.01, double.nan, double.infinity, double.negativeInfinity, 1e12 + 1]) {
        final errs = CashSettings(asOf: '2026-12-31', items: [
          _item('甲', amount: 1),
          _item('乙', amount: bad),
        ]).validate(today: today);
        expect(errs, contains('第 2 条现金明细的金额必须是不小于 0 的数字'), reason: '$bad');
      }
      expect(CashSettings(asOf: '2026-12-31', items: [_item('零', amount: 0)]).validate(today: today), isEmpty);
      expect(CashSettings(asOf: '2026-12-31', items: [_item('上限', amount: 1e12)]).validate(today: today), isEmpty);
    });

    test('明细条数：50 通过，51 报错', () {
      final fiftyOne = [
        for (var i = 0; i < 51; i++) _item('现金${i + 1}', amount: 1),
      ];
      final errs = CashSettings(asOf: '2026-12-31', items: fiftyOne).validate(today: today);
      expect(errs, contains('现金明细最多 50 条'));
    });

    test('备注：单条 121 字报错并带序号；整体备注 121 字报错', () {
      final errs = CashSettings(asOf: '2026-12-31', items: [
        _item('甲', amount: 1),
        _item('乙', amount: 2, note: '备' * 121),
      ]).validate(today: today);
      expect(errs, contains('第 2 条现金明细的备注超过 120 字'));

      final whole = _settings(note: '注' * 121).validate(today: today);
      expect(whole, contains('现金设置备注超过 120 字'));
    });

    test('多条错误同时返回（按规则顺序）', () {
      final errs = CashSettings(asOf: '2026-02-30', items: [
        _item('', amount: -1),
        _item('甲', amount: double.nan),
      ]).validate(today: today);
      expect(errs.length, 4);
      expect(errs[0], '现金数据日期格式应为 YYYY-MM-DD');
      expect(errs.contains('第 1 条现金明细的名称不能为空'), isTrue);
      expect(errs.contains('第 1 条现金明细的金额必须是不小于 0 的数字'), isTrue);
      expect(errs.contains('第 2 条现金明细的金额必须是不小于 0 的数字'), isTrue);
    });

    test('空明细不校验日期且允许（等同清空）；整体备注仍校验', () {
      final emptyItems = const CashSettings(asOf: 'bad-date', items: []).validate(today: today);
      expect(emptyItems, isEmpty);
      expect(const CashSettings(asOf: null, items: []).validate(today: today), isEmpty);
    });
  });

  group('normalized / totalAmount / isStale', () {
    test('normalized：名称与备注去空白、空备注置 null、日期去空白、保留顺序', () {
      final s = CashSettings(
        asOf: ' 2026-12-31 ',
        items: [
          _item(' 活期  ', amount: 1, note: '   '),
          _item('货币基金', kind: CashKind.moneyFund, amount: 2, note: ' T+0 '),
        ],
        note: '  ',
        updatedAt: 't',
      ).normalized();
      expect(s.asOf, '2026-12-31');
      expect(s.items[0].label, '活期');
      expect(s.items[0].note, isNull);
      expect(s.items[1].label, '货币基金');
      expect(s.items[1].note, 'T+0');
      expect(s.items.map((e) => e.label).toList(), ['活期', '货币基金']);
      expect(s.note, isNull);
      expect(s.updatedAt, 't');
      expect(s.version, 1);
    });

    test('totalAmount：空为 0，多币值求和', () {
      expect(CashSettings.empty.totalAmount, 0);
      expect(_settings().totalAmount, closeTo(80000, 1e-9));
      final s = _settings(items: [
        _item('甲', amount: 0.1),
        _item('乙', amount: 0.2),
      ]);
      expect(s.totalAmount, closeTo(0.3, 1e-12));
    });

    test('isStale：早于持仓日 true；等于 / 晚于 / 任一为空 false', () {
      final s = _settings(asOf: '2026-12-24');
      expect(s.isStale('2026-12-25'), isTrue);
      expect(s.isStale('2026-12-24'), isFalse);
      expect(s.isStale('2026-12-23'), isFalse);
      expect(s.isStale(null), isFalse);
      expect(_settings(asOf: null).items.length, 2);
      expect(const CashSettings(items: []).isStale('2026-12-25'), isFalse);
      expect(CashSettings.empty.isStale('2026-12-25'), isFalse);
      expect(CashSettings.empty.hasCash, isFalse);
      expect(_settings().hasCash, isTrue);
    });

    test('metaKey 固定为 portfolio.cash，空设置 items 为空', () {
      expect(CashSettings.metaKey, 'portfolio.cash');
      expect(CashSettings.empty.asOf, isNull);
      expect(CashSettings.empty.items, isEmpty);
      expect(CashSettings.currentVersion, 1);
    });
  });

  // -------------------------------------------------------------------------
  // CashService：app_meta['portfolio.cash'] 的读写（任务 1.2，注入时钟便于固定「今天」）
  // -------------------------------------------------------------------------
  group('CashService', () {
    // 注入时钟：固定「今天」= 2027-01-02（与 design 示例一致）。
    DateTime fixedClock() => DateTime(2027, 1, 2, 9, 30);

    CashService svc(AppDatabase db, {DateTime Function()? clock}) =>
        CashService(db, clock: clock ?? fixedClock);

    /// 读 app_meta 里 portfolio.cash 的原始字符串（不存在返回 null）。
    Future<String?> rawMeta(AppDatabase db) async {
      final rows = await db.customSelect(
        'SELECT value FROM app_meta WHERE key = ?',
        variables: [Variable<String>(CashSettings.metaKey)],
      ).get();
      return rows.isEmpty ? null : rows.first.data['value'] as String?;
    }

    /// 直接把任意文本写进 app_meta['portfolio.cash']（模拟历史坏数据 / 外部写入）。
    Future<void> writeRaw(AppDatabase db, String raw) async {
      await db.customStatement(
        'INSERT INTO app_meta (key, value) VALUES (?, ?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        [CashSettings.metaKey, raw],
      );
    }

    test('缺失时 load 返回空设置，且不写库（app_meta 仍无该键），loadError 为 null', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);

      final loaded = await s.load();
      expect(loaded.items, isEmpty);
      expect(loaded.hasCash, isFalse);
      expect(loaded.asOf, isNull);
      expect(await s.loadError(), isNull);
      expect(await rawMeta(db), isNull);
    });

    test('save → load 往返：asOf / 明细（名称、类型、金额、备注）/ note 一致，写 version=1 与注入时钟的 updatedAt', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);

      final input = CashSettings(
        asOf: '2026-12-31',
        items: [
          _item('活期存款', amount: 50000, note: '工资卡'),
          _item('货币基金', kind: CashKind.moneyFund, amount: 30000, note: 'T+0 可取'),
        ],
        note: '年末盘点',
      );
      final saved = await s.save(input);

      // 返回值：落库后的设置
      expect(saved.version, 1);
      expect(saved.updatedAt, fixedClock().toIso8601String());
      expect(saved.totalAmount, closeTo(80000, 1e-9));

      // app_meta 中确实写入了该键，且是版本 1 的 JSON
      final raw = await rawMeta(db);
      expect(raw, isNotNull);
      expect(raw, contains('"version":1'));
      expect(raw, contains('"updatedAt":"2027-01-02T09:30:00.000"'));

      // 往返
      final loaded = await s.load();
      expect(loaded.version, 1);
      expect(loaded.asOf, '2026-12-31');
      expect(loaded.note, '年末盘点');
      expect(loaded.updatedAt, '2027-01-02T09:30:00.000');
      expect(loaded.items.length, 2);
      expect(loaded.items[0].id, makeCashId('活期存款', 0));
      expect(loaded.items[0].label, '活期存款');
      expect(loaded.items[0].kind, CashKind.bank);
      expect(loaded.items[0].amount, 50000);
      expect(loaded.items[0].note, '工资卡');
      expect(loaded.items[1].label, '货币基金');
      expect(loaded.items[1].kind, CashKind.moneyFund);
      expect(loaded.items[1].amount, 30000);
      expect(loaded.items[1].note, 'T+0 可取');
      expect(loaded.hasCash, isTrue);
      expect(await s.loadError(), isNull);
    });

    test('保存时名称 / 备注 / 日期首尾空白被 normalized 去掉', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);

      await s.save(CashSettings(
        asOf: ' 2026-12-31 ',
        items: [
          _item('  活期存款  ', amount: 1000, note: '  工资卡  '),
          _item(' 货币基金 ', kind: CashKind.moneyFund, amount: 2000, note: '   '),
        ],
        note: '  年末盘点  ',
      ));

      final loaded = await s.load();
      expect(loaded.asOf, '2026-12-31');
      expect(loaded.items[0].label, '活期存款');
      expect(loaded.items[0].note, '工资卡');
      expect(loaded.items[1].label, '货币基金');
      expect(loaded.items[1].note, isNull);
      expect(loaded.note, '年末盘点');
    });

    test('非法保存抛 ArgumentError（中文消息）且不写库：空库时无该键，已有原值时原值不变', () async {
      // 空库：非法保存后键不存在
      final emptyDb = AppDatabase.memory();
      addTearDown(emptyDb.close);
      final s0 = svc(emptyDb);
      await expectLater(
        () => s0.save(CashSettings(asOf: '2026-12-31', items: [_item('活期存款', amount: -1)])),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', '第 1 条现金明细的金额必须是不小于 0 的数字')),
      );
      expect(await rawMeta(emptyDb), isNull);
      expect((await s0.load()).items, isEmpty);

      // 多条错误用中文分号连接
      await expectLater(
        () => s0.save(CashSettings(asOf: '2026-02-30', items: [_item('   ', amount: -1), _item('甲', amount: 1)])),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          '现金数据日期格式应为 YYYY-MM-DD；第 1 条现金明细的名称不能为空；第 1 条现金明细的金额必须是不小于 0 的数字',
        )),
      );
      expect(await rawMeta(emptyDb), isNull);

      // 已有合法原值：非法保存不修改原值
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);
      await s.save(CashSettings(asOf: '2026-12-31', items: [_item('活期存款', amount: 50000)], note: '年末盘点'));
      final before = await rawMeta(db);
      expect(before, isNotNull);

      await expectLater(
        () => s.save(CashSettings(asOf: '2027-01-03', items: [_item('货币基金', kind: CashKind.moneyFund, amount: 1)])),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', '现金数据日期不能晚于今天')),
      );
      expect(await rawMeta(db), before);

      final loaded = await s.load();
      expect(loaded.items.length, 1);
      expect(loaded.items.single.label, '活期存款');
      expect(loaded.items.single.amount, 50000);
      expect(loaded.note, '年末盘点');
    });

    test('空明细保存等同清空：删除 app_meta 键并返回 empty', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);
      await s.save(CashSettings(asOf: '2026-12-31', items: [_item('活期存款', amount: 50000)]));
      expect(await rawMeta(db), isNotNull);

      // 日期写坏也不报错（空明细不校验日期），结果就是清空
      final ret = await s.save(const CashSettings(asOf: '2026-12-31', items: []));
      expect(ret.items, isEmpty);
      expect(ret.hasCash, isFalse);
      expect(ret.updatedAt, isNull);
      expect(await rawMeta(db), isNull);

      final loaded = await s.load();
      expect(loaded.items, isEmpty);
      expect(loaded.hasCash, isFalse);
    });

    test('clear() 删除 app_meta 键（重复调用无副作用）', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);
      await s.save(CashSettings(asOf: '2026-12-31', items: [_item('活期存款', amount: 50000)]));
      expect(await rawMeta(db), isNotNull);

      await s.clear();
      expect(await rawMeta(db), isNull);
      expect((await s.load()).items, isEmpty);

      await s.clear();
      expect(await rawMeta(db), isNull);
    });

    test('损坏 JSON：load 回落空、原值仍保留、loadError 非 null；合法 save 后恢复且 loadError 归 null', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);

      await writeRaw(db, '{not json');
      final loaded = await s.load();
      expect(loaded.items, isEmpty);
      expect(loaded.hasCash, isFalse);
      expect(loaded.asOf, isNull);
      // 原值（坏文本）不被覆盖
      expect(await rawMeta(db), '{not json');
      final err = await s.loadError();
      expect(err, isNotNull);
      expect(err, contains('现金配置已损坏'));

      // 合法保存覆盖恢复
      await s.save(CashSettings(asOf: '2026-12-31', items: [_item('活期存款', amount: 50000)]));
      expect(await s.loadError(), isNull);
      final after = await s.load();
      expect(after.items.length, 1);
      expect(after.items.single.label, '活期存款');
      expect(after.items.single.amount, 50000);
      expect(await s.loadError(), isNull);
      expect(await rawMeta(db), isNot('{not json'));
    });

    test('顶层非对象（数组 / 数字 / 字符串）与空串同样回落空设置且不覆盖原值', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);

      for (final raw in ['[1,2]', '42', '"text"']) {
        await writeRaw(db, raw);
        final loaded = await s.load();
        expect(loaded.items, isEmpty, reason: raw);
        expect(await rawMeta(db), raw, reason: raw);
        expect(await s.loadError(), isNotNull, reason: raw);
      }

      // 空串：视为未配置，不算损坏
      await writeRaw(db, '   ');
      final blank = await s.load();
      expect(blank.items, isEmpty);
      expect(await s.loadError(), isNull);
      expect(await rawMeta(db), '   ');
    });

    test('字段类型异常时 load 不崩溃：金额坏了回落 NaN 但 items 仍可读，原值不被覆盖', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);

      const raw = '{"version":"x","asOf":123,"items":[{"id":"a","label":null,"kind":true,"amount":"abc"}],"note":5}';
      await writeRaw(db, raw);
      final loaded = await s.load();
      expect(loaded.items.length, 1);
      expect(loaded.items.single.amount.isNaN, isTrue);
      expect(loaded.items.single.kind, CashKind.other);
      expect(await rawMeta(db), raw);
    });

    test('注入时钟固定 2027-01-02：今天通过、明天抛错；时钟固定 2026-12-31：2027-01-01 被拒', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db, clock: () => DateTime(2027, 1, 2, 23, 59));

      final today = await s.save(CashSettings(asOf: '2027-01-02', items: [_item('活期存款', amount: 1000)]));
      expect(today.asOf, '2027-01-02');
      expect(today.updatedAt, DateTime(2027, 1, 2, 23, 59).toIso8601String());

      await expectLater(
        () => s.save(CashSettings(asOf: '2027-01-03', items: [_item('活期存款', amount: 1000)])),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', '现金数据日期不能晚于今天')),
      );

      // 跨年边界：今天 = 2026-12-31 时，2027-01-01 也不允许
      final db2 = AppDatabase.memory();
      addTearDown(db2.close);
      final s2 = svc(db2, clock: () => DateTime(2026, 12, 31, 8));
      await expectLater(
        () => s2.save(CashSettings(asOf: '2027-01-01', items: [_item('活期存款', amount: 1000)])),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', '现金数据日期不能晚于今天')),
      );
      expect(await rawMeta(db2), isNull);

      final ok = await s2.save(CashSettings(asOf: '2026-12-31', items: [_item('活期存款', amount: 1000)]));
      expect(ok.asOf, '2026-12-31');
      expect(ok.updatedAt, DateTime(2026, 12, 31, 8).toIso8601String());
    });

    test('两次保存以最后一次为准（覆盖写，不产生多条 app_meta）', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final s = svc(db);

      await s.save(CashSettings(asOf: '2026-12-30', items: [_item('活期存款', amount: 1000)]));
      await s.save(CashSettings(asOf: '2026-12-31', items: [_item('货币基金', kind: CashKind.moneyFund, amount: 2000)]));

      final count = await db.customSelect(
        'SELECT COUNT(*) AS c FROM app_meta WHERE key = ?',
        variables: [Variable<String>(CashSettings.metaKey)],
      ).get();
      expect(count.first.data['c'], 1);

      final loaded = await s.load();
      expect(loaded.asOf, '2026-12-31');
      expect(loaded.items.single.label, '货币基金');
      expect(loaded.items.single.amount, 2000);
    });
  });
}
