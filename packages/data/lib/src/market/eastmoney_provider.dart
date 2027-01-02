import 'dart:convert';

import 'package:http/http.dart' as http;

import 'http_retry.dart';
import 'market_models.dart';

/// 东方财富公开行情接口适配器（首选数据源）。
///
/// 只用日 K 线接口 `push2his.eastmoney.com/api/qt/stock/kline/get`：
///  - `fqt=0` 未复权 → [fetchDailyBars]
///  - `fqt=1` 前复权 → [fetchAdjFactors] 用于反推复权因子事件
///  - 指数日线同接口 → [fetchIndexBars] / [fetchTradeCalendar]
///
/// 网络稳健性：所有请求带限速 + 指数退避重试（[RetryPolicy]，应对连接被重置/超时/5xx/429）；
/// 同一 provider 实例内相同参数的 K 线请求会命中内存缓存（避免一次同步重复下载 raw/qfq）。
class EastMoneyProvider implements MarketDataProvider {
  EastMoneyProvider({
    http.Client? client,
    this.minInterval = Duration.zero,
    this.retryPolicy = const RetryPolicy(),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final RetryPolicy retryPolicy;

  /// 相邻两次请求的最小间隔（全量抓取时防限流，默认 0；实际批量用 300ms）。
  final Duration minInterval;
  DateTime _lastRequestAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// K 线响应缓存（key 含 secid/fqt/beg/end/lmt），只在同一实例生命周期内有效。
  final Map<String, Map<String, dynamic>> _klineCache = {};

  static const String _klineHost = 'push2his.eastmoney.com';
  static const String _suggestHost = 'searchapi.eastmoney.com';
  static const String _suggestToken = 'D43BF722C8E33BDC906FB84D85E326E8';

  @override
  String get name => 'eastmoney';

  Future<void> _pace() async {
    final wait = minInterval - DateTime.now().difference(_lastRequestAt);
    if (wait > Duration.zero) {
      await Future<void>.delayed(wait);
    }
    _lastRequestAt = DateTime.now();
  }

  /// 带限速与重试的 GET；5xx/429 按瞬时错误重试，其余非 200 直接抛 [MarketException]。
  Future<http.Response> _getWithRetry(
    Uri uri, {
    required Map<String, String> headers,
    required String label,
  }) {
    return withRetry(
      () async {
        final resp = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 20));
        if (resp.statusCode >= 500 || resp.statusCode == 429) {
          throw RetryableHttpStatus(resp.statusCode, uri);
        }
        if (resp.statusCode != 200) {
          throw MarketException('$label HTTP ${resp.statusCode}');
        }
        return resp;
      },
      policy: retryPolicy,
      beforeAttempt: _pace,
    );
  }

