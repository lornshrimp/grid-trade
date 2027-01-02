/// 指数自动关联用的外部画像 provider（v1.1）：天天基金 F10 基金档案 + 个股所属行业。
///
/// 解析全部为纯函数（有界正则提取），不引入 HTML 解析依赖；网络请求复用 [RetryPolicy] 与限速。
library;

import 'dart:async';
import 'dart:convert';

import 'package:fast_gbk/fast_gbk.dart';
import 'package:http/http.dart' as http;

import '../market/eastmoney_provider.dart';
import '../market/http_retry.dart';

/// 基金档案（只取指数关联需要的字段）。
class FundProfile {
  const FundProfile({
    required this.code,
    this.name,
    this.fundType,
    this.benchmarkText,
    this.trackingTargetText,
  });

  final String code;
  final String? name;
  final String? fundType;

  /// 业绩比较基准（原文，如「沪深300指数×95%＋银行活期存款利率(税后)×5%」）
  final String? benchmarkText;

  /// 跟踪标的（原文，如「沪深300指数」）
  final String? trackingTargetText;
}

abstract class FundProfileProvider {
  Future<FundProfile?> fetchProfile(String code);
  void close() {}
}

abstract class StockIndustryProvider {
  /// 个股所属行业名（东财 `f127`，如「白酒Ⅱ」）；无数据返回 null。
  Future<String?> fetchIndustryName(String code);
}

/// 用 [EastMoneyProvider.fetchStockIndustryName] 实现的个股行业 provider。
class EastMoneyStockIndustryProvider implements StockIndustryProvider {
  EastMoneyStockIndustryProvider(this.provider);
  final EastMoneyProvider provider;

  @override
  Future<String?> fetchIndustryName(String code) => provider.fetchStockIndustryName(code);
}

/// 清理一段 HTML 片段：去标签、常见实体、折叠空白后 trim。
String cleanHtmlText(String raw) {
  var t = raw.replaceAll(RegExp(r'<[^>]*>'), ' ');
  t = t
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&ldquo;', '“')
      .replaceAll('&rdquo;', '”');
  t = t.replaceAll(RegExp(r'&[a-zA-Z#0-9]+;'), ' ');
  t = t.replaceAll(RegExp(r'[\s\u3000]+'), ' ').trim();
  return t;
}

/// 从 F10 表格里按中文行标签提取相邻 `td` 文本（定位 `th` 后在有界窗口内找最近一个 `td`）。
String? extractF10Field(String html, String label) {
  final re = RegExp('<th[^>]*>[\\s\\u3000]*${RegExp.escape(label)}[\\s\\u3000]*</th>', caseSensitive: false);
  final m = re.firstMatch(html);
  if (m == null) return null;
  final tail = html.substring(m.end, m.end + 2400 > html.length ? html.length : m.end + 2400);
  final td = RegExp(r'<td[^>]*>([\s\S]*?)</td>', caseSensitive: false).firstMatch(tail);
  if (td == null) return null;
  final text = cleanHtmlText(td.group(1) ?? '');
  return text.isEmpty ? null : text;
}

/// 解析天天基金 F10「基金概况」页 HTML（纯函数）。
FundProfile parseFundProfileHtml(String html, String code) {
  String? pick(String label) => extractF10Field(html, label);
  return FundProfile(
    code: code.trim(),
    name: pick('基金全称') ?? pick('基金简称'),
    fundType: pick('基金类型'),
    benchmarkText: pick('业绩比较基准'),
    trackingTargetText: pick('跟踪标的'),
  );
}

/// 业绩比较基准里的一段候选（权益类）。
class BenchmarkCandidate {
  const BenchmarkCandidate({required this.name, this.weight});
  final String name;
  final double? weight;
}

const List<String> _kNonEquityKeywords = [
  '活期',
  '存款',
  '货币',
  '国债',
  '债券',
  '中债',
  '回购',
  '利率',
  '定存',
  '大额存单',
];

