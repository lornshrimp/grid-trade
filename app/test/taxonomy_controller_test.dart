// v0.9.2 任务 2.1：AppController 的分类与目标读取 / 保存（loadTaxonomy / saveTaxonomy）。
//
// 断言：
//   1) 未配置时 loadTaxonomy 返回空设置（tolerancePp=5.0）；
//   2) 保存成功写 app_meta['portfolio.taxonomy']、revision++、notifyListeners、返回 toast 文案
//      「已保存 N 个标签、M 只已归类」（M = 落库归属条数）；
//   3) 不调用 _run / _runJob（不触发同步、导入、计算或备份），不置 busy、不产生收据、不写 message；
//   4) 校验失败抛中文 ArgumentError，不改原配置、不增 revision、不通知；
//   5) 悬空归属被清理且不计入文案、坏 JSON 回落且原值不被覆盖。

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';

TaxonomySettings _settings({
  List<TaxonomyTag>? tags,
  Map<String, String>? assignments,
}) =>
    TaxonomySettings(
      tags: tags ??
          const [
            TaxonomyTag(id: 'tag-wide', name: '宽基', targetPct: 40),
            TaxonomyTag(id: 'tag-med', name: '医药', targetPct: 20),
          ],
      assignments: assignments ?? const {'510300': 'tag-wide', '600000': 'tag-med'},
    );

void main() {
  late AppDatabase db;
  late AppController c;
  late List<String> jobs;
  late int notified;

  setUp(() async {
    db = AppDatabase.memory();
    c = AppController(db);
    jobs = <String>[];
    c.debugJobOverride = (kind, full) async {
      jobs.add(kind);
      return 'unexpected';
    };
    notified = 0;
    c.addListener(() => notified++);
  });

  tearDown(() async {
    c.dispose();
    await db.close();
  });

  test('未配置时 loadTaxonomy 返回空设置（tolerancePp 默认 5.0）', () async {
    final s = await c.loadTaxonomy();
    expect(s.tags, isEmpty);
    expect(s.assignments, isEmpty);
    expect(s.hasTargets, isFalse);
    expect(s.tolerancePp, 5.0);
  });

  test('保存成功：写 app_meta、revision++、notifyListeners、toast 文案', () async {
    final rev0 = c.revision;
    final n0 = notified;

    final msg = await c.saveTaxonomy(_settings());

    expect(msg, '已保存 2 个标签、2 只已归类');
    expect(c.revision, rev0 + 1);
    expect(notified, greaterThan(n0));
    expect(c.message, isNull, reason: '轻量保存不写状态条 message');
    expect(c.busy, isFalse);
    expect(c.lastReceipt, isNull);
    expect(jobs, isEmpty, reason: '不触发任何后台任务 / 同步 / 计算 / 备份');

    final back = await c.loadTaxonomy();
    expect(back.tags.length, 2);
    expect(back.tags.first.name, '宽基');
    expect(back.tags.first.targetPct, 40);
    expect(back.assignments, {'510300': 'tag-wide', '600000': 'tag-med'});

    final rows = await db
        .customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.taxonomy'")
        .get();
    expect(rows, hasLength(1));
    final decoded = TaxonomySettings.tryDecode(rows.first.data['value'] as String?)!;
    expect(decoded.version, 1);
  });

  test('连续保存两次：revision 各 +1、jobs 恒空（不触发同步 / 计算 / 备份）', () async {
    final rev0 = c.revision;
    await c.saveTaxonomy(_settings());
    final rev1 = c.revision;
    expect(rev1, rev0 + 1);
    await c.saveTaxonomy(_settings(
      tags: const [TaxonomyTag(id: 'tag-wide', name: '宽基')],
      assignments: const {'510300': 'tag-wide'},
    ));
    expect(c.revision, rev1 + 1);
    expect(jobs, isEmpty);
    expect(c.busy, isFalse);
    expect(c.lastReceipt, isNull);
  });

  test('校验失败：抛中文 ArgumentError、不改原配置、不增 revision、不通知、不写库', () async {
    await c.saveTaxonomy(_settings());
    final rev = c.revision;
    final n = notified;

    await expectLater(
      () => c.saveTaxonomy(const TaxonomySettings(tags: [
        TaxonomyTag(id: 'tag-wide', name: '宽基', targetPct: 60),
        TaxonomyTag(id: 'tag-med', name: '医药', targetPct: 45),
      ])),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('不能超过 100%'))),
    );
    await expectLater(
      () => c.saveTaxonomy(const TaxonomySettings(tags: [
        TaxonomyTag(id: 'tag-a', name: '宽基'),
        TaxonomyTag(id: 'tag-b', name: '宽基'),
      ])),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('标签名称重复'))),
    );
    await expectLater(
      () => c.saveTaxonomy(const TaxonomySettings(tags: [TaxonomyTag(id: 'tag-a', name: '  ')])),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('名称不能为空'))),
    );

    expect(c.revision, rev);
    expect(notified, n);
    expect(jobs, isEmpty);
    final back = await c.loadTaxonomy();
    expect(back.tags.length, 2);
    expect(back.tags.first.targetPct, 40);
    expect(back.assignments, {'510300': 'tag-wide', '600000': 'tag-med'});
  });

  test('悬空归属被清理：保存成功但文案的 M 只计有效归属', () async {
    final msg = await c.saveTaxonomy(_settings(
      assignments: const {'510300': 'tag-wide', '999999': 'tag-gone'},
    ));
    expect(msg, '已保存 2 个标签、1 只已归类');
    final back = await c.loadTaxonomy();
    expect(back.assignments, {'510300': 'tag-wide'});
  });

  test('坏 JSON：loadTaxonomy 回落空设置且原值不被覆盖；合法保存后恢复', () async {
    await db.customStatement(
      "INSERT INTO app_meta (key, value) VALUES ('portfolio.taxonomy', '{bad json')",
    );
    final s = await c.loadTaxonomy();
    expect(s.tags, isEmpty);
    final raw = await db
        .customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.taxonomy'")
        .get();
    expect(raw.first.data['value'], '{bad json');

    final msg = await c.saveTaxonomy(_settings());
    expect(msg, '已保存 2 个标签、2 只已归类');
    expect((await c.loadTaxonomy()).tags.length, 2);
  });

  test('空标签保存：文案「已保存 0 个标签、0 只已归类」，key 保留但 hasTaxonomy 为 false', () async {
    final msg = await c.saveTaxonomy(const TaxonomySettings());
    expect(msg, '已保存 0 个标签、0 只已归类');
    final back = await c.loadTaxonomy();
    expect(back.tags, isEmpty);
    expect(back.hasTargets, isFalse);
  });
}
