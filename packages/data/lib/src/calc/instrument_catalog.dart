// 品种目录：在线搜索 → 写入/补全 dim_instruments 维度（代码 / 名称 / 类型 / 方式）。
//
// 新流程下不再依赖 PBIX 迁移来获得品种维度：
//  - 手动「添加标的」：在线搜索（东财搜索建议接口）选中一条 → upsert 品种 + 加入追踪；
//  - 导入交易流水：流水里出现的品种先由 ImportService 建占位行（code + name），
//    再由 InstrumentCatalogService 按代码在线解析补齐 投资类型（股票/基金）与 投资方式（场内）。
// 已有行情/迁移数据的品种只补缺失字段，不覆盖已有的对应指数、参考比例、分组等。

import 'package:drift/drift.dart';

import '../database.dart';
import '../market/market_models.dart';
import 'tracking_service.dart';

/// 可供绑定的指数候选（来源：dim_indices ∪ dim_instruments 指数行）。
class IndexCandidate {
  const IndexCandidate({
    required this.code,
    required this.name,
    this.valuationName,
    this.source = 'dim_indices',
  });

  final String code;
  final String name;

  /// 股指估值表中的「股指名称」
  final String? valuationName;
  final String source;

  String get label => name == code || name.isEmpty ? code : '$code  $name';
}

/// 维护界面用：追踪标的 + 当前指数关联/参考比例。
class InstrumentLinkView {
  const InstrumentLinkView({
    required this.code,
    this.name,
    this.investType,
    this.isHeld = false,
    this.heldQty = 0,
    this.indexCode,
    this.indexName,
    this.refRatio,
    this.effectiveIndexCode,
    this.byNameOnly = false,
    this.linkSource,
    this.linkLocked = false,
  });

  final String code;
  final String? name;
  final String? investType;
  final bool isHeld;
  final double heldQty;
  final String? indexCode;
  final String? indexName;
  final double? refRatio;

  /// 当前生效的指数代码（显式 indexCode 优先；否则尝试用旧版 indexName 匹配指数候选）
  final String? effectiveIndexCode;

  /// true 表示仅靠旧版 indexName 按名称匹配，尚未显式保存 indexCode
  final bool byNameOnly;

  /// 指数关联来源（v1.1：manual / f10_benchmark / industry_map / industry_bk / correlation / name_match；旧数据 null）
  final String? linkSource;

  /// 手工锁定（true 时自动关联一律跳过）
  final bool linkLocked;
}

/// 保存指数关联的结果（用于决定后续同步/计算方式）。
class InstrumentLinkUpdate {
  const InstrumentLinkUpdate({
    required this.changed,
    required this.indexChanged,
    required this.needsIndexSync,
    this.metaChanged = false,
  });

  /// 绑定数据（指数代码 / 名称 / 参考比例）是否变化
  final bool changed;
  final bool indexChanged;
  final bool needsIndexSync;

  /// 仅来源/锁定标记变化（不触发重算）
  final bool metaChanged;
}

/// 指数关联建议的置信度（纯本地名称/代码匹配，不联网）。
enum IndexLinkConfidence { high, medium, low, none }

/// 单只标的的指数关联建议（批量补齐弹窗用）。
class IndexLinkSuggestion {
  const IndexLinkSuggestion({
    required this.code,
    this.name,
    this.investType,
    this.isHeld = false,
    this.heldQty = 0,
    this.heldWeight,
    this.indexCode,
    this.indexName,
    this.refRatio,
    this.byNameOnly = false,
    this.candidate,
    this.confidence = IndexLinkConfidence.none,
    this.reason = '',
    this.linkSource,
    this.linkLocked = false,
  });

  final String code;
  final String? name;
  final String? investType;
  final bool isHeld;
  final double heldQty;

  /// 最新持仓日该标的占总持仓市值的比例（无持仓数据时为 null）
  final double? heldWeight;

  /// 当前已显式绑定的指数代码（仅按名称匹配的旧版记录为 null）
  final String? indexCode;
  final String? indexName;
  final double? refRatio;

  /// true 表示仅靠旧版 index_name 按名称匹配，尚未显式保存 index_code
  final bool byNameOnly;

  /// 推荐候选（无匹配时为 null）
  final IndexCandidate? candidate;
  final IndexLinkConfidence confidence;

  /// 一句中文依据
  final String reason;

  /// 指数关联来源（v1.1；旧数据 null）
  final String? linkSource;