  /// 标的在线搜索（东财搜索建议接口）：支持代码、名称、拼音首字母，如 600519 / 茅台 / gzmt。
  ///
  /// 返回未过滤的原始候选（含场外基金、指数、港美股等），调用方用 [SymbolSuggestion.isOnExchange] 筛选。
  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async {
    final kw = keyword.trim();
    if (kw.isEmpty) return const [];
    final uri = Uri.https(_suggestHost, '/api/suggest/get', {
      'input': kw,
      'type': '14',
      'token': _suggestToken,
      'count': '$count',
    });
    final resp = await _getWithRetry(uri, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      'Referer': 'https://quote.eastmoney.com/',
    }, label: '东财搜索接口');
    final body = jsonDecode(utf8.decode(resp.bodyBytes));
    if (body is! Map) throw MarketException('东财搜索返回格式异常');
    final table = body['QuotationCodeTable'];
    final list = (table is Map ? table['Data'] as List? : null) ?? const [];
    final out = <SymbolSuggestion>[];
    final seen = <String>{};
    for (final it in list) {
      if (it is! Map) continue;
      final code = (it['Code'] ?? '').toString().trim();
      final nm = (it['Name'] ?? '').toString().trim();
      if (code.isEmpty || nm.isEmpty) continue;
      final s = SymbolSuggestion(
        code: code,
        name: nm,
        classify: (it['Classify'] ?? '').toString(),
        securityTypeName: (it['SecurityTypeName'] ?? '').toString(),
        marketType: (it['MarketType'] ?? '').toString(),
        quoteId: (it['QuoteID'] ?? '').toString(),
      );
      if (seen.add(s.key)) out.add(s);
    }
    return out;
  }

  void close() {
    _klineCache.clear();
    _industryCache.clear();
    _boardCache = null;
    if (_ownsClient) _client.close();
  }

  void clearCache() {
    _klineCache.clear();
    _industryCache.clear();
    _boardCache = null;
  }

  /// 个股所属东财行业名缓存（v1.1，`f127`，如「白酒Ⅱ」）。
  final Map<String, String?> _industryCache = {};

  /// 东财行业板块全表缓存（`fs=m:90+t:2`，本次运行只拉一次）。
  List<({String code, String name})>? _boardCache;

  /// 拉取个股所属行业名称（东财 `stock/get` 的 `f127`）；无数据返回 null，失败抛 [MarketException]。
  Future<String?> fetchStockIndustryName(String code) async {
    final c = code.trim().toUpperCase();
    if (_industryCache.containsKey(c)) return _industryCache[c];
    final uri = Uri.https('push2.eastmoney.com', '/api/qt/stock/get', {
      'secid': secId(c),
      'fields': 'f57,f58,f127',
    });
    final resp = await _getWithRetry(uri, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      'Referer': 'https://quote.eastmoney.com/',
    }, label: '东财行业接口（$c）');
    final body = jsonDecode(utf8.decode(resp.bodyBytes));
    if (body is! Map) throw MarketException('东财行业返回格式异常（$c）');
    final data = body['data'];
    final raw = data is Map ? data['f127'] : null;
    final name = raw?.toString().trim();
    final out = (name == null || name.isEmpty || name == '-') ? null : name;
    _industryCache[c] = out;
    return out;
  }

  /// 拉取东财行业板块列表（`BKxxxx` → 名称），本次实例内存缓存。
  Future<List<({String code, String name})>> fetchIndustryBoards() async {
    final cached = _boardCache;
    if (cached != null) return cached;
    final uri = Uri.https('push2.eastmoney.com', '/api/qt/clist/get', {
      'pn': '1',
      'pz': '500',
      'po': '1',
      'np': '1',
      'fltt': '2',
      'invt': '2',
      'fs': 'm:90+t:2',
      'fields': 'f12,f14',
    });
    final resp = await _getWithRetry(uri, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      'Referer': 'https://quote.eastmoney.com/',
    }, label: '东财行业板块列表');
    final body = jsonDecode(utf8.decode(resp.bodyBytes));
    final data = body is Map ? body['data'] : null;
    final diff = (data is Map ? data['diff'] : null) as List? ?? const [];
    final out = <({String code, String name})>[];
    for (final it in diff) {
      if (it is! Map) continue;
      final code = (it['f12'] ?? '').toString().trim().toUpperCase();
      final name = (it['f14'] ?? '').toString().trim();
      if (code.startsWith('BK') && name.isNotEmpty) out.add((code: code, name: name));
    }
    _boardCache = out;
    return out;
  }

  /// 代码 → secid（市场前缀：1=沪，0=深/北）。
  ///
  /// 规则：沪市 6/9/5 开头股票与基金、沪市指数 000xxx、中证指数 9xxxxx（除 399）；
  /// 深市 0/1/2/3 开头、深证指数 399xxx；北交所 4/8/92 开头归 0。
  static String secId(String code, {bool isIndex = false}) {
    final c = code.trim().toUpperCase();
    if (c.contains('.')) {
      // 已带市场前缀，如 1.510300
      return c;
    }
    // 东财行业/概念板块（v1.1）：BKxxxx 固定归市场 90（必须放在其它前缀规则之前）
    if (c.startsWith('BK')) return '90.$c';
    if (isIndex) {
      if (c.startsWith('399')) return '0.$c';
      return '1.$c';
    }
    // 北交所：4/8/92 开头
    if (c.startsWith('4') || c.startsWith('8') || c.startsWith('92')) return '0.$c';
    // 沪市：股票 60/68、基金 50/51/52/56/58、可转债 11、B 股 900
    if (c.startsWith('6') ||
        c.startsWith('5') ||
        c.startsWith('11') ||
        c.startsWith('900')) {
      return '1.$c';
    }
    // 其余（00/30/20/15/16/18/12 等）归深市
    return '0.$c';
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  Future<Map<String, dynamic>> _getKline({
    required String secId,
    required int fqt,
    DateTime? start,
    DateTime? end,
    int? limit,
  }) async {
    final beg = start != null ? _fmt(start) : '0';
    final fin = end != null ? _fmt(end) : '20500101';
    final cacheKey = '$secId|$fqt|$beg|$fin|${limit ?? 0}';
    final cached = _klineCache[cacheKey];
    if (cached != null) return cached;
    final q = <String, String>{
      'secid': secId,
      'fields1': 'f1,f2,f3,f4,f5,f6',
      'fields2': 'f51,f52,f53,f54,f55,f56,f57,f58,f59,f60,f61',
      'klt': '101',
      'fqt': '$fqt',
      'beg': beg,
      'end': fin,
      if (limit != null) 'lmt': '$limit',
    };
    final uri = Uri.https(_klineHost, '/api/qt/stock/kline/get', q);
    final resp = await _getWithRetry(uri, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      'Referer': 'https://quote.eastmoney.com/',
      'Connection': 'close',
    }, label: '东财接口（$secId）');
    final body = jsonDecode(utf8.decode(resp.bodyBytes));
    if (body is! Map<String, dynamic>) {
      throw MarketException('东财返回格式异常（$secId）');
    }
    final data = body['data'];
    if (data == null) {
      throw MarketException('东财无此代码行情：$secId');
    }
    final result = data as Map<String, dynamic>;
    _klineCache[cacheKey] = result;
    return result;
  }

  List<RawBar> _parseKlines(String code, List<dynamic> klines) {
    final bars = <RawBar>[];
    for (final line in klines) {
      final p = (line as String).split(',');
      if (p.length < 11) continue;
      double? d(int i) {
        if (i >= p.length) return null;
        final s = p[i].trim();
        if (s.isEmpty || s == '-') return null;
        return double.tryParse(s);
      }

      final close = d(2);
      if (close == null) continue;
      final changePct = d(8);
      final change = d(9);
      // 昨收 = 收盘 - 涨跌额；优先用涨跌额推算
      double? preClose;
      if (change != null) {
        preClose = close - change;
      } else if (changePct != null && changePct != -100) {
        preClose = close / (1 + changePct / 100);
      }
      bars.add(RawBar(
        code: code,
        date: p[0],
        open: d(1),
        close: close,
        high: d(3),
        low: d(4),
        volume: d(5),
        amount: d(6),
        amplitude: d(7),
        changePct: changePct,
        preClose: preClose,
        turnover: d(10),
      ));
    }
    return bars;
  }

  @override
  Future<List<RawBar>> fetchDailyBars(
    String code, {
    DateTime? start,
    DateTime? end,
  }) async {
    final data = await _getKline(
      secId: secId(code),
      fqt: 0,
      start: start,
      end: end,
      limit: 1000000,
    );
    final klines = (data['klines'] as List?) ?? const [];
    return _parseKlines(code, klines);
  }

  @override
  Future<List<RawBar>> fetchIndexBars(
    String indexCode, {
    DateTime? start,
    DateTime? end,
  }) async {
    final data = await _getKline(
      secId: secId(indexCode, isIndex: true),
      fqt: 0,
      start: start,
      end: end,
      limit: 1000000,
    );
    final klines = (data['klines'] as List?) ?? const [];
    return _parseKlines(indexCode, klines);
  }

