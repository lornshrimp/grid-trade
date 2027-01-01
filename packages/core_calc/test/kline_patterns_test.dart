import 'package:core_calc/core_calc.dart';
import 'package:test/test.dart';

void main() {
  test('K 线形态：十字星与看涨吞没可识别', () {
    final bars = <PriceBar>[
      PriceBar(date: '2026-01-01', open: 10, high: 10.5, low: 9.5, close: 9.7, volume: 1000),
      PriceBar(date: '2026-01-02', open: 9.6, high: 10.4, low: 9.4, close: 10.3, volume: 1500),
      PriceBar(date: '2026-01-03', open: 10.3, high: 10.6, low: 10.0, close: 10.3, volume: 800),
    ];
    final p = KlinePatternEngine.recognize(bars);
    expect(p.length, 3);
    expect(p[1], contains('看涨吞没'));
    expect(p[2], contains('十字星'));
    for (final names in p) {
      for (final n in names) {
        expect(KlinePatternEngine.patternNames, contains(n));
      }
    }
  });

  test('IndicatorEngine 填充 klinePatterns，且 12 形态名称齐全', () {
    expect(KlinePatternEngine.patternNames.length, 12);
    final bars = <PriceBar>[
      for (var i = 0; i < 30; i++)
        PriceBar(
          date: '2026-01-${(i + 1).toString().padLeft(2, '0')}',
          open: 10 + i * 0.1,
          high: 10.4 + i * 0.1,
          low: 9.8 + i * 0.1,
          close: 10.2 + i * 0.1,
          volume: 1000,
        ),
    ];
    final rows = IndicatorEngine.compute(bars);
    expect(rows.length, 30);
    expect(rows.every((r) => r.klinePatterns.every((n) => KlinePatternEngine.patternNames.contains(n))), isTrue);
  });
}