  /// 手工锁定
  final bool linkLocked;

  /// 已显式绑定（非仅按名称）
  bool get bound => (indexCode ?? '').isNotEmpty && !byNameOnly;

  /// 推荐直接采用的指数代码（无候选时 null）
  String? get suggestedIndexCode => candidate?.code;
}

/// 批量保存指数关联的一条修改：[indexCode] 为 null/空表示清除绑定。
/// [source]（v1.1）：记录关联来源（手工保存缺省写 `manual`；自动任务写实际来源）。
class IndexLinkBatchEdit {
  const IndexLinkBatchEdit({required this.code, this.indexCode, this.refRatio, this.source});

  final String code;
  final String? indexCode;
  final double? refRatio;
  final String? source;
}

/// 批量保存指数关联的结果。
class IndexLinkBatchResult {
  const IndexLinkBatchResult({
    required this.changed,
    required this.skipped,
    required this.cleared,
    required this.indexCodes,
    required this.needsIndexSync,
  });

  final int changed;
  final int skipped;

  /// 本次被清除绑定的只数（原已绑定 → 改为不绑定）
  final int cleared;

  /// 发生变化的指数代码（新增/改绑；清除的不计）
  final Set<String> indexCodes;
  final bool needsIndexSync;
}

/// 名称匹配结果（[suggestLinkFor] 的返回值）。
class IndexLinkMatch {
  const IndexLinkMatch(this.candidate, this.confidence, this.reason);

  final IndexCandidate? candidate;
  final IndexLinkConfidence confidence;
  final String reason;
}

/// 批量补齐指数关联写入 `recalc_queue` 时使用的 reason 标记。
const String kIndexLinkBatchReason = 'index_link_batch';

String _compactName(String s) => s.replaceAll(RegExp(r'[\s\u3000]+'), '').toUpperCase();

/// 归一化指数/标的名称：去空白、去括号内容、大写、去常见后缀（ETF/联接/LOF/指数/基金）。
String normalizeIndexName(String s) {
  var t = _compactName(s);
  t = t.replaceAll(RegExp(r'[（(][^（）()]*[）)]'), '');
  var changed = true;
  while (changed) {
    changed = false;
    for (final suf in const ['ETF联接', 'ETF', '联接', 'LOF', '指数基金', '指数', '基金']) {
      if (t.length > suf.length && t.endsWith(suf)) {
        t = t.substring(0, t.length - suf.length);
        changed = true;
      }
    }
  }
  return t;
}

int _cjkCount(String s) => RegExp(r'[\u4e00-\u9fff]').allMatches(s).length;

int _commonPrefixLen(String a, String b) {
  var n = 0;
  final m = a.length < b.length ? a.length : b.length;
  while (n < m && a.codeUnitAt(n) == b.codeUnitAt(n)) {
    n++;
  }
  return n;
}

String _longestCommonSubstring(String a, String b) {
  if (a.isEmpty || b.isEmpty) return '';
  var bestLen = 0;
  var bestEnd = 0;
  var prev = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    for (var j = 1; j <= b.length; j++) {
      if (a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1)) {
        cur[j] = prev[j - 1] + 1;
        if (cur[j] > bestLen) {
          bestLen = cur[j];
          bestEnd = i;
        }
      }
    }
    prev = cur;
  }
  return bestLen == 0 ? '' : a.substring(bestEnd - bestLen, bestEnd);
}

