// 列映射记忆（v0.6 列映射向导）：存 app_meta，键 `import.trade_mapping.<表头指纹>`。
//
// - 不改表结构（app_meta 已有 key/value），不需要 schema 迁移；
// - 最多保留 [TradeMappingStore.maxEntries] 套，写入时按 last_used_at 淘汰最旧；
// - 每条值 JSON：TradeMapping 的 toJson + fingerprint + last_used_at；
// - 删除只影响记忆，不影响已导入的流水数据。

import 'dart:convert';

import 'package:drift/drift.dart';

import '../database.dart';
import 'trade_mapping.dart';

/// 一条已保存的列映射（含指纹与最后使用时间）。
class SavedTradeMapping {
  const SavedTradeMapping({
    required this.fingerprint,
    required this.mapping,
    required this.lastUsedAt,
  });

  final String fingerprint;
  final TradeMapping mapping;

  /// 最后使用时间（UTC ISO 字符串；列表按它倒序）。
  final String lastUsedAt;
}

class TradeMappingStore {
  TradeMappingStore(this.db);

  final AppDatabase db;

  static const String keyPrefix = 'import.trade_mapping.';
  static const int maxEntries = 5;

  String _key(String fingerprint) => '$keyPrefix$fingerprint';

  /// 按表头指纹读取映射；没有或数据损坏时返回 null。
  Future<TradeMapping?> load(String fingerprint) async {
    final row = await (db.select(db.appMeta)..where((t) => t.key.equals(_key(fingerprint)))).getSingleOrNull();
    if (row == null) return null;
    try {
      final m = jsonDecode(row.value);
      if (m is Map) return TradeMapping.fromJson(m.cast<String, dynamic>());
    } catch (_) {
      // 损坏的记忆按未命中处理
    }
    return null;
  }

  /// 保存或更新映射（刷新 last_used_at），然后按 last_used_at 只保留最近 [maxEntries] 套。
  Future<void> save(String fingerprint, TradeMapping mapping, {DateTime? now}) async {
    final ts = (now ?? DateTime.now()).toUtc().toIso8601String();
    final payload = <String, dynamic>{
      ...mapping.toJson(),
      'fingerprint': fingerprint,
      'last_used_at': ts,
    };
    await db.into(db.appMeta).insert(
          AppMetaCompanion.insert(key: _key(fingerprint), value: jsonEncode(payload)),
          mode: InsertMode.insertOrReplace,
        );
    final all = await list();
    if (all.length > maxEntries) {
      for (final old in all.sublist(maxEntries)) {
        await delete(old.fingerprint);
      }
    }
  }

  /// 全部已保存的映射（最后使用时间倒序）。
  Future<List<SavedTradeMapping>> list() async {
    final rows = await (db.select(db.appMeta)..where((t) => t.key.like('$keyPrefix%'))).get();
    final out = <SavedTradeMapping>[];
    for (final r in rows) {
      try {
        final m = jsonDecode(r.value);
        if (m is! Map) continue;
        final map = m.cast<String, dynamic>();
        final fp = '${map['fingerprint'] ?? r.key.substring(keyPrefix.length)}';
        out.add(SavedTradeMapping(
          fingerprint: fp,
          mapping: TradeMapping.fromJson(map),
          lastUsedAt: '${map['last_used_at'] ?? ''}',
        ));
      } catch (_) {
        // 损坏的记忆忽略
      }
    }
    out.sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
    return out;
  }

  /// 删除一条记忆（只删 app_meta，不动已导入数据）。
  Future<bool> delete(String fingerprint) async {
    final n = await (db.delete(db.appMeta)..where((t) => t.key.equals(_key(fingerprint)))).go();
    return n > 0;
  }
}