/// 交易日历与窗口函数（纯函数，输入均为 `YYYY-MM-DD` 文本）。
///
/// 两套口径：
///  - [CalcMode.compat]：PBIX 原口径 —— 短窗按自然日 `(maxdate − N, maxdate]`，长窗按 `EDATE(maxdate, −6/−12/−24)`；
///  - [CalcMode.v2]：新口径 —— 一律按**交易日个数**（含当日）取窗口。
library;

import 'package:core_models/core_models.dart';

/// 窗口类型。
enum WindowKind {
  /// N 个自然日：`(d − N, d]`
  naturalDays,

  /// N 个自然月：`(EDATE(d, −N), d]`
  naturalMonths,

  /// N 个交易日（含当日）
  tradingDays,
}

/// 日期工具。
class DateUtil {
  DateUtil._();

  static String fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime parse(String date) => DateTime.parse(date);

  static String addDays(String date, int days) {
    final d = DateTime.parse(date);
    return fmt(DateTime(d.year, d.month, d.day + days));
  }

  /// 日历天数差 (b − a)。
  static int diffDays(String a, String b) => DateTime.parse(b).difference(DateTime.parse(a)).inDays;

  /// 类似 DAX `EDATE(date, months)`：月末对齐（如 3-31 前推 1 个月 → 2-28/29）。
  static String edate(String date, int months) {
    final d = DateTime.parse(date);
    final total = (d.year * 12 + (d.month - 1)) + months;
    final y = total ~/ 12;
    final m = total % 12 + 1;
    final lastDay = DateTime(y, m + 1, 0).day;
    final day = d.day > lastDay ? lastDay : d.day;
    return fmt(DateTime(y, m, day));
  }
}

/// 交易日历（由全部交易日升序构成）。
class TradingCalendar {
  TradingCalendar(Iterable<String> dates) : dates = (dates.toSet().toList()..sort());

  final List<String> dates;
  late final Map<String, int> _idx = {for (var i = 0; i < dates.length; i++) dates[i]: i};

  bool get isEmpty => dates.isEmpty;
  String get first => dates.first;
  String get last => dates.last;

  int? indexOf(String date) => _idx[date];

  /// ≤ date 的最近交易日下标；没有则 null。
  int? indexOnOrBefore(String date) {
    var lo = 0, hi = dates.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (dates[mid].compareTo(date) <= 0) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans < 0 ? null : ans;
  }

  /// 某自然日区间 [from, to] 内的交易日。
  List<String> between(String from, String to) =>
      dates.where((d) => d.compareTo(from) >= 0 && d.compareTo(to) <= 0).toList();

  /// 某自然日区间的全部自然日（升序，含首尾）。
  static List<String> calendarDaysBetween(String from, String to) {
    final out = <String>[];
    var d = DateTime.parse(from);
    final end = DateTime.parse(to);
    while (!d.isAfter(end)) {
      out.add(DateUtil.fmt(d));
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return out;
  }
}

/// 窗口定位器：在一条升序的日期序列 [dates] 上，为每个位置 i 给出窗口起点下标（含）。
class WindowResolver {
  WindowResolver(this.dates, {required this.mode, required this.params});

  final List<String> dates;
  final CalcMode mode;
  final CalcParams params;

  /// 返回窗口起始下标（闭区间 [start, endIdx]）。窗口未攒满时按已有数据取（PBIX 行为：窗口内有什么用什么）。
  int startIndex(WindowKind kind, int endIdx, int n) {
    final d = dates[endIdx];
    switch (kind) {
      case WindowKind.tradingDays:
        return endIdx - n + 1 < 0 ? 0 : endIdx - n + 1;
      case WindowKind.naturalDays:
        final bound = DateUtil.addDays(d, -n);
        return _firstGreater(bound, endIdx);
      case WindowKind.naturalMonths:
        final bound = DateUtil.edate(d, -n);
        return _firstGreater(bound, endIdx);
    }
  }

  /// 第一个日期 > bound 的下标（在 [0, endIdx] 内）；若都不满足返回 endIdx。
  int _firstGreater(String bound, int endIdx) {
    var lo = 0, hi = endIdx, ans = endIdx;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (dates[mid].compareTo(bound) > 0) {
        ans = mid;
        hi = mid - 1;
      } else {
        lo = mid + 1;
      }
    }
    return ans;
  }

  /// 按口径给出「自然日 vs 交易日」：
  /// - [naturalDays] 在 compat 下按自然日、v2 下按交易日；
  /// - [naturalMonths] 在 compat 下按 EDATE 月、v2 下按 [tradingDayCountEquivalent] 个交易日。
  int startFor(WindowKind kind, int endIdx, int n, {required int tradingDayEquivalent}) {
    if (mode == CalcMode.compat) {
      return startIndex(kind, endIdx, n);
    }
    return startIndex(WindowKind.tradingDays, endIdx, tradingDayEquivalent);
  }
}