/// 纯本地名称/代码匹配：为一只标的挑一个最可能的指数候选（high > medium > low > none）。
///
/// [name] 标的名称；[candidates] 指数候选（`indexCandidates()`）。
IndexLinkMatch suggestLinkFor(String? name, List<IndexCandidate> candidates) {
  final raw = (name ?? '').trim();
  if (raw.isEmpty) {
    return const IndexLinkMatch(null, IndexLinkConfidence.none, '名称为空');
  }
  if (candidates.isEmpty) {
    return const IndexLinkMatch(null, IndexLinkConfidence.none, '没有可用的指数候选');
  }
  final upperRaw = _compactName(raw);
  final normInst = normalizeIndexName(raw);
  final sorted = [...candidates]..sort((a, b) => a.code.compareTo(b.code));

  // 1) high：名称互为子串（较短一方 ≥ 2 汉字）或去后缀后与指数名一致
  IndexLinkMatch? highHit;
  var highScore = 0;
  for (final c in sorted) {
    final cn = c.name.trim();
    final vn = (c.valuationName ?? '').trim();
    final names = <String>[
      if (cn.isNotEmpty) cn,
      if (vn.isNotEmpty && vn != cn) vn,
    ];
    for (final nm in names) {
      final u = _compactName(nm);
      if (u.isEmpty) continue;
      IndexLinkMatch? hit;
      var score = 0;
      if (upperRaw == u) {
        hit = IndexLinkMatch(c, IndexLinkConfidence.high, '名称与指数「$nm」一致');
        score = 100 + u.length;
      } else if (u.length <= upperRaw.length && upperRaw.contains(u) && _cjkCount(u) >= 2) {
        hit = IndexLinkMatch(c, IndexLinkConfidence.high, '名称含「$nm」→ ${c.code} ${c.name}');
        score = u.length;
      } else if (upperRaw.length < u.length && u.contains(upperRaw) && _cjkCount(upperRaw) >= 2) {
        hit = IndexLinkMatch(c, IndexLinkConfidence.high, '指数名「$nm」含标的名称 → ${c.code} ${c.name}');
        score = upperRaw.length;
      } else if (normInst.isNotEmpty && normInst != upperRaw) {
        final nc = normalizeIndexName(nm);
        if (nc.isNotEmpty && nc == normInst) {
          hit = IndexLinkMatch(c, IndexLinkConfidence.high, '去掉 ETF 等后缀后与指数「$nm」一致');
          score = 50 + nc.length;
        }
      }
      if (hit != null && score > highScore) {
        highScore = score;
        highHit = hit;
      }
    }
  }
  if (highHit != null) return highHit;

  // 2) medium：归一化后互含 / 主干公共前缀 ≥ 3 且候选名 ≥ 4 字符 / 指数代码数字串命中名称
  IndexLinkMatch? medHit;
  var medScore = 0;
  for (final c in sorted) {
    final cn = c.name.trim();
    if (cn.isEmpty) continue;
    final nc = normalizeIndexName(cn);
    if (nc.isEmpty) continue;
    IndexLinkMatch? hit;
    var score = 0;
    if (normInst.length >= 2 && nc != normInst && (normInst.contains(nc) || nc.contains(normInst))) {
      hit = IndexLinkMatch(c, IndexLinkConfidence.medium, '去掉括号/后缀后名称相近（「$nc」≈「$normInst」）→ ${c.code} ${c.name}');
      score = 60 + (nc.length < normInst.length ? nc.length : normInst.length);
    } else {
      final p = _commonPrefixLen(nc, normInst);
      if (nc.length >= 4 && p >= 3) {
        hit = IndexLinkMatch(c, IndexLinkConfidence.medium, '名称主干一致（「${nc.substring(0, p)}」…）→ ${c.code} ${c.name}');
        score = 40 + p;
      } else {
        final codeDigits = c.code.replaceAll(RegExp(r'[^0-9]'), '');
        final trimmed = codeDigits.replaceFirst(RegExp(r'^0+'), '');
        if (trimmed.length >= 3 && upperRaw.contains(trimmed)) {
          hit = IndexLinkMatch(c, IndexLinkConfidence.medium, '代码 ${c.code} 命中「$trimmed」字样');
          score = 30 + trimmed.length;
        }
      }
    }
    if (hit != null && score > medScore) {
      medScore = score;
      medHit = hit;
    }
  }
  if (medHit != null) return medHit;

  // 3) low：最长公共片段 ≥ 2 汉字，且唯一最高分候选
  var bestScore = 0;
  var bestSub = '';
  IndexCandidate? bestCand;
  var tied = false;
  for (final c in sorted) {
    final cn = c.name.trim();
    if (cn.isEmpty) continue;
    final nc = normalizeIndexName(cn);
    if (nc.isEmpty || normInst.isEmpty) continue;
    final sub = _longestCommonSubstring(nc, normInst);
    final sc = _cjkCount(sub) >= 2 ? sub.length : 0;
    if (sc > bestScore) {
      bestScore = sc;
      bestSub = sub;
      bestCand = c;
      tied = false;
    } else if (sc > 0 && sc == bestScore) {
      tied = true;
    }
  }
  if (bestCand != null && !tied) {
    return IndexLinkMatch(bestCand, IndexLinkConfidence.low, '模糊相似（公共片段「$bestSub」）→ ${bestCand.code} ${bestCand.name}');
  }
  return const IndexLinkMatch(null, IndexLinkConfidence.none, '未找到名称相近的指数');
}

