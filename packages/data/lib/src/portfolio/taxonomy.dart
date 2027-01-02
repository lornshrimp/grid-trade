// v0.9.2 分类与目标（classification-targets）：赛道标签、目标占比与偏离（需求 1、2）。
//
// 口径边界（.kiro/specs/v0.9.2-classification-targets/design.md §1–§3）：
// - 只存 `app_meta['portfolio.taxonomy']` 的 JSON 文档（版本 1），不建表、不改 schemaVersion；
// - 一只标的至多属于一个主赛道（单标签）；目标是**占场内持仓总市值**的百分比，合计 ≤100%；
// - 三档偏离由「偏离百分点 vs 容差」直接决定（1× / 2× 容差），只陈述事实，不出买卖指令；
// - 校验、归属统计、偏离分档全部是纯 Dart 函数（不依赖 Flutter），界面只调用模型与服务；
// - 坏 JSON / 缺省 / 未知字段一律回落安全值，读取不覆盖原值。

import 'dart:convert';

import 'package:drift/drift.dart' show Variable;

import '../database.dart';
import '../importers/xlsx_reader.dart' show fnv1a64Hex;
import 'portfolio_queries.dart' show HoldingRow;

/// JSON 结构版本（读取时缺省按 1 处理）。
const int kTaxonomyVersion = 1;

/// 版本常量别名（架构蓝图命名）。
const int kTaxonomySettingsVersion = kTaxonomyVersion;

/// 默认容差（百分点）。
const double kTaxonomyDefaultTolerancePp = 5.0;

/// 未分类项的固定 `tagId`（不是真实标签，只用于聚合与筛选）。
const String kUnclassifiedTagId = '__unclassified__';

/// 未分类项的展示名。
const String kUnclassifiedTagName = '未分类';

/// 目标合计的浮点容差（百分点）：合计 ≤ 100.01 视为通过（需求 1.2）。
const double kTaxonomyTargetSumEpsilon = 0.01;

/// 标签名称最大长度（字符数，按 rune 计）。
const int kTaxonomyNameMaxLength = 20;

/// 架构蓝图命名别名。
const int kTagNameMaxLength = kTaxonomyNameMaxLength;

/// 目标合计容差别名。
const double kTargetSumEpsilon = kTaxonomyTargetSumEpsilon;

/// 容差合法区间（百分点）。
const double kTaxonomyToleranceMin = 0.5;
const double kTaxonomyToleranceMax = 50.0;

/// 标签 `id` 合法格式：小写 ASCII 字母 / 数字 / 短横线，1–64 长度。
final RegExp _kTagIdPattern = RegExp(r'^[a-z0-9-]{1,64}$');

/// 一个赛道标签（`id` 稳定、重命名不变；`targetPct` 为空表示只看实际占比、不参与偏离）。
class TaxonomyTag {
  const TaxonomyTag({
    required this.id,
    required this.name,
    this.targetPct,
    this.tolerancePp,
  });

  final String id;
  final String name;

  /// 目标占比（占场内持仓总市值的百分比，0–100）；null = 未设目标。
  final double? targetPct;

  /// 该标签单独设置的容差（百分点）；null = 用设置级默认 [TaxonomySettings.tolerancePp]。
  final double? tolerancePp;

  /// 是否设了目标。
  bool get hasTarget => targetPct != null;

  /// 有效容差：自设优先，否则用设置级默认。
  double toleranceOr(double defaultTolerancePp) => tolerancePp ?? defaultTolerancePp;

  TaxonomyTag copyWith({String? name, double? targetPct, double? tolerancePp, bool clearTarget = false, bool clearTolerance = false}) =>
      TaxonomyTag(
        id: id,
        name: name ?? this.name,
        targetPct: clearTarget ? null : (targetPct ?? this.targetPct),
        tolerancePp: clearTolerance ? null : (tolerancePp ?? this.tolerancePp),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'targetPct': targetPct,
        'tolerancePp': tolerancePp,
      };

