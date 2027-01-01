/// 行情指标（L4）：均线 / 高低价 / 波动率 / 价格差比例 / DIF-DEA-MACD 及 2 年分位 / 2 年股价位置比例。
///
/// 公式逐条对应 PBIX `投资价格数据` 表度量值（见 `_analysis/dumps/measures_all.txt`）。
/// 两种口径只影响**窗口**：
///  - compat：7/28/84/21 自然日窗口、半年/1年/2年用 EDATE(−6/−12/−24)；
///  - v2：全部按交易日个数（7/28/84/21 与 120/250/500）。
library;

import 'package:core_models/core_models.dart';

import 'calendar.dart';
import 'kline_patterns.dart';

/// 一根日线（已复权，供指标计算）。
class PriceBar {
  const PriceBar({
    required this.date,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume,
  });

  final String date;
  final double open;
  final double high;
  final double low;
  final double close;
  final double? volume;
}

/// 某标的某交易日的全部行情指标（未算出的为 null，对应 DAX 的 BLANK）。
class IndicatorRow {
  IndicatorRow({
    required this.date,
    required this.close,
    this.ma7,
    this.ma28,
    this.ma84,
    this.ma120,
    this.ma250,
    this.ma500,
    this.high7,
    this.low7,
    this.high28,
    this.low28,
    this.high84,
    this.low84,
    this.high120,
    this.low120,
    this.high250,
    this.low250,
    this.high500,
    this.low500,
    this.maxClose1y,
    this.minClose1y,
    this.vol1d,
    this.vol7d,
    this.avgVol1dHalf,
    this.avgVol7d2y,
    this.dif,
    this.dea,
    this.macd,
    this.maxMacd2y,
    this.minMacd2y,
    this.macdPct,
    this.difdeaAvg,
    this.maxDifdea2y,
    this.minDifdea2y,
    this.difdeaPct,
    this.pos2y,
    this.maxCloseGrowth1y,
    this.maxCloseDrop1y,
    this.diff84to1y,
    this.ratioMa84vs1yMax,
    this.ratio1yMinVs1yMax,
    this.ratioMa7vs84Max,
    this.ratio1yMinVs84Max,
    this.klinePatterns = const [],
  });

  final String date;
  final double close;

  // 均线
  final double? ma7, ma28, ma84, ma120, ma250, ma500;
  // 窗口最高/最低（high/low 口径）
  final double? high7, low7, high28, low28, high84, low84, high120, low120, high250, low250, high500, low500;
  // 1 年收盘价最高/最低
  final double? maxClose1y, minClose1y;
  // 波动率
  final double? vol1d, vol7d, avgVol1dHalf, avgVol7d2y;
  // MACD 族
  final double? dif, dea, macd, maxMacd2y, minMacd2y, macdPct;
  final double? difdeaAvg, maxDifdea2y, minDifdea2y, difdeaPct;
  // 2 年股价位置比例
  final double? pos2y;
  // 1 年最大收盘价涨幅 / 降幅
  final double? maxCloseGrowth1y, maxCloseDrop1y;
  // 价格差比例（阈值合成用）
  final double? diff84to1y; // [84日比1年价格差比例]
  final double? ratioMa84vs1yMax; // [84日平均价格相对1年最大价格差比例]
  final double? ratio1yMinVs1yMax; // [1年最小相对最大价格差比例]
  final double? ratioMa7vs84Max; // [7日平均价格相对84日最大价格差比例]
  final double? ratio1yMinVs84Max; // [1年最小相对84日最大价格差比例]

  /// K 线形态（展示用附加字段，默认空；不影响任何决策公式）。
  List<String> klinePatterns;
}

class IndicatorEngine {
  IndicatorEngine._();

  static double? _div(double? a, double? b) {
    if (a == null || b == null || b == 0) return null;
    return a / b;
  }

  /// 计算某标的全部交易日的指标（要求 [bars] 按日期升序、无重复）。
  static List<IndicatorRow> compute(
    List<PriceBar> bars, {
    CalcMode mode = CalcMode.v2,
    CalcParams params = const CalcParams(),
  }) {
    final n = bars.length;
    if (n == 0) return const [];
    final dates = [for (final b in bars) b.date];
    final resolver = WindowResolver(dates, mode: mode, params: params);

    int win(int i, WindowKind compatKind, int compatN, int tradingN) {
      if (mode == CalcMode.compat) return resolver.startIndex(compatKind, i, compatN);
      return resolver.startIndex(WindowKind.tradingDays, i, tradingN);
    }

    final s7 = List<int>.filled(n, 0), s28 = List<int>.filled(n, 0), s84 = List<int>.filled(n, 0);
    final sDea = List<int>.filled(n, 0), sHalf = List<int>.filled(n, 0), s1y = List<int>.filled(n, 0), s2y = List<int>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      s7[i] = win(i, WindowKind.naturalDays, params.ma7Days, params.ma7Days);
      s28[i] = win(i, WindowKind.naturalDays, params.ma28Days, params.ma28Days);
      s84[i] = win(i, WindowKind.naturalDays, params.ma84Days, params.ma84Days);
      sDea[i] = win(i, WindowKind.naturalDays, params.deaWindowDays, params.deaWindowDays);
      sHalf[i] = win(i, WindowKind.naturalMonths, 6, params.halfYearDays);
      s1y[i] = win(i, WindowKind.naturalMonths, 12, params.oneYearDays);
      s2y[i] = win(i, WindowKind.naturalMonths, 24, params.twoYearDays);
    }