class InstrumentCatalogService {
  InstrumentCatalogService(this.db);

  final AppDatabase db;

  /// 场内投资方式。
  static const String onExchange = '场内';

  bool _isIndexRow(DimInstrument r) =>
      (r.investType ?? '') == '指数' || (r.investWay ?? '') == '指数';

  /// 指数候选列表（dim_indices 优先，其次 dim_instruments 中指数型标的）。
  Future<List<IndexCandidate>> indexCandidates() async {
    final idxRows = await db.select(db.dimIndices).get();
    final insRows = await db.select(db.dimInstruments).get();
    final map = <String, IndexCandidate>{};
    for (final r in idxRows) {
      final code = r.code.trim().toUpperCase();
      if (code.isEmpty) continue;
      final nm = (r.name ?? '').trim();
      final vn = (r.valuationName ?? '').trim();
      map[code] = IndexCandidate(
        code: code,
        name: nm.isNotEmpty ? nm : (vn.isNotEmpty ? vn : code),
        valuationName: vn.isEmpty ? null : vn,
        source: 'dim_indices',
      );
    }
    for (final r in insRows) {
      if (!_isIndexRow(r)) continue;
      final code = r.code.trim().toUpperCase();
      if (code.isEmpty) continue;
      final nm = (r.name ?? '').trim();
      final existing = map[code];
      if (existing == null) {
        map[code] = IndexCandidate(
          code: code,
          name: nm.isNotEmpty ? nm : code,
          valuationName: nm.isNotEmpty ? nm : code,
          source: 'dim_instruments',
        );
      } else if ((existing.name == existing.code || existing.name.isEmpty) && nm.isNotEmpty && nm != code) {
        map[code] = IndexCandidate(
          code: code,
          name: nm,
          valuationName: existing.valuationName ?? nm,
          source: existing.source,
        );
      }
    }
    final list = map.values.toList()..sort((a, b) => a.code.compareTo(b.code));
    return list;
  }

  /// 追踪标的及其当前指数关联（用于「对应指数 / 参考比例」维护界面）。
  Future<List<InstrumentLinkView>> instrumentLinks() async {
    final tracked = await TrackingService(db).list();
    final ins = await db.select(db.dimInstruments).get();
    final byCode = {for (final r in ins) r.code: r};
    final cands = await indexCandidates();
    final candByCode = {for (final c in cands) c.code: c};
    final candByName = <String, String>{
      for (final c in cands) ...{
        if (c.name.isNotEmpty) c.name: c.code,
        if ((c.valuationName ?? '').isNotEmpty) c.valuationName!: c.code,
      },
    };
    final out = <InstrumentLinkView>[];
    for (final v in tracked) {
      final r = byCode[v.code];
      final rawCode = (r?.indexCode ?? '').trim().toUpperCase();
      final rawName = (r?.indexName ?? '').trim();
      String? eff;
      var byName = false;
      if (rawCode.isNotEmpty) {
        eff = rawCode;
      } else if (rawName.isNotEmpty) {
        eff = candByName[rawName] ?? candByCode.values.where((c) => c.name == rawName || c.valuationName == rawName).map((c) => c.code).firstOrNull;
        byName = eff != null;
      }
      out.add(InstrumentLinkView(
        code: v.code,
        name: v.name,
        investType: v.investType,
        isHeld: v.isHeld,
        heldQty: v.heldQty,
        indexCode: rawCode.isEmpty ? null : rawCode,
        indexName: rawName.isEmpty ? null : rawName,
        refRatio: r?.refRatio,
        effectiveIndexCode: eff,
        byNameOnly: byName,
        linkSource: r?.indexLinkSource,
        linkLocked: r?.indexLinkLocked ?? false,
      ));
    }
    return out;
  }