  /// 宽松解析：字段类型不对时给安全默认（`id` / `name` 缺失给空串，由校验拦截）。
  factory TaxonomyTag.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawName = json['name'];
    final rawTarget = json['targetPct'];
    final rawTol = json['tolerancePp'];
    final name = rawName is String ? rawName : (rawName == null ? '' : '$rawName');
    var id = rawId is String ? rawId.trim() : (rawId == null ? '' : '$rawId'.trim());
    if (id.isEmpty && name.trim().isNotEmpty) {
      // 缺 id 的旧数据：用名称生成稳定 id，保证可读入而非整份失败。
      id = 'tag-${fnv1a64Hex(name.trim()).substring(0, 8)}';
    }
    return TaxonomyTag(
      id: id,
      name: name,
      targetPct: rawTarget is num ? rawTarget.toDouble() : null,
      tolerancePp: rawTol is num ? rawTol.toDouble() : null,
    );
  }
}

/// 分类与目标设置（存 `app_meta['portfolio.taxonomy']`，版本 1）。
class TaxonomySettings {
  const TaxonomySettings({
    this.version = kTaxonomyVersion,
    this.tolerancePp = kTaxonomyDefaultTolerancePp,
    this.tags = const [],
    this.assignments = const {},
  });

  /// `app_meta` 键名。
  static const String metaKey = 'portfolio.taxonomy';

  /// 默认容差别名（架构蓝图命名）。
  static const double defaultTolerancePp = kTaxonomyDefaultTolerancePp;

  /// 未配置（空）设置。
  static const TaxonomySettings empty = TaxonomySettings();

  final int version;

  /// 设置级默认容差（百分点），默认 5.0，合法 `[0.5, 50]`。
  final double tolerancePp;
  final List<TaxonomyTag> tags;

  /// `code`（大写）→ `tagId`；不保存空值 / 未分类映射。
  final Map<String, String> assignments;

  /// 规范化副本：名称去首尾空白、`code` 大写并去空白、空值映射丢弃、`id` 去空白（不改 id 值）。
  TaxonomySettings normalized() {
    final tags = <TaxonomyTag>[
      for (final t in this.tags)
        TaxonomyTag(
          id: t.id.trim(),
          name: t.name.trim(),
          targetPct: t.targetPct,
          tolerancePp: t.tolerancePp,
        ),
    ];
    final tmp = <String, String>{};
    for (final e in assignments.entries) {
      final code = e.key.trim().toUpperCase();
      final tagId = e.value.trim();
      if (code.isEmpty || tagId.isEmpty) continue;
      tmp[code] = tagId;
    }
    final asg = <String, String>{};
    final keys = tmp.keys.toList()..sort();
    for (final k in keys) {
      asg[k] = tmp[k]!;
    }
    return TaxonomySettings(
      version: version,
      tolerancePp: tolerancePp,
      tags: tags,
      assignments: asg,
    );
  }

