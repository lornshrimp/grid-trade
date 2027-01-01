/// K 线形态识别（展示型附加指标，不参与阈值/决策/回测撮合）。
library;

import 'indicators.dart' show PriceBar;

class KlinePatternEngine {
  KlinePatternEngine._();

  static const List<String> patternNames = [
    '十字星',
    '锤子线',
    '上吊线',
    '流星线',
    '倒锤子',
    '看涨吞没',
    '看跌吞没',
    '乌云盖顶',
    '刺透',
    '孕线',
    '启明星',
    '黄昏星',
  ];

  /// 返回与 bars 等长的列表；每个元素为当日确认的形态名称（可能多个）。
  static List<List<String>> recognize(List<PriceBar> bars) {
    final n = bars.length;
    final out = List.generate(n, (_) => <String>[]);
    for (var i = 0; i < n; i++) {
      final b = bars[i];
      final range = b.high - b.low;
      if (range <= 0 || b.open.isNaN || b.close.isNaN) continue;
      final body = (b.close - b.open).abs();
      final upper = b.high - (b.open > b.close ? b.open : b.close);
      final lower = (b.open < b.close ? b.open : b.close) - b.low;
      final bull = b.close >= b.open;

      if (body <= 0.1 * range) out[i].add('十字星');
      if (body <= 0.35 * range && lower >= 2 * body && upper <= 0.25 * range) {
        if (i >= 3 && _trend(bars, i, -1)) {
          out[i].add('锤子线');
        } else if (i >= 3 && _trend(bars, i, 1) && !bull) {
          out[i].add('上吊线');
        }
      }
      if (body <= 0.35 * range && upper >= 2 * body && lower <= 0.25 * range) {
        if (i >= 3 && _trend(bars, i, 1)) {
          out[i].add('流星线');
        } else if (i >= 3 && _trend(bars, i, -1)) {
          out[i].add('倒锤子');
        }
      }
      if (i >= 1) {
        final p = bars[i - 1];
        final prange = p.high - p.low;
        if (prange > 0) {
          final pbody = (p.close - p.open).abs();
          final top = b.open > b.close ? b.open : b.close;
          final bot = b.open > b.close ? b.close : b.open;
          final ptop = p.open > p.close ? p.open : p.close;
          final pbot = p.open > p.close ? p.close : p.open;
          final prevBull = p.close >= p.open;
          if (!prevBull && bull && pbody > 0 && body > 0 && bot <= p.close && top >= p.open) {
            out[i].add('看涨吞没');
          }
          if (prevBull && !bull && pbody > 0 && body > 0 && top >= p.close && bot <= p.open) {
            out[i].add('看跌吞没');
          }
          if (prevBull && !bull) {
            final mid = (p.open + p.close) / 2;
            if (b.open > p.close && b.close < mid && b.close > p.open) out[i].add('乌云盖顶');
          }
          if (!prevBull && bull) {
            final mid = (p.open + p.close) / 2;
            if (b.open < p.close && b.close > mid && b.close < p.open) out[i].add('刺透');
          }
          if (body < pbody && top <= ptop && bot >= pbot) out[i].add('孕线');
        }
      }
      if (i >= 2) {
        final a = bars[i - 2], c = bars[i - 1];
        final ar = a.high - a.low;
        final cr = c.high - c.low;
        if (ar > 0 && cr > 0) {
          final aBody = (a.close - a.open).abs();
          final cBody = (c.close - c.open).abs();
          final aBull = a.close >= a.open;
          final cSmall = cBody <= 0.3 * cr;
          final aMid = (a.open + a.close) / 2;
          if (!aBull && aBody > 0 && cSmall && c.close < a.close && b.close > a.open && b.close > aMid) {
            // 简化：使用 b（i）作为确认阳线
            out[i].add('启明星');
          }
          if (aBull && aBody > 0 && cSmall && c.close > a.close && b.close < a.open && b.close < aMid) {
            out[i].add('黄昏星');
          }
        }
      }
    }
    return out;
  }

  static bool _trend(List<PriceBar> bars, int i, int dir) {
    if (i < 3) return false;
    final now = bars[i].close;
    final prev = bars[i - 3].close;
    return dir < 0 ? now < prev : now > prev;
  }
}