    final close = [for (final b in bars) b.close];
    final high = [for (final b in bars) b.high];
    final low = [for (final b in bars) b.low];

    final pClose = _prefix(close);
    
    double? mean(List<double> p, int s, int i) => (p[i + 1] - p[s]) / (i + 1 - s);

    final ma7 = [for (var i = 0; i < n; i++) mean(pClose, s7[i], i)];
    final ma28 = [for (var i = 0; i < n; i++) mean(pClose, s28[i], i)];
    final ma84 = [for (var i = 0; i < n; i++) mean(pClose, s84[i], i)];
    final ma120 = [for (var i = 0; i < n; i++) mean(pClose, sHalf[i], i)];
    final ma250 = [for (var i = 0; i < n; i++) mean(pClose, s1y[i], i)];
    final ma500 = [for (var i = 0; i < n; i++) mean(pClose, s2y[i], i)];

    final high7 = _slidingMax(high, s7), low7 = _slidingMin(low, s7);
    final high28 = _slidingMax(high, s28), low28 = _slidingMin(low, s28);
    final high84 = _slidingMax(high, s84), low84 = _slidingMin(low, s84);
    final high120 = _slidingMax(high, sHalf), low120 = _slidingMin(low, sHalf);
    final high250 = _slidingMax(high, s1y), low250 = _slidingMin(low, s1y);
    final high500 = _slidingMax(high, s2y), low500 = _slidingMin(low, s2y);

    final maxClose1y = _slidingMax(close, s1y), minClose1y = _slidingMin(close, s1y);

    // 1日波动率 = 当日 (高−低)/((高+低)/2)；7日波动率 = 7 日窗口 (最高−最低)/((最高+最低)/2)
    final vol1d = <double?>[for (var i = 0; i < n; i++) _vol(high[i], low[i])];
    final vol7d = <double?>[for (var i = 0; i < n; i++) _vol(high7[i], low7[i])];
    final pVol1 = _prefixNullable(vol1d), cVol1 = _countNullable(vol1d);
    final pVol7 = _prefixNullable(vol7d), cVol7 = _countNullable(vol7d);
    final avgVol1dHalf = <double?>[for (var i = 0; i < n; i++) _meanNullable(pVol1, cVol1, sHalf[i], i)];
    final avgVol7d2y = <double?>[for (var i = 0; i < n; i++) _meanNullable(pVol7, cVol7, s2y[i], i)];

    // DIF / DEA / MACD
    final dif = [for (var i = 0; i < n; i++) ma28[i]! - ma84[i]!];
    final pDif = _prefix(dif);
    final dea = [for (var i = 0; i < n; i++) mean(pDif, sDea[i], i)!];
    final macd = [for (var i = 0; i < n; i++) (dif[i] - dea[i]) * 2];
    final maxMacd2y = _slidingMax(macd, s2y), minMacd2y = _slidingMin(macd, s2y);
    final difdea = [for (var i = 0; i < n; i++) (dif[i] + dea[i]) / 2];
    final maxDifdea2y = _slidingMax(difdea, s2y), minDifdea2y = _slidingMin(difdea, s2y);

    double? quantile(double v, double? maxV, double? minV) {
      if (v == 0) return 0.5;
      if (v > 0) {
        if (maxV == null || maxV == 0) return null;
        return 0.5 + (v / maxV) / 2;
      }
      if (minV == null || minV == 0) return null;
      return 0.5 - (v / minV) / 2;
    }

