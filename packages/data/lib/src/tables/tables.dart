// 数据库表定义（Drift / SQLite）。
// 约定：
//  - 日期统一用文本 'YYYY-MM-DD'（东八区自然日，便于索引与 SQL 阅读）；
//  - 时间戳用 UTC ISO-8601 文本；
//  - 金额/价格/数量统一 REAL（股数为小数以兼容份额折算）；
//  - 物化结果表（fact_*_daily）可整层清空重算。

import 'package:drift/drift.dart';

// ────────────────────────────── 维度表 ──────────────────────────────

/// 投资信息 / 品种池（PBIX 投资信息）。
class DimInstruments extends Table {
  TextColumn get code => text()();
  TextColumn get name => text().nullable()();
  /// 股票 / 基金 / 指数 / 贵金属
  TextColumn get investType => text().nullable()();
  /// 场内 / 指数
  TextColumn get investWay => text().nullable()();
  TextColumn get indexCode => text().nullable()();
  TextColumn get indexName => text().nullable()();
  RealColumn get refRatio => real().nullable()();
  BoolColumn get isInvested => boolean().withDefault(const Constant(false))();
  TextColumn get groupName => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  /// 指数关联来源（v1.1）：manual / f10_benchmark / industry_map / industry_bk / correlation / name_match；旧数据为 null
  TextColumn get indexLinkSource => text().nullable()();

  /// 手工锁定（v1.1）：true 时自动关联任务一律跳过
  BoolColumn get indexLinkLocked => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {code};
}

/// 家庭投资（账户 × 品种）。
class DimAccounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get holder => text()();
  TextColumn get channel => text()();
  TextColumn get code => text()();
  @override
  List<Set<Column>> get uniqueKeys => [
        {holder, channel, code},
      ];
}

/// 投资分组系数（PBIX 家庭投资金额）。
class DimGroupCoefs extends Table {
  TextColumn get groupName => text()();
  RealColumn get coef => real()();
  @override
  Set<Column> get primaryKey => {groupName};
}

/// 交易日历（由指数日线或交易所日历生成）。
class DimCalendar extends Table {
  TextColumn get date => text()();
  BoolColumn get isTradingDay => boolean().withDefault(const Constant(true))();
  BoolColumn get isMonthEnd => boolean().withDefault(const Constant(false))();
  BoolColumn get isWeekEnd => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {date};
}

/// 指数信息（含对应估值名称）。
class DimIndices extends Table {
  TextColumn get code => text()();
  TextColumn get name => text().nullable()();
  /// 股指估值中的“股指名称”，用于把估值表关联到指数
  TextColumn get valuationName => text().nullable()();
  TextColumn get investType => text().nullable()();
  @override
  Set<Column> get primaryKey => {code};
}

// ────────────────────────────── 原始事实表 ──────────────────────────────

/// 未复权日线行情（品种 + 指数共用）。
class FactQuoteRaw extends Table {
  TextColumn get code => text()();
  TextColumn get date => text()();
  RealColumn get open => real().nullable()();
  RealColumn get high => real().nullable()();
  RealColumn get low => real().nullable()();
  RealColumn get close => real()();
  RealColumn get preClose => real().nullable()();
  RealColumn get changePct => real().nullable()();
  RealColumn get volume => real().nullable()();
  RealColumn get amount => real().nullable()();
  RealColumn get turnover => real().nullable()();
  RealColumn get amplitude => real().nullable()();
  RealColumn get volumeRatio => real().nullable()();
  TextColumn get source => text().withDefault(const Constant('eastmoney'))();
  TextColumn get fetchedAt => text()();
  @override
  Set<Column> get primaryKey => {code, date};
}

/// 复权因子：每个除权除息日一条增量记录。
class FactAdjFactors extends Table {
  TextColumn get code => text()();
  TextColumn get exDate => text()();
  /// 每股现金红利（元）
  RealColumn get cashDiv => real().withDefault(const Constant(0))();
  /// 送转比例（每股送转股数，如 10 送 3 → 0.3）
  RealColumn get bonusRatio => real().withDefault(const Constant(0))();
  /// 配股价 / 配股比例（预留）
  RealColumn get rightsPrice => real().nullable()();
  RealColumn get rightsRatio => real().nullable()();
  /// 当日复权增量 f_t = 前收盘参考价 / 前收盘（≤1）
  RealColumn get factor => real()();
  /// 来源：api（行情前复权推算）/ 流水反推 / 手工
  TextColumn get source => text().withDefault(const Constant('api'))();
  TextColumn get note => text().nullable()();
  @override
  Set<Column> get primaryKey => {code, exDate};
}

