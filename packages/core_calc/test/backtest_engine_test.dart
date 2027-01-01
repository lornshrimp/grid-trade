import 'dart:math' as math;

import 'package:core_calc/core_calc.dart';
import 'package:test/test.dart';

List<String> _dates(int n) {
  final out = <String>[];
  var d = DateTime(2023, 1, 1);
  while (out.length < n) {
    if (d.weekday <= 5) {
      out.add('${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
    }
    d = d.add(const Duration(days: 1));
  }
  return out;
}

List<PriceBar> _bars(List<String> dates, double Function(int i) price) {
  return [
    for (var i = 0; i < dates.length; i++)
      () {
        final c = price(i);
        final o = i == 0 ? c : price(i - 1);
        return PriceBar(
          date: dates[i],
          open: o,
          high: math.max(o, c) * 1.01,
          low: math.min(o, c) * 0.99,
          close: c,
          volume: 1000000,
        );
      }(),
  ];
}

BacktestRequest _request({BacktestFillPrice fill = BacktestFillPrice.nextOpen, BacktestAnchor anchor = BacktestAnchor.lastFill}) {
  final dates = _dates(620);
  // 前 540 天缓慢下行，后 80 天震荡反弹，便于触发建底仓与网格交易。
  double px(int i) {
    if (i < 540) return 30 - i * 0.04;
    return 8.4 + 2.2 * math.sin((i - 540) / 6.0);
  }

  final bars = _bars(dates, px);
  const code = '510300';
  final ins = InstrumentInfo(
    investIdx: code,
    code: code,
    name: '测试ETF',
    type: '基金',
    way: '场内',
    indexIdx: code,
    refRatio: 0.8,
    isInvest: true,
  );
  final vals = ValuationStore();
  for (final d in dates) {
    vals.add(code, ValuationRecord(date: d, lowRate: 0.9, pePbPct: 0.2, prosperity: 60));
  }
  vals.seal();
  final cfg = BacktestConfig(
    startDate: dates[560],
    endDate: dates.last,
    codes: const [code],
    initialCapital: 200000,
    fillPrice: fill,
    anchor: anchor,
  );
  return BacktestRequest(
    config: cfg,
    calendar: dates,
    instruments: {code: ins},
    barsByCode: {code: bars},
    valuations: vals,
  );
}

void main() {
  test('回测引擎：权益点数=区间交易日数、现金不为负、整手成交、统计自洽', () {
    final req = _request();
    final res = BacktestEngine.run(req);
    final dates = req.calendar;
    final start = dates.indexOf(req.config.startDate);
    final end = dates.indexOf(req.config.endDate);
    expect(res.equity.length, end - start + 1);
    expect(res.equity.first.date, req.config.startDate);
    expect(res.equity.last.date, req.config.endDate);
    expect(res.stats.tradeCount, res.trades.length);
    expect(res.stats.endEquity, closeTo(res.equity.last.equity, 1e-6));
    expect(res.stats.totalReturn, closeTo(res.stats.endEquity / 200000 - 1, 1e-9));
    expect(res.stats.maxDrawdown, greaterThanOrEqualTo(0));
    expect(res.stats.benchmarkAvailable, isTrue);
    for (final t in res.trades) {
      expect(t.cashAfter, greaterThanOrEqualTo(-1e-6));
      expect(t.qty % 100, 0);
      expect(t.amount, closeTo(t.price * t.qty, 1e-6));
    }
    // 合成行情下应能触发至少一笔交易（建底仓或网格）
    expect(res.trades, isNotEmpty);
  });

  test('配置校验与取消异常', () {
    final req = _request();
    expect(
      () => BacktestConfig(startDate: '2026-01-02', endDate: '2026-01-01', codes: const ['510300']).validate(availableCodes: {'510300'}),
      throwsA(isA<BacktestConfigException>()),
    );
    expect(
      () => BacktestConfig(startDate: '2026-01-01', endDate: '2026-01-05', codes: const ['999999']).validate(availableCodes: {'510300'}),
      throwsA(isA<BacktestConfigException>()),
    );
    expect(
      () => BacktestEngine.run(req, isCancelled: () => true),
      throwsA(isA<BacktestCancelledException>()),
    );
  });

  test('当日收盘成交与上次建议收盘价锚点模式可运行', () {
    final req = _request(fill: BacktestFillPrice.close, anchor: BacktestAnchor.lastAdviceClose);
    final res = BacktestEngine.run(req);
    expect(res.equity, isNotEmpty);
    expect(res.stats.endEquity.isFinite, isTrue);
    for (final t in res.trades) {
      expect(t.cashAfter, greaterThanOrEqualTo(-1e-6));
    }
  });
}