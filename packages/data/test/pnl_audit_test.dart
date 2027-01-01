// v0.9.1 口径自检测试：A 现金流恒等式 vs B 账本清仓收益 + 股息净额。
import 'package:data/data.dart';
import 'package:test/test.dart';

Future<void> _instrument(AppDatabase db, String code, String name) => db.customStatement(
      'INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) '
      "VALUES (?, ?, '股票', '场内', 1, 1)",
      [code, name],
    );

Future<void> _account(AppDatabase db, int id, String code) => db.customStatement(
      "INSERT INTO dim_accounts (id, holder, channel, code) VALUES (?, '我', '示例券商', ?)",
      [id, code],
    );

var _seq = 0;

Future<void> _trade(
  AppDatabase db, {
  required String date,
  required String code,
  required String cls,
  required double qty,
  required double amount,
}) {
  _seq++;
  return db.customStatement(
    'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key) VALUES (?, ?, ?, ?, ?, ?)',
    [code, date, cls, qty, amount, 'k-$_seq-$date-$code-$cls'],
  );
}

Future<void> _pos(
  AppDatabase db, {
  required int account,
  required String date,
  required double qty,
  required double cost,
  required double? balance,
  double? sellProfit,
}) =>
    db.customStatement(
      'INSERT INTO fact_position_daily '
      '(account_id, date, holding_qty, invest_cost, balance, sell_profit) VALUES (?, ?, ?, ?, ?, ?)',
      [account, date, qty, cost, balance, sellProfit],
    );