/// 公司行为事件（含从交易流水识别出的）。
class FactCorporateActions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text()();
  TextColumn get exDate => text()();
  /// 除息 / 红利税 / 送转 / 拆分 / 折算 / 配股 / 其他
  TextColumn get type => text()();
  /// api / trade / manual
  TextColumn get source => text()();
  IntColumn get refTradeId => integer().nullable()();
  TextColumn get remark => text().nullable()();
}

/// 交易流水（PBIX 场内投资交易记录 / Excel 家庭动产(场内投资)）。
class FactTrades extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get date => text()();
  TextColumn get code => text()();
  TextColumn get name => text().nullable()();
  TextColumn get holder => text().nullable()();
  TextColumn get channel => text().nullable()();
  /// 成交数量（股）
  RealColumn get qty => real()();
  RealColumn get price => real().nullable()();
  /// 发生金额（流入为正、流出为负，除息为正、红利税为负）
  RealColumn get amount => real()();
  RealColumn get fee => real().nullable()();
  RealColumn get stampTax => real().nullable()();
  RealColumn get transferFee => real().nullable()();
  /// buy / sell / cashDividend / dividendTax / shareBonus / shareConvert / rightsIssue / other
  TextColumn get tradeClass => text()();
  TextColumn get remark => text().nullable()();
  TextColumn get importBatch => text().nullable()();
  /// 幂等去重键
  TextColumn get dedupKey => text().unique()();
  IntColumn get sourceRow => integer().nullable()();
}

/// 股指估值（手工录入 / Excel 导入 / 蛋卷自动分位）。
class FactValuations extends Table {
  TextColumn get indexName => text()();
  TextColumn get date => text()();
  RealColumn get undervalueRatio => real().nullable()();
  RealColumn get pePbPct => real().nullable()();
  RealColumn get roe => real().nullable()();
  RealColumn get prosperity => real().nullable()();

  /// PE(TTM) 滚动历史分位（0–1，v1.1；与旧 pePbPct 分开存，不混语义）
  RealColumn get pePct => real().nullable()();

  /// PB 滚动历史分位（0–1，v1.1）
  RealColumn get pbPct => real().nullable()();

  /// 股息率滚动历史分位（0–1，v1.1；首版自动源无长历史，写 null）
  RealColumn get divPct => real().nullable()();

  /// manual / excel / migration / api / danjuan
  TextColumn get source => text().withDefault(const Constant('manual'))();
  TextColumn get batchId => text().nullable()();
  @override
  Set<Column> get primaryKey => {indexName, date};
}

/// 家庭投资事件（拆分/分红/降息/QE…）。
class FactEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get date => text()();
  TextColumn get event => text().nullable()();
  TextColumn get detail => text().nullable()();
  TextColumn get investType => text().nullable()();
  TextColumn get investName => text().nullable()();
  RealColumn get impactAmount => real().nullable()();
  TextColumn get dedupKey => text().unique()();
}

// ────────────────────────────── 物化结果表 ──────────────────────────────

/// L1 复权行情（前复权供指标/展示，后复权供回测）。
class FactQuoteAdj extends Table {
  TextColumn get code => text()();
  TextColumn get date => text()();
  RealColumn get qfqOpen => real()();
  RealColumn get qfqHigh => real()();
  RealColumn get qfqLow => real()();
  RealColumn get qfqClose => real()();
  RealColumn get hfqClose => real()();
  RealColumn get rawClose => real()();
  /// 当日累计后复权因子（相对上市首日）
  RealColumn get adjFactor => real()();
  RealColumn get volume => real().nullable()();
  @override
  Set<Column> get primaryKey => {code, date};
}

/// L2 持仓日志（账户 × 交易日）。
class FactPositionDaily extends Table {
  IntColumn get accountId => integer()();
  TextColumn get date => text()();
  RealColumn get totalBuyQty => real().nullable()();
  RealColumn get totalSellQty => real().nullable()();
  RealColumn get holdingQty => real().nullable()();
  TextColumn get lastFlatDate => text().nullable()();
  RealColumn get openAvgCost => real().nullable()();
  RealColumn get todayBuyAmount => real().nullable()();
  RealColumn get todayBuyQty => real().nullable()();
  RealColumn get todaySellQty => real().nullable()();
  RealColumn get sellCost => real().nullable()();
  RealColumn get sellProfit => real().nullable()();
  RealColumn get investCost => real().nullable()();
  RealColumn get balance => real().nullable()();
  RealColumn get todayAvgPrice => real().nullable()();
  TextColumn get remark => text().nullable()();
  @override
  Set<Column> get primaryKey => {accountId, date};
}

