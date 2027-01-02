// v1.1 自动估值内核单测：滚动分位、V_auto 合成、pbPrimary 判定、统一取值。
import 'package:core_calc/core_calc.dart';
import 'package:test/test.dart';

List<({String date, double value})> _weeklySeries({
  required String start,
  required int count,
  double Function(int i)? valueOf,
}) {
  final s = DateTime.parse(start);
  final out = <({String date, double value})>[];
  for (var i = 0; i < count; i++) {
    final d = s.add(Duration(days: i * 7));
    final ds = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    out.add((date: ds, value: valueOf == null ? 10.0 + (i % 20) : valueOf(i)));
  }
  return out;
}

void main() {
  group('shiftDateYears', () {
    test('闰日 02-29 落到 02-28', () {
      expect(shiftDateYears('2024-02-29', 1), '2025-02-28');
      expect(shiftDateYears('2024-02-29', -4), '2020-02-29');
      expect(shiftDateYears('2026-07-15', -10), '2016-07-15');
    });
  });

  group('rollingPercentileRank', () {
    test('窗口跨度不足（minYears）返回 null', () {
      final s = _weeklySeries(start: '2024-01-01', count: 130);
      expect(rollingPercentileRank(s, asOf: s.last.date, windowYears: 10, minYears: 3), isNull);
    });

    test('样本不足 minSamples 返回 null', () {
      final s = _weeklySeries(start: '2018-01-01', count: 50);
      expect(rollingPercentileRank(s, asOf: s.last.date, windowYears: 10, minYears: 3), isNull);
    });

    test('无未来函数：asOf 之后追加极端值结果不变', () {
      final base = _weeklySeries(start: '2018-01-01', count: 260);
      final asOf = base[200].date;
      final r1 = rollingPercentileRank(base, asOf: asOf, windowYears: 10, minYears: 3);
      final withFuture = [...base, (date: '2099-01-01', value: 99999.0)];
      final r2 = rollingPercentileRank(withFuture, asOf: asOf, windowYears: 10, minYears: 3);
      expect(r1, isNotNull);
      expect(r1, r2);
    });

    test('分位计算 = count(v<=x)/N，0.0 是最低分位合法值', () {
      final s = _weeklySeries(start: '2018-01-01', count: 200);
      final r = rollingPercentileRank(s, asOf: s.last.date, windowYears: 10, minYears: 3);
      expect(r, isNotNull);
      expect(r! >= 0.0 && r <= 1.0, isTrue);
      // 单调递增序列：最新值最大 → 分位 1.0
      final inc = _weeklySeries(start: '2018-01-01', count: 200, valueOf: (i) => 10.0 + i);
      expect(rollingPercentileRank(inc, asOf: inc.last.date, windowYears: 10, minYears: 3), closeTo(1.0, 1e-9));
      // 单调递减序列：最新值最小 → 分位 1/N
      final dec = _weeklySeries(start: '2018-01-01', count: 200, valueOf: (i) => 500.0 - i);
      final rd = rollingPercentileRank(dec, asOf: dec.last.date, windowYears: 10, minYears: 3);
      expect(rd, closeTo(1 / 200, 1e-9));
    });

    test('PE/PB ≤0 或非有限样本不参与', () {
      final s = _weeklySeries(start: '2018-01-01', count: 200);
      final dirty = [
        ...s,
        (date: '2098-01-01', value: -5.0),
        (date: '2098-01-08', value: 0.0),
        (date: '2098-01-15', value: double.nan),
      ];
      final r = rollingPercentileRank(dirty, asOf: s.last.date, windowYears: 10, minYears: 3);
      expect(r, isNotNull);
      expect(r! >= 0 && r <= 1, isTrue);
    });
  });

  group('computeAutoLowRate', () {
    test('divPct=null 精确归一到 0.5625/0.4375（非金融）与 0.1875/0.8125（PB 主导）', () {
      expect(computeAutoLowRate(pePct: 0.2, pbPct: 0.4, divPct: null, pbPrimary: false), closeTo(1 - 0.5625 * 0.2 - 0.4375 * 0.4 - 0.0, 1e-12));
      expect(computeAutoLowRate(pePct: 0.2, pbPct: 0.4, divPct: null, pbPrimary: false), closeTo(0.7125, 1e-12));
      expect(computeAutoLowRate(pePct: 0.2, pbPct: 0.4, divPct: null, pbPrimary: true), closeTo(1 - 0.1875 * 0.2 - 0.8125 * 0.4, 1e-12));
      expect(computeAutoLowRate(pePct: 0.2, pbPct: 0.4, divPct: null, pbPrimary: true), closeTo(0.6375, 1e-12));
    });

    test('pePct=0.0 是合法最低分位，与 null 严格区分', () {
      final a = computeAutoLowRate(pePct: 0.0, pbPct: 0.5, divPct: 0.0, pbPrimary: false);
      final b = computeAutoLowRate(pePct: null, pbPct: 0.5, divPct: 0.0, pbPrimary: false);
      // a: 0.45*1 + 0.35*0.5 + 0.20*0 = 0.625
      expect(a, closeTo(0.625, 1e-12));
      // b: PE 剔除，(0.35*0.5 + 0.20*0)/(0.35+0.20) = 0.175/0.55
      expect(b, closeTo(0.175 / 0.55, 1e-12));
      expect(a != b, isTrue);
    });

    test('越界/非有限项分子分母同剔；全无效返回 null', () {
      final v = computeAutoLowRate(pePct: 1.5, pbPct: 0.4, divPct: -0.1, pbPrimary: false);
      expect(v, closeTo(0.6, 1e-12)); // 只剩 pbPct=0.4 → 1-0.4
      expect(computeAutoLowRate(pePct: null, pbPct: null, divPct: null, pbPrimary: false), isNull);
      expect(computeAutoLowRate(pePct: double.nan, pbPct: double.infinity, divPct: 2.0, pbPrimary: true), isNull);
    });

    test('clamp [0,1]', () {
      expect(computeAutoLowRate(pePct: 0.0, pbPct: 0.0, divPct: 1.0, pbPrimary: false), closeTo(1.0, 1e-12));
      expect(computeAutoLowRate(pePct: 1.0, pbPct: 1.0, divPct: 0.0, pbPrimary: false), closeTo(0.0, 1e-12));
    });
  });

  group('isPbPrimaryIndex', () {
    test('覆盖集合非空时优先；否则 pbFlag → 内置代码/关键词 → false', () {
      expect(isPbPrimaryIndex(code: '000300', name: '沪深300', pbFlag: true, overrideCodes: {'399986'}), isFalse);
      expect(isPbPrimaryIndex(code: '399986', name: '中证银行', overrideCodes: {'399986'}), isTrue);
      expect(isPbPrimaryIndex(code: '000300', name: '沪深300', pbFlag: true), isTrue);
      expect(isPbPrimaryIndex(code: '000300', name: '沪深300', pbFlag: false), isFalse);
      expect(isPbPrimaryIndex(code: '399986', name: '中证银行'), isTrue);
      expect(isPbPrimaryIndex(code: '399975', name: '证券公司'), isTrue);
      expect(isPbPrimaryIndex(code: '399998', name: '中证煤炭'), isTrue);
      expect(isPbPrimaryIndex(code: '399393', name: '国证地产'), isTrue);
      expect(isPbPrimaryIndex(code: '000300', name: '沪深300'), isFalse);
      expect(isPbPrimaryIndex(code: '000300', name: '某某银行指数'), isTrue);
    });
  });

  group('ValuationAlgo / resolveValuationLowRate', () {
    test('storage 往返：缺省/未知一律 autoV2', () {
      expect(ValuationAlgo.legacy.storage, 'legacy');
      expect(ValuationAlgo.autoV2.storage, 'auto_v2');
      expect(ValuationAlgo.parse('legacy'), ValuationAlgo.legacy);
      expect(ValuationAlgo.parse('auto_v2'), ValuationAlgo.autoV2);
      expect(ValuationAlgo.parse(null), ValuationAlgo.autoV2);
      expect(ValuationAlgo.parse('garbage'), ValuationAlgo.autoV2);
    });

    test('compat / legacy 恒走旧口径 lowRate ?? computeUndervalueRatio', () {
      final expectOld = computeUndervalueRatio(pePbPct: 0.4, roe: 0.15, prosperity: 60);
      for (final algo in ValuationAlgo.values) {
        expect(
          resolveValuationLowRate(
            mode: CalcMode.compat,
            algo: algo,
            lowRate: null,
            pePbPct: 0.4,
            roe: 0.15,
            prosperity: 60,
            pePct: 0.05,
            pbPct: 0.05,
            divPct: 0.9,
          ),
          expectOld,
        );
      }
      expect(
        resolveValuationLowRate(
          mode: CalcMode.v2,
          algo: ValuationAlgo.legacy,
          lowRate: 0.33,
          pePbPct: 0.4,
          roe: 0.15,
          prosperity: 60,
          pePct: 0.0,
          pbPct: 0.0,
          divPct: 1.0,
        ),
        0.33,
      );
    });

    test('v2 + autoV2：新分位有效即用 V_auto；无新分位回退旧口径', () {
      final auto = resolveValuationLowRate(
        mode: CalcMode.v2,
        algo: ValuationAlgo.autoV2,
        lowRate: 0.99,
        pePbPct: 0.4,
        roe: 0.15,
        prosperity: 60,
        pePct: 0.2,
        pbPct: 0.4,
        divPct: null,
      );
      expect(auto, closeTo(0.7125, 1e-12));
      // 旧 manual/excel 行三新分位为 null → 回退 lowRate ?? 旧公式（零回归）
      expect(
        resolveValuationLowRate(
          mode: CalcMode.v2,
          algo: ValuationAlgo.autoV2,
          lowRate: 0.27,
          pePbPct: 0.4,
          roe: 0.15,
          prosperity: 60,
          pePct: null,
          pbPct: null,
          divPct: null,
        ),
        0.27,
      );
      expect(
        resolveValuationLowRate(
          mode: CalcMode.v2,
          algo: ValuationAlgo.autoV2,
          lowRate: null,
          pePbPct: 0.4,
          roe: 0.15,
          prosperity: 60,
          pePct: null,
          pbPct: null,
          divPct: null,
        ),
        computeUndervalueRatio(pePbPct: 0.4, roe: 0.15, prosperity: 60),
      );
    });
  });
}