  /// 校验并返回中文错误列表；空列表 = 合法（需求 1.2）。
  List<String> validate() {
    final errors = <String>[];
    final seenNames = <String>{};
    final seenIds = <String>{};
    var targetSum = 0.0;
    var hasAnyTarget = false;

    if (!tolerancePp.isFinite || tolerancePp < kTaxonomyToleranceMin || tolerancePp > kTaxonomyToleranceMax) {
      errors.add('默认容差必须在 0.5–50 个百分点之间');
    }

    for (var i = 0; i < tags.length; i++) {
      final t = tags[i];
      final no = i + 1;
      final name = t.name.trim();
      if (name.isEmpty) {
        errors.add('第 $no 个标签的名称不能为空');
      } else if (name.runes.length > kTaxonomyNameMaxLength) {
        errors.add('标签「$name」名称超过 $kTaxonomyNameMaxLength 字');
      } else {
        final key = name.toLowerCase();
        if (seenNames.contains(key)) {
          errors.add('标签名称重复：$name');
        } else {
          seenNames.add(key);
        }
      }
      final id = t.id.trim();
      if (id.isEmpty || !_kTagIdPattern.hasMatch(id)) {
        errors.add('标签 id 非法或重复');
      } else if (seenIds.contains(id)) {
        errors.add('标签 id 非法或重复');
      } else {
        seenIds.add(id);
      }
      final target = t.targetPct;
      if (target != null) {
        if (!target.isFinite || target < 0 || target > 100) {
          errors.add('标签「${name.isEmpty ? '未命名' : name}」的目标占比必须在 0–100 之间');
        } else {
          targetSum += target;
          hasAnyTarget = true;
        }
      }
      final tol = t.tolerancePp;
      if (tol != null && (!tol.isFinite || tol < kTaxonomyToleranceMin || tol > kTaxonomyToleranceMax)) {
        errors.add('标签「${name.isEmpty ? '未命名' : name}」的容差必须在 0.5–50 个百分点之间');
      }
    }

    if (hasAnyTarget && targetSum > 100 + kTaxonomyTargetSumEpsilon) {
      errors.add('目标占比合计 ${_fmtPct(targetSum)}%，不能超过 100%');
    }
    return errors;
  }

  /// 当前有效目标集合（至少一个 `targetPct != null`）。
  bool get hasTargets => tags.any((t) => t.targetPct != null);

  /// 非空目标合计（百分点）。
  double get targetTotalPct =>
      tags.fold<double>(0, (s, t) => s + (t.targetPct ?? 0));

  /// 按 id 找标签；找不到返回 null。
  TaxonomyTag? tagById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final t in tags) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// 代码 → 有效标签 id（命中且标签存在时非 null）。
  String? tagIdFor(String code) {
    final tagId = assignments[code.trim().toUpperCase()];
    if (tagId == null) return null;
    return tagById(tagId) == null ? null : tagId;
  }

  /// 代码 → 标签名（未归类 / 悬空返回 null）。
  String? tagNameFor(String code) => tagById(tagIdFor(code))?.name;

  /// 读取时丢弃指向未知标签的归属；返回清理后的副本与丢弃数量（不写回）。
  ({TaxonomySettings settings, int droppedAssignments}) sanitized() {
    final knownIds = {for (final t in tags) t.id.trim()};
    final kept = <String, String>{};
    var dropped = 0;
    for (final e in assignments.entries) {
      final code = e.key.trim().toUpperCase();
      final tagId = e.value.trim();
      if (code.isEmpty || tagId.isEmpty) continue;
      if (knownIds.contains(tagId)) {
        kept[code] = tagId;
      } else {
        dropped++;
      }
    }
    return (
      settings: TaxonomySettings(
        version: version,
        tolerancePp: tolerancePp,
        tags: tags,
        assignments: kept,
      ),
      droppedAssignments: dropped,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'tolerancePp': tolerancePp,
        'tags': [for (final t in tags) t.toJson()],
        'assignments': assignments,
      };

  /// 宽松解析：缺失 / 类型不对的字段回落安全默认；数值为 int 时按 num 读。
  factory TaxonomySettings.fromJson(Map<String, dynamic> json) {
    final rawVersion = json['version'];
    final version = rawVersion is num ? rawVersion.toInt() : kTaxonomyVersion;
    final rawTol = json['tolerancePp'];
    final tol = rawTol is num ? rawTol.toDouble() : kTaxonomyDefaultTolerancePp;
    final rawTags = json['tags'];
    final tags = <TaxonomyTag>[];
    if (rawTags is List) {
      for (final item in rawTags) {
        if (item is Map) {
          tags.add(TaxonomyTag.fromJson(item.cast<String, dynamic>()));
        }
      }
    }
    final rawAsg = json['assignments'];
    final asg = <String, String>{};
    if (rawAsg is Map) {
      for (final e in rawAsg.entries) {
        final v = e.value;
        if (v is String) asg['${e.key}'] = v;
      }
    }
    return TaxonomySettings(
      version: version,
      tolerancePp: tol,
      tags: tags,
      assignments: asg,
    );
  }

  /// 解码 `app_meta` 原始字符串：null / 空串 / 坏 JSON / 顶层非对象 → null（不抛）。
  static TaxonomySettings? tryDecode(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) return TaxonomySettings.fromJson(decoded.cast<String, dynamic>());
      return null;
    } catch (_) {
      return null;
    }
  }
}

