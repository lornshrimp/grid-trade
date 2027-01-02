/// 指数自动关联服务（v1.1）：基金 F10 跟踪标的 → 股票行业映射 → 东财 BK 行业板块 →
/// 本地名称匹配 → 收益率相关性兜底，按证据强度给出 `high/medium/low/none` 与中文依据。
///
/// 纯函数（行业名归一、基准权重解析在 link_providers.dart、相关系数与对齐、默认行业映射表）
/// 与有状态服务分离；网络全部可注入，单测零外网请求。
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../database.dart';
import '../market/eastmoney_provider.dart';
import '../market/market_models.dart';
import '../valuation/danjuan_provider.dart';
import '../valuation/valuation_algo_settings.dart';
import 'instrument_catalog.dart';
import 'link_providers.dart';

/// 自动关联证据来源。
enum AutoLinkSource {
  f10Benchmark,
  industryMap,
  industryBk,
  correlation,
  nameMatch;

  /// 写入 `dim_instruments.index_link_source` 的存储字符串。
  String get storage => switch (this) {
        AutoLinkSource.f10Benchmark => 'f10_benchmark',
        AutoLinkSource.industryMap => 'industry_map',
        AutoLinkSource.industryBk => 'industry_bk',
        AutoLinkSource.correlation => 'correlation',
        AutoLinkSource.nameMatch => 'name_match',
      };

  /// 界面中文标签。
  String get label => switch (this) {
        AutoLinkSource.f10Benchmark => '跟踪标的',
        AutoLinkSource.industryMap => '行业映射',
        AutoLinkSource.industryBk => '行业板块',
        AutoLinkSource.correlation => '相关性',
        AutoLinkSource.nameMatch => '名称匹配',
      };
}

/// 存储字符串 → 中文标签（手工/未知来源回落原文）。
String autoLinkSourceLabel(String? storage) {
  final s = (storage ?? '').trim();
  if (s.isEmpty) return '';
  for (final v in AutoLinkSource.values) {
    if (v.storage == s) return v.label;
  }
  return switch (s) {
    'manual' => '手工指定',
    'auto' => '自动关联',
    _ => s,
  };
}

/// 单只标的的自动关联评估结果。
class AutoLinkEvaluation {
  const AutoLinkEvaluation({
    required this.code,
    required this.name,
    this.indexCode,
    this.indexName,
    this.confidence = IndexLinkConfidence.none,
    this.source,
    this.reason = '',
    this.correlation,
    this.runnerUpCorrelation,
  });

  final String code;
  final String name;
  final String? indexCode;
  final String? indexName;
  final IndexLinkConfidence confidence;
  final AutoLinkSource? source;
  final String reason;
  final double? correlation;
  final double? runnerUpCorrelation;
}

/// 归一行业名：去空白、去尾部 `Ⅱ`/`Ⅲ`/`II`/`III` 罗马数字后缀。
String normalizeIndustryName(String raw) {
  var t = raw.replaceAll(RegExp(r'[\s\u3000]+'), '').trim();
  var changed = true;
  while (changed) {
    changed = false;
    for (final suf in const ['Ⅲ', 'Ⅱ', 'III', 'II']) {
      if (t.length > suf.length && t.toUpperCase().endsWith(suf)) {
        t = t.substring(0, t.length - suf.length);
        changed = true;
      }
    }
  }
  return t;
}

/// 内置「东财行业名（归一）→ 本地指数代码」保守默认映射（design §3.4）。
///
/// 只收录行业口径足够接近、且蛋卷列表有对应估值指数的方向；宁缺毋滥。
const Map<String, String> kDefaultIndustryIndexMap = {
  '银行': '399986',
  '股份制银行': '399986',
  '国有大型银行': '399986',
  '证券': '399975',
  '多元金融': '399975',
  '白酒': '399997',
  '食品饮料': '000932',
  '食品加工': '000932',
  '饮料乳品': '000932',
  '医药生物': '000991',
  '化学制药': '000991',
  '中药': '000991',
  '医疗器械': '000991',
  '医疗服务': '000991',
  '医疗': '399989',
  '电子': '930652',
  '半导体': '930652',
  '元件': '930652',
  '消费电子': '930652',
  '计算机': '000993',
  '软件开发': '000993',
  'IT服务': '000993',
  '通信设备': '000993',
  '通信服务': '000993',
  '国防军工': '399967',
  '航空航天装备': '399967',
  '煤炭': '399998',
  '煤炭开采': '399998',
  '焦炭': '399998',
  '电力设备': '399417',
  '光伏设备': '399417',
  '风电设备': '399417',
  '电池': '399417',
  '房地产': '399393',
  '房地产开发': '399393',
};

