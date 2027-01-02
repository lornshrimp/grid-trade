/// 估值口径设置、代理映射与统一估值键解析（v1.1）。
///
/// `app_meta` 键：
/// - `valuation.algo_version`：`auto_v2`（缺省）或 `legacy`；
/// - `valuation.last_auto_sync_date`：自动估值自然日节流依据（YYYY-MM-DD）；
/// - `valuation.proxy_map`：JSON `{本地指数代码: 蛋卷 index_code}`（覆盖/并入内置保守默认表）；
/// - `valuation.industry_map`：JSON `{归一后行业名: 本地指数代码}`（行业映射覆盖/扩展）；
/// - `valuation.pb_primary_codes`：JSON 字符串数组（显式指定 PB 主导的本地指数代码）；
/// - `valuation.dj_index_meta`：JSON `{djCode: {name, pbFlag, updatedAt}}`（蛋卷列表缓存）。
library;

import 'dart:convert';

import 'package:core_calc/core_calc.dart';
import 'package:drift/drift.dart';

import '../database.dart';
import '../valuation/danjuan_provider.dart';

const String kValAlgoKey = 'valuation.algo_version';
const String kValLastAutoSyncKey = 'valuation.last_auto_sync_date';
const String kValProxyMapKey = 'valuation.proxy_map';
const String kValIndustryMapKey = 'valuation.industry_map';
const String kValPbPrimaryCodesKey = 'valuation.pb_primary_codes';
const String kValDjIndexMetaKey = 'valuation.dj_index_meta';

/// 读 `app_meta`（不存在返回 null）。
Future<String?> appMetaGet(AppDatabase db, String key) async {
  final rows = await db.customSelect(
    'SELECT value FROM app_meta WHERE key = ?',
    variables: [Variable<String>(key)],
  ).get();
  if (rows.isEmpty) return null;
  final v = rows.first.data['value'];
  return v == null ? null : '$v';
}

/// 写 `app_meta`（upsert）。
Future<void> appMetaSet(AppDatabase db, String key, String value) async {
  await db.customStatement(
    'INSERT INTO app_meta (key, value) VALUES (?, ?) '
    'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
    [key, value],
  );
}

/// `valuation.algo_version` 读写助手（缺省视为 `auto_v2`）。
class ValuationAlgoSetting {
  /// 读取当前口径设置；`CalcMode.compat` 不走这里（调用处恒忽略）。
  static Future<ValuationAlgo> read(AppDatabase db) async =>
      ValuationAlgo.parse(await appMetaGet(db, kValAlgoKey));

  static Future<void> write(AppDatabase db, ValuationAlgo algo) =>
      appMetaSet(db, kValAlgoKey, algo.storage);
}

/// 内置保守代理估值表：首版不内置任何代理（宁缺毋滥：未覆盖指数按价格位置计算），
/// 用户可在 `valuation.proxy_map` 里显式配置 `{本地指数代码: 蛋卷 index_code}`。
const Map<String, String> kDefaultProxyMap = {};

Map<String, String> _decodeStringMap(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const {};
  try {
    final d = jsonDecode(raw);
    if (d is! Map) return const {};
    final out = <String, String>{};
    for (final e in d.entries) {
      final k = e.key.toString().trim();
      final v = e.value?.toString().trim() ?? '';
      if (k.isNotEmpty && v.isNotEmpty) out[k] = v;
    }
    return out;
  } catch (_) {
    return const {};
  }
}

/// 读取代理映射：内置默认表 ∪ `valuation.proxy_map`（后者覆盖前者）；key 统一大写本地代码，
/// value 归一为蛋卷归一代码（`SH000300` → `000300`）。
Future<Map<String, String>> readProxyMap(AppDatabase db) async {
  final user = _decodeStringMap(await appMetaGet(db, kValProxyMapKey));
  final out = <String, String>{};
  for (final e in kDefaultProxyMap.entries) {
    out[e.key.trim().toUpperCase()] = normalizeDanjuanIndexCode(e.value);
  }
  for (final e in user.entries) {
    out[e.key.trim().toUpperCase()] = normalizeDanjuanIndexCode(e.value);
  }
  return out;
}