/// L3 账户日级。
class FactAccountDaily extends Table {
  IntColumn get accountId => integer()();
  TextColumn get date => text()();
  RealColumn get investCost => real().nullable()();
  RealColumn get balance => real().nullable()();
  RealColumn get holdingQty => real().nullable()();
  RealColumn get profit => real().nullable()();
  TextColumn get lastStatDate => text().nullable()();
  RealColumn get balanceDelta => real().nullable()();
  RealColumn get investCostDelta => real().nullable()();
  RealColumn get profitDelta => real().nullable()();
  @override
  Set<Column> get primaryKey => {accountId, date};
}

/// L4 指标日级（列较多，核心列 + JSON 载荷，M2 可再提升为独立列）。
class FactIndicatorDaily extends Table {
  TextColumn get code => text()();
  TextColumn get date => text()();
  RealColumn get closeQfq => real()();
  RealColumn get maShort => real().nullable()();
  RealColumn get maLong => real().nullable()();
  RealColumn get volatility => real().nullable()();
  RealColumn get macd => real().nullable()();
  RealColumn get macdPct => real().nullable()();
  TextColumn get payloadJson => text().nullable()();
  TextColumn get calcVersion => text().nullable()();
  @override
  Set<Column> get primaryKey => {code, date};
}

/// L5 阈值日级。
class FactThresholdDaily extends Table {
  TextColumn get code => text()();
  TextColumn get date => text()();
  RealColumn get undervalueRatio => real().nullable()();
  RealColumn get priceAdjUndervalue => real().nullable()();
  RealColumn get stopLossThreshold => real().nullable()();
  RealColumn get takeProfitThreshold => real().nullable()();
  RealColumn get baseProfitDiffThreshold => real().nullable()();
  RealColumn get takeProfitProfitDiffThreshold => real().nullable()();
  RealColumn get reduceThreshold => real().nullable()();
  RealColumn get buildBasePriceThreshold => real().nullable()();
  TextColumn get payloadJson => text().nullable()();
  @override
  Set<Column> get primaryKey => {code, date};
}

/// L6 决策日级（网格建议）。
class FactDecisionDaily extends Table {
  TextColumn get code => text()();
  TextColumn get date => text()();
  RealColumn get investAmount => real().nullable()();
  RealColumn get availableInvestAmount => real().nullable()();
  RealColumn get availablePosition => real().nullable()();
  RealColumn get upStep => real().nullable()();
  RealColumn get downStep => real().nullable()();
  RealColumn get buyOrderQty => real().nullable()();
  RealColumn get sellOrderQty => real().nullable()();
  BoolColumn get buildBaseFlag => boolean().withDefault(const Constant(false))();
  RealColumn get buildBaseQty => real().nullable()();
  RealColumn get buildBaseAmount => real().nullable()();
  BoolColumn get adjustFlag => boolean().withDefault(const Constant(false))();
  IntColumn get paramSetId => integer().nullable()();
  TextColumn get payloadJson => text().nullable()();
  @override
  Set<Column> get primaryKey => {code, date};
}

// ────────────────────────────── 版本与系统表 ──────────────────────────────

/// 参数方案（JSON 全量参数）。
class ParamSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get paramsJson => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().nullable()();
  TextColumn get createdAt => text()();
}

/// 正式建议版本（含从 PBIX 家庭投资网格迁移的历史版本）。
class SuggestionVersions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get effectiveDate => text()();
  IntColumn get paramSetId => integer().nullable()();
  TextColumn get generatedAt => text()();
  TextColumn get note => text().nullable()();
  /// draft / adopted / migrated
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get source => text().withDefault(const Constant('app'))();
}

/// 版本明细。
class SuggestionItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get versionId => integer()();
  TextColumn get code => text()();
  TextColumn get name => text().nullable()();
  TextColumn get holder => text().nullable()();
  TextColumn get channel => text().nullable()();
  TextColumn get investType => text().nullable()();
  RealColumn get upStep => real().nullable()();
  RealColumn get downStep => real().nullable()();
  RealColumn get buyOrderQty => real().nullable()();
  RealColumn get sellOrderQty => real().nullable()();
  RealColumn get holdingReturn => real().nullable()();
  RealColumn get incrReturn => real().nullable()();
  /// none / added / removed / changed
  TextColumn get changeFlag => text().withDefault(const Constant('none'))();
  TextColumn get oldValuesJson => text().nullable()();
  @override
  List<Set<Column>> get uniqueKeys => [
        {versionId, code},
      ];
}

