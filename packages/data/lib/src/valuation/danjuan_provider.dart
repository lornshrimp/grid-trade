/// 蛋卷（且慢 / 蛋卷基金）公开指数估值接口适配器（v1.1）。
///
/// - 列表：`GET https://danjuanfunds.com/djapi/index_eva/dj`（约 63 个指数，含 `pe`、`pb`、
///   `pe_percentile`、`pb_percentile`、`roe`、`yeild`（原拼写，股息率）、`pb_flag`、`ts`、`begin_at`）；
/// - 历史：`GET https://danjuanfunds.com/djapi/index_eva/pe_history/{djCode}?day=all`（`pb_history` 同构），
///   周频；`day=10y` 等参数会被接口拒绝（`result_code=999001 参数错误`），只能 `day=all`。
///
/// 不新增第三方依赖：复用现有 `http` 与 `http_retry.dart`。
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../market/http_retry.dart';

/// 蛋卷列表中的一条指数估值截面。
class DanjuanIndexItem {
  const DanjuanIndexItem({
    required this.djCode,
    required this.name,
    this.pe,
    this.pb,
    this.pePercentile,
    this.pbPercentile,
    this.dividendYield,
    this.pbFlag = false,
    this.beginAtMs,
    this.ts,
  });

  /// 原始代码：`SH000300` / `SZ399986` / `CSI930652` / `HKHSI` / `SP500` 等
  final String djCode;
  final String name;
  final double? pe;
  final double? pb;

  /// 0–1；越界或非数字为 null
  final double? pePercentile;
  final double? pbPercentile;

  /// 股息率（接口字段原拼写 `yeild`，原值是百分数数值，如 2.35 表示 2.35%）
  final double? dividendYield;

  /// 是否 PB 主导（接口 `pb_flag`）
  final bool pbFlag;

  /// 估值起点（毫秒时间戳）
  final int? beginAtMs;

  /// 截面时间（毫秒时间戳）
  final int? ts;
}

abstract class DanjuanApi {
  Future<List<DanjuanIndexItem>> fetchList();
  Future<List<({int ts, double value})>> fetchPeHistory(String djCode);
  Future<List<({int ts, double value})>> fetchPbHistory(String djCode);
  void close() {}
}

/// 蛋卷指数代码归一：`SH/SZ` + 6 位、`CSI` + 6 位去前缀；港股/美股/其他（如 `CSIH30533`、`HKHSI`、`SP500`）原样返回。
String normalizeDanjuanIndexCode(String raw) {
  final s = raw.trim().toUpperCase();
  final m = RegExp(r'^(?:SH|SZ)(\d{6})$').firstMatch(s);
  if (m != null) return m.group(1)!;
  final c = RegExp(r'^CSI(\d{6})$').firstMatch(s);
  if (c != null) return c.group(1)!;
  return s;
}

/// 毫秒时间戳 → 东八区自然日 `YYYY-MM-DD`（`ts` 若为北京时间 0 点，UTC 是前一日 16 点，必须 +8h 再取日期）。
String djTimestampToDate(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms + 8 * 3600 * 1000, isUtc: true);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
}

double? _numOrNull(dynamic v) {
  if (v is num) {
    final d = v.toDouble();
    return d.isFinite ? d : null;
  }
  if (v is String) {
    final d = double.tryParse(v.trim());
    return (d != null && d.isFinite) ? d : null;
  }
  return null;
}

double? _pctOrNull(dynamic v) {
  final d = _numOrNull(v);
  if (d == null || d < 0 || d > 1) return null;
  return d;
}

bool _flagOf(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v.toLowerCase() == 'true' || v == '1';
  return false;
}