/// 内置常见指数代码 → 名称（解析到本地没有的指数时补建 dim_indices 用）。
const Map<String, String> kKnownIndexNames = {
  '000300': '沪深300',
  '000905': '中证500',
  '000852': '中证1000',
  '000016': '上证50',
  '399006': '创业板指',
  '399986': '中证银行',
  '399975': '证券公司',
  '399997': '中证白酒',
  '000932': '主要消费',
  '000991': '全指医药',
  '399989': '中证医疗',
  '930652': '中证电子',
  '000993': '全指信息',
  '399610': 'TMT50',
  '399967': '中证军工',
  '399998': '中证煤炭',
  '399417': '新能源车',
  '399393': '国证地产',
};

/// 相关性兜底时候选池额外纳入的主要宽基指数（本地无日线时自然跳过）。
const List<String> kCorrelationMajorIndices = ['000300', '000905', '000852', '000016', '399006'];

/// 皮尔逊相关系数；长度不等抛 [ArgumentError]，长度 < 2 或任一方差为 0 返回 null。
double? pearsonCorrelation(List<double> a, List<double> b) {
  if (a.length != b.length) throw ArgumentError('pearsonCorrelation: 两个序列长度必须相等');
  final n = a.length;
  if (n < 2) return null;
  var ma = 0.0, mb = 0.0;
  for (var i = 0; i < n; i++) {
    ma += a[i];
    mb += b[i];
  }
  ma /= n;
  mb /= n;
  var cov = 0.0, va = 0.0, vb = 0.0;
  for (var i = 0; i < n; i++) {
    final da = a[i] - ma;
    final db = b[i] - mb;
    cov += da * db;
    va += da * da;
    vb += db * db;
  }
  if (va <= 0 || vb <= 0 || !va.isFinite || !vb.isFinite) return null;
  final r = cov / math.sqrt(va * vb);
  if (!r.isFinite) return null;
  return r.clamp(-1.0, 1.0).toDouble();
}

/// 对齐两条收盘价序列的「共同相邻交易日」简单日收益率（最近 250 对，最少 120 对，否则返回 null）。
({List<double> a, List<double> b})? alignDailyReturns(Map<String, double> closesA, Map<String, double> closesB) {
  final common = closesA.keys.where((d) => closesB.containsKey(d) && closesA[d]! > 0 && closesB[d]! > 0).toList()..sort();
  if (common.length < 2) return null;
  final ra = <double>[];
  final rb = <double>[];
  for (var i = 1; i < common.length; i++) {
    final d0 = common[i - 1];
    final d1 = common[i];
    if (d1.compareTo(d0) <= 0) continue;
    final a0 = closesA[d0]!, a1 = closesA[d1]!;
    final b0 = closesB[d0]!, b1 = closesB[d1]!;
    if (a0 <= 0 || b0 <= 0) continue;
    ra.add(a1 / a0 - 1);
    rb.add(b1 / b0 - 1);
  }
  if (ra.length < 120) return null;
  if (ra.length > 250) {
    return (a: ra.sublist(ra.length - 250), b: rb.sublist(rb.length - 250));
  }
  return (a: ra, b: rb);
}

/// 自动指数关联服务（有状态：持有网络 provider 与本次运行缓存）。
class AutoIndexLinkService {
  AutoIndexLinkService(
    this.db, {
    FundProfileProvider? fundProfileProvider,
    StockIndustryProvider? stockIndustryProvider,
    EastMoneyProvider? eastMoney,
    Future<List<SymbolSuggestion>> Function(String keyword, int count)? searchSymbols,
    Future<List<RawBar>> Function(String indexCode, DateTime start, DateTime end)? fetchIndexBars,
    DateTime Function()? now,
  })  : _fund = fundProfileProvider ?? TiantianFundProfileProvider(),
        _em = eastMoney ?? EastMoneyProvider(minInterval: const Duration(milliseconds: 300)),
        _ownsEm = eastMoney == null,
        _search = searchSymbols,
        _fetchBars = fetchIndexBars,
        _now = now ?? DateTime.now,
        _ownsFund = fundProfileProvider == null {
    _industry = stockIndustryProvider ?? EastMoneyStockIndustryProvider(_em);
  }

