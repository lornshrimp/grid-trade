// v0.10 现金与仓位比例（cash-position）：现金余额手工快照模型与纯函数（需求 1）。
//
// 口径边界（.kiro/specs/v0.10-cash-position/design.md §1 / §3.2）：
// - 现金是「截至某日的手工余额快照」，不是流水账；不自动随买卖 / 分红变化；
// - 只存 `app_meta['portfolio.cash']` 的 JSON 文档（版本 1），不建表、不改 schemaVersion；
// - 只派生「含现金总资产 / 仓位比例 / 现金比例」三个组合页展示值，不进入 TWR、浮盈、
//   健康度、决策、回测与归因；
// - 坏 JSON / 缺省 / 未知字段一律回退安全值，读取不覆盖原值。

import 'dart:convert';

import '../importers/xlsx_reader.dart' show fnv1a64Hex;

/// 现金明细类型（4 个合法取值）。
enum CashKind {
  bank('银行存款/活期'),
  moneyFund('货币基金/理财'),
  cash('现金'),
  other('其他');

  const CashKind(this.label);

  /// 中文标签（界面下拉与文档共用）。
  final String label;

  /// 解析存储值；未知 / 非字符串回退 [CashKind.other]（不让整份配置失败）。
  static CashKind parse(Object? raw) {
    if (raw is String) {
      final s = raw.trim();
      for (final k in CashKind.values) {
        if (k.name == s) return k;
      }
    }
    return CashKind.other;
  }
}

/// 一条现金明细（名称 / 类型 / 金额 / 可选备注）。
class CashItem {
  const CashItem({
    required this.id,
    required this.label,
    required this.kind,
    required this.amount,
    this.note,
  });

  /// 行标识（界面用于删除 / 编辑行定位；稳定且非空）。
  final String id;
  final String label;
  final CashKind kind;

  /// 金额（元）；校验要求有限、≥0、≤1e12。
  final double amount;
  final String? note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'kind': kind.name,
        'amount': amount,
        if (note != null && note!.isNotEmpty) 'note': note,
      };

  /// 宽松解析（读取用）：字段类型不对时给安全默认，不让整份配置失败。
  factory CashItem.fromJson(Map<String, dynamic> json) {
    final rawLabel = json['label'];
    final rawId = json['id'];
    final rawAmount = json['amount'];
    final rawNote = json['note'];
    final label = rawLabel is String ? rawLabel : (rawLabel == null ? '' : '$rawLabel');
    final amount = rawAmount is num ? rawAmount.toDouble() : double.nan;
    String id;
    if (rawId is String && rawId.trim().isNotEmpty) {
      id = rawId.trim();
    } else {
      id = makeCashId(label, 0);
    }
    final note = rawNote == null ? null : (rawNote is String ? rawNote : '$rawNote');
    return CashItem(
      id: id,
      label: label,
      kind: CashKind.parse(json['kind']),
      amount: amount,
      note: (note == null || note.isEmpty) ? null : note,
    );
  }
}

/// 生成一条现金明细的稳定短 id（`cash-` + 8 位 FNV-1a 十六进制）。
String makeCashId(String label, int seq) => 'cash-${fnv1a64Hex('$label|$seq').substring(0, 8)}';

/// 现金快照设置（存 `app_meta['portfolio.cash']`，版本 1）。
class CashSettings {
  const CashSettings({
    this.version = 1,
    this.asOf,
    this.items = const [],
    this.note,
    this.updatedAt,
  });

  /// `app_meta` 键名。
  static const String metaKey = 'portfolio.cash';

  /// 当前 JSON 版本。
  static const int currentVersion = kCashSettingsVersion;

  /// 未配置（空）设置。
  static const CashSettings empty = CashSettings();

  final int version;

  /// 数据截至日 `YYYY-MM-DD`；未配置时可为 null。
  final String? asOf;
  final List<CashItem> items;
  final String? note;

  /// 最近一次保存时间（ISO8601 本地时间字符串）。
  final String? updatedAt;

  bool get hasCash => items.isNotEmpty;

  /// 所有明细金额之和（空为 0）。
  double get totalAmount {
    var sum = 0.0;
    for (final e in items) {
      sum += e.amount;
    }
    return sum;
  }

  /// 数据截至日早于最新持仓日 → 过期（仅提示，不阻断计算与展示）。
  bool isStale(String? latestPositionDate) =>
      asOf != null &&
      asOf!.isNotEmpty &&
      latestPositionDate != null &&
      latestPositionDate.isNotEmpty &&
      asOf!.compareTo(latestPositionDate) < 0;