/// 读取行业映射覆盖表（`valuation.industry_map`，key 已归一行业名）。
Future<Map<String, String>> readIndustryMapOverride(AppDatabase db) async {
  final user = _decodeStringMap(await appMetaGet(db, kValIndustryMapKey));
  final out = <String, String>{};
  for (final e in user.entries) {
    out[normalizeIndustryKey(e.key)] = e.value.trim().toUpperCase();
  }
  return out;
}

/// 行业名归一键：去空白、大写（用于映射表 key 匹配）。
String normalizeIndustryKey(String s) => s.replaceAll(RegExp(r'[\s\u3000]+'), '').toUpperCase();

/// 读取 `valuation.pb_primary_codes`（null = 未显式覆盖）。
Future<Set<String>?> readPbPrimaryOverride(AppDatabase db) async {
  final raw = await appMetaGet(db, kValPbPrimaryCodesKey);
  if (raw == null || raw.trim().isEmpty) return null;
  try {
    final d = jsonDecode(raw);
    if (d is! List) return null;
    final out = <String>{};
    for (final x in d) {
      final s = x?.toString().trim().toUpperCase() ?? '';
      if (s.isNotEmpty) out.add(s);
    }
    return out.isEmpty ? null : out;
  } catch (_) {
    return null;
  }
}

/// 估值键解析上下文（从 `app_meta` 读取）。
class ValuationKeyContext {
  const ValuationKeyContext({
    required this.proxyMap,
    required this.djNames,
    required this.djPbFlags,
    this.pbPrimaryOverride,
  });

  /// 本地指数代码（大写）→ 蛋卷归一代码
  final Map<String, String> proxyMap;

  /// 蛋卷归一代码 → 蛋卷名称
  final Map<String, String> djNames;

  /// 蛋卷归一代码 → pbFlag
  final Map<String, bool> djPbFlags;

  /// `valuation.pb_primary_codes`（null = 未显式覆盖）
  final Set<String>? pbPrimaryOverride;
}

Future<ValuationKeyContext> loadValuationKeyContext(AppDatabase db) async {
  final proxyMap = await readProxyMap(db);
  final names = <String, String>{};
  final flags = <String, bool>{};
  final rawMeta = await appMetaGet(db, kValDjIndexMetaKey);
  if (rawMeta != null && rawMeta.trim().isNotEmpty) {
    try {
      final d = jsonDecode(rawMeta);
      if (d is Map) {
        for (final e in d.entries) {
          final norm = normalizeDanjuanIndexCode(e.key.toString());
          final v = e.value;
          if (v is Map) {
            final nm = (v['name'] ?? '').toString().trim();
            if (nm.isNotEmpty) names[norm] = nm;
            final pf = v['pbFlag'];
            if (pf is bool) flags[norm] = pf;
          }
        }
      }
    } catch (_) {
      // 缓存损坏视为空
    }
  }
  final override = await readPbPrimaryOverride(db);
  return ValuationKeyContext(proxyMap: proxyMap, djNames: names, djPbFlags: flags, pbPrimaryOverride: override);
}

/// 估值键解析结果。
class ValuationKeyResolution {
  const ValuationKeyResolution({required this.effectiveKeyByLocalCode, required this.proxyKeyByDj});

  /// 本地指数代码（大写）→ 有效估值键（代理映射生效时为代理估值键）
  final Map<String, String> effectiveKeyByLocalCode;

  /// 蛋卷归一代码 → 代理规范估值键（仅含已配置的代理目标）
  final Map<String, String> proxyKeyByDj;
}

