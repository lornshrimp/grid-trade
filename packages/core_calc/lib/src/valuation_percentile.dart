/// 滚动历史估值分位与 `pbPrimary` 判定（`core_calc`，纯函数）。
///
/// 对应 v1.1 需求 4.3 / 5.1 / 5.2：
/// - [rollingPercentileRank]：只用 `date <= asOf` 且落在最近 `windowYears` 年内的样本，
///   计算 `count(v <= x) / N`（x = 窗口内最新值）。窗口跨度不足 `minYears` 年或样本数
///   少于 `minSamples` 时返回 `null`（样本不足不猜）。
/// - [isPbPrimaryIndex]：判断某个指数是否按「PB 主导」权重合成低估比例。
library;

/// 把 `YYYY-MM-DD` 解析为 (年, 月, 日)；非法返回 null。
({int y, int m, int d})? _parseYmd(String s) {
  final t = s.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(t)) return null;
  final y = int.parse(t.substring(0, 4));
  final m = int.parse(t.substring(5, 7));
  final d = int.parse(t.substring(8, 10));
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  return (y: y, m: m, d: d);
}

String _fmt(int y, int m, int d) =>
    '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

int _daysInMonth(int y, int m) {
  const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  if (m == 2) {
    final leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
    return leap ? 29 : 28;
  }
  return days[m - 1];
}

/// 日期按年平移（处理闰日：02-29 落到 02-28）。
String shiftDateYears(String date, int years) {
  final p = _parseYmd(date);
  if (p == null) return date;
  final y = p.y + years;
  final d = p.m == 2 && p.d == 29 && _daysInMonth(y, 2) == 28 ? 28 : p.d;
  return _fmt(y, p.m, d);
}

/// 滚动历史分位（无未来函数）。
///
/// - 只取 `date <= asOf` 且 `date > shiftDateYears(asOf, -windowYears)` 的样本；
/// - 估值 ≤ 0 或非有限值不参与分位样本，也不作为 x；
/// - `x` 取窗口内日期最大（并列取遍历中最后一条）的值；
/// - 分位 = 样本中 `v <= x` 的个数 / 样本总数，夹 `[0, 1]`；
/// - 样本数 `< minSamples`，或样本首尾日历跨度 `< minYears` 年 → 返回 null。
double? rollingPercentileRank(
  List<({String date, double value})> series, {
  required String asOf,
  required int windowYears,
  required int minYears,
  int minSamples = 120,
}) {
  if (windowYears <= 0) return null;
  final cutoff = shiftDateYears(asOf, -windowYears);
  final samples = <({String date, double value})>[];
  for (final e in series) {
    if (!e.value.isFinite || e.value <= 0) continue;
    final d = e.date.trim();
    if (d.isEmpty || d.compareTo(asOf) > 0) continue;
    if (d.compareTo(cutoff) <= 0) continue;
    samples.add((date: d, value: e.value));
  }
  if (samples.length < minSamples || minSamples <= 0) return null;
  samples.sort((a, b) => a.date.compareTo(b.date));
  // 窗口内最新的一条作为 x（日期并列时取排序后最后一条）。
  final x = samples.last.value;
  if (minYears > 0) {
    final first = samples.first.date;
    final last = samples.last.date;
    if (last.compareTo(shiftDateYears(first, minYears)) < 0) return null;
  }
  var le = 0;
  for (final s in samples) {
    if (s.value <= x) le++;
  }
  return (le / samples.length).clamp(0.0, 1.0).toDouble();
}

/// 内置「PB 主导」指数代码（金融 / 周期）。
const Set<String> kDefaultPbPrimaryCodes = {
  '399986', // 中证银行
  '399975', // 证券公司
  '399998', // 中证煤炭
  '399393', // 国证地产
};

/// 内置「PB 主导」指数名称关键词。
const List<String> kDefaultPbPrimaryKeywords = [
  '银行',
  '证券',
  '保险',
  '地产',
  '煤炭',
  '钢铁',
  '有色',
  '化工',
  '建材',
];

/// 判断指数是否按「PB 主导」权重合成低估比例。
///
/// 优先级：显式覆盖集合（`valuation.pb_primary_codes`，非空才生效）→ 蛋卷 `pb_flag`
/// → 内置金融/周期代码与名称关键词 → false。
bool isPbPrimaryIndex({
  required String code,
  String? name,
  bool? pbFlag,
  Set<String>? overrideCodes,
}) {
  final c = code.trim().toUpperCase();
  if (overrideCodes != null && overrideCodes.isNotEmpty) {
    return overrideCodes.map((e) => e.trim().toUpperCase()).contains(c);
  }
  if (pbFlag != null) return pbFlag;
  if (kDefaultPbPrimaryCodes.contains(c)) return true;
  final n = name ?? '';
  if (n.isEmpty) return false;
  for (final k in kDefaultPbPrimaryKeywords) {
    if (n.contains(k)) return true;
  }
  return false;
}