  /// 全部追踪标的的指数关联建议（纯本地名称/代码匹配，不联网）。
  ///
  /// 排序：持仓优先 → 未绑定/仅按名称优先 → 置信度 high > medium > low > none →
  /// 持仓权重降序 → 持仓数量降序 → 代码。
  Future<List<IndexLinkSuggestion>> suggestIndexLinks() async {
    final links = await instrumentLinks();
    final cands = await indexCandidates();
    final candByCode = {for (final c in cands) c.code: c};
    final weights = await _latestHeldWeights();
    final out = <IndexLinkSuggestion>[];
    for (final l in links) {
      IndexLinkMatch m;
      if (l.effectiveIndexCode != null && !l.byNameOnly) {
        final idx = l.effectiveIndexCode!;
        final cand = candByCode[idx] ??
            IndexCandidate(
              code: idx,
              name: l.indexName ?? idx,
              valuationName: l.indexName,
            );
        m = IndexLinkMatch(cand, IndexLinkConfidence.high, '已绑定');
      } else {
        m = suggestLinkFor(l.name, cands);
      }
      out.add(IndexLinkSuggestion(
        code: l.code,
        name: l.name,
        investType: l.investType,
        isHeld: l.isHeld,
        heldQty: l.heldQty,
        heldWeight: weights[l.code],
        indexCode: l.indexCode,
        indexName: l.indexName,
        refRatio: l.refRatio,
        byNameOnly: l.byNameOnly,
        candidate: m.candidate,
        confidence: m.confidence,
        reason: m.reason,
        linkSource: l.linkSource,
        linkLocked: l.linkLocked,
      ));
    }
    int confRank(IndexLinkConfidence c) => switch (c) {
          IndexLinkConfidence.high => 3,
          IndexLinkConfidence.medium => 2,
          IndexLinkConfidence.low => 1,
          IndexLinkConfidence.none => 0,
        };
    int needAttention(IndexLinkSuggestion s) => (s.indexCode == null || s.byNameOnly) ? 0 : 1;
    out.sort((a, b) {
      var c = (b.isHeld ? 1 : 0).compareTo(a.isHeld ? 1 : 0);
      if (c != 0) return c;
      c = needAttention(a).compareTo(needAttention(b));
      if (c != 0) return c;
      c = confRank(b.confidence).compareTo(confRank(a.confidence));
      if (c != 0) return c;
      c = (b.heldWeight ?? -1).compareTo(a.heldWeight ?? -1);
      if (c != 0) return c;
      c = b.heldQty.compareTo(a.heldQty);
      if (c != 0) return c;
      return a.code.compareTo(b.code);
    });
    return out;
  }

  /// 最新持仓日各代码的持仓市值占比（无持仓数据或查询失败时返回空表）。
  Future<Map<String, double>> _latestHeldWeights() async {
    try {
      final rows = await db.customSelect(
        'SELECT a.code AS code, SUM(p.balance) AS mv FROM fact_position_daily p '
        'JOIN dim_accounts a ON a.id = p.account_id '
        'WHERE p.date = (SELECT MAX(date) FROM fact_position_daily) AND p.holding_qty > 0 '
        'GROUP BY a.code',
      ).get();
      final mv = <String, double>{};
      var total = 0.0;
      for (final r in rows) {
        final v = r.data['mv'];
        final d = v is num ? v.toDouble() : 0.0;
        if (d > 0) {
          mv[r.read<String>('code')] = d;
          total += d;
        }
      }
      if (total <= 0) return const {};
      return {for (final e in mv.entries) e.key: e.value / total};
    } catch (_) {
      return const {};
    }
  }