/// 纯函数：本地指数 → 估值键（含代理映射）。
///
/// - 直接命中：本地指数 `X` 的估值键 = `rawKeyByLocalCode[X]`（即 `valuation_name` 非空优先，否则 `name`）；
/// - 代理：`proxyMap[X] = djNorm` → 代理规范估值键 = 本地已存在对应指数（代码 == djNorm）时取该本地指数的
///   估值键；否则本地有同名指数（名称 == 蛋卷名称）时取它的估值键；否则取蛋卷名称（无名称则 djNorm）。
ValuationKeyResolution resolveValuationKeys({
  required Map<String, String> rawKeyByLocalCode,
  required Map<String, String> localNameByCode,
  required Map<String, String> proxyMap,
  required Map<String, String> djNameByNormCode,
}) {
  final rawUpper = {for (final e in rawKeyByLocalCode.entries) e.key.trim().toUpperCase(): e.value};
  final nameUpper = {for (final e in localNameByCode.entries) e.key.trim().toUpperCase(): e.value.trim()};
  final proxyKeyByDj = <String, String>{};
  final effective = <String, String>{...rawUpper};

  for (final e in proxyMap.entries) {
    final local = e.key.trim().toUpperCase();
    final dj = normalizeDanjuanIndexCode(e.value);
    if (local.isEmpty || dj.isEmpty) continue;
    String key;
    if (rawUpper.containsKey(dj)) {
      key = rawUpper[dj]!;
    } else {
      final djName = (djNameByNormCode[dj] ?? '').trim();
      String? byName;
      if (djName.isNotEmpty) {
        for (final le in nameUpper.entries) {
          if (le.value == djName) {
            byName = rawUpper[le.key];
            break;
          }
        }
      }
      key = byName ?? (djName.isNotEmpty ? djName : dj);
    }
    proxyKeyByDj[dj] = key;
    if (rawUpper.containsKey(local) || localNameByCode.containsKey(local)) {
      effective[local] = key;
    } else {
      // 本地没有该指数维度也保留代理键，便于调用方按代理写入
      effective[local] = key;
    }
  }
  return ValuationKeyResolution(effectiveKeyByLocalCode: effective, proxyKeyByDj: proxyKeyByDj);
}

/// `effectiveValuationKey`：有代理映射且该代理已落库（存在估值行）时返回代理规范估值键，否则返回原估值键。
String effectiveValuationKey(
  String localIndexCode,
  String localValName,
  Map<String, String> proxyMap,
  Map<String, String> proxyCanonicalKeyByDj, {
  required Set<String> existingValuationNames,
}) {
  final c = localIndexCode.trim().toUpperCase();
  final dj = proxyMap[c];
  if (dj != null) {
    final pk = proxyCanonicalKeyByDj[normalizeDanjuanIndexCode(dj)];
    if (pk != null && pk.isNotEmpty && existingValuationNames.contains(pk)) return pk;
  }
  return localValName;
}

/// DB 感知的估值键解析：从 `dim_indices`（为空时退回指数型 `dim_instruments`）构建本地指数估值键，
/// 应用代理映射；只有代理估值键在 `fact_valuations` 已有行时才让代理生效（否则回退本地原键）。
Future<({ValuationKeyResolution resolution, ValuationKeyContext context})> loadValuationKeyResolution(AppDatabase db) async {
  final rawByCode = <String, String>{};
  final nameByCode = <String, String>{};
  final idxRows = await db.select(db.dimIndices).get();
  for (final r in idxRows) {
    final c = r.code.trim().toUpperCase();
    if (c.isEmpty) continue;
    final nm = (r.name ?? '').trim();
    final vn = (r.valuationName ?? '').trim();
    rawByCode[c] = vn.isNotEmpty ? vn : (nm.isNotEmpty ? nm : c);
    nameByCode[c] = nm.isNotEmpty ? nm : c;
  }
  if (rawByCode.isEmpty) {
    final insRows = await db.select(db.dimInstruments).get();
    for (final r in insRows) {
      if ((r.investType ?? '') != '指数' && (r.investWay ?? '') != '指数') continue;
      final c = r.code.trim().toUpperCase();
      final nm = (r.name ?? '').trim();
      if (c.isEmpty || nm.isEmpty) continue;
      rawByCode[c] = nm;
      nameByCode[c] = nm;
    }
  }
  final ctx = await loadValuationKeyContext(db);
  final res = resolveValuationKeys(
    rawKeyByLocalCode: rawByCode,
    localNameByCode: nameByCode,
    proxyMap: ctx.proxyMap,
    djNameByNormCode: ctx.djNames,
  );
  final existing = (await db.customSelect('SELECT DISTINCT index_name AS n FROM fact_valuations').get())
      .map((r) => (r.data['n'] ?? '').toString().trim())
      .where((s) => s.isNotEmpty)
      .toSet();
  final effective = <String, String>{};
  for (final e in res.effectiveKeyByLocalCode.entries) {
    final raw = rawByCode[e.key] ?? e.value;
    effective[e.key] = effectiveValuationKey(
      e.key,
      raw,
      ctx.proxyMap,
      res.proxyKeyByDj,
      existingValuationNames: existing,
    );
  }
  return (
    resolution: ValuationKeyResolution(effectiveKeyByLocalCode: effective, proxyKeyByDj: res.proxyKeyByDj),
    context: ctx,
  );
}