/// 解析蛋卷列表 JSON。
List<DanjuanIndexItem> parseDanjuanList(Map<String, dynamic> body) {
  final data = body['data'];
  final items = (data is Map ? data['items'] : null) as List? ?? const [];
  final out = <DanjuanIndexItem>[];
  for (final it in items) {
    if (it is! Map) continue;
    final code = (it['index_code'] ?? '').toString().trim();
    final name = (it['name'] ?? '').toString().trim();
    if (code.isEmpty) continue;
    out.add(DanjuanIndexItem(
      djCode: code,
      name: name.isEmpty ? code : name,
      pe: _numOrNull(it['pe']),
      pb: _numOrNull(it['pb']),
      pePercentile: _pctOrNull(it['pe_percentile']),
      pbPercentile: _pctOrNull(it['pb_percentile']),
      dividendYield: _numOrNull(it['yeild'] ?? it['yield']),
      pbFlag: _flagOf(it['pb_flag']),
      beginAtMs: it['begin_at'] is num ? (it['begin_at'] as num).toInt() : null,
      ts: it['ts'] is num ? (it['ts'] as num).toInt() : null,
    ));
  }
  return out;
}

/// 解析蛋卷 PE / PB 历史 JSON（`index_eva_pe_growths` / `index_eva_pb_growths`），按日期去重升序。
List<({int ts, double value})> parseDanjuanHistory(Map<String, dynamic> body, {required bool pe}) {
  final data = body['data'];
  final listKey = pe ? 'index_eva_pe_growths' : 'index_eva_pb_growths';
  final valKey = pe ? 'pe' : 'pb';
  final list = (data is Map ? data[listKey] : null) as List? ?? const [];
  final byDate = <String, ({int ts, double value})>{};
  for (final it in list) {
    if (it is! Map) continue;
    final ts = it['ts'];
    final v = _numOrNull(it[valKey]);
    if (ts is! num || v == null) continue;
    final ms = ts.toInt();
    final date = djTimestampToDate(ms);
    final prev = byDate[date];
    if (prev == null || ms >= prev.ts) byDate[date] = (ts: ms, value: v);
  }
  final out = byDate.values.toList()..sort((a, b) => a.ts.compareTo(b.ts));
  return out;
}

/// 蛋卷公开接口的 HTTP 实现（限速 ≥300ms、20s 超时、429/5xx 走 [withRetry]）。
class HttpDanjuanApi implements DanjuanApi {
  HttpDanjuanApi({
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

  /// 一次运行内列表只抓一次。
  List<DanjuanIndexItem>? _listCache;

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
    'Referer': 'https://danjuanfunds.com/',
    'Accept': 'application/json',
  };

  Future<void> _pace() async {
    final wait = minInterval - DateTime.now().difference(_lastAt);
    if (wait > Duration.zero) {
      await Future<void>.delayed(wait);
    }
    _lastAt = DateTime.now();
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final resp = await withRetry(
      () async {
        final r = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 20));
        if (r.statusCode >= 500 || r.statusCode == 429) {
          throw RetryableHttpStatus(r.statusCode, uri);
        }
        if (r.statusCode != 200) {
          throw Exception('蛋卷接口 HTTP ${r.statusCode}');
        }
        return r;
      },
      policy: retryPolicy,
      beforeAttempt: _pace,
    );
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw Exception('蛋卷接口返回格式异常');
    }
    final code = decoded['result_code'];
    if (code is num && code != 0) {
      final msg = (decoded['message'] ?? '未知错误').toString();
      throw Exception('蛋卷接口返回错误：result_code=$code $msg');
    }
    return decoded;
  }

  @override
  Future<List<DanjuanIndexItem>> fetchList() async {
    final cached = _listCache;
    if (cached != null) return cached;
    final uri = Uri.https('danjuanfunds.com', '/djapi/index_eva/dj');
    final body = await _getJson(uri);
    final list = parseDanjuanList(body);
    _listCache = list;
    return list;
  }

  Future<List<({int ts, double value})>> _history(String djCode, {required bool pe}) async {
    final c = djCode.trim().toUpperCase();
    final uri = Uri.https(
      'danjuanfunds.com',
      '/djapi/index_eva/${pe ? 'pe' : 'pb'}_history/$c',
      {'day': 'all'},
    );
    final body = await _getJson(uri);
    return parseDanjuanHistory(body, pe: pe);
  }

  @override
  Future<List<({int ts, double value})>> fetchPeHistory(String djCode) => _history(djCode, pe: true);

  @override
  Future<List<({int ts, double value})>> fetchPbHistory(String djCode) => _history(djCode, pe: false);

  @override
  void close() {
    _listCache = null;
    if (_ownsClient) _client.close();
  }
}