void main() {
  test('两条路径一致：买入→部分卖出→清仓→股息→红利税→再买入（consistent）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _instrument(db, '600001', '甲股');
    await _instrument(db, '601001', '丙股');
    await _account(db, 1, '600001');
    await _account(db, 2, '601001');

    await _trade(db, date: '2026-01-05', code: '600001', cls: 'buy', qty: 1000, amount: -10000);
    await _trade(db, date: '2026-01-10', code: '600001', cls: 'sell', qty: 400, amount: 4800);
    await _trade(db, date: '2026-01-15', code: '600001', cls: 'sell', qty: 600, amount: 6600);
    await _trade(db, date: '2026-01-20', code: '600001', cls: 'cashDividend', qty: 0, amount: 150);
    await _trade(db, date: '2026-01-20', code: '600001', cls: 'dividendTax', qty: 0, amount: -30);
    await _trade(db, date: '2026-01-25', code: '601001', cls: 'buy', qty: 500, amount: -7500);

    // 账本：01-10 部分卖出收益 800；01-15 清仓收益 600；01-25 新仓（无 sell_profit 行）
    await _pos(db, account: 1, date: '2026-01-10', qty: 600, cost: 6000, balance: 6900, sellProfit: 800);
    await _pos(db, account: 1, date: '2026-01-15', qty: 0, cost: 0, balance: 0, sellProfit: 600);
    await _pos(db, account: 2, date: '2026-01-25', qty: 500, cost: 7500, balance: 8000);

    final q = PortfolioQueries(db);
    final a = await q.pnlAudit();

    expect(a.asOf, '2026-01-25');
    // Σ amount = −10000 + 4800 + 6600 + 150 − 30 − 7500 = −5980
    expect(a.totalPnlIdentity, closeTo(8000 - 5980, 1e-6)); // A1 = 2020
    expect(a.realizedIdentity, closeTo(7500 - 5980, 1e-6)); // A2 = 1520
    expect(a.sellProfitSum, closeTo(1400, 1e-6)); // B1
    expect(a.sellProfitRows, 2);
    expect(a.sellProfitFirstDate, '2026-01-10');
    expect(a.sellProfitLastDate, '2026-01-15');
    expect(a.dividendNet, closeTo(120, 1e-6)); // B2 = 150 − 30
    expect(a.realizedLedger, closeTo(1520, 1e-6)); // B
    expect(a.diff, closeTo(0, 1e-6));
    expect(a.conclusion, PnlAuditConclusion.consistent);
    expect(a.reasons, isEmpty);
    expect(a.isConsistent, isTrue);
    expect(a.hasGap, isFalse);

    // 与组合快照的显示口径互相印证：A2 == 已实现+分红
    final s = await q.snapshot();
    expect(s.realizedAndDividend, closeTo(a.realizedIdentity!, 1e-6));

    // 指定历史截止日：01-10 只到部分卖出（A2 = 6000 − 5200 = 800，B = 800）
    final mid = await q.pnlAudit(asOf: '2026-01-10');
    expect(mid.asOf, '2026-01-10');
    expect(mid.realizedIdentity, closeTo(800, 1e-6));
    expect(mid.realizedLedger, closeTo(800, 1e-6));
    expect(mid.conclusion, PnlAuditConclusion.consistent);
  });

  test('有差额且账本无非零售出收益：原因列股息净额 + 无收益记录（differs）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _instrument(db, '600001', '甲股');
    await _account(db, 1, '600001');

    await _trade(db, date: '2026-02-02', code: '600001', cls: 'buy', qty: 1000, amount: -10000);
    await _trade(db, date: '2026-02-05', code: '600001', cls: 'sell', qty: 500, amount: 5500);
    await _trade(db, date: '2026-02-10', code: '600001', cls: 'cashDividend', qty: 0, amount: 200);
    await _pos(db, account: 1, date: '2026-02-10', qty: 500, cost: 5000, balance: 5200);

    final a = await PortfolioQueries(db).pnlAudit();
    // Σ amount = −10000 + 5500 + 200 = −4300
    expect(a.realizedIdentity, closeTo(5000 - 4300, 1e-6)); // 700
    expect(a.sellProfitSum, 0);
    expect(a.sellProfitRows, 0);
    expect(a.sellProfitFirstDate, isNull);
    expect(a.dividendNet, closeTo(200, 1e-6));
    expect(a.realizedLedger, closeTo(200, 1e-6));
    expect(a.diff, closeTo(500, 1e-6));
    expect(a.conclusion, PnlAuditConclusion.differs);
    expect(a.hasGap, isTrue);
    expect(a.reasons.length, 2);
    expect(a.reasons[0], contains('含股息/红利税净额'));
    expect(a.reasons[0], contains('¥200.00'));
    expect(a.reasons[1], contains('账本没有非零售出收益记录'));
  });

  test('有差额且收益记录晚于最早流水日：原因列出收益记录起点（differs）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _instrument(db, '600001', '甲股');
    await _account(db, 1, '600001');

    await _trade(db, date: '2026-03-01', code: '600001', cls: 'buy', qty: 1000, amount: -10000);
    await _trade(db, date: '2026-03-10', code: '600001', cls: 'sell', qty: 500, amount: 5400);
    await _trade(db, date: '2026-03-15', code: '600001', cls: 'buy', qty: 500, amount: -2800);
    await _pos(db, account: 1, date: '2026-03-15', qty: 1000, cost: 7800, balance: 8200, sellProfit: 350);

    final a = await PortfolioQueries(db).pnlAudit();
    // Σ amount = −10000 + 5400 − 2800 = −7400 → A2 = 7800 − 7400 = 400；B = 350
    expect(a.realizedIdentity, closeTo(400, 1e-6));
    expect(a.sellProfitRows, 1);
    expect(a.sellProfitFirstDate, '2026-03-15');
    expect(a.realizedLedger, closeTo(350, 1e-6));
    expect(a.diff, closeTo(50, 1e-6));
    expect(a.conclusion, PnlAuditConclusion.differs);
    expect(a.reasons.length, 1);
    expect(a.reasons.single, '清仓收益记录从 2026-03-15 起，早于此的清仓周期未覆盖');
  });

  test('有差额但收益记录与最早流水同日：仅给「送转/拆分或成本重置」兜底原因', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _instrument(db, '600001', '甲股');
    await _account(db, 1, '600001');

    await _trade(db, date: '2026-04-01', code: '600001', cls: 'buy', qty: 1000, amount: -10000);
    await _trade(db, date: '2026-04-01', code: '600001', cls: 'sell', qty: 500, amount: 5500);
    await _pos(db, account: 1, date: '2026-04-01', qty: 500, cost: 5000, balance: 5200, sellProfit: 300);

    final a = await PortfolioQueries(db).pnlAudit();
    expect(a.realizedIdentity, closeTo(500, 1e-6));
    expect(a.realizedLedger, closeTo(300, 1e-6));
    expect(a.diff, closeTo(200, 1e-6));
    expect(a.conclusion, PnlAuditConclusion.differs);
    expect(a.reasons.single, '差额 ¥200.00 可能来自送转/拆分或成本重置口径');
  });

  test('数据不足：空库 / 有流水无持仓 / 有持仓无流水（insufficient，不抛异常）', () async {
    final empty = AppDatabase.memory();
    addTearDown(empty.close);
    final e = await PortfolioQueries(empty).pnlAudit();
    expect(e.conclusion, PnlAuditConclusion.insufficient);
    expect(e.asOf, '');
    expect(e.totalPnlIdentity, isNull);
    expect(e.realizedIdentity, isNull);
    expect(e.realizedLedger, isNull);
    expect(e.diff, isNull);
    expect(e.reasons, isNotEmpty);
    expect(e.conclusion.label, '数据不足');

    // 有流水、没有持仓记录
    final tradesOnly = AppDatabase.memory();
    addTearDown(tradesOnly.close);
    await _instrument(tradesOnly, '600001', '甲股');
    await _trade(tradesOnly, date: '2026-05-06', code: '600001', cls: 'buy', qty: 100, amount: -1000);
    final t = await PortfolioQueries(tradesOnly).pnlAudit();
    expect(t.conclusion, PnlAuditConclusion.insufficient);
    expect(t.totalPnlIdentity, isNull);

    // 有持仓、没有任何流水
    final posOnly = AppDatabase.memory();
    addTearDown(posOnly.close);
    await _instrument(posOnly, '600001', '甲股');
    await _account(posOnly, 1, '600001');
    await _pos(posOnly, account: 1, date: '2026-05-06', qty: 100, cost: 1000, balance: 1100);
    final p = await PortfolioQueries(posOnly).pnlAudit();
    expect(p.conclusion, PnlAuditConclusion.insufficient);
    expect(p.asOf, '2026-05-06');
    expect(p.diff, isNull);
    expect(p.reasons.single, contains('交易流水'));
  });

  test('原因清单纯函数：股息 + 无收益记录时不再追加兜底；金额格式带千分位', () {
    final reasons = buildPnlAuditReasons(
      diff: 12345.6,
      dividendNet: 1234.5,
      sellProfitRows: 0,
      sellProfitFirstDate: null,
      firstTradeDate: '2020-01-02',
    );
    expect(reasons.length, 2);
    expect(reasons[0], contains('¥1,234.50'));
    expect(reasons[1], contains('没有非零售出收益记录'));
    expect(formatPnlAuditMoney(-1234567.891), '-¥1,234,567.89');
    expect(formatPnlAuditMoney(0), '¥0.00');
  });
}