@override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async {
    final c = code.trim().toUpperCase();
    final data = await _getKline(
      secId: secId(c),
      fqt: 1,
      start: start,
      end: end,
      limit: 1000000,
    );
    return _parseKlines(c, (data['klines'] as List?) ?? const []);
  }

  /// 复权因子事件（每除权除息日一条）。
  ///
  /// 实测结论：东财 `fqt=1` 为**减法前复权**（qfq = raw − 未来累计每股分红/送转价差，取整 0.001）。
  ///  - 股票：走东财 F10 分红送配（RPT_SHAREBONUS_DET），得到精确的每股现金红利 / 送转比例；
  ///  - 基金（ETF/LOF）：由“raw − qfq”价差的台阶反推每股除权除息价差 D，
  ///    比例因子 f = (前收 − D) / 前收，供后复权/回测使用。
  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async {
    final c = code.trim().toUpperCase();
    if (_isStockCode(c)) {
      return _fetchStockBonusFactors(c, start: start);
    }
    final sid = secId(c);
    final rawData = await _getKline(secId: sid, fqt: 0, start: start, limit: 1000000);
    final qfqData = await _getKline(secId: sid, fqt: 1, start: start, limit: 1000000);
    final raw = _parseKlines(c, (rawData['klines'] as List?) ?? const []);
    final qfq = _parseKlines(c, (qfqData['klines'] as List?) ?? const []);
    return deriveAdjFactors(c, raw, qfq);
  }

  static bool _isStockCode(String c) =>
      c.startsWith('60') ||
      c.startsWith('68') ||
      c.startsWith('00') ||
      c.startsWith('30') ||
      c.startsWith('8') ||
      c.startsWith('4') ||
      c.startsWith('92');

  /// 股票：东财 F10 分红送配明细 → 复权因子（以除权日前收盘为基准）。
  Future<List<AdjFactorEvent>> _fetchStockBonusFactors(String code, {DateTime? start}) async {
    final rawData = await _getKline(secId: secId(code), fqt: 0, start: start, limit: 1000000);
    final raw = _parseKlines(code, (rawData['klines'] as List?) ?? const []);
    final prevCloseByDate = <String, double>{};
    for (var i = 1; i < raw.length; i++) {
      prevCloseByDate[raw[i].date] = raw[i - 1].close;
    }
    final uri = Uri.https('datacenter-web.eastmoney.com', '/api/data/v1/get', {
      'reportName': 'RPT_SHAREBONUS_DET',
      'columns': 'SECURITY_CODE,EX_DIVIDEND_DATE,PRETAX_BONUS_RMB,BONUS_RATIO,IT_RATIO,REPORT_DATE,ASSIGN_PROGRESS,IMPL_PLAN_PROFILE',
      'filter': '(SECURITY_CODE="$code")',
      'pageNumber': '1',
      'pageSize': '200',
      'sortColumns': 'EX_DIVIDEND_DATE',
      'sortTypes': '1',
    });
    final resp = await _getWithRetry(uri, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      'Referer': 'https://data.eastmoney.com/',
      'Connection': 'close',
    }, label: '东财分红接口（$code）');
    final body = jsonDecode(utf8.decode(resp.bodyBytes));
    final result = body is Map ? body['result'] : null;
    final list = (result is Map ? result['data'] as List? : null) ?? const [];
    final events = <AdjFactorEvent>[];
    for (final it in list) {
      final m = it as Map<String, dynamic>;
      final exRaw = (m['EX_DIVIDEND_DATE'] ?? '').toString();
      if (exRaw.length < 10) continue; // 未实施（还没有除权除息日）
      final exDate = exRaw.substring(0, 10);
      final prev = prevCloseByDate[exDate];
      if (prev == null || prev <= 0) continue;
      final cash = ((m['PRETAX_BONUS_RMB'] as num?)?.toDouble() ?? 0) / 10; // 每 10 股派 → 每股
      final bonus = ((m['BONUS_RATIO'] as num?)?.toDouble() ?? 0) / 10; // 每 10 股送转 → 每股
      final factor = (prev - cash) / (prev * (1 + bonus));
      if (factor <= 0 || factor > 1.0001) continue;
      events.add(AdjFactorEvent(
        code: code,
        exDate: exDate,
        factor: factor,
        cashDiv: cash,
        bonusRatio: bonus,
        source: 'api',
        note: (m['IMPL_PLAN_PROFILE'] ?? '').toString(),
      ));
    }
    return events;
  }

  /// 纯函数：由减法前复权反推复权因子事件（用于基金）。
  ///
  /// `diff_t = raw_t − qfq_t` 在除权除息日向下跳一个每股价差 D（取整噪声 ±0.001，故门槛 0.0025）；
  /// 比例因子 f = (前收 − D) / 前收。
  static List<AdjFactorEvent> deriveAdjFactors(
    String code,
    List<RawBar> raw,
    List<RawBar> qfq, {
    String? fromDate,
    double minStep = 0.0025,
  }) {
    final qfqByDate = {for (final b in qfq) b.date: b.close};
    // 第一遍：取 diff = raw − qfq 序列
    final dates = <String>[];
    final diffs = <double>[];
    final closes = <double>[];
    for (final b in raw) {
      final q = qfqByDate[b.date];
      if (q == null) continue;
      dates.add(b.date);
      diffs.add(b.close - q);
      closes.add(b.close);
    }
    // 一致性判定：纯减法前复权的 diff 是非增台阶（仅除权日向下跳，其余仅 0.001 取整抖动）。
    // 实测部分基金（如 510500）的 qfq 是“涨跌幅复权/份额折算”型（乘法），diff 日间跳动 0.01+，
    // 此时反推因子全是噪声，直接放弃（返回空），只保留 qfq 原序列入库。
    var noiseDays = 0;
    for (var i = 1; i < diffs.length; i++) {
      if (diffs[i] - diffs[i - 1] > minStep) noiseDays++; // diff 回升 = 非台阶
    }
    if (diffs.length > 6 && noiseDays > 2 && noiseDays > diffs.length * 0.01) {
      return const [];
    }
    final events = <AdjFactorEvent>[];
    for (var i = 1; i < diffs.length; i++) {
      final step = diffs[i - 1] - diffs[i]; // >0 表示除权除息价差
      final prevRawClose = closes[i - 1];
      if (step > minStep && prevRawClose > 0 && (fromDate == null || dates[i].compareTo(fromDate) >= 0)) {
        final f = (prevRawClose - step) / prevRawClose;
        if (f > 0 && f <= 1.0001) {
          events.add(AdjFactorEvent(
            code: code,
            exDate: dates[i],
            factor: f,
            cashDiv: step,
            source: 'api',
            note: '由减法前复权价差反推（送转时 cashDiv 为每股除权价差）',
          ));
        }
      }
    }
    return events;
  }

  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async {
    final start = year == null ? kQuoteHistoryStart : DateTime(year, 1, 1);
    final end = year == null ? DateTime.now() : DateTime(year, 12, 31);
    final bars = await fetchIndexBars('000001', start: start, end: end);
    return bars.map((b) => b.date).toList();
  }
}