/// 目标偏离等级（三档 + 未设目标）。数值越大越差，便于取最差。
enum TargetDeviationLevel { missing, good, watch, alert }

extension TargetDeviationLevelX on TargetDeviationLevel {
  String get label => switch (this) {
        TargetDeviationLevel.good => '良好',
        TargetDeviationLevel.watch => '留意',
        TargetDeviationLevel.alert => '预警',
        TargetDeviationLevel.missing => '未设目标',
      };

  /// 越差排越前（alert=3、watch=2、good=1、missing=0）。
  int get severity => switch (this) {
        TargetDeviationLevel.alert => 3,
        TargetDeviationLevel.watch => 2,
        TargetDeviationLevel.good => 1,
        TargetDeviationLevel.missing => 0,
      };
}

/// 一个赛道（或「未分类」）的持仓聚合结果。
class TagAllocation {
  const TagAllocation({
    required this.tagId,
    required this.name,
    required this.count,
    required this.marketValue,
    required this.weight,
    required this.targetPct,
    required this.tolerancePp,
    required this.deviationPp,
    required this.level,
  });

  final String tagId;
  final String name;
  final int count;
  final double marketValue;

  /// 市值权重（0..1）。
  final double weight;

  /// 目标占比（百分点）；未分类 / 未设目标为 null。
  final double? targetPct;

  /// 有效容差（百分点）：标签自设或设置级默认。
  final double tolerancePp;

  /// 偏离（百分点，实际 − 目标）；无目标为 null。
  final double? deviationPp;
  final TargetDeviationLevel level;

  /// 是否「未分类」项。
  bool get isUnclassified => tagId == kUnclassifiedTagId;

  /// 实际占比（百分点）。
  double get actualPct => weight * 100;

  /// 文案片段：`超配 +2.3 个百分点` / `低配 −4.5 个百分点` / `未设目标` / `当前无持仓`。
  String get deviationText {
    if (level == TargetDeviationLevel.missing || deviationPp == null) return '未设目标';
    if (count == 0) return '当前无持仓';
    final d = deviationPp!;
    final abs = d.abs().toStringAsFixed(1);
    return d >= 0 ? '超配 +$abs 个百分点' : '低配 −$abs 个百分点';
  }
}

/// 偏离分档（纯函数，需求 2.3）。
///
/// - `targetPct == null` → `missing`（不参与健康项判定）；
/// - 目标 > 0 且实际为 0（`actualWeight == 0`）→ `alert`（当前无持仓）；
/// - `|Δ| ≤ tol` → good；`tol < |Δ| ≤ 2·tol` → watch；`|Δ| > 2·tol` → alert。
TargetDeviationLevel classifyTargetDeviation({
  required double? targetPct,
  required double actualWeight,
  required double tolerancePp,
}) {
  if (targetPct == null) return TargetDeviationLevel.missing;
  // 容差兜底：非法值按默认容差。
  final tol = (tolerancePp.isFinite && tolerancePp >= kTaxonomyToleranceMin && tolerancePp <= kTaxonomyToleranceMax)
      ? tolerancePp
      : kTaxonomyDefaultTolerancePp;
  final actualPct = actualWeight * 100;
  if (actualWeight <= 0) {
    // 目标 0 且实际 0：偏离为 0，属良好；目标 > 0 且实际 0：预警（当前无持仓）。
    return targetPct <= 0 ? TargetDeviationLevel.good : TargetDeviationLevel.alert;
  }
  final delta = (actualPct - targetPct).abs();
  const eps = 1e-9;
  if (delta <= tol + eps) return TargetDeviationLevel.good;
  if (delta <= 2 * tol + eps) return TargetDeviationLevel.watch;
  return TargetDeviationLevel.alert;
}

