// 日志与错误信息脱敏（任务 2.4）：本地日志、sync_logs、界面错误提示不得落金额、股数、账号等敏感值。
//
// 说明：
//  - 应用自身不主动输出 print/debugPrint 日志；此处主要防护异常文本、数据源返回的错误消息、
//    以及导入/同步失败摘要中可能夹带的原始字段（例如 SQLite 约束错误或解析器带出的单元格值）。
//  - 只掩码明确的敏感字段标签、长数字串（账号/卡号/身份证）、手机号与邮箱；
//    保留股票代码（6 位）、日期、百分比、路径等排查所需信息。

const String kRedactedMask = '***';

final RegExp _labeledNumber = RegExp(
  r'''((?:发生金额|成交金额|交易金额|投资金额|可用金额|投资总额|成本金额|金额|市值|余额|盈亏|利润|成交价|单价|价格|参考比例|持仓数量|成交数量|持仓|股数|数量|份额|资金账号|证券账号|银行卡号|账号|账户|卡号|持有人|姓名|手机号|手机|身份证号|身份证)\s*(?:[=:：]|为)?\s*)(["']?)([+-]?(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d+)?)(["']?)''',
  caseSensitive: false,
);

final RegExp _labeledName = RegExp(
  r'''((?:持有人|姓名|账户名|用户名)\s*(?:[=:：]|为)?\s*)(?!\*\*\*)([^\s，,；;。]+)''',
  caseSensitive: false,
);

final RegExp _labeledSecretEn = RegExp(
  r'''\b(account|holder|owner|username|user|password|passwd|pwd|token|secret|authorization)\b\s*([:=])\s*([^\s,;]+)''',
  caseSensitive: false,
);

final RegExp _bearer = RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false);
final RegExp _email = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');
final RegExp _phone = RegExp(r'(?<!\d)1[3-9]\d{9}(?!\d)');
final RegExp _longDigits = RegExp(r'(?<!\d)\d{12,}(?!\d)');

/// 将文本中的金额、股数、账号、手机号、邮箱等敏感值替换为 `***`。
String redactSensitiveText(String input) {
  if (input.isEmpty) return input;
  var s = input;
  s = s.replaceAllMapped(_labeledNumber, (m) => '${m[1]}$kRedactedMask');
  s = s.replaceAllMapped(_labeledName, (m) => '${m[1]}$kRedactedMask');
  s = s.replaceAllMapped(_labeledSecretEn, (m) => '${m[1]}${m[2]}$kRedactedMask');
  s = s.replaceAll(_bearer, 'Bearer $kRedactedMask');
  s = s.replaceAll(_email, kRedactedMask);
  s = s.replaceAll(_phone, kRedactedMask);
  s = s.replaceAll(_longDigits, kRedactedMask);
  return s;
}

/// 展示/落库前的异常摘要：去掉堆栈帧、压成单行、脱敏并限制长度。
String redactErrorMessage(Object? error, {int maxLength = 240}) {
  if (error == null) return '';
  var s = '$error';
  s = s
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('#'))
      .join(' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  s = redactSensitiveText(s);
  if (s.length > maxLength) {
    s = '${s.substring(0, maxLength)}…';
  }
  return s;
}