/// 每层水位线。
class CalcStates extends Table {
  /// 层：L0 / L1 / L2 / L3 / L4 / L5 / L6
  TextColumn get layer => text()();
  TextColumn get lastDate => text().nullable()();
  TextColumn get lastRunAt => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('idle'))();
  TextColumn get note => text().nullable()();
  @override
  Set<Column> get primaryKey => {layer};
}

/// 待重算任务队列。
class RecalcQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get layer => text()();
  /// 标的/账户，或 'all'
  TextColumn get scope => text()();
  TextColumn get fromDate => text().nullable()();
  TextColumn get reason => text().nullable()();
  /// queued / running / done / failed
  TextColumn get state => text().withDefault(const Constant('queued'))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text().nullable()();
}

/// 抓取日志。
class SyncLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();
  TextColumn get target => text().nullable()();
  TextColumn get startedAt => text()();
  TextColumn get finishedAt => text().nullable()();
  IntColumn get rows => integer().nullable()();
  BoolColumn get ok => boolean().withDefault(const Constant(false))();
  TextColumn get message => text().nullable()();
}

/// 导入批次。
class ImportBatches extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get sourceFile => text().nullable()();
  TextColumn get startedAt => text()();
  TextColumn get finishedAt => text().nullable()();
  IntColumn get totalRows => integer().nullable()();
  IntColumn get insertedRows => integer().nullable()();
  IntColumn get updatedRows => integer().nullable()();
  IntColumn get skippedRows => integer().nullable()();
  BoolColumn get ok => boolean().withDefault(const Constant(false))();
  TextColumn get message => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

/// 应用元信息。
class AppMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

/// 追踪标的（用户手动添加的自选池）。
///
/// 实际「追踪中」的标的 = 本表 ∪ 当前持仓（交易流水按代码汇总 qty>0，动态推导、不可移除）。
/// 追踪范围决定 L4 指标（含关联指数）/ L5 阈值 / L6 决策 / 建议版本 / 行情同步的品种集合。
class TrackedInstruments extends Table {
  TextColumn get code => text()();
  TextColumn get note => text().nullable()();
  TextColumn get createdAt => text()();
  @override
  Set<Column> get primaryKey => {code};
}
/// 回测运行记录。
class BtRuns extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withDefault(const Constant('未命名回测'))();
  TextColumn get createdAt => text()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text()();
  TextColumn get codesJson => text()();
  TextColumn get configJson => text()();
  TextColumn get paramsJson => text()();
  TextColumn get paramName => text().nullable()();
  IntColumn get paramVersion => integer().nullable()();
  RealColumn get initialCapital => real()();
  RealColumn get endEquity => real()();
  RealColumn get totalReturn => real()();
  RealColumn get annualizedReturn => real()();
  RealColumn get maxDrawdown => real()();
  RealColumn get winRate => real().nullable()();
  RealColumn get turnoverRate => real()();
  IntColumn get tradeCount => integer()();
  RealColumn get totalFee => real()();
  RealColumn get realizedPnl => real()();
  RealColumn get unrealizedPnl => real()();
  RealColumn get benchmarkReturn => real()();
  BoolColumn get benchmarkAvailable => boolean().withDefault(const Constant(false))();
  TextColumn get dataFingerprint => text().nullable()();
  TextColumn get calcVersion => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('done'))();
  TextColumn get note => text().nullable()();
}

/// 回测成交明细。
class BtTrades extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get runId => integer()();
  IntColumn get seq => integer()();
  TextColumn get date => text()();
  TextColumn get code => text()();
  /// buy / sell
  TextColumn get side => text()();
  /// buildBase / gridBuy / gridSell
  TextColumn get reason => text()();
  RealColumn get price => real()();
  RealColumn get qty => real()();
  RealColumn get amount => real()();
  RealColumn get fee => real()();
  RealColumn get realizedPnl => real().nullable()();
  RealColumn get cashAfter => real()();
  RealColumn get positionAfter => real()();
  TextColumn get note => text().nullable()();
}

/// 回测每日权益与基准。
class BtEquity extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get runId => integer()();
  TextColumn get date => text()();
  RealColumn get equity => real()();
  RealColumn get cash => real()();
  RealColumn get marketValue => real()();
  RealColumn get benchmark => real()();
  RealColumn get drawdown => real()();
}