  /// 保存某追踪标的的对应指数与参考比例。
  ///
  /// - 传入 [indexCode] 为空（或空白）表示清除对应指数关联；
  /// - 绑定的指数若不在 dim_indices，会自动补建一条指数维度（name/valuation_name）；
  /// - 字段有变化时清除 L4–L6 物化行与水位线（L2/L3 账本保留），下次计算自动重建；
  /// - [needsIndexSync] 为 true 表示应同步该指数行情后再计算。
  /// - [markManual]（v1.1，默认 true）：写 `index_link_source='manual'` 并加手工锁
  ///   `index_link_locked=true`（自动任务永不再改）；内部自动/解除锁调用可传 false。
  Future<InstrumentLinkUpdate> updateIndexLink(
    String code, {
    String? indexCode,
    String? indexName,
    double? refRatio,
    bool markManual = true,
  }) async {
    final c = code.trim().toUpperCase();
    final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals(c))).getSingleOrNull();
    if (row == null) throw StateError('品种不存在：$c');
    final cands = await indexCandidates();
    late InstrumentLinkUpdate result;
    await db.transaction(() async {
      result = await _applyLinkRow(
        row,
        c,
        indexCode: indexCode,
        indexName: indexName,
        refRatio: refRatio,
        cands: cands,
        source: markManual ? 'manual' : null,
        lock: markManual ? true : null,
      );
    });
    return result;
  }

  /// 解除手工锁定并恢复自动关联（v1.1）：清 `index_link_locked=false`、清来源标记，
  /// 保留当前绑定与参考比例；下次自动评估纳入该标的。返回实际解锁只数。
  Future<int> unlockIndexLinks(Iterable<String> codes) async {
    var n = 0;
    await db.transaction(() async {
      for (final raw in codes) {
        final c = raw.trim().toUpperCase();
        if (c.isEmpty) continue;
        final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals(c))).getSingleOrNull();
        if (row == null) continue;
        if (!row.indexLinkLocked && (row.indexLinkSource ?? '') != 'manual') continue;
        await (db.update(db.dimInstruments)..where((t) => t.code.equals(c))).write(
          const DimInstrumentsCompanion(
            indexLinkLocked: Value(false),
            indexLinkSource: Value(null),
          ),
        );
        n++;
      }
    });
    return n;
  }

  /// 批量保存指数关联与参考比例（单事务）。
  ///
  /// 逐条复用 [updateIndexLink] 的保存语义；整批只在有任何绑定变更时清一次 L4–L6 物化与水位、
  /// 并向 `recalc_queue` 入队一次（L4/L5/L6 三个全量任务，reason = [kIndexLinkBatchReason]）。
  ///
  /// [automatic]（v1.1）：自动关联模式——跳过手工锁定行与（未开启 [includeUnlockedReevaluate] 时的）
  /// 已绑定行，也跳过 `indexLinkSource='manual'` 的行；只写来源、`index_link_locked=false`，
  /// **不碰参考比例**（一律保持行原值）；自动模式不执行清除（indexCode 为空则跳过）。
  Future<IndexLinkBatchResult> batchUpdateIndexLinks(
    List<IndexLinkBatchEdit> edits, {
    bool automatic = false,
    bool includeUnlockedReevaluate = false,
  }) async {
    if (edits.isEmpty) {
      return const IndexLinkBatchResult(
        changed: 0,
        skipped: 0,
        cleared: 0,
        indexCodes: <String>{},
        needsIndexSync: false,
      );
    }
    final cands = await indexCandidates();
    var changed = 0;
    var skipped = 0;
    var cleared = 0;
    var anyBindingChanged = false;
    final indexCodes = <String>{};
    await db.transaction(() async {
      for (final e in edits) {
        final c = e.code.trim().toUpperCase();
        final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals(c))).getSingleOrNull();
        if (row == null) throw StateError('品种不存在：$c');
        if (_isIndexRow(row)) {
          if (automatic) {
            skipped++;
            continue;
          }
          throw StateError('指数类标的本身无需绑定对应指数');
        }
        final oldIdx = (row.indexCode ?? '').trim().toUpperCase();
        final idxRaw = (e.indexCode ?? '').trim().toUpperCase();
        final idx = idxRaw.isEmpty ? null : idxRaw;
        final src = (e.source ?? '').trim();
        if (automatic) {
          // 手工锁 / 手工来源：自动任务永不改写
          if (row.indexLinkLocked || (row.indexLinkSource ?? '') == 'manual') {
            skipped++;
            continue;
          }
          // 已绑定：未开启「重新评估未锁定自动绑定」时跳过
          if (oldIdx.isNotEmpty && !includeUnlockedReevaluate) {
            skipped++;
            continue;
          }
          // 自动模式只绑定、不清除
          if (idx == null) {
            skipped++;
            continue;
          }
        } else {
          final rr = e.refRatio;
          if (rr != null && (!rr.isFinite || rr < 0 || rr > 10)) {
            throw StateError('参考比例需在 0–10 之间：$c');
          }
        }
        final targetSource = src.isEmpty ? (automatic ? 'auto' : 'manual') : src;
        final targetRef = automatic ? row.refRatio : e.refRatio;
        // 手工模式：绑定与参考比例都没变 → 维持原语义直接跳过（不改锁/来源标记）。
        if (!automatic && idx == oldIdx && row.refRatio == targetRef) {
          skipped++;
          continue;
        }
        final r = await _applyLinkRow(
          row,
          c,
          indexCode: idx,
          refRatio: targetRef,
          cands: cands,
          invalidate: false,
          source: targetSource,
          lock: !automatic,
        );
        if (!r.changed && !r.metaChanged) {
          skipped++;
          continue;
        }
        changed++;
        if (r.changed) anyBindingChanged = true;
        if (r.changed && r.indexChanged) {
          if (idx != null) indexCodes.add(idx);
          if (idx == null && oldIdx.isNotEmpty) cleared++;
        }
      }
      if (changed > 0 && anyBindingChanged) {
        // 仅来源/锁定标记变化不需要重算；有任何绑定数据变化才清 L4–L6 并入队。
        await TrackingService(db).invalidateCalc();
        final now = DateTime.now().toUtc().toIso8601String();
        for (final layer in const ['L4', 'L5', 'L6']) {
          await db.into(db.recalcQueue).insert(RecalcQueueCompanion.insert(
                layer: layer,
                scope: 'all',
                reason: const Value(kIndexLinkBatchReason),
                state: const Value('queued'),
                createdAt: now,
                updatedAt: Value(now),
              ));
        }
      }
    });
    return IndexLinkBatchResult(
      changed: changed,
      skipped: skipped,
      cleared: cleared,
      indexCodes: indexCodes,
      needsIndexSync: indexCodes.isNotEmpty,
    );
  }

  /// 单条保存核心（[updateIndexLink] 与 [batchUpdateIndexLinks] 共用；调用方负责事务）。
  Future<InstrumentLinkUpdate> _applyLinkRow(
    DimInstrument row,
    String c, {
    String? indexCode,
    String? indexName,
    double? refRatio,
    List<IndexCandidate>? cands,
    bool invalidate = true,
    String? source,
    bool? lock,
  }) async {
    if (_isIndexRow(row)) throw StateError('指数类标的本身无需绑定对应指数');
    if (refRatio != null && (!refRatio.isFinite || refRatio < 0 || refRatio > 10)) {
      throw StateError('参考比例需在 0–10 之间');
    }
    final idxRaw = (indexCode ?? '').trim().toUpperCase();
    final idx = idxRaw.isEmpty ? null : idxRaw;
    final oldIdx = (row.indexCode ?? '').trim().toUpperCase();
    String? newName;
    DimIndicesCompanion? dimInsert;
    DimIndicesCompanion? dimPatch;
    if (idx != null) {
      final candsList = cands ?? await indexCandidates();
      IndexCandidate? cand;
      for (final x in candsList) {
        if (x.code == idx) {
          cand = x;
          break;
        }
      }
      var nm = (indexName ?? '').trim();
      if (nm.isEmpty && cand != null && cand.name.isNotEmpty && cand.name != cand.code) nm = cand.name;
      if (nm.isEmpty && oldIdx == idx) nm = (row.indexName ?? '').trim();
      if (nm.isEmpty && cand != null && cand.name.isNotEmpty) nm = cand.name;
      if (nm.isEmpty) nm = idx;
      newName = nm;
      final idxRow = await (db.select(db.dimIndices)..where((t) => t.code.equals(idx))).getSingleOrNull();
      if (idxRow == null) {
        dimInsert = DimIndicesCompanion.insert(
          code: idx,
          name: Value(newName),
          valuationName: Value((cand?.valuationName ?? '').trim().isEmpty ? newName : cand!.valuationName!.trim()),
          investType: const Value('指数'),
        );
      } else {
        final oldN = (idxRow.name ?? '').trim();
        final oldV = (idxRow.valuationName ?? '').trim();
        final patchN = oldN.isEmpty ? newName : oldN;
        final patchV = oldV.isEmpty ? ((cand?.valuationName ?? '').trim().isEmpty ? newName : cand!.valuationName!.trim()) : oldV;
        if (patchN != (idxRow.name ?? '') || patchV != (idxRow.valuationName ?? '')) {
          dimPatch = DimIndicesCompanion(name: Value(patchN), valuationName: Value(patchV));
        }
      }
    }
    final oldName = (row.indexName ?? '').trim();
    final indexChanged = (idx ?? '') != oldIdx;
    final nameChanged = idx == null ? oldName.isNotEmpty : newName != oldName;
    final refChanged = row.refRatio != refRatio;
    final changed = indexChanged || nameChanged || refChanged;
    final oldSource = row.indexLinkSource;
    final oldLocked = row.indexLinkLocked;
    final metaChanged = (source != null && source != oldSource) || (lock != null && lock != oldLocked);
    var needsIndexSync = false;
    if (idx != null) {
      final raw = await db
          .customSelect('SELECT 1 AS x FROM fact_quote_raw WHERE code = ? LIMIT 1', variables: [Variable<String>(idx)])
          .get();
      final adj = await db
          .customSelect('SELECT 1 AS x FROM fact_quote_adj WHERE code = ? LIMIT 1', variables: [Variable<String>(idx)])
          .get();
      needsIndexSync = indexChanged || raw.isEmpty || adj.isEmpty;
    }
    if (!changed && !metaChanged && dimInsert == null && dimPatch == null) {
      return InstrumentLinkUpdate(changed: false, indexChanged: false, needsIndexSync: needsIndexSync);
    }
    if (idx != null) {
      if (dimInsert != null) {
        await db.into(db.dimIndices).insert(dimInsert, mode: InsertMode.insertOrIgnore);
      } else if (dimPatch != null) {
        await (db.update(db.dimIndices)..where((t) => t.code.equals(idx))).write(dimPatch);
      }
    }
    if (changed || metaChanged) {
      await (db.update(db.dimInstruments)..where((t) => t.code.equals(c))).write(DimInstrumentsCompanion(
        indexCode: Value(idx),
        indexName: Value(idx == null ? null : newName),
        refRatio: Value(refRatio),
        indexLinkSource: source != null ? Value(source) : const Value.absent(),
        indexLinkLocked: lock != null ? Value(lock) : const Value.absent(),
      ));
      if (invalidate && (changed || refChanged)) await TrackingService(db).invalidateCalc();
    }
    return InstrumentLinkUpdate(
      changed: changed,
      indexChanged: indexChanged,
      needsIndexSync: needsIndexSync,
      metaChanged: metaChanged,
    );
  }

  /// 用搜索结果写入/补全品种维度（仅场内股票/基金）。返回是否写入。
  ///
  /// 已存在的行只补齐为空的 name / investType / investWay，不覆盖其余字段。
  Future<bool> upsertFromSuggestion(SymbolSuggestion s) async {
    if (!s.isOnExchange) return false;
    final type = s.investType;
    final existed =
        await (db.select(db.dimInstruments)..where((t) => t.code.equals(s.code))).getSingleOrNull();
    if (existed == null) {
      await db.into(db.dimInstruments).insert(
            DimInstrumentsCompanion.insert(
              code: s.code,
              name: Value(s.name),
              investType: Value(type),
              investWay: const Value(onExchange),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      return true;
    }
    final patch = DimInstrumentsCompanion(
      name: Value((existed.name ?? '').isEmpty ? s.name : existed.name),
      investType: Value((existed.investType ?? '').isEmpty ? type : existed.investType),
      investWay: Value((existed.investWay ?? '').isEmpty ? onExchange : existed.investWay),
    );
    await (db.update(db.dimInstruments)..where((t) => t.code.equals(s.code))).write(patch);
    return true;
  }

  /// 按代码在线解析单个场内可交易品种（精确匹配代码，优先 A 股/场内基金）；找到则补全维度并返回。
  Future<SymbolSuggestion?> resolveCode(MarketDataProvider provider, String code) async {
    final c = code.trim();
    if (c.isEmpty) return null;
    try {
      final list = await provider.searchSymbols(c, count: 20);
      for (final s in list) {
        if (s.code == c && s.isOnExchange) {
          await upsertFromSuggestion(s);
          return s;
        }
      }
    } catch (_) {
      // 网络/接口失败：保持原样（不阻断导入）
    }
    return null;
  }

  /// 补齐 dim_instruments 中缺少「投资类型 / 投资方式」的非指数品种（导入交易流水后自动调用）。
  ///
  /// [codes] 为空时检查全部品种。返回已解析数量与未解析代码列表。
  Future<({int resolved, List<String> unresolved})> resolveMissing(
    MarketDataProvider provider, {
    Iterable<String>? codes,
    void Function(int done, int total, String code)? onProgress,
  }) async {
    final rows = await db.select(db.dimInstruments).get();
    final want = codes?.toSet();
    final missing = <String>[
      for (final r in rows)
        if ((want == null || want.contains(r.code)) &&
            !_isIndexRow(r) &&
            ((r.investType ?? '').isEmpty || (r.investWay ?? '').isEmpty))
          r.code,
    ]..sort();
    var resolved = 0;
    final unresolved = <String>[];
    for (var i = 0; i < missing.length; i++) {
      final c = missing[i];
      onProgress?.call(i, missing.length, c);
      final s = await resolveCode(provider, c);
      if (s != null) {
        resolved++;
      } else {
        unresolved.add(c);
      }
    }
    return (resolved: resolved, unresolved: unresolved);
  }
}