  final AppDatabase db;
  final FundProfileProvider _fund;
  final EastMoneyProvider _em;
  final bool _ownsEm;
  final bool _ownsFund;
  StockIndustryProvider? _industry;
  final Future<List<SymbolSuggestion>> Function(String keyword, int count)? _search;
  final Future<List<RawBar>> Function(String indexCode, DateTime start, DateTime end)? _fetchBars;
  final DateTime Function() _now;

  final Map<String, bool> _gateCache = {};
  List<({String code, String name})>? _boardsCache;
  Map<String, String>? _djNamesCache;
  Map<String, String>? _industryOverride;

  void close() {
    if (_ownsFund) _fund.close();
    if (_ownsEm) _em.close();
  }

  bool _isIndexRow(DimInstrument r) => (r.investType ?? '') == '指数' || (r.investWay ?? '') == '指数';

  bool _looksLikeFund(DimInstrument r) {
    final t = (r.investType ?? '').trim();
    if (t.contains('基金')) return true;
    if (t.contains('股票')) return false;
    final c = r.code.trim();
    return c.startsWith('50') || c.startsWith('51') || c.startsWith('52') || c.startsWith('56') || c.startsWith('58') || c.startsWith('15') || c.startsWith('16');
  }

  bool _looksLikeStock(DimInstrument r) {
    final t = (r.investType ?? '').trim();
    if (t.contains('股票')) return true;
    if (t.contains('基金')) return false;
    final c = r.code.trim();
    return c.startsWith('60') || c.startsWith('68') || c.startsWith('00') || c.startsWith('30');
  }