/// 用于写入侧（自动估值）：本地指数 → 蛋卷估值目标（直接或代理）。
class ValuationTarget {
  const ValuationTarget({
    required this.localIndexCode,
    required this.djNormCode,
    required this.djCodeRaw,
    required this.djName,
    required this.isProxy,
    required this.valuationKey,
  });

  final String localIndexCode;

  /// 归一后的蛋卷代码（如 `000300`、`930652`）
  final String djNormCode;

  /// 蛋卷原始代码（如 `SH000300`、`CSI930652`），拉历史时用
  final String djCodeRaw;
  final String djName;
  final bool isProxy;

  /// 写入 `fact_valuations.index_name` 的规范估值键
  final String valuationKey;
}

/// 本地指数 → 蛋卷估值目标解析（纯函数）。
///
/// 顺序按 AC 4.2：① 本地代码（数字归一）== 蛋卷归一代码 → 直接命中；② 归一化名称与蛋卷 name 一致
/// → 直接命中；③ 代理映射（`proxyMap[本地代码]` = 蛋卷代码）→ `isProxy=true`；④ 都不命中 → null（未覆盖）。
ValuationTarget? matchValuationTarget({
  required String localIndexCode,
  String? localIndexName,
  String? localValuationName,
  required List<DanjuanIndexItem> djItems,
  required Map<String, String> proxyMap,
  required Map<String, String> localNameByLocalCode,
  required Map<String, String> rawKeyByLocalCode,
}) {
  final code = localIndexCode.trim().toUpperCase();
  final normName = _normValName(localIndexName ?? '');
  final normValName = _normValName(localValuationName ?? '');
  DanjuanIndexItem? direct;
  for (final it in djItems) {
    if (normalizeDanjuanIndexCode(it.djCode) == code) {
      direct = it;
      break;
    }
  }
  if (direct == null && (normName.isNotEmpty || normValName.isNotEmpty)) {
    for (final it in djItems) {
      final n = _normValName(it.name);
      if (n.isNotEmpty && (n == normName || n == normValName)) {
        direct = it;
        break;
      }
    }
  }
  if (direct != null) {
    final key = rawKeyByLocalCode[code] ??
        (localValuationName?.trim().isNotEmpty == true
            ? localValuationName!.trim()
            : (localIndexName?.trim().isNotEmpty == true ? localIndexName!.trim() : direct.name));
    return ValuationTarget(
      localIndexCode: code,
      djNormCode: normalizeDanjuanIndexCode(direct.djCode),
      djCodeRaw: direct.djCode,
      djName: direct.name,
      isProxy: false,
      valuationKey: key,
    );
  }
  final djProxyRaw = proxyMap[code];
  if (djProxyRaw != null && djProxyRaw.isNotEmpty) {
    final djNorm = normalizeDanjuanIndexCode(djProxyRaw);
    DanjuanIndexItem? p;
    for (final it in djItems) {
      if (normalizeDanjuanIndexCode(it.djCode) == djNorm) {
        p = it;
        break;
      }
    }
    if (p != null) {
      final res = resolveValuationKeys(
        rawKeyByLocalCode: rawKeyByLocalCode,
        localNameByCode: localNameByLocalCode,
        proxyMap: {code: djProxyRaw},
        djNameByNormCode: {djNorm: p.name},
      );
      return ValuationTarget(
        localIndexCode: code,
        djNormCode: djNorm,
        djCodeRaw: p.djCode,
        djName: p.name,
        isProxy: true,
        valuationKey: res.proxyKeyByDj[djNorm] ?? res.effectiveKeyByLocalCode[code] ?? p.name,
      );
    }
  }
  return null;
}

String _normValName(String s) => s.replaceAll(RegExp(r'[\s\u3000]+'), '').toUpperCase();
