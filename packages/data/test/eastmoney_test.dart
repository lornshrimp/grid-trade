import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('secId 市场前缀规则', () {
    expect(EastMoneyProvider.secId('510300'), '1.510300'); // 沪 ETF
    expect(EastMoneyProvider.secId('600036'), '1.600036'); // 沪股票
    expect(EastMoneyProvider.secId('688981'), '1.688981'); // 科创板
    expect(EastMoneyProvider.secId('000001'), '0.000001'); // 深股票
    expect(EastMoneyProvider.secId('300750'), '0.300750'); // 创业板
    expect(EastMoneyProvider.secId('159915'), '0.159915'); // 深 ETF
    expect(EastMoneyProvider.secId('161725'), '0.161725'); // 深 LOF
    expect(EastMoneyProvider.secId('830799'), '0.830799'); // 北交所
    expect(EastMoneyProvider.secId('920002'), '0.920002'); // 北交所新代码
    expect(EastMoneyProvider.secId('000300', isIndex: true), '1.000300'); // 沪深300
    expect(EastMoneyProvider.secId('399006', isIndex: true), '0.399006'); // 创业板指
    expect(EastMoneyProvider.secId('1.510300'), '1.510300'); // 已带前缀
  });

  test('deriveAdjFactors：由减法前复权价差反推复权因子', () {
    RawBar bar(String d, double c) => RawBar(
          code: 'X',
          date: d,
          open: c,
          high: c,
          low: c,
          close: c,
          preClose: c,
          changePct: 0,
          volume: 0,
          amount: 0,
          turnover: 0,
          amplitude: 0,
        );
    // 第 3 天 10 送 10（价格腰斩）：raw 10→5，qfq 全程 5 不变
    final raw = [bar('2024-01-02', 10), bar('2024-01-03', 10), bar('2024-01-04', 5), bar('2024-01-05', 5.5)];
    final qfq = [bar('2024-01-02', 5), bar('2024-01-03', 5), bar('2024-01-04', 5), bar('2024-01-05', 5.5)];
    final ev = EastMoneyProvider.deriveAdjFactors('X', raw, qfq);
    expect(ev.length, 1);
    expect(ev.single.exDate, '2024-01-04');
    expect(ev.single.factor, closeTo(0.5, 1e-9));
  });

  test('deriveAdjFactors：非减法（乘积型/涨跌幅复权）序列的噪声被识别，不产出虚假事件', () {
    RawBar bar(String d, double c) => RawBar(
          code: 'Y', date: d, open: c, high: c, low: c, close: c,
          preClose: c, changePct: 0, volume: 0, amount: 0, turnover: 0, amplitude: 0,
        );
    final raw = <RawBar>[];
    final qfq = <RawBar>[];
    for (var i = 0; i < 20; i++) {
      final c = 5 + (i % 4) * 0.03;
      final d = '2024-03-${(i + 1).toString().padLeft(2, '0')}';
      raw.add(bar(d, double.parse(c.toStringAsFixed(3))));
      // 乘性复权：比例 ≈ 0.8，按日有取整抖动
      qfq.add(bar(d, double.parse((c * (0.80 + (i % 3) * 0.002)).toStringAsFixed(3))));
    }
    final ev = EastMoneyProvider.deriveAdjFactors('Y', raw, qfq);
    expect(ev, isEmpty);
  });
  test('实盘冒烟（LIVE_MARKET=1 时才跑）：拉取 510300 日线、复权因子、交易日历并入内存库', () async {
    if (Platform.environment['LIVE_MARKET'] != '1') {
      markTestSkipped('设置 LIVE_MARKET=1 开启实盘测试');
      return;
    }
    final provider = EastMoneyProvider();
    addTearDown(provider.close);
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final sync = MarketSyncService(db, provider);

    final s = await sync.syncSymbol('510300');
    // ignore: avoid_print
    print('510300: ${s.toString()}');
    expect(s.ok, isTrue, reason: s.message);
    expect(s.barsWritten, greaterThan(1000));
    // 前复权管线：首次为基准，数量与 raw 一致
    expect(s.qfqOutcome, QfqSyncOutcome.baseline);
    expect(s.qfqRows, s.barsWritten);
    expect(await db.factQuoteAdj.count().getSingle(), s.qfqRows);
    // 基金除息由减法前复权价差反推：沪深300ETF 在 2025-06-18、2026-01-19 两次分红
    expect(s.adjEvents, inInclusiveRange(10, 20));
    final rawCount = await db.factQuoteRaw.count().getSingle();
    expect(rawCount, s.barsWritten);
    final adjRows = await db.select(db.factAdjFactors).get();
    // ignore: avoid_print
    print('510300 复权因子: ${adjRows.map((a) => '${a.exDate}:${a.factor.toStringAsFixed(4)}').join(', ')}');
    expect(adjRows.any((a) => a.exDate == '2025-06-18'), isTrue);
    expect(adjRows.any((a) => a.exDate == '2026-01-19'), isTrue);
    final exRows = await (db.select(db.factAdjFactors)..where((t) => t.code.equals('510300') & t.exDate.equals('2026-01-19'))).get();
    expect(exRows.single.cashDiv, closeTo(0.123, 0.01));

    // 增量：再跑一次只抓水位日之后（含水位日 1 天回溯）
    final s2 = await db.factQuoteRaw.count().getSingle() == 0 ? s : await sync.syncSymbol('510300');
    // ignore: avoid_print
    print('510300 增量: barsFetched=${s2.barsFetched} written=${s2.barsWritten}');
    expect(await db.factQuoteRaw.count().getSingle(), rawCount, reason: '增量同步不应产生重复行');
    // 同日重复同步：qfq 指纹一致 → unchanged，不触发重算
    expect(s2.qfqOutcome, QfqSyncOutcome.unchanged);
    expect(await db.factQuoteAdj.count().getSingle(), s.qfqRows);
    final queued = await db.select(db.recalcQueue).get();
    expect(queued, isEmpty, reason: '无复权变化不应入队重算');

    final cal = await sync.syncCalendar(year: 2026);
    // ignore: avoid_print
    print('2026 交易日数=$cal');
    // 2026 年 A 股交易日约 240±5 天
    expect(cal, inInclusiveRange(230, 250));

    final idx = await sync.syncSymbol('000300', isIndex: true, fetchAdj: false);
    // ignore: avoid_print
    print('000300 指数: ${idx.toString()}');
    expect(idx.ok, isTrue, reason: idx.message);
    expect(idx.barsWritten, greaterThan(1000));

    // 股票：东财 F10 分红送配 → 精确因子（招商银行 600036 每年分红）
    final stock = await sync.syncSymbol('600036', start: DateTime(2020, 1, 1));
    // ignore: avoid_print
    print('600036: ${stock.toString()}');
    expect(stock.ok, isTrue, reason: stock.message);
    final stockAdj = await (db.select(db.factAdjFactors)..where((t) => t.code.equals('600036'))).get();
    // ignore: avoid_print
    print('600036 复权因子(${stockAdj.length}): ${stockAdj.take(5).map((a) => '${a.exDate}:f=${a.factor.toStringAsFixed(4)}/每10股派${(a.cashDiv * 10).toStringAsFixed(2)}').join(', ')}');
    expect(stockAdj.length, greaterThanOrEqualTo(4));
    expect(stockAdj.every((a) => a.factor > 0.3 && a.factor <= 1.0001), isTrue);
    // ignore: avoid_print
    print('600036 最小因子: ${stockAdj.map((a) => a.factor).reduce((a, b) => a < b ? a : b).toStringAsFixed(4)}');
    expect(stockAdj.any((a) => a.cashDiv > 0), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('实盘冒烟（LIVE_MARKET=1 时才跑）：标的搜索建议接口', () async {
    if (Platform.environment['LIVE_MARKET'] != '1') {
      markTestSkipped('设置 LIVE_MARKET=1 开启实盘测试');
      return;
    }
    final provider = EastMoneyProvider();
    addTearDown(provider.close);
    final byName = await provider.searchSymbols('沪深300');
    // ignore: avoid_print
    print('搜索 沪深300: ${byName.take(6).map((s) => '${s.code}/${s.name}/${s.classify}/${s.securityTypeName}').join(', ')}');
    expect(byName.any((s) => s.code == '510300' && s.isOnExchange && s.investType == '基金'), isTrue);
    expect(byName.any((s) => s.code == '000300' && s.classify == 'Index' && !s.isOnExchange), isTrue);

    final byCode = await provider.searchSymbols('600519');
    // ignore: avoid_print
    print('搜索 600519: ${byCode.map((s) => '${s.code}/${s.name}/${s.classify}').join(', ')}');
    expect(byCode.any((s) => s.code == '600519' && s.isOnExchange && s.investType == '股票'), isTrue);

    // 科创板（classify=23）也属于场内 A 股
    final star = await provider.searchSymbols('688981');
    expect(star.any((s) => s.code == '688981' && s.isOnExchange && s.investType == '股票'), isTrue);

    final byPinyin = await provider.searchSymbols('gzmt');
    expect(byPinyin.any((s) => s.code == '600519'), isTrue);

    // 场外基金需被 isOnExchange 过滤掉
    final otc = await provider.searchSymbols('华夏上证50');
    expect(otc.any((s) => s.classify == 'OTCFUND' && !s.isOnExchange), isTrue);
  });
}