/// 从「业绩比较基准」文本提取权益类指数段（按权重降序；剔除存款/债券/货币等非权益项）。
///
/// 支持 `沪深300指数×95%+银行活期存款利率(税后)×5%`、`中证500×70%+中证1000×30%` 等写法；
/// 名称去掉尾部「收益率」后缀；权重缺失记为 null 排在后面。
List<BenchmarkCandidate> parseBenchmarkCandidates(String benchmarkText) {
  final out = <BenchmarkCandidate>[];
  final text = benchmarkText.trim();
  if (text.isEmpty) return out;
  final parts = text.split(RegExp(r'[+＋]'));
  for (final rawPart in parts) {
    var seg = rawPart.trim();
    if (seg.isEmpty) continue;
    seg = seg.replaceAll(RegExp(r'[（(][^（）()]*[）)]'), '').trim();
    if (seg.isEmpty) continue;
    double? weight;
    var name = seg;
    final m = RegExp(r'^(.*?)[×xX*]\s*(\d+(?:\.\d+)?)\s*%').firstMatch(seg);
    if (m != null) {
      name = (m.group(1) ?? '').trim();
      weight = double.tryParse(m.group(2) ?? '');
    }
    // 去掉尾部「收益率 / 收益 / 指数收益率」等描述后缀（仅做匹配用）
    name = name.replaceAll(RegExp(r'(指数)?收益率?$'), '').trim();
    if (name.isEmpty) continue;
    if (_kNonEquityKeywords.any(name.contains)) continue;
    if (weight != null && weight <= 0) continue;
    out.add(BenchmarkCandidate(name: name, weight: weight));
  }
  out.sort((a, b) => (b.weight ?? -1).compareTo(a.weight ?? -1));
  return out;
}

/// 指数名/跟踪标的的展示归一：去尾部「指数」一次（仅做匹配用）。
String stripIndexSuffix(String s) {
  var t = s.trim();
  if (t.length > 2 && t.endsWith('指数')) t = t.substring(0, t.length - 2);
  return t.trim();
}

/// 天天基金 F10 基金档案 provider（`https://fundf10.eastmoney.com/jbgk_<code>.html`）。
class TiantianFundProfileProvider implements FundProfileProvider {
  TiantianFundProfileProvider({
    http.Client? client,
    this.minInterval = const Duration(milliseconds: 300),
    this.retryPolicy = const RetryPolicy(),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final Duration minInterval;
  final RetryPolicy retryPolicy;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 本次运行内存缓存（同一基金只抓一次）。
  final Map<String, FundProfile?> _cache = {};

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
    'Referer': 'https://fundf10.eastmoney.com/',
  };

  Future<void> _pace() async {
    final wait = minInterval - DateTime.now().difference(_lastAt);
    if (wait > Duration.zero) {
      await Future<void>.delayed(wait);
    }
    _lastAt = DateTime.now();
  }

  @override
  Future<FundProfile?> fetchProfile(String code) async {
    final c = code.trim();
    if (c.isEmpty) return null;
    if (_cache.containsKey(c)) return _cache[c];
    final uri = Uri.https('fundf10.eastmoney.com', '/jbgk_$c.html');
    final resp = await withRetry(
      () async {
        final r = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 20));
        if (r.statusCode >= 500 || r.statusCode == 429) {
          throw RetryableHttpStatus(r.statusCode, uri);
        }
        if (r.statusCode != 200) {
          throw Exception('天天基金 F10 HTTP ${r.statusCode}');
        }
        return r;
      },
      policy: retryPolicy,
      beforeAttempt: _pace,
    );
    final html = decodeFundHtml(resp);
    final p = html.trim().isEmpty ? null : parseFundProfileHtml(html, c);
    _cache[c] = p;
    return p;
  }

  @override
  void close() {
    _cache.clear();
    if (_ownsClient) _client.close();
  }
}

/// 按响应头 / meta charset 解码 F10 页面字节：gb 系列走 `fast_gbk`，其余 UTF-8。
String decodeFundHtml(http.Response resp) {
  final head = resp.headers['content-type'] ?? '';
  final bytes = resp.bodyBytes;
  var isGb = head.toLowerCase().contains('gb');
  if (!isGb) {
    final prefix = utf8.decode(bytes.length > 4096 ? bytes.sublist(0, 4096) : bytes, allowMalformed: true);
    final m = RegExp(r'''charset\s*=\s*["']?\s*([a-zA-Z0-9_-]+)''', caseSensitive: false).firstMatch(prefix);
    final cs = (m?.group(1) ?? '').toLowerCase();
    if (cs.contains('gb')) isGb = true;
  }
  if (isGb) {
    try {
      return gbk.decode(bytes, allowMalformed: true);
    } catch (_) {
      return utf8.decode(bytes, allowMalformed: true);
    }
  }
  try {
    return utf8.decode(bytes);
  } catch (_) {
    return gbk.decode(bytes, allowMalformed: true);
  }
}
