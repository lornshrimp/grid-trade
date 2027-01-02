import 'eastmoney_provider.dart';
import 'market_models.dart';
import 'tencent_provider.dart';

/// 多数据源选择器：优先使用上次成功的源，整批同步前探测一次并固定；
/// **运行期兜底**：当前源任一请求最终失败（重试耗尽）时，立即探测并切换备用源完成该请求，
/// 之后整批粘在备用源上，避免“探测能过、批量请求被重置”导致整批失败。
///
/// 探测分两步：先拉上证指数 `000001` 自 [kQuoteHistoryStart] 起的日线（≥20 条），
/// 再模拟一次真实标的尾段请求（`510300` 近 60 天）；两步都成功才视为可用，
/// 能识别“指数小请求能过、标的请求被重置”的伪可用源。
///
/// 为什么不做请求内临时切换而复用探测：东财与腾讯的限流都会时好时坏，逐请求切换会让同一批同步
/// raw/qfq 跨源、源来回漂移；切换只在当前源整体失败、且备用源探测通过后发生一次，之后固定备用源。
class FallbackMarketDataProvider implements MarketDataProvider {
  FallbackMarketDataProvider(
    List<MarketDataProvider> sources, {
    Future<bool> Function(MarketDataProvider p)? probe,
  })  : assert(sources.isNotEmpty),
        _sources = List.of(sources),
        _probe = probe ?? _defaultProbe;

  final List<MarketDataProvider> _sources;
  final Future<bool> Function(MarketDataProvider p) _probe;
  MarketDataProvider? _active;
  Future<void>? _selecting;

  /// 探测失败的数据源在冷却期内不再重复探测（避免每个失败标的都白等一次备用源探测）。
  final Map<MarketDataProvider, DateTime> _unavailableUntil = {};

  bool _isUnavailable(MarketDataProvider p) =>
      _unavailableUntil[p]?.isAfter(DateTime.now()) ?? false;

  void _markUnavailable(MarketDataProvider p) {
    _unavailableUntil[p] = DateTime.now().add(const Duration(minutes: 5));
  }

  @override
  String get name => _active?.name ?? _sources.first.name;

  Future<void> _ensureSelected() async {
    if (_active != null) return;
    _selecting ??= _select();
    try {
      await _selecting;
    } catch (_) {
      _selecting = null; // 探测整体失败：允许后续调用重新探测
      rethrow;
    }
  }

  Future<void> _select() async {
    Object? firstError;
    for (final p in _sources) {
      try {
        if (await _probe(p)) {
          _active = p;
          return;
        }
      } catch (e) {
        firstError ??= e;
      }
    }
    throw MarketException('行情源均不可用${firstError == null ? '' : '：$firstError'}，请检查网络后重试');
  }

  static Future<bool> _defaultProbe(MarketDataProvider p) async {
    // 只做两次小请求：指数近 60 天日线 + 标的 510300 近 60 天日线。
    // 能识别“指数能过、标的被重置”的伪可用源，同时不消耗全窗口多页请求（降低触发腾讯 WAF 的概率）。
    final from = DateTime.now().subtract(const Duration(days: 60));
    final idx = await p.fetchIndexBars('000001', start: from);
    if (idx.length < 10) return false;
    final sample = await p.fetchDailyBars('510300', start: from);
    return sample.isNotEmpty;
  }

  Future<T> _call<T>(Future<T> Function(MarketDataProvider p) fn) async {
    await _ensureSelected();
    return fn(_active!);
  }

  /// 行情类请求：当前源失败后探测并切换到备用源重试一次；切换成功后后续请求固定走新源。
  Future<T> _callQuote<T>(Future<T> Function(MarketDataProvider p) fn) async {
    await _ensureSelected();
    final active = _active!;
    try {
      return await fn(active);
    } catch (e, st) {
      // 当前源整体不可用：标记冷却并尝试其他尚未冷却的源
      _markUnavailable(active);
      for (final p in _sources) {
        if (identical(p, active) || _isUnavailable(p)) continue;
        try {
          if (!await _probe(p)) {
            _markUnavailable(p);
            continue;
          }
          final result = await fn(p);
          _active = p;
          return result;
        } catch (_) {
          _markUnavailable(p);
          // 尝试下一个备用源
        }
      }
      Error.throwWithStackTrace(e, st);
    }
  }

  void close() {
    for (final p in _sources) {
      if (p is EastMoneyProvider) p.close();
      if (p is TencentProvider) p.close();
    }
  }

  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) =>
      _call((p) => p.searchSymbols(keyword, count: count));

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) =>
      _callQuote((p) => p.fetchDailyBars(code, start: start, end: end));

  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) =>
      _callQuote((p) => p.fetchQfqBars(code, start: start, end: end));

  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) =>
      _callQuote((p) => p.fetchAdjFactors(code, start: start));

  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) {
    // BK 行业板块指数只有东财认（腾讯代码体系不认 BK）：固定走东财、不轮换备源（v1.1）。
    if (indexCode.trim().toUpperCase().startsWith('BK')) {
      for (final p in _sources) {
        if (p is EastMoneyProvider) return p.fetchIndexBars(indexCode, start: start, end: end);
      }
      throw MarketException('BK 板块行情仅支持东财数据源：$indexCode');
    }
    return _callQuote((p) => p.fetchIndexBars(indexCode, start: start, end: end));
  }

  @override
  Future<List<String>> fetchTradeCalendar({int? year}) =>
      _callQuote((p) => p.fetchTradeCalendar(year: year));
}