/// 按标签 + 未分类聚合当前持仓市值与权重（纯函数，需求 2.4）。
///
/// - 只对传入的 `holdings`（当前持仓）聚合；非持仓归属不计入；
/// - `hasTaxonomy == false`（没有任何标签）时返回空列表（默认零侵入）；
/// - 返回列表按市值降序（同值按名称升序）；未分类项 `tagId = kUnclassifiedTagId`、不参与偏移；
/// - 各标签与未分类市值之和与 [totalMarketValue] 的误差 ≤ 0.01 元。
List<TagAllocation> buildTagAllocations(
  List<HoldingRow> holdings, {
  required double totalMarketValue,
  required TaxonomySettings settings,
}) {
  final tags = settings.tags;
  if (tags.isEmpty || holdings.isEmpty) return const [];
  final byId = {for (final t in tags) t.id: t};
  final nameOf = {for (final t in tags) t.id: t.name};

  // 每个标签都出项（含 0 市值，目标 0 实际 0 也需要它来判等级）；
  // 未分类项只在确实有未归类持仓时加入。
  final mv = <String, double>{for (final t in tags) t.id: 0};
  final count = <String, int>{for (final t in tags) t.id: 0};
  final order = <String>[for (final t in tags) t.id];
  var addUnclassified = false;

  void add(String id, double value) {
    if (!mv.containsKey(id)) {
      mv[id] = 0;
      count[id] = 0;
      order.add(id);
    }
    mv[id] = mv[id]! + value;
    count[id] = count[id]! + 1;
  }

  for (final h in holdings) {
    final code = h.code.trim().toUpperCase();
    final tagId = settings.tagIdFor(code);
    if (tagId != null && byId.containsKey(tagId)) {
      add(tagId, h.marketValue);
    } else {
      addUnclassified = true;
      add(kUnclassifiedTagId, h.marketValue);
    }
  }
  if (!addUnclassified) {
    // 没有任何未归类持仓：不生成未分类项（占比 0、不计入统计）。
    mv.remove(kUnclassifiedTagId);
    count.remove(kUnclassifiedTagId);
    order.remove(kUnclassifiedTagId);
  }

  final safeTotal = totalMarketValue.abs() < 1e-9 ? 0.0 : totalMarketValue;

  final out = <TagAllocation>[];
  for (final id in order) {
    final isUn = id == kUnclassifiedTagId;
    final tag = isUn ? null : byId[id];
    final value = mv[id]!;
    final weight = safeTotal <= 0 ? 0.0 : value / safeTotal;
    final targetPct = tag?.targetPct;
    final tol = tag?.tolerancePp ?? settings.tolerancePp;
    final level = classifyTargetDeviation(
      targetPct: targetPct,
      actualWeight: weight,
      tolerancePp: tol,
    );
    final deviation = targetPct == null ? null : weight * 100 - targetPct;
    out.add(TagAllocation(
      tagId: id,
      name: isUn ? kUnclassifiedTagName : (nameOf[id] ?? id),
      count: count[id]!,
      marketValue: value,
      weight: weight,
      targetPct: targetPct,
      tolerancePp: tol,
      deviationPp: deviation,
      level: level,
    ));
  }
  out.sort((a, b) {
    final c = b.marketValue.compareTo(a.marketValue);
    if (c != 0) return c;
    // 未分类排最后（同市值时），其余按名称。
    if (a.isUnclassified != b.isUnclassified) return a.isUnclassified ? 1 : -1;
    return a.name.compareTo(b.name);
  });
  return out;
}