  /// 评估全部标的（串行；回调进度；`isCancelled` 为 true 时提前结束并返回已收集结果）。
  Future<List<AutoLinkEvaluation>> evaluateAll(
    List<String> codes, {
    bool includeAutoReevaluate = false,
    void Function(int done, int total, String code)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final out = <AutoLinkEvaluation>[];
    final list = codes.map((e) => e.trim().toUpperCase()).where((e) => e.isNotEmpty).toList();
    for (var i = 0; i < list.length; i++) {
      if (isCancelled?.call() ?? false) break;
      final c = list[i];
      onProgress?.call(i, list.length, c);
      AutoLinkEvaluation ev;
      try {
        ev = await evaluateFor(c, includeAutoReevaluate: includeAutoReevaluate);
      } catch (e) {
        ev = AutoLinkEvaluation(code: c, name: '', confidence: IndexLinkConfidence.none, reason: '评估失败：${_safeErr(e)}');
      }
      out.add(ev);
      if (i + 1 < list.length) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    onProgress?.call(list.length, list.length, '');
    return out;
  }

  String _safeErr(Object e) {
    var s = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (s.length > 120) s = '${s.substring(0, 120)}…';
    return s;
  }

  /// 单只标的评估（决策树顺序固定，见 design §3.2）。
  Future<AutoLinkEvaluation> evaluateFor(String code, {bool includeAutoReevaluate = false}) async {
    final c = code.trim().toUpperCase();
    final row = await (db.select(db.dimInstruments)..where((t) => t.code.equals(c))).getSingleOrNull();
    if (row == null) {
      return AutoLinkEvaluation(code: c, name: '', confidence: IndexLinkConfidence.none, reason: '品种不存在');
    }
    final nm = (row.name ?? '').trim();
    AutoLinkEvaluation skip(String reason) =>
        AutoLinkEvaluation(code: c, name: nm, confidence: IndexLinkConfidence.none, reason: reason);
    if (_isIndexRow(row) || c.startsWith('BK')) return skip('指数本身无需绑定对应指数');
    if (row.indexLinkLocked) return skip('手工指定已锁定（自动任务不改）');
    final oldIdx = (row.indexCode ?? '').trim().toUpperCase();
    if (oldIdx.isNotEmpty) {
      if (!includeAutoReevaluate || (row.indexLinkSource ?? '') == 'manual') {
        return skip('已有绑定（${row.indexName ?? oldIdx}）');
      }
    }

    AutoLinkEvaluation? hardMedium; // F10 复合基准 / 名称 medium 等硬证据候选（非 high）

    // ---------- 基金分支：F10 跟踪标的 / 业绩比较基准 ----------
    if (_looksLikeFund(row)) {
      FundProfile? p;
      try {
        p = await _fund.fetchProfile(c);
      } catch (_) {
        p = null;
      }
      if (p != null) {
        final target = (p.trackingTargetText ?? '').trim();
        if (target.isNotEmpty) {
          final q = stripIndexSuffix(target);
          final hit = await _resolveIndex(q);
          if (hit != null) {
            final ok = await _gate(hit.code);
            if (ok) {
              await _ensureDimIndex(hit.code, hit.name);
              return AutoLinkEvaluation(
                code: c,
                name: nm,
                indexCode: hit.code,
                indexName: hit.name,
                confidence: IndexLinkConfidence.high,
                source: AutoLinkSource.f10Benchmark,
                reason: '基金 F10 跟踪标的「$target」→ ${hit.code} ${hit.name}',
              );
            }
            hardMedium = AutoLinkEvaluation(
              code: c,
              name: nm,
              indexCode: hit.code,
              indexName: hit.name,
              confidence: IndexLinkConfidence.medium,
              source: AutoLinkSource.f10Benchmark,
              reason: '跟踪标的「$target」解析为 ${hit.code} ${hit.name}，但该指数行情暂不可取（绑定后价格项按 BLANK 处理，需人工确认）',
            );
          }
        }
        final bm = parseBenchmarkCandidates(p.benchmarkText ?? '');
        final top = bm.isEmpty ? null : bm.first;
        if ((top?.weight ?? 0) >= 60 && (top?.name ?? '').isNotEmpty) {
          final hit = await _resolveIndex(top!.name);
          if (hit != null) {
            final ok = await _gate(hit.code);
            final w = top.weight ?? 0.0;
            final wtxt = w == w.roundToDouble() ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
            final ev = AutoLinkEvaluation(
              code: c,
              name: nm,
              indexCode: hit.code,
              indexName: hit.name,
              confidence: IndexLinkConfidence.medium,
              source: AutoLinkSource.f10Benchmark,
              reason: ok
                  ? '业绩比较基准中权重 $wtxt% 的指数「${top.name}」→ ${hit.code} ${hit.name}（需人工确认）'
                  : '业绩比较基准中权重 $wtxt% 的指数「${top.name}」→ ${hit.code} ${hit.name}，但该指数行情暂不可取（需人工确认）',
            );
            if (hardMedium == null || (hardMedium.confidence == IndexLinkConfidence.low)) hardMedium = ev;
          }
        }
      }
    }

    // ---------- 股票分支：行业映射 → 东财 BK 板块 ----------
    if (_looksLikeStock(row)) {
      String? rawInd;
      try {
        final provider = _industry;
        rawInd = provider == null ? null : await provider.fetchIndustryName(c);
      } catch (_) {
        rawInd = null;
      }
      final ind = (rawInd ?? '').trim();
      if (ind.isNotEmpty) {
        final norm = normalizeIndustryName(ind);
        final map = await _industryMap();
        final targetCode = map[normalizeIndustryKey(norm)];
        if (targetCode != null && targetCode.isNotEmpty) {
          final ok = await _gate(targetCode);
          if (ok) {
            final name = await _indexNameOf(targetCode);
            await _ensureDimIndex(targetCode, name);
            return AutoLinkEvaluation(
              code: c,
              name: nm,
              indexCode: targetCode,
              indexName: name,
              confidence: IndexLinkConfidence.high,
              source: AutoLinkSource.industryMap,
              reason: '所属行业「$ind」→ 行业映射指数 $targetCode $name',
            );
          }
        }
        // 未命中映射表或目标指数行情不可用：查东财行业板块
        try {
          final boards = await _boards();
          final nk = normalizeIndustryKey(norm);
          final matches = <({String code, String name})>[];
          final seen = <String>{};
          for (final b in boards) {
            if (normalizeIndustryKey(normalizeIndustryName(b.name)) == nk && seen.add(b.code)) matches.add(b);
          }
          if (matches.length == 1) {
            final b = matches.first;
            await _ensureDimIndex(b.code, b.name);
            return AutoLinkEvaluation(
              code: c,
              name: nm,
              indexCode: b.code,
              indexName: b.name,
              confidence: IndexLinkConfidence.high,
              source: AutoLinkSource.industryBk,
              reason: '东财所属行业「$ind」→ 行业板块指数 ${b.code} ${b.name}',
            );
          }
          if (matches.length >= 2) {
            hardMedium = AutoLinkEvaluation(
              code: c,
              name: nm,
              indexCode: matches.first.code,
              indexName: matches.first.name,
              confidence: IndexLinkConfidence.low,
              source: AutoLinkSource.industryBk,
              reason: '行业名「$ind」对应多个行业板块（${matches.take(3).map((e) => '${e.code} ${e.name}').join('、')}${matches.length > 3 ? '…' : ''}），请人工确认',
            );
          }
        } catch (_) {
          // 板块列表失败：继续兜底
        }
      }
    }

    // ---------- 本地名称匹配兜底（仅当 F10 / 行业路径均无 high/medium 时） ----------
    if (hardMedium == null || hardMedium.confidence != IndexLinkConfidence.medium) {
      final cands = await _candidatePool();
      final m = suggestLinkFor(nm, cands);
      if (m.confidence == IndexLinkConfidence.high && m.candidate != null) {
        final cand = m.candidate!;
        await _ensureDimIndex(cand.code, cand.name);
        final ok = await _gate(cand.code);
        if (ok) {
          return AutoLinkEvaluation(
            code: c,
            name: nm,
            indexCode: cand.code,
            indexName: cand.name,
            confidence: IndexLinkConfidence.high,
            source: AutoLinkSource.nameMatch,
            reason: '${m.reason}（名称匹配且行情可用）',
          );
        }
        hardMedium ??= AutoLinkEvaluation(
          code: c,
          name: nm,
          indexCode: cand.code,
          indexName: cand.name,
          confidence: IndexLinkConfidence.medium,
          source: AutoLinkSource.nameMatch,
          reason: '${m.reason}；该指数行情暂不可取，绑定后价格项将按 BLANK 处理（需人工确认）',
        );
      } else if (m.confidence != IndexLinkConfidence.none && m.candidate != null) {
        hardMedium ??= AutoLinkEvaluation(
          code: c,
          name: nm,
          indexCode: m.candidate!.code,
          indexName: m.candidate!.name,
          confidence: m.confidence == IndexLinkConfidence.medium ? IndexLinkConfidence.medium : IndexLinkConfidence.low,
          source: AutoLinkSource.nameMatch,
          reason: m.reason,
        );
      }
    }
    if (hardMedium != null && hardMedium.confidence == IndexLinkConfidence.medium) {
      return hardMedium;
    }

    // ---------- 相关性兜底（仅当无 high/medium 硬证据，或仅有 low 时） ----------
    try {
      final corr = await _correlationFallback(c, candsOverride: await _candidatePool());
      if (corr != null) {
        final r1 = corr.best.r;
        final r2 = corr.runnerUp;
        final lead = r2 == null ? 1.0 : r1 - r2;
        if (r1 >= 0.75 && lead >= 0.05) {
          return AutoLinkEvaluation(
            code: c,
            name: nm,
            indexCode: corr.best.code,
            indexName: corr.best.name,
            confidence: IndexLinkConfidence.medium,
            source: AutoLinkSource.correlation,
            reason: '与 ${corr.best.code} ${corr.best.name} 的 ${corr.pairs} 日收益率相关系数 ${r1.toStringAsFixed(2)}'
                '${r2 == null ? '' : '（领先第二名 +${lead.toStringAsFixed(2)}）'}（需人工确认）',
            correlation: r1,
            runnerUpCorrelation: r2,
          );
        }
        // 相关性最高候选：保留为 low 候选供界面展示
        final lowEv = AutoLinkEvaluation(
          code: c,
          name: nm,
          indexCode: corr.best.code,
          indexName: corr.best.name,
          confidence: IndexLinkConfidence.low,
          source: AutoLinkSource.correlation,
          reason: r1 >= 0.75
              ? '相关性最高候选 ${corr.best.code} ${corr.best.name}（r=${r1.toStringAsFixed(2)}，但领先第二名不足 0.05，请人工确认）'
              : '相关性最高候选 ${corr.best.code} ${corr.best.name}（r=${r1.toStringAsFixed(2)}，未达 0.75，请人工确认）',
          correlation: r1,
          runnerUpCorrelation: r2,
        );
        if (hardMedium != null) {
          // 已有 low 硬证据候选：把相关性附进 reason 供参考，保留原候选
          return AutoLinkEvaluation(
            code: c,
            name: nm,
            indexCode: hardMedium.indexCode,
            indexName: hardMedium.indexName,
            confidence: hardMedium.confidence,
            source: hardMedium.source,
            reason: '${hardMedium.reason}；相关性参考：与 ${corr.best.code} ${corr.best.name} r=${r1.toStringAsFixed(2)}',
            correlation: r1,
            runnerUpCorrelation: r2,
          );
        }
        return lowEv;
      }
    } catch (_) {
      // 相关性兜底失败按无结果处理
    }

    if (hardMedium != null) return hardMedium;
    return skip('未找到可靠关联：跟踪标的 / 行业 / 名称 / 相关性均无命中，请人工指定');
  }

  // ---------------------------------------------------------------------------
  // 候选池 / 解析 / 行情闸口
  // ---------------------------------------------------------------------------

  Future<List<IndexCandidate>> _candidatePool() async {
    final local = await InstrumentCatalogService(db).indexCandidates();
    final map = <String, IndexCandidate>{for (final c in local) c.code.toUpperCase(): c};
    final dj = await _djNames();
    for (final e in dj.entries) {
      if (e.value.trim().isEmpty) continue;
      map.putIfAbsent(
        e.key.toUpperCase(),
        () => IndexCandidate(code: e.key.toUpperCase(), name: e.value.trim(), valuationName: e.value.trim(), source: 'danjuan'),
      );
    }
    final out = map.values.toList()..sort((a, b) => a.code.compareTo(b.code));
    return out;
  }

  /// 蛋卷列表缓存（`valuation.dj_index_meta`）→ 归一代码到名称；没有缓存返回空表。
  Future<Map<String, String>> _djNames() async {
    final cached = _djNamesCache;
    if (cached != null) return cached;
    final out = <String, String>{};
    final raw = await appMetaGet(db, kValDjIndexMetaKey);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        if (d is Map) {
          for (final e in d.entries) {
            final norm = normalizeDanjuanIndexCode(e.key.toString());
            final v = e.value;
            if (v is Map) {
              final nm = (v['name'] ?? '').toString().trim();
              if (nm.isNotEmpty) out[norm] = nm;
            } else if (v is String && v.trim().isNotEmpty) {
              out[norm] = v.trim();
            }
          }
        }
      } catch (_) {
        // 缓存损坏视为空
      }
    }
    _djNamesCache = out;
    return out;
  }

