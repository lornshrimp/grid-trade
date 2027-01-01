// 数字、日期与错误文本格式化工具。
//
// 展示规范（v1.0 8.5）：金额 2 位小数（带符号用 fmtMoneySigned）、权重 / 占比 1 位（digits: 1）、
// 收益率 2 位（带符号 signed: true）、价格 3 位、数量整数带千分位；同一屏不混用不同小数位（导出文件可另定精度）。

import 'package:data/data.dart' show redactErrorMessage;

/// 展示到界面前的异常摘要（自动脱敏，避免金额/股数/账号出现在错误提示中）。
String fmtError(Object? e) => redactErrorMessage(e);

String _group(String intPart) {
  final neg = intPart.startsWith('-');
  var s = neg ? intPart.substring(1) : intPart;
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  s = b.toString();
  return neg ? '-$s' : s;
}

String _fixed(double v, int digits) {
  final s = v.toStringAsFixed(digits);
  final parts = s.split('.');
  final g = _group(parts[0]);
  return parts.length > 1 ? '$g.${parts[1]}' : g;
}

/// 普通数字（带千分位）。
String fmtNum(num? v, {int digits = 2, String empty = '—'}) {
  if (v == null) return empty;
  return _fixed(v.toDouble(), digits);
}

/// 金额。
String fmtMoney(num? v, {int digits = 2, String empty = '—'}) {
  if (v == null) return empty;
  return '¥${_fixed(v.toDouble(), digits)}';
}

/// 带符号金额：正数带 `+`、负数带 `-`，零不带号（v1.0 8.5：同一屏金额一律 2 位小数）。
String fmtMoneySigned(num? v, {int digits = 2, String empty = '—'}) {
  if (v == null) return empty;
  final d = v.toDouble();
  final s = '¥${_fixed(d.abs(), digits)}';
  if (d > 0) return '+$s';
  if (d < 0) return '-$s';
  return s;
}

/// 百分比（输入为小数，如 0.0523 → 5.23%）。
String fmtPct(num? v, {int digits = 2, String empty = '—', bool signed = false}) {
  if (v == null) return empty;
  final p = v.toDouble() * 100;
  final s = '${p.toStringAsFixed(digits)}%';
  return signed && p > 0 ? '+$s' : s;
}

/// 数量（整数，带千分位）。
String fmtQty(num? v, {String empty = '—'}) {
  if (v == null) return empty;
  return _fixed(v.toDouble(), 0);
}

String fmtDate(String? iso) => iso ?? '—';

/// 时间戳 → 本地时间 `yyyy-MM-dd HH:mm`（库里存的是 UTC，展示前统一转本地）。
String fmtLocalTime(String? raw, {String empty = '—'}) {
  if (raw == null || raw.isEmpty) return empty;
  final t = DateTime.tryParse(raw);
  if (t == null) return raw;
  final l = t.isUtc ? t.toLocal() : t;
  String p(int v) => v.toString().padLeft(2, '0');
  return '${l.year}-${p(l.month)}-${p(l.day)} ${p(l.hour)}:${p(l.minute)}';
}

/// 价格：固定 3 位小数（基金/场内 ETF 报价习惯），带千分位。
String fmtPrice(num? v, {int digits = 3, String empty = '—'}) {
  if (v == null) return empty;
  return _fixed(v.toDouble(), digits);
}