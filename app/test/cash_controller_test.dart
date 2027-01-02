// v0.10-cash-position 任务 2.1：AppController 的现金设置读取 / 保存。
//
// 断言：
//   1) 保存成功写 app_meta、revision++、notifyListeners、返回 toast 文案；
//   2) 不调用 _run / _runJob（不触发同步、导入、计算或备份），不置 busy、不产生收据；
//   3) 校验失败抛中文 ArgumentError，不改原配置、不增 revision、不通知；
//   4) 空明细保存等同清空 → 「已清除现金设置」。

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';

CashSettings _cash(double amount, {String asOf = '2026-12-25'}) => CashSettings(
      asOf: asOf,
      items: [
        CashItem(id: 'cash-test01', label: '活期存款', kind: CashKind.bank, amount: amount),
      ],
    );

void main() {
  late AppDatabase db;
  late AppController c;
  late List<String> jobs;
  late int notified;

  setUp(() async {
    db = AppDatabase.memory();
    c = AppController(db);
    c.cashClock = () => DateTime(2026, 12, 25, 10, 30);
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

  test('未配置时 loadCashSettings 返回空设置', () async {
    final s = await c.loadCashSettings();
    expect(s.hasCash, isFalse);
    expect(s.items, isEmpty);
    expect(s.totalAmount, 0);
  });

  test('保存成功：写 app_meta、revision++、notifyListeners、toast 文案', () async {
    final rev0 = c.revision;
    final notifications0 = notified;

    final msg = await c.saveCashSettings(_cash(30000.5));

    expect(msg, '已保存现金余额 ¥30,000.50（截至 2026-12-25）');
    expect(c.revision, rev0 + 1);
    expect(notified, greaterThan(notifications0));
    expect(c.message, isNull, reason: '轻量保存不写状态条 message');
    expect(c.messageIsError, isFalse);
    expect(c.busy, isFalse);
    expect(c.lastReceipt, isNull);

    final back = await c.loadCashSettings();
    expect(back.hasCash, isTrue);
    expect(back.asOf, '2026-12-25');
    expect(back.totalAmount, closeTo(30000.5, 1e-9));
    expect(back.items.single.label, '活期存款');
    expect(back.items.single.kind, CashKind.bank);

    // app_meta 中确实有 portfolio.cash，且 version=1 / updatedAt 已写入。
    final rows = await db
        .customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.cash'").get();
    expect(rows, hasLength(1));
    final decoded = CashSettings.tryDecode(rows.first.data['value'] as String?)!;
    expect(decoded.version, kCashSettingsVersion);
    expect(decoded.updatedAt, isNotNull);

    expect(jobs, isEmpty, reason: '不触发任何后台任务 / 同步 / 计算 / 备份');
  });

  test('不改变 busy 状态，也不跑 job', () async {
    expect(c.busy, isFalse);
    await c.saveCashSettings(_cash(1000));
    expect(c.busy, isFalse);
    expect(c.busyLabel, isNull);
    expect(jobs, isEmpty);
  });

  test('校验失败：抛中文 ArgumentError、不改原配置、不增 revision、不通知', () async {
    await c.saveCashSettings(_cash(5000));
    final rev = c.revision;
    final n = notified;

    // 日期晚于注入的「今天」2026-12-25 → 校验失败。
    await expectLater(
      () => c.saveCashSettings(_cash(9999, asOf: '2026-12-26')),
      throwsA(
        isA<ArgumentError>().having((e) => e.message, 'message', contains('现金数据日期不能晚于今天')),
      ),
    );

    expect(c.revision, rev);
    expect(notified, n);
    final back = await c.loadCashSettings();
    expect(back.totalAmount, closeTo(5000, 1e-9));
    expect(back.asOf, '2026-12-25');
    expect(jobs, isEmpty);
  });

  test('负金额 / 空名 / 重名 → 中文错误且不写库', () async {
    await expectLater(
      () => c.saveCashSettings(const CashSettings(asOf: '2026-12-25', items: [
        CashItem(id: 'a', label: '活期', kind: CashKind.bank, amount: -1),
      ])),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('第 1 条现金明细的金额'))),
    );
    await expectLater(
      () => c.saveCashSettings(const CashSettings(asOf: '2026-12-25', items: [
        CashItem(id: 'a', label: '  ', kind: CashKind.bank, amount: 1),
      ])),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('名称不能为空'))),
    );
    await expectLater(
      () => c.saveCashSettings(const CashSettings(asOf: '2026-12-25', items: [
        CashItem(id: 'a', label: '活期', kind: CashKind.bank, amount: 1),
        CashItem(id: 'b', label: '活期', kind: CashKind.cash, amount: 2),
      ])),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('名称重复'))),
    );
    expect((await c.loadCashSettings()).hasCash, isFalse);
  });

  test('空明细保存等同清空：toast「已清除现金设置」、键被删除', () async {
    await c.saveCashSettings(_cash(8000));
    final rev = c.revision;

    final msg = await c.saveCashSettings(const CashSettings());

    expect(msg, '已清除现金设置');
    expect(c.revision, rev + 1);
    final rows = await db
        .customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.cash'").get();
    expect(rows, isEmpty);
    expect((await c.loadCashSettings()).hasCash, isFalse);
    expect(jobs, isEmpty);
  });

  test('坏 JSON 时 loadCashSettings 回落空设置且不覆盖原值', () async {
    await db.customStatement(
      'INSERT INTO app_meta (key, value) VALUES (?, ?)',
      [CashSettings.metaKey, '{bad json'],
    );
    final s = await c.loadCashSettings();
    expect(s.hasCash, isFalse);
    final rows = await db
        .customSelect("SELECT value FROM app_meta WHERE key = 'portfolio.cash'").get();
    expect(rows.first.data['value'], '{bad json');

    // 随后合法保存会覆盖坏值。
    await c.saveCashSettings(_cash(1200));
    expect((await c.loadCashSettings()).totalAmount, closeTo(1200, 1e-9));
  });

  test('组合快照同步反映现金派生值（revision 增后可重读）', () async {
    // 合成夹具：一只股票、一手持仓与行情（与 portfolio_page_test 同构，金额均为合成值）。
    await db.customStatement(
        'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_name, is_active, is_invested) '
        "VALUES ('600001', '甲股', '股票', '场内', NULL, 1, 1)");
    await db.customStatement(
        "INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '600001')");
    await db.customStatement(
        'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) '
        "VALUES (1, '2026-12-25', 1000, 20000, 21000)");
    await db.customStatement(
        'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
        "VALUES ('600001', '2026-12-25', 21, 21, 21, 21, 21, 21, 1)");

    final before = (await c.portfolio.load()).snapshot;
    expect(before.marketValue, closeTo(21000, 1e-9));
    expect(before.hasCash, isFalse);
    expect(before.totalAssets, isNull);
    expect(before.positionRatio, isNull);
    expect(before.cashRatio, isNull);

    await c.saveCashSettings(_cash(9000));
    final after = (await c.portfolio.load()).snapshot;
    expect(after.hasCash, isTrue);
    expect(after.cashBalance, closeTo(9000, 1e-9));
    expect(after.totalAssets, closeTo(30000, 1e-9));
    expect(after.positionRatio, closeTo(0.7, 1e-9));
    expect(after.cashRatio, closeTo(0.3, 1e-9));
    expect(after.cashAsOf, '2026-12-25');
    expect(after.marketValue, closeTo(21000, 1e-9));

    // 清空后回到基线。
    await c.saveCashSettings(const CashSettings());
    final cleared = (await c.portfolio.load()).snapshot;
    expect(cleared.hasCash, isFalse);
    expect(cleared.totalAssets, isNull);
    expect(cleared.marketValue, closeTo(21000, 1e-9));
  });
}