  Future<Map<String, String>> _industryMap() async {
    final override = _industryOverride ??= await readIndustryMapOverride(db);
    final out = <String, String>{
      for (final e in kDefaultIndustryIndexMap.entries) normalizeIndustryKey(e.key): e.value,
    };
    out.addAll(override);
    return out;
  }

  Future<List<({String code, String name})>> _boards() async {
    final cached = _boardsCache;
    if (cached != null) return cached;
    final list = await _em.fetchIndustryBoards();
    _boardsCache = list;
    return list;
  }

  Future<String> _indexNameOf(String code) async {
    final c = code.trim().toUpperCase();
    final cands = await _candidatePool();
    for (final x in cands) {
      if (x.code.toUpperCase() == c && x.name.isNotEmpty && x.name != x.code) return x.name;
    }
    return kKnownIndexNames[c] ?? c;
  }

  Future<void> _ensureDimIndex(String code, String name) async {
    final c = code.trim().toUpperCase();
    final ex = await (db.select(db.dimIndices)..where((t) => t.code.equals(c))).getSingleOrNull();
    if (ex != null) return;
    await db.into(db.dimIndices).insert(
          DimIndicesCompanion.insert(
            code: c,
            name: Value(name),
            valuationName: Value(name),
            investType: const Value('指数'),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  /// 指数名称 → 本地指数代码：本地候选 + 蛋卷缓存名称 + 东财在线搜索（过滤 ETF/基金条目）。
  Future<({String code, String name})?> _resolveIndex(String indexName) async {
    final q = indexName.trim();
    if (q.isEmpty) return null;
    final cands = await _candidatePool();
    final m = suggestLinkFor(q, cands);
    if (m.candidate != null && (m.confidence == IndexLinkConfidence.high || m.confidence == IndexLinkConfidence.medium)) {
      return (code: m.candidate!.code.toUpperCase(), name: m.candidate!.name);
    }
    // 在线搜索（指数代码）
    final nq = q.replaceAll(RegExp(r'[\s\u3000]+'), '');
    List<SymbolSuggestion> found;
    try {
      final fn = _search;
      if (fn != null) {
        found = await fn(nq, 10);
      } else {
        found = await _em.searchSymbols(nq, count: 10);
      }
    } catch (_) {
      found = const [];
    }
    SymbolSuggestion? pick;
    for (final s in found) {
      final sc = s.code.trim();
      if (!RegExp(r'^\d{6}$').hasMatch(sc)) continue;
      final sn = s.name.trim();
      final joined = '${s.classify} ${s.securityTypeName}'.toUpperCase();
      if (joined.contains('ETF') || joined.contains('LOF') || joined.contains('基金')) continue;
      if (joined.contains('A股') || joined.contains('股票')) continue;
      final normSn = stripIndexSuffix(sn);
      final isExact = sn == q || normSn == nq || sn == '$nq指数' || sn == '$nq指';
      if (isExact) {
        pick = s;
        break;
      }
      pick ??= s;
    }
    if (pick == null) return null;
    final name = stripIndexSuffix(pick.name.trim());
    return (code: pick.code.trim().toUpperCase(), name: name.isEmpty ? pick.code.trim().toUpperCase() : name);
  }

  /// 行情可用性闸口：指数日 K 近 30 日返回 ≥ 5 条才视为可用；同一代码本次运行只探测一次。
  Future<bool> _gate(String indexCode) async {
    final c = indexCode.trim().toUpperCase();
    if (c.startsWith('BK')) return true;
    final cached = _gateCache[c];
    if (cached != null) return cached;
    var ok = false;
    try {
      final end = _now();
      final start = end.subtract(const Duration(days: 30));
      final fn = _fetchBars;
      final bars = fn != null ? await fn(c, start, end) : await _em.fetchIndexBars(c, start: start, end: end);
      ok = bars.length >= 5;
    } catch (_) {
      ok = false;
    }
    _gateCache[c] = ok;
    return ok;
  }

  // ---------------------------------------------------------------------------
  // 相关性兜底
  // ---------------------------------------------------------------------------

  Future<_CorrOutcome?> _correlationFallback(String code, {List<IndexCandidate>? candsOverride}) async {
    final target = await _qfqCloses(code);
    if (target.isEmpty) return null;
    final cands = candsOverride ?? await _candidatePool();
    final codes = <String>{};
    final nameByCode = <String, String>{};
    for (final c in cands) {
      if (c.code == code) continue;
      codes.add(c.code.toUpperCase());
      nameByCode[c.code.toUpperCase()] = c.name;
    }
    for (final k in kCorrelationMajorIndices) {
      codes.add(k);
      nameByCode.putIfAbsent(k, () => kKnownIndexNames[k] ?? k);
    }
    final scored = <({String code, String name, double r, int pairs})>[];
    for (final ic in codes) {
      final other = await _qfqCloses(ic);
      if (other.isEmpty) continue;
      final aligned = alignDailyReturns(target, other);
      if (aligned == null) continue;
      final r = pearsonCorrelation(aligned.a, aligned.b);
      if (r == null || r.isNaN) continue;
      scored.add((code: ic, name: nameByCode[ic] ?? ic, r: r, pairs: aligned.a.length));
    }
    if (scored.isEmpty) return null;
    scored.sort((a, b) => b.r.compareTo(a.r));
    final best = scored.first;
    final runner = scored.length > 1 ? scored[1].r : null;
    return _CorrOutcome(best: best, runnerUp: runner, pairs: best.pairs);
  }

  Future<Map<String, double>> _qfqCloses(String code) async {
    final rows = await db.customSelect(
      'SELECT date, qfq_close FROM fact_quote_adj WHERE code = ? ORDER BY date ASC',
      variables: [Variable<String>(code.trim().toUpperCase())],
      readsFrom: {db.factQuoteAdj},
    ).get();
    final out = <String, double>{};
    for (final r in rows) {
      final d = (r.data['date'] ?? '').toString();
      final v = r.data['qfq_close'];
      if (d.isNotEmpty && v is num && v.toDouble() > 0) out[d] = v.toDouble();
    }
    return out;
  }
}

class _CorrOutcome {
  const _CorrOutcome({required this.best, this.runnerUp, required this.pairs});
  final ({String code, String name, double r, int pairs}) best;
  final double? runnerUp;
  final int pairs;
}