/// 所有有目标标签里最差的一档（需求 2.3 / 3.4）。
TargetDeviationLevel worstTargetLevel(List<TagAllocation> tags) {
  var worst = TargetDeviationLevel.missing;
  for (final t in tags) {
    if (t.targetPct == null) continue;
    if (t.level.severity > worst.severity) worst = t.level;
  }
  return worst;
}

/// 从当前持仓的 `index_name` 生成候选标签与归属（纯函数，不联网、不写库，需求 1.4）。
///
/// - 取非空 `index_name` 去空白、去重，按名称排序生成候选标签（`targetPct` 留空）；
/// - 已有同名标签（不区分大小写）复用其 `id`，不重复添加；
/// - 只为「当前无归属且该指数有持仓」的代码补归属，不覆盖已有归属；
/// - 返回新设置，`assignments` 中保留原有归属。
TaxonomySettings suggestTaxonomyFromIndexes(
  List<HoldingRow> holdings,
  TaxonomySettings current, {
  required String Function(String name) slugify,
}) {
  final existingByName = {for (final t in current.tags) t.name.trim().toLowerCase(): t};
  final existingIds = {for (final t in current.tags) t.id};
  final indexNames = <String>{};
  for (final h in holdings) {
    final n = h.indexName.trim();
    if (n.isNotEmpty) indexNames.add(n);
  }
  final sortedNames = indexNames.toList()..sort();
  final newTags = [...current.tags];
  final nameToId = <String, String>{};
  for (final name in sortedNames) {
    final key = name.toLowerCase();
    final existing = existingByName[key];
    if (existing != null) {
      nameToId[name] = existing.id;
      continue;
    }
    var id = slugify(name);
    var seq = 1;
    while (existingIds.contains(id) || newTags.any((t) => t.id == id)) {
      id = '${slugify(name)}-$seq';
      seq++;
    }
    existingIds.add(id);
    newTags.add(TaxonomyTag(id: id, name: name));
    nameToId[name] = id;
  }
  final assignments = <String, String>{...current.assignments};
  for (final h in holdings) {
    final code = h.code.trim().toUpperCase();
    if (assignments.containsKey(code)) continue;
    final idx = h.indexName.trim();
    if (idx.isEmpty) continue;
    final id = nameToId[idx];
    if (id == null) continue;
    assignments[code] = id;
  }
  return TaxonomySettings(
    version: current.version,
    tolerancePp: current.tolerancePp,
    tags: newTags,
    assignments: assignments,
  );
}

/// 标签 id 生成：`tag-` + FNV-1a 64 位十六进制前 8 位（稳定、ASCII 安全，重命名不改 id）。
String taxonomySlugify(String name) =>
    'tag-${fnv1a64Hex(name.trim()).substring(0, 8)}';

String _fmtPct(double v) => v.toStringAsFixed(1);

// ────────────────────────────── 服务 ──────────────────────────────

/// 分类与目标的读写服务（`app_meta['portfolio.taxonomy']`）。
///
/// 边界（design §2.3 / §3.1）：
/// - 只读写 `app_meta` 的一个 JSON 文档，**不建表、不改 schemaVersion**，不新增依赖；
/// - 读取遇到缺失 / 空串 / 坏 JSON / 顶层非对象：返回 `TaxonomySettings.empty`，
///   **绝不写库、不覆盖原值**，只在 [loadError] 记一句中文提示；
/// - 保存先 `normalized()` → `sanitized()` → `validate()`，校验失败抛 [ArgumentError]（中文消息）且不写库；
/// - 写入是单条 SQL 的原子 upsert。
class TaxonomyService {
  TaxonomyService(this.db);

  final AppDatabase db;

  /// 最近一次 [load] 是否遇到损坏 JSON / 顶层非对象（null = 正常）。
  String? _loadError;

