/// 行情适配器统一数据模型（与具体数据源解耦）。
library;

/// 默认历史窗口起点：行情下载、指标/决策计算只覆盖该日期之后
/// （与 PBIX 历史数据起点 2019-05-06 对齐，约 7 年 / 1,850 个交易日）。
/// 可通过 [MarketSyncService.historyStart] / [CalcPipeline.historyStart] 覆盖。
final DateTime kQuoteHistoryStart = DateTime(2019, 5, 1);

class RawBar {
  const RawBar({
    required this.code,
    required this.date,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.preClose,
    required this.changePct,
    required this.volume,
    required this.amount,
    required this.turnover,
    required this.amplitude,
  });

  final String code;

  /// 'YYYY-MM-DD'
  final String date;
  final double? open;
  final double? high;
  final double? low;
  final double close;
  final double? preClose;
  final double? changePct;
  final double? volume;
  final double? amount;
  final double? turnover;
  final double? amplitude;
}

/// 除权除息因子事件：exDate 当日相对上一交易日的复权增量 f ∈ (0, 1]。
class AdjFactorEvent {
  const AdjFactorEvent({
    required this.code,
    required this.exDate,
    required this.factor,
    this.cashDiv = 0,
    this.bonusRatio = 0,
    this.source = 'api',
    this.note,
  });

  final String code;
  final String exDate;
  final double factor;
  final double cashDiv;
  final double bonusRatio;
  final String source;
  final String? note;
}

/// 标的搜索候选（东财搜索建议接口返回，已映射到本应用的品种分类）。
class SymbolSuggestion {
  const SymbolSuggestion({
    required this.code,
    required this.name,
    required this.classify,
    required this.securityTypeName,
    required this.marketType,
    required this.quoteId,
  });

  final String code;
  final String name;

  /// 东财分类：AStock / Fund / Index / OTCFUND / BK / HK / UsStock …
  /// 实测：科创板为 '23'（SecurityTypeName=科创板）、北交所为 'NEEQ'（SecurityTypeName=京A）、
  /// 债券为 'Bond'、B 股为 'BStock'、部分指数为 '34'。
  final String classify;

  /// 东财证券类型名称：沪A / 深A / 基金 / 指数 / 板块 …
  final String securityTypeName;

  /// 东财市场编号：1=沪 2=深 5=港股 6=场外基金 7=美股 …（-1 等为异常）
  final String marketType;

  /// 东财 secid（如 1.510300）。
  final String quoteId;

  /// A 股股票（沪深主板/创业板 `AStock`、科创板 `23`、北交所 `NEEQ`）。
  bool get isStock => classify == 'AStock' || classify == '23' || classify == 'NEEQ';

  /// 场内基金（ETF / LOF：`Fund` 且沪深市场）。
  bool get isOnExchangeFund => classify == 'Fund' && (marketType == '1' || marketType == '2');

  /// 是否场内可交易品种：A 股（沪/深/北）或 场内基金（ETF/LOF）；排除场外基金、指数、债券、板块、港美股等。
  bool get isOnExchange => isStock || isOnExchangeFund;

  /// 本应用品种分类：股票 / 基金 / 指数；其他返回 null。
  String? get investType {
    if (isStock) return '股票';
    if (classify == 'Fund') return '基金';
    if (classify == 'Index' || classify == '34') return '指数';
    return null;
  }

  /// 展示用类型标签。
  String get typeLabel => switch (classify) {
        'AStock' || '23' || 'NEEQ' => '股票',
        'Fund' => '场内基金',
        'Index' || '34' => '指数',
        'OTCFUND' => '场外基金',
        'Bond' => '债券',
        'BStock' => 'B股',
        'BK' => '板块',
        _ => securityTypeName.isEmpty ? classify : securityTypeName,
      };

  /// 唯一键（同一 code 可能同时是股票与指数，如 000001）。
  String get key => '$code|$classify';
}

/// 行情数据源接口（东财为首选，腾讯/新浪可后续追加）。
abstract class MarketDataProvider {
  String get name;

  /// 标的在线搜索（代码 / 名称 / 拼音），用于「添加标的」自动补全与代码解析。
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20});

  /// 未复权日线（fqt=0）。
  Future<List<RawBar>> fetchDailyBars(
    String code, {
    DateTime? start,
    DateTime? end,
  });

  /// 行情源的前复权日线（东财为“减法前复权”：qfq = raw − 未来累计每股分红/送转价差）。
  /// 全历史会在每次除权除息后被数据源重算——由 [MarketSyncService] 对账指纹触发整体替换。
  Future<List<RawBar>> fetchQfqBars(
    String code, {
    DateTime? start,
    DateTime? end,
  });

  /// 由未复权与前复权序列推算复权因子事件（每除权除息日一条）。
  Future<List<AdjFactorEvent>> fetchAdjFactors(
    String code, {
    DateTime? start,
  });

  /// 指数日线（用于交易日历与指数估值关联）。
  Future<List<RawBar>> fetchIndexBars(
    String indexCode, {
    DateTime? start,
    DateTime? end,
  });

  /// 交易日历：取上证指数日线日期作为交易日集合。
  Future<List<String>> fetchTradeCalendar({int? year});
}

/// 行情接口/数据层异常（携带用户可读信息）。
class MarketException implements Exception {
  MarketException(this.message);
  final String message;
  @override
  String toString() => 'MarketException: $message';
}