    final out = <IndicatorRow>[];
    for (var i = 0; i < n; i++) {
      final c = close[i];
      out.add(IndicatorRow(
        date: dates[i],
        close: c,
        ma7: ma7[i],
        ma28: ma28[i],
        ma84: ma84[i],
        ma120: ma120[i],
        ma250: ma250[i],
        ma500: ma500[i],
        high7: high7[i],
        low7: low7[i],
        high28: high28[i],
        low28: low28[i],
        high84: high84[i],
        low84: low84[i],
        high120: high120[i],
        low120: low120[i],
        high250: high250[i],
        low250: low250[i],
        high500: high500[i],
        low500: low500[i],
        maxClose1y: maxClose1y[i],
        minClose1y: minClose1y[i],
        vol1d: vol1d[i],
        vol7d: vol7d[i],
        avgVol1dHalf: avgVol1dHalf[i],
        avgVol7d2y: avgVol7d2y[i],
        dif: dif[i],
        dea: dea[i],
        macd: macd[i],
        maxMacd2y: maxMacd2y[i],
        minMacd2y: minMacd2y[i],
        macdPct: quantile(macd[i], maxMacd2y[i], minMacd2y[i]),
        difdeaAvg: difdea[i],
        maxDifdea2y: maxDifdea2y[i],
        minDifdea2y: minDifdea2y[i],
        difdeaPct: quantile(difdea[i], maxDifdea2y[i], minDifdea2y[i]),
        pos2y: _div(c - low500[i], high500[i] - low500[i]),
        maxCloseGrowth1y: _div(maxClose1y[i] - ma250[i]!, ma250[i]),
        maxCloseDrop1y: _div(minClose1y[i] - ma250[i]!, ma250[i]),
        diff84to1y: _div(ma84[i]! - ma250[i]!, ma250[i]),
        ratioMa84vs1yMax: _div(ma84[i]! - high250[i], high250[i]),
        ratio1yMinVs1yMax: _div(low250[i] - high250[i], high250[i]),
        ratioMa7vs84Max: _div(ma7[i]! - high84[i], high84[i]),
        ratio1yMinVs84Max: _div(low250[i] - high84[i], high84[i]),
      ));
    }
    final patterns = KlinePatternEngine.recognize(bars);
    for (var i = 0; i < out.length; i++) {
      out[i].klinePatterns = patterns[i];
    }
    return out;
  }

  static double? _vol(double? h, double? l) {
    if (h == null || l == null) return null;
    final mid = (h + l) / 2;
    if (mid == 0) return null;
    return (h - l) / mid;
  }

  static List<double> _prefix(List<double> v) {
    final p = List<double>.filled(v.length + 1, 0);
    for (var i = 0; i < v.length; i++) {
      p[i + 1] = p[i] + v[i];
    }
    return p;
  }

  /// 可空序列的前缀和（null 当 0 计）与前缀计数，用于窗口均值（DAX AVERAGEX 忽略 BLANK）。
  static List<double> _prefixNullable(List<double?> v) {
    final p = List<double>.filled(v.length + 1, 0);
    for (var i = 0; i < v.length; i++) {
      p[i + 1] = p[i] + (v[i] ?? 0);
    }
    return p;
  }

  static List<int> _countNullable(List<double?> v) {
    final p = List<int>.filled(v.length + 1, 0);
    for (var i = 0; i < v.length; i++) {
      p[i + 1] = p[i] + (v[i] == null ? 0 : 1);
    }
    return p;
  }

  /// 可空序列的窗口均值（DAX AVERAGEX 忽略 BLANK）；窗口内全为 null 时返回 null。
  static double? _meanNullable(List<double> prefix, List<int> count, int s, int i) {
    final c = count[i + 1] - count[s];
    if (c == 0) return null;
    return (prefix[i + 1] - prefix[s]) / c;
  }

  static List<double> _slidingMax(List<double> v, List<int> starts) {
    final n = v.length;
    final out = List<double>.filled(n, 0);
    final dq = <int>[];
    var head = 0;
    for (var i = 0; i < n; i++) {
      while (dq.length > head && v[dq.last] <= v[i]) {
        dq.removeLast();
      }
      dq.add(i);
      while (dq[head] < starts[i]) {
        head++;
      }
      out[i] = v[dq[head]];
    }
    return out;
  }

  static List<double> _slidingMin(List<double> v, List<int> starts) {
    final n = v.length;
    final out = List<double>.filled(n, 0);
    final dq = <int>[];
    var head = 0;
    for (var i = 0; i < n; i++) {
      while (dq.length > head && v[dq.last] >= v[i]) {
        dq.removeLast();
      }
      dq.add(i);
      while (dq[head] < starts[i]) {
        head++;
      }
      out[i] = v[dq[head]];
    }
    return out;
  }

  /// 供测试：滑动极值（窗口起点下标数组）。
  static List<double> debugSlidingMax(List<double> v, List<int> starts) => _slidingMax(v, starts);
  static List<double> debugSlidingMin(List<double> v, List<int> starts) => _slidingMin(v, starts);
}