  static const String _kLoadErrorText = '分类与目标配置已损坏，已回落为空设置';

  /// 读取分类设置（缺失 / 损坏回落 `TaxonomySettings.empty`，不写库、不覆盖原值）。
  Future<TaxonomySettings> load() async {
    _loadError = null;
    final rows = await db.customSelect(
      'SELECT value FROM app_meta WHERE key = ?',
      variables: [Variable<String>(TaxonomySettings.metaKey)],
      readsFrom: {db.appMeta},
    ).get();
    if (rows.isEmpty) return TaxonomySettings.empty;
    final raw = rows.first.data['value'];
    if (raw == null) return TaxonomySettings.empty;
    final text = '$raw';
    if (text.trim().isEmpty) return TaxonomySettings.empty;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        final s = TaxonomySettings.fromJson(decoded.cast<String, dynamic>());
        return s.sanitized().settings;
      }
      _loadError = _kLoadErrorText;
      return TaxonomySettings.empty;
    } catch (_) {
      _loadError = _kLoadErrorText;
      return TaxonomySettings.empty;
    }
  }

  /// 保存分类设置：规范化 → 清理悬空归属 → 校验 → 单条 upsert；返回实际落库设置。
  ///
  /// 校验失败抛 [ArgumentError]（多条错误用 `；` 连接）且**不写库**。
  Future<TaxonomySettings> save(TaxonomySettings s) async => (await saveWithReport(s)).settings;

  /// 同 [save]，额外返回被清理的悬空归属数量（需求 1.3「删除标签返回受影响只数」）。
  Future<({TaxonomySettings settings, int droppedAssignments})> saveWithReport(TaxonomySettings s) async {
    final norm = s.normalized();
    final cleaned = norm.sanitized();
    final errors = cleaned.settings.validate();
    if (errors.isNotEmpty) {
      throw ArgumentError(errors.join('；'));
    }
    final stored = TaxonomySettings(
      version: kTaxonomyVersion,
      tolerancePp: cleaned.settings.tolerancePp,
      tags: cleaned.settings.tags,
      assignments: cleaned.settings.assignments,
    );
    await db.customStatement(
      'INSERT INTO app_meta (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [TaxonomySettings.metaKey, jsonEncode(stored.toJson())],
    );
    _loadError = null;
    return (settings: stored, droppedAssignments: cleaned.droppedAssignments);
  }

  /// 删除标签并同事务清除它的全部归属，返回受影响只数（需求 1.3）。
  ///
  /// 标签不存在时原样返回（`cleared = 0`）。删除后目标合计自然下降。
  Future<({TaxonomySettings settings, int cleared})> deleteTag(String tagId) async {
    final id = tagId.trim();
    final cur = await load();
    if (!cur.tags.any((t) => t.id == id)) {
      return (settings: cur, cleared: 0);
    }
    final remaining = [for (final t in cur.tags) if (t.id != id) t];
    final kept = <String, String>{};
    var cleared = 0;
    for (final e in cur.assignments.entries) {
      if (e.value == id) {
        cleared++;
      } else {
        kept[e.key] = e.value;
      }
    }
    final saved = await save(TaxonomySettings(
      version: cur.version,
      tolerancePp: cur.tolerancePp,
      tags: remaining,
      assignments: kept,
    ));
    return (settings: saved, cleared: cleared);
  }

  /// 显式清空：删除 `app_meta['portfolio.taxonomy']`（已不存在时无副作用）。
  Future<void> clear() async {
    await db.customStatement('DELETE FROM app_meta WHERE key = ?', [TaxonomySettings.metaKey]);
    _loadError = null;
  }

  /// 批量设置 / 清除归属：`null` 或空串表示清除；`tagId` 必须存在于当前标签，否则抛中文错误。
  ///
  /// 一次 load-modify-save；完成后写库并返回新设置。
  Future<TaxonomySettings> assignMany(Map<String, String?> edits) async {
    final cur = await load();
    final validIds = {for (final t in cur.tags) t.id};
    final missing = <String>[];
    for (final e in edits.entries) {
      final tagId = e.value?.trim() ?? '';
      if (tagId.isEmpty) continue;
      if (!validIds.contains(tagId)) missing.add(tagId);
    }
    if (missing.isNotEmpty) {
      throw ArgumentError('标签不存在：${missing.toSet().join('、')}');
    }
    final next = <String, String>{...cur.assignments};
    for (final e in edits.entries) {
      final code = e.key.trim().toUpperCase();
      if (code.isEmpty) continue;
      final tagId = e.value?.trim() ?? '';
      if (tagId.isEmpty) {
        next.remove(code);
      } else {
        next[code] = tagId;
      }
    }
    return db.transaction(() => save(TaxonomySettings(
          version: cur.version,
          tolerancePp: cur.tolerancePp,
          tags: cur.tags,
          assignments: next,
        )));
  }

  /// 清理非当前持仓代码的归属（保留当前持仓），返回清理后的设置与清理数量。
  Future<({TaxonomySettings settings, int cleared})> removeOrphanAssignments(Set<String> heldCodes) async {
    final cur = await load();
    final held = {for (final c in heldCodes) c.trim().toUpperCase()};
    final kept = <String, String>{};
    var cleared = 0;
    for (final e in cur.assignments.entries) {
      if (held.contains(e.key)) {
        kept[e.key] = e.value;
      } else {
        cleared++;
      }
    }
    if (cleared == 0) return (settings: cur, cleared: 0);
    final saved = await db.transaction(() => save(TaxonomySettings(
          version: cur.version,
          tolerancePp: cur.tolerancePp,
          tags: cur.tags,
          assignments: kept,
        )));
    return (settings: saved, cleared: cleared);
  }

  /// 从当前持仓的 `index_name` 生成候选标签与归属（不写库，返回给界面编辑）。
  Future<TaxonomySettings> suggestFromIndex() async {
    final cur = await load();
    final holdings = await _currentHoldings();
    return suggestTaxonomyFromIndexes(holdings, cur, slugify: taxonomySlugify);
  }

  /// 当前持仓代码 + 已绑定指数名（取最新持仓日 `fact_position_daily`，与组合页同口径：
  /// 按代码聚合、`holding_qty > 0`）。
  Future<List<HoldingRow>> _currentHoldings() async {
    final out = <HoldingRow>[];
    try {
      final rows = await db.customSelect(
        '''SELECT a.code AS code, COALESCE(i.index_name, '') AS index_name
           FROM fact_position_daily p
           JOIN dim_accounts a ON a.id = p.account_id
           LEFT JOIN dim_instruments i ON i.code = a.code
           WHERE p.date = (SELECT MAX(date) FROM fact_position_daily)
             AND p.holding_qty > 0
           GROUP BY a.code
           HAVING SUM(p.holding_qty) > 0''',
        readsFrom: {db.factPositionDaily, db.dimAccounts, db.dimInstruments},
      ).get();
      for (final r in rows) {
        final code = (r.data['code'] as String? ?? '').trim();
        if (code.isEmpty) continue;
        out.add(HoldingRow(
          code: code,
          name: code,
          type: '',
          way: '',
          indexName: (r.data['index_name'] as String? ?? '').trim(),
          qty: 0,
          marketValue: 0,
          investCost: 0,
          weight: 0,
          todayPct: null,
          lastTradeDate: null,
          accountCount: 1,
          unpriced: false,
        ));
      }
    } catch (_) {
      // 空库 / 表缺失：给空列表，不阻断。
    }
    return out;
  }

  /// 最近一次 [load] 遇到的损坏 / 类型异常的中文短描述；正常或未加载时为 null。
  Future<String?> loadError() async => _loadError;
}
