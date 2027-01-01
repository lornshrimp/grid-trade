import 'dart:convert';

import 'package:http/http.dart' as http;

import 'eastmoney_provider.dart';
import 'http_retry.dart';
import 'market_models.dart';

/// 腾讯证券公开行情接口适配器（备用数据源）。
///
/// 接口（三个域名返回同一份数据，互为热备）：
///  - `web.ifzq.gtimg.cn/appstock/app/...`、`ifzq.gtimg.cn/appstock/app/...`
///  - `proxy.finance.qq.com/ifzqgtimg/appstock/app/...`
///  - 未复权：`/appstock/app/kline/kline?param=<symbol>,day,<start>,<end>,640`
///    返回 `data[symbol].day`，每行 `[date, open, close, high, low, volume]`
///  - 前复权：`/appstock/app/fqkline/get?param=<symbol>,day,<start>,<end>,640,qfq`
///    返回 `data[symbol].qfqday`（无复权处理时回退为 `day`）
/// 接口单次最多返回 640 行，且返回的是 [start, end] 区间内**最后** 640 行；
/// 因此按日期区间从后往前分页：`end = 上一页首日 − 1 天`，直到覆盖到 [start]。
///
/// 限流与 WAF：短时间高频请求时腾讯会对单个域名返回 HTTP 501 的 WAF 拦截页
/// （实测 `web.ifzq.gtimg.cn/.../fqkline/get` 会被单独拦截，而同域名 raw 或其他域名正常）。
/// 本适配器对每次请求**轮换域名**分摊压力；某域名命中 WAF 后拉黑 [wafCooldown] 并立即换下一个域名，
/// 不再对已被拦截的请求做无意义重试。所有域名都在冷却时抛出明确的限流提示。
class TencentProvider implements MarketDataProvider {
  TencentProvider({
    http.Client? client,
    this.minInterval = Duration.zero,
    this.retryPolicy = const RetryPolicy(),
    this.wafCooldown = const Duration(seconds: 90),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final RetryPolicy retryPolicy;
  final Duration minInterval;

  /// 某域名命中 WAF 后的冷却时长，期间不再请求该域名。
  final Duration wafCooldown;

  DateTime _lastRequestAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _hostCursor = 0;
  final Map<String, DateTime> _hostBlockedUntil = {};
  final Map<String, List<RawBar>> _seriesCache = {};

  static const List<_TencentHost> _hosts = [
    _TencentHost('web.ifzq.gtimg.cn', ''),
    _TencentHost('ifzq.gtimg.cn', ''),
    _TencentHost('proxy.finance.qq.com', '/ifzqgtimg'),
  ];
  static const int _pageSize = 640;
  static const int _maxPages = 30;

  @override
  String get name => 'tencent';

  void close() {
    _seriesCache.clear();
    if (_ownsClient) _client.close();
  }

  void clearCache() => _seriesCache.clear();

  /// 代码 → 腾讯符号（sh/sz/bj + 代码）。
  static String symbolOf(String code, {bool isIndex = false}) {
    final c = code.trim().toUpperCase();
    if (c.startsWith('SH') || c.startsWith('SZ') || c.startsWith('BJ')) return c.toLowerCase();
    if (isIndex) {
      if (c.startsWith('399')) return 'sz$c';
      return 'sh$c';
    }
    if (c.startsWith('4') || c.startsWith('8') || c.startsWith('92')) return 'bj$c';
    if (c.startsWith('6') || c.startsWith('5') || c.startsWith('11') || c.startsWith('900')) {
      return 'sh$c';
    }
    return 'sz$c';
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pace() async {
    final wait = minInterval - DateTime.now().difference(_lastRequestAt);
    if (wait > Duration.zero) {
      await Future<void>.delayed(wait);
    }
    _lastRequestAt = DateTime.now();
  }

  static bool _looksLikeWaf(http.Response r) {
    final text = utf8.decode(r.bodyBytes, allowMalformed: true);
    return text.contains('waf.tencent.com') || text.contains('501page');
  }

  /// 在指定域名上请求 [pathSuffix]（如 `/appstock/app/kline/kline`）。
  /// WAF 501 抛 [_WafBlocked]（不重试）；其他 5xx/429/网络错误按 [retryPolicy] 重试。
  Future<Map<String, dynamic>> _getJsonOnHost(
    _TencentHost host,
    String pathSuffix,
    Map<String, String> query,
    String label,
  ) async {
    final uri = Uri.https(host.host, '${host.prefix}$pathSuffix', query);
    final resp = await withRetry(
      () async {
        final r = await _client.get(uri, headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
          'Referer': 'https://gu.qq.com/',
        }).timeout(const Duration(seconds: 20));
        if (r.statusCode == 501 && _looksLikeWaf(r)) {
          throw const _WafBlocked();
        }
        if (r.statusCode >= 500 || r.statusCode == 429) {
          throw RetryableHttpStatus(r.statusCode, uri);
        }
        if (r.statusCode != 200) {
          throw MarketException('$label HTTP ${r.statusCode}');
        }
        return r;
      },
      policy: retryPolicy,
      beforeAttempt: _pace,
    );
    final body = jsonDecode(utf8.decode(resp.bodyBytes));
    if (body is! Map<String, dynamic>) {
      throw MarketException('腾讯行情返回格式异常（$label）');
    }
    return body;
  }

  static MarketException _wrapError(Object e, String label) =>
      MarketException('腾讯行情请求失败（$label）：$e');

  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async {
    throw MarketException('腾讯行情源不支持标的搜索');
  }

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) =>
      _fetchSeries(code, qfq: false, start: start, end: end);

  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) =>
      _fetchSeries(code, qfq: true, start: start, end: end);

  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) =>
      _fetchSeries(indexCode, qfq: false, start: start, end: end, isIndex: true);

  Future<List<RawBar>> _fetchSeries(
    String code, {
    required bool qfq,
    DateTime? start,
    DateTime? end,
    bool isIndex = false,
  }) async {
    final c = code.trim();
    final sym = symbolOf(c, isIndex: isIndex);
    final s0 = _dateOnly(start ?? DateTime(1990, 1, 1));
    final e0 = _dateOnly(end ?? DateTime.now());
    final openFirstEnd = end == null;
    final cacheKey = '$sym|${qfq ? 'qfq' : 'raw'}|${_fmt(s0)}|${openFirstEnd ? 'latest' : _fmt(e0)}';
    final cached = _seriesCache[cacheKey];
    if (cached != null) return List.of(cached);

    final now = DateTime.now();
    if (_hosts.every((h) => _hostBlockedUntil[h.host]?.isAfter(now) ?? false)) {
      throw MarketException('腾讯行情源暂时限流（WAF HTTP 501），请稍后重试');
    }
    // 同一序列的所有分页固定在同一个域名上拉取（不同镜像域名的历史 qfq 完备性可能略有差异，
    // 混用会把缺口拼进同一条序列）；某页失败则整条序列换下一个域名重新分页。
    Map<String, RawBar>? rawByDate;
    Object? lastError;
    final label = '腾讯行情（$sym）';
    final startCursor = _hostCursor;
    for (var attempt = 0; attempt < _hosts.length; attempt++) {
      final idx = (startCursor + attempt) % _hosts.length;
      final host = _hosts[idx];
      if (_hostBlockedUntil[host.host]?.isAfter(DateTime.now()) ?? false) continue;
      _hostCursor = (idx + 1) % _hosts.length;
      try {
        rawByDate = await _fetchPagesOnHost(host, code, sym,
            qfq: qfq, s0: s0, e0: e0, label: label, openFirstEnd: openFirstEnd);
        break;
      } on _WafBlocked {
        _hostBlockedUntil[host.host] = DateTime.now().add(wafCooldown);
        lastError = MarketException('腾讯行情源限流（${host.host} 返回 WAF HTTP 501），请稍后重试');
      } catch (e) {
        lastError ??= e is MarketException ? e : _wrapError(e, label);
      }
    }
    if (rawByDate == null) {
      if (lastError is MarketException) throw lastError;
      if (lastError == null) throw MarketException('腾讯行情源暂时限流（WAF HTTP 501），请稍后重试');
      throw MarketException('腾讯行情请求失败（$label）：$lastError');
    }

    if (rawByDate.isEmpty) return const [];
    final dates = rawByDate.keys.toList()..sort();
    final raw = <RawBar>[];
    for (var i = 0; i < dates.length; i++) {
      final b = rawByDate[dates[i]]!;
      final prev = i > 0 ? rawByDate[dates[i - 1]]!.close : null;
      raw.add(withPrevClose(code, b, prev));
    }
    _seriesCache[cacheKey] = raw;
    return List.of(raw);
  }

  /// 在固定域名上从后往前分页拉取整条序列（直到覆盖到 [s0] 或不足一页）。
  Future<Map<String, RawBar>> _fetchPagesOnHost(
    _TencentHost host,
    String code,
    String sym, {
    required bool qfq,
    required DateTime s0,
    required DateTime e0,
    required String label,
    bool openFirstEnd = false,
  }) async {
    final rawByDate = <String, RawBar>{};
    var cursorEnd = e0;
    for (var page = 0; page < _maxPages; page++) {
      if (cursorEnd.isBefore(s0)) break;
      // 首屏且调用方未指定 end 时，end 参数留空让腾讯按“最新交易日”返回：
      // 实测 2026-12-22 收盘后部分标的用 end=2026-12-22 或 12-23 的 qfq 仍只到 12-21，
      // 留空（如 `sh510300,day,2026-12-10,,640,qfq`）则稳定包含 12-22；后续翻页仍用显式 cursorEnd。
      final endStr = (page == 0 && openFirstEnd) ? '' : _fmt(cursorEnd);
      final param = qfq
          ? '$sym,day,${_fmt(s0)},$endStr,$_pageSize,qfq'
          : '$sym,day,${_fmt(s0)},$endStr,$_pageSize';
      final path = qfq ? '/appstock/app/fqkline/get' : '/appstock/app/kline/kline';
      final body = await _getJsonOnHost(host, path, {'param': param}, label);
      final data = body['data'];
      final node = data is Map ? data[sym] : null;
      final list = node is Map ? (node['qfqday'] ?? node['day']) : null;
      if (list is! List || list.isEmpty) break;
      final rows = <RawBar>[];
      for (final it in list) {
        final row = parseRow(code, it);
        if (row != null) rows.add(row);
      }
      if (rows.isEmpty) break;
      for (final r in rows) {
        rawByDate[r.date] = r;
      }
      final firstDate = rows.first.date;
      final first = DateTime.tryParse(firstDate);
      if (first == null || rows.length < _pageSize || !first.isAfter(s0)) break;
      // 往更早一页：end = 本页首日 − 1 天（避免重复返回首日造成死循环）
      final prevEnd = first.subtract(const Duration(days: 1));
      if (!prevEnd.isBefore(cursorEnd)) break;
      cursorEnd = prevEnd;
    }
    return rawByDate;
  }

  /// 解析腾讯行情行 `[date, open, close, high, low, volume]`。
  static RawBar? parseRow(String code, Object? item) {
    if (item is! List || item.length < 6) return null;
    double? numAt(int i) {
      final v = item[i];
      if (v == null) return null;
      if (v is num) return v.toDouble();
      final s = v.toString().trim();
      if (s.isEmpty || s == '-') return null;
      return double.tryParse(s);
    }

    final date = item[0]?.toString() ?? '';
    if (date.length < 10) return null;
    final open = numAt(1);
    final close = numAt(2);
    final high = numAt(3);
    final low = numAt(4);
    final volume = numAt(5);
    if (close == null) return null;
    return RawBar(
      code: code,
      date: date.substring(0, 10),
      open: open,
      high: high,
      low: low,
      close: close,
      preClose: null,
      changePct: null,
      volume: volume,
      amount: null,
      turnover: null,
      amplitude: null,
    );
  }

  /// 用前一日收盘价补齐 preClose / changePct / amplitude。
  static RawBar withPrevClose(String code, RawBar b, double? prevClose) {
    double? changePct;
    double? amplitude;
    if (prevClose != null && prevClose > 0) {
      changePct = (b.close / prevClose - 1) * 100;
      if (b.high != null && b.low != null) {
        amplitude = (b.high! - b.low!) / prevClose * 100;
      }
    }
    return RawBar(
      code: code,
      date: b.date,
      open: b.open,
      high: b.high,
      low: b.low,
      close: b.close,
      preClose: prevClose ?? b.preClose,
      changePct: changePct ?? b.changePct,
      volume: b.volume,
      amount: b.amount,
      turnover: b.turnover,
      amplitude: amplitude ?? b.amplitude,
    );
  }

  /// 由未复权与前复权序列反推复权因子事件。
  ///
  /// 实测腾讯 `qfq` 与东财一样是**减法前复权**（qfq = raw − 未来累计每股分红/送转价差，
  /// 如 510300 在 2019-05-06：raw 3.673 / qfq 3.120，价差 0.553 在除息日台阶式下降），
  /// 故直接复用 [EastMoneyProvider.deriveAdjFactors] 的价差台阶法（对非减法序列会返回空，避免虚假事件）。
  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async {
    final raw = await fetchDailyBars(code, start: start);
    final qfq = await fetchQfqBars(code, start: start);
    return deriveAdjFactors(code, raw, qfq, start: start);
  }

  static List<AdjFactorEvent> deriveAdjFactors(
    String code,
    List<RawBar> raw,
    List<RawBar> qfq, {
    DateTime? start,
    double minStep = 0.0025,
  }) {
    return EastMoneyProvider.deriveAdjFactors(
      code,
      raw,
      qfq,
      fromDate: start == null ? null : _fmt(_dateOnly(start)),
      minStep: minStep,
    );
  }

  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async {
    final start = year == null ? kQuoteHistoryStart : DateTime(year, 1, 1);
    final end = year == null ? DateTime.now() : DateTime(year, 12, 31);
    final bars = await fetchIndexBars('000001', start: start, end: end);
    return bars.map((b) => b.date).toList();
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}

class _TencentHost {
  const _TencentHost(this.host, this.prefix);
  final String host;
  final String prefix;
}

class _WafBlocked implements Exception {
  const _WafBlocked();
  @override
  String toString() => 'WAF HTTP 501';
}