  /// 中文错误列表；[today] 为本地日期 `YYYY-MM-DD`（由调用方注入，便于测试）。
  ///
  /// 空明细（`items.isEmpty`）不报错：等同清空设置（AC 1.3）。
  List<String> validate({required String today}) {
    final errors = <String>[];
    if (items.isEmpty) {
      // 空明细保存 = 清空设置；仍校验备注长度（整体备注可选）。
      final noteLen = note?.trim().length ?? 0;
      if (noteLen > kCashNoteMaxLength) {
        errors.add('现金设置备注超过 $kCashNoteMaxLength 字');
      }
      return errors;
    }
    final a = asOf?.trim() ?? '';
    if (!_isValidIsoDate(a)) {
      errors.add('现金数据日期格式应为 YYYY-MM-DD');
    } else if (a.compareTo(today) > 0) {
      errors.add('现金数据日期不能晚于今天');
    }
    final noteLen = note?.trim().length ?? 0;
    if (noteLen > kCashNoteMaxLength) {
      errors.add('现金设置备注超过 $kCashNoteMaxLength 字');
    }
    if (items.length > kCashMaxItems) {
      errors.add('现金明细最多 $kCashMaxItems 条');
    }
    final seen = <String>{};
    final dupReported = <String>{};
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final n = i + 1;
      final label = it.label.trim();
      if (label.isEmpty) {
        errors.add('第 $n 条现金明细的名称不能为空');
      } else if (label.length > kCashLabelMaxLength) {
        errors.add('第 $n 条现金明细的名称超过 $kCashLabelMaxLength 字');
      } else {
        final key = label.toLowerCase();
        if (!seen.add(key) && dupReported.add(key)) {
          errors.add('现金明细名称重复：$label');
        }
      }
      if (!_isValidAmount(it.amount)) {
        errors.add('第 $n 条现金明细的金额必须是不小于 0 的数字');
      }
      final itemNote = it.note?.trim() ?? '';
      if (itemNote.length > kCashNoteMaxLength) {
        errors.add('第 $n 条现金明细的备注超过 $kCashNoteMaxLength 字');
      }
    }
    return errors;
  }

  /// 规范化：名称 / 备注去首尾空白、空备注置 null、日期去空白；保留传入顺序。
  CashSettings normalized() => CashSettings(
        version: kCashSettingsVersion,
        asOf: asOf?.trim(),
        items: [
          for (final it in items)
            CashItem(
              id: it.id,
              label: it.label.trim(),
              kind: it.kind,
              amount: it.amount,
              note: (it.note?.trim().isEmpty ?? true) ? null : it.note!.trim(),
            ),
        ],
        note: (note?.trim().isEmpty ?? true) ? null : note!.trim(),
        updatedAt: updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'asOf': asOf,
        'items': [for (final it in items) it.toJson()],
        if (note != null && note!.isNotEmpty) 'note': note,
        if (updatedAt != null && updatedAt!.isNotEmpty) 'updatedAt': updatedAt,
      };

  /// 宽松解析（读取用）：缺省字段与未知类型回退安全值。
  factory CashSettings.fromJson(Map<String, dynamic> json) {
    final rawVersion = json['version'];
    final v = rawVersion is num ? rawVersion.toInt() : kCashSettingsVersion;
    final rawAsOf = json['asOf'];
    final rawItems = json['items'];
    final rawNote = json['note'];
    final rawUpdated = json['updatedAt'];
    final items = <CashItem>[];
    if (rawItems is List) {
      var seq = 0;
      for (final e in rawItems) {
        if (e is Map) {
          final item = CashItem.fromJson(e.cast<String, dynamic>());
          // 缺 id / 非字符串 id 时按「名称 + 位置」补一个稳定短 id。
          final hasId = e['id'] is String && (e['id'] as String).trim().isNotEmpty;
          items.add(hasId
              ? item
              : CashItem(
                  id: makeCashId(item.label, seq),
                  label: item.label,
                  kind: item.kind,
                  amount: item.amount,
                  note: item.note,
                ));
          seq++;
        }
      }
    }
    String? str(Object? o) => o is String ? o : (o == null ? null : '$o');
    final asOf = str(rawAsOf);
    final note = str(rawNote);
    final updatedAt = str(rawUpdated);
    return CashSettings(
      version: v,
      asOf: asOf,
      items: items,
      note: (note == null || note.isEmpty) ? null : note,
      updatedAt: (updatedAt == null || updatedAt.isEmpty) ? null : updatedAt,
    );
  }

  /// 解码 `app_meta` 原始字符串：null / 空串 / 坏 JSON / 顶层非对象 → null（不抛）。
  static CashSettings? tryDecode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final d = jsonDecode(raw);
      if (d is Map) return CashSettings.fromJson(d.cast<String, dynamic>());
    } catch (_) {
      // 坏 JSON 视为未配置 / 损坏，由调用方回落 empty，不覆盖原值。
    }
    return null;
  }
}

/// 当前现金快照 JSON 版本。
const int kCashSettingsVersion = 1;

/// 明细条数上限（AC 1.2）。
const int kCashMaxItems = 50;

/// 名称长度上限（去空白后 1–24 字）。
const int kCashLabelMaxLength = 24;

/// 备注长度上限（120 字）。
const int kCashNoteMaxLength = 120;

/// 金额上限（1e12 元，覆盖从万元以下到亿元以内；AC 1.2）。
const double kCashAmountMax = 1e12;

bool _isValidAmount(double v) => v.isFinite && v >= 0 && v <= kCashAmountMax;

final RegExp _isoDateRe = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// 严格 `YYYY-MM-DD` 且为真实日历日（拒绝 2026-02-30、2027/01/02 等）。
bool _isValidIsoDate(String s) {
  final m = _isoDateRe.firstMatch(s);
  if (m == null) return false;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  if (y < 1990 || y > 2100 || mo < 1 || mo > 12 || d < 1 || d > 31) return false;
  final dt = DateTime.utc(y, mo, d);
  return dt.year == y && dt.month == mo && dt.day == d;
}
