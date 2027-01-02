// 投资组合看板查询（v0.9）：把「每天要看的组合」算成一组只读视图。
//
// 设计要点（详见 docs/12 与 .kiro/specs/v0.9-portfolio-cockpit/design.md）：
// - 粒度：按 **代码** 聚合（跨账户求和），过滤 `holding_qty <= 0` 的零持仓行；
// - 今日盈亏：`MV(t) − MV(t−1) + Σ amount(t)`，amount 为资金视角（买负卖正、分红正、红利税负），
//   自动剔除买卖资金进出，当日无成交时即纯价格波动；
// - 累计口径：`累计总收益 = 持仓总市值 + Σ amount`（会计恒等式），
//   `已实现+分红 = 累计总收益 − 浮动盈亏`；清仓会重置投入成本，只看浮亏会低估历史成绩；
// - 组合走势：资金流调整（TWR）指数，默认从 2022 年起（行情只覆盖当前追踪标的，
//   2020–2021 年历史清仓标的缺行情 → 原始市值曲线会算出假回撤）；
// - 健康度：分项红黄绿 + 计数概览，**不打综合分**；规则阈值可被 `app_meta['portfolio.health_rules']` 覆盖；
// - 全部只读，不改表结构（schemaVersion 保持 3）。

import 'dart:convert';
import 'dart:math' as math;

import 'package:core_calc/core_calc.dart'
    show CalcMode, isPbPrimaryIndex, resolveValuationLowRate;
import 'package:drift/drift.dart';

import '../calc/tracking_service.dart';
import '../database.dart';
import '../valuation/danjuan_provider.dart' show normalizeDanjuanIndexCode;
import '../valuation/valuation_algo_settings.dart';
import '../ledger/trade_ledger.dart'
    show TradeLedgerQueries, TradeRowView, tradeSourceLabel, tradeSourceOf;
import 'freshness.dart';
import 'pnl_audit.dart';
import 'cash.dart';
import 'taxonomy.dart';

export 'freshness.dart';
export 'pnl_audit.dart';

/// 健康度状态：良好 / 留意 / 预警 / 待补数据 / 汇总（非红黄绿）。
enum PortfolioLevel { good, watch, alert, missing, info }

extension PortfolioLevelX on PortfolioLevel {
  String get label => switch (this) {
        PortfolioLevel.good => '良好',
        PortfolioLevel.watch => '留意',
        PortfolioLevel.alert => '预警',
        PortfolioLevel.missing => '待补数据',
        PortfolioLevel.info => '汇总',
      };

  String get icon => switch (this) {
        PortfolioLevel.good => '✓',
        PortfolioLevel.watch => '!',
        PortfolioLevel.alert => '▲',
        PortfolioLevel.missing => '·',
        PortfolioLevel.info => 'i',
      };

  bool get isProblem => this == PortfolioLevel.watch || this == PortfolioLevel.alert;

  int get rank => switch (this) {
        PortfolioLevel.alert => 0,
        PortfolioLevel.watch => 1,
        PortfolioLevel.missing => 2,
        PortfolioLevel.info => 3,
        PortfolioLevel.good => 4,
      };
}

/// 建议动作的去处（界面据此决定跳哪一页 / 哪个筛选）。
enum PortfolioTarget {
  none,
  sync,
  indexLink,
  holdingsAll,
  holdingsLoss,
  holdingsWatch,
  dataPage,
  decisionPage,
  taxonomy,
}

/// 健康度阈值（默认值见字段；可由 `app_meta['portfolio.health_rules']` 的 JSON 覆盖）。
class PortfolioRules {
  const PortfolioRules({
    this.top1Good = 0.10,
    this.top1Watch = 0.15,
    this.top5Good = 0.40,
    this.top5Watch = 0.60,
    this.deepLossRate = 0.20,
    this.deepLossGood = 0.10,
    this.deepLossWatch = 0.25,
    this.lossBreadthGood = 0.50,
    this.lossBreadthWatch = 0.70,
    this.drawdownGood = 0.10,
    this.drawdownWatch = 0.20,
    this.freshnessWatchDays = 2,
    this.freshnessAlertDays = 3,
    this.indexCoverageGood = 0.50,
    this.valuationGood = 0.5,
    this.valuationWatch = 0.3,
    this.historyStart = '2022-01-04',
  });

  /// 最大单一权重：≤10% 良好，≤15% 留意，>15% 预警。
  final double top1Good;
  final double top1Watch;

  /// 前五权重和：≤40% 良好，≤60% 留意，>60% 预警。
  final double top5Good;
  final double top5Watch;

  /// 「浮亏深度」的定义：浮动收益率低于 −[deepLossRate] 视为深亏。
  final double deepLossRate;

  /// 深亏持仓的市值占比：≤10% 良好，≤25% 留意，>25% 预警。
  final double deepLossGood;
  final double deepLossWatch;

  /// 亏损面（浮亏只数 ÷ 持仓只数）：≤50% 良好，≤70% 留意，>70% 预警。
  final double lossBreadthGood;
  final double lossBreadthWatch;

  /// 当前回撤：≤10% 良好，≤20% 留意，>20% 预警。
  final double drawdownGood;
  final double drawdownWatch;

  /// 数据落后：0–[freshnessWatchDays] 个交易日良好，超过 [freshnessAlertDays] 预警。
  final int freshnessWatchDays;
  final int freshnessAlertDays;

  /// 指数关联覆盖率：≥50% 良好，>0 留意，0 预警（数据待补）。
  final double indexCoverageGood;

  /// 估值分位（持仓市值加权的低估比例 V）：≥0.50 良好（低估），≥0.30 留意（合理），<0.30 预警（偏高）。
  final double valuationGood;
  final double valuationWatch;

  /// 组合走势起点（行情完整区间；更早的历史清仓标的缺行情）。
  final String historyStart;

  static const PortfolioRules defaults = PortfolioRules();

  /// 序列化（与 [fromJson] 同键；写回 `app_meta['portfolio.health_rules']` 用）。
  Map<String, dynamic> toJson() => {
        'top1Good': top1Good,
        'top1Watch': top1Watch,
        'top5Good': top5Good,
        'top5Watch': top5Watch,
        'deepLossRate': deepLossRate,
        'deepLossGood': deepLossGood,
        'deepLossWatch': deepLossWatch,
        'lossBreadthGood': lossBreadthGood,
        'lossBreadthWatch': lossBreadthWatch,
        'drawdownGood': drawdownGood,
        'drawdownWatch': drawdownWatch,
        'freshnessWatchDays': freshnessWatchDays,
        'freshnessAlertDays': freshnessAlertDays,
        'indexCoverageGood': indexCoverageGood,
        'valuationGood': valuationGood,
        'valuationWatch': valuationWatch,
        'historyStart': historyStart,
      };

  factory PortfolioRules.fromJson(Map<String, dynamic> json) {
    double? d(Object? v) => v is num ? v.toDouble() : null;
    int? i(Object? v) => v is num ? v.toInt() : null;
    return PortfolioRules(
      top1Good: d(json['top1Good']) ?? defaults.top1Good,
      top1Watch: d(json['top1Watch']) ?? defaults.top1Watch,
      top5Good: d(json['top5Good']) ?? defaults.top5Good,
      top5Watch: d(json['top5Watch']) ?? defaults.top5Watch,
      deepLossRate: d(json['deepLossRate']) ?? defaults.deepLossRate,
      deepLossGood: d(json['deepLossGood']) ?? defaults.deepLossGood,
      deepLossWatch: d(json['deepLossWatch']) ?? defaults.deepLossWatch,
      lossBreadthGood: d(json['lossBreadthGood']) ?? defaults.lossBreadthGood,
      lossBreadthWatch: d(json['lossBreadthWatch']) ?? defaults.lossBreadthWatch,
      drawdownGood: d(json['drawdownGood']) ?? defaults.drawdownGood,
      drawdownWatch: d(json['drawdownWatch']) ?? defaults.drawdownWatch,
      freshnessWatchDays: i(json['freshnessWatchDays']) ?? defaults.freshnessWatchDays,
      freshnessAlertDays: i(json['freshnessAlertDays']) ?? defaults.freshnessAlertDays,
      indexCoverageGood: d(json['indexCoverageGood']) ?? defaults.indexCoverageGood,
      valuationGood: d(json['valuationGood']) ?? defaults.valuationGood,
      valuationWatch: d(json['valuationWatch']) ?? defaults.valuationWatch,
      historyStart: (json['historyStart'] as String?) ?? defaults.historyStart,
    );
  }
}

// ────────────────────────────── 模型 ──────────────────────────────

/// 组合总览（最新持仓日的一条快照）。
class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.asOf,
    required this.prevDate,
    required this.calendarLatest,
    required this.staleTradingDays,
    required this.marketValue,
    required this.investCost,
    required this.holdingsCount,
    required this.stockCount,
    required this.fundCount,
    required this.otherCount,
    required this.top1Weight,
    required this.top5Weight,
    required this.top10Weight,
    required this.hhi,
    required this.todayPnl,
    required this.todayPct,
    required this.cumulativeNetInvest,
    required this.cumulativeTotalPnl,
    required this.firstTradeDate,
    required this.unpricedCount,
    this.cashBalance,
    this.totalAssets,
    this.positionRatio,
    this.cashRatio,
    this.cashAsOf,
  });

  /// 持仓日（`fact_position_daily` 最新日期）；库空时为 null。
  final String? asOf;

  /// 上一持仓日（用于今日盈亏与持仓变化）。
  final String? prevDate;

  /// 交易日历最新交易日（用于「落后 N 个交易日」提示）。
  final String? calendarLatest;
  final int staleTradingDays;

  final double marketValue;
  final double investCost;
  final int holdingsCount;
  final int stockCount;
  final int fundCount;
  final int otherCount;

  final double top1Weight;
  final double top5Weight;
  final double top10Weight;

  /// 赫芬达尔指数（权重平方和）；等效等权只数 = 1 / hhi。
  final double hhi;

  final double? todayPnl;
  final double? todayPct;

  /// 累计净投入 = −Σ amount（全部流水，现金口径）。
  final double? cumulativeNetInvest;

  /// 累计总收益 = 持仓总市值 + Σ amount（会计恒等式，含已实现 + 分红 + 费用）。
  final double? cumulativeTotalPnl;
  final String? firstTradeDate;

  /// 完全没有行情的持仓只数（市值不可算）。
  final int unpricedCount;

  // ── 现金与仓位比例（v0.10-cash-position，全部可选）────────────────────────
  //
  // 口径边界（design.md §3.2）：现金只派生这 5 个展示字段；不进入 TWR、浮盈、
  // 健康度、今日变化、决策与回测。未配置现金时全部为 null。

  /// 手工录入的现金余额合计；未配置（或坏配置）为 null。
  final double? cashBalance;

  /// 含现金总资产 = [marketValue] + [cashBalance]。
  final double? totalAssets;

  /// 仓位比例 = [marketValue] ÷ [totalAssets]；总资产 ≤ 0 时为 null。
  final double? positionRatio;

  /// 现金比例 = [cashBalance] ÷ [totalAssets]；总资产 ≤ 0 时为 null。
  final double? cashRatio;

  /// 现金数据截至日（`YYYY-MM-DD`）；未配置为 null。
  final String? cashAsOf;

  /// 是否录入了现金快照。
  bool get hasCash => cashBalance != null;

  double get pnl => marketValue - investCost;
  double? get pnlRate => investCost.abs() < 1e-9 ? null : pnl / investCost;

  /// 已实现 + 分红（累计）= 累计总收益 − 浮动盈亏。
  double? get realizedAndDividend =>
      cumulativeTotalPnl == null ? null : cumulativeTotalPnl! - pnl;

  bool get isEmpty => asOf == null || holdingsCount == 0;
  bool get stale => staleTradingDays > 0;

  /// 等效等权只数（HHI 的直观解释）。
  int get effectiveHoldings => hhi <= 0 ? 0 : (1 / hhi).round();
}

/// 一行持仓（按代码聚合，跨账户求和）。
class HoldingRow {
  const HoldingRow({
    required this.code,
    required this.name,
    required this.type,
    required this.way,
    required this.indexName,
    required this.qty,
    required this.marketValue,
    required this.investCost,
    required this.weight,
    required this.todayPct,
    required this.lastTradeDate,
    required this.accountCount,
    required this.unpriced,
    this.tagId,
    this.tagName,
  });

  final String code;
  final String name;

  /// 股票 / 基金 / 指数 / 贵金属（`dim_instruments.invest_type`）。
  final String type;

  /// 场内 / 指数（`dim_instruments.invest_way`）。
  final String way;

  /// 已绑定的对应指数名称；未绑定为空串。
  final String indexName;

  final double qty;
  final double marketValue;
  final double investCost;

  /// 市值权重（0..1）。
  final double weight;

  /// 今日涨跌（复权收盘两日对比）；无行情时为 null。
  final double? todayPct;

  final String? lastTradeDate;

  /// 该代码涉及账户数（>1 时明细可展开）。
  final int accountCount;

  /// 该代码全部账户都没有行情（市值不可算）。
  final bool unpriced;

  /// 赛道标签 id（v0.9.2）：仅当 `assignments[code]` 命中有效标签时非 null。
  final String? tagId;

  /// 赛道标签名；显示用 `tagName ?? '未分类'`。
  final String? tagName;

  /// 成本价 = 投入成本 ÷ 数量。
  double? get avgCost => qty.abs() < 1e-9 ? null : investCost / qty;

  /// 现价 = 市值 ÷ 数量（无行情时为 null）。
  double? get price => unpriced || qty.abs() < 1e-9 ? null : marketValue / qty;

  double get pnl => marketValue - investCost;
  double? get pnlRate => investCost.abs() < 1e-9 ? null : pnl / investCost;

  String get typeLabel {
    if (type.isEmpty && way.isEmpty) return '未分类';
    if (way.isNotEmpty && way != '场内' && way != '指数') return '$type/$way';
    return type.isEmpty ? way : type;
  }
}

/// 成本线 / 现价迷你图的一个点（v1.0 需求 7.2）。
class HoldingCostPoint {
  const HoldingCostPoint({required this.date, required this.cost, required this.price});

  final String date;

  /// 单位成本 = 投入成本 ÷ 持仓数量；数量为 0 时为 null。
  final double? cost;

  /// 当日原始收盘价（不复权，与持仓成本同口径）；缺行情为 null。
  final double? price;
}

/// 单只持仓的「今日网格区间」（参考买卖价与建底仓基准价；缺数据时给 [missingReason]）。
class HoldingGridRange {
  const HoldingGridRange({
    this.date,
    this.close,
    this.downStep,
    this.upStep,
    this.buyPrice,
    this.sellPrice,
    this.buildBasePrice,
    this.missingReason,
  });

  /// 决策日（该只最近一条决策的日期）。
  final String? date;

  /// 决策日收盘价（原始价）。
  final double? close;

  /// 每跌（负数）/ 每涨（正数）比例。
  final double? downStep;
  final double? upStep;

  /// 参考买入价 = 收盘价 × (1 + 每跌)；参考卖出价 = 收盘价 × (1 + 每涨)。
  final double? buyPrice;
  final double? sellPrice;

  /// 建底仓基准价（决策载荷 basePositionPrice）。
  final double? buildBasePrice;

  /// 没有网格数据时的原因（写给用户看的一句话）。
  final String? missingReason;

  bool get hasData => date != null;
}

/// 单只持仓详情（v1.0 需求 7.2）：一次查询返回抽屉所需的全部数据。
class HoldingDetail {
  const HoldingDetail({
    required this.asOf,
    required this.row,
    required this.recentTrades,
    required this.costLine,
    required this.gridRange,
  });

  final String asOf;
  final HoldingRow row;

  /// 最近 10 笔流水（日期倒序）。
  final List<TradeRowView> recentTrades;

  /// 近 60 个有持仓交易日的成本线（日期升序，附当日原始收盘价）。
  final List<HoldingCostPoint> costLine;

  /// 今日网格区间。
  final HoldingGridRange gridRange;
}

class TypeAllocation {
  const TypeAllocation({
    required this.label,
    required this.count,
    required this.marketValue,
    required this.investCost,
    required this.weight,
  });

  final String label;
  final int count;
  final double marketValue;
  final double investCost;
  final double weight;

  double get pnl => marketValue - investCost;
}

class PositionSlice {
  const PositionSlice({
    required this.code,
    required this.name,
    required this.marketValue,
    required this.weight,
    required this.pnlRate,
  });

  final String code;
  final String name;
  final double marketValue;
  final double weight;
  final double? pnlRate;
}

class PnlBucket {
  const PnlBucket({
    required this.key,
    required this.label,
    required this.count,
    required this.marketValue,
    required this.weight,
  });

  final String key;
  final String label;
  final int count;
  final double marketValue;
  final double weight;
}

class AccountSlice {
  const AccountSlice({
    required this.label,
    required this.count,
    required this.marketValue,
    required this.weight,
  });

  final String label;
  final int count;
  final double marketValue;
  final double weight;
}

class IndexSlice {
  const IndexSlice({
    required this.indexName,
    required this.count,
    required this.marketValue,
    required this.weight,
  });

  final String indexName;
  final int count;
  final double marketValue;
  final double weight;
}

/// 组合分布：按类型 / 按证券（Top N + 其余）/ 按盈亏分桶 / 按账户 / 按指数。
class PortfolioAllocation {
  const PortfolioAllocation({
    required this.total,
    required this.types,
    required this.topSlices,
    required this.topLimit,
    required this.restSlices,
    required this.restCount,
    required this.restValue,
    required this.buckets,
    required this.accounts,
    required this.indexes,
    required this.unclassifiedCount,
    required this.unclassifiedValue,
    this.tags = const [],
    this.hasTaxonomy = false,
    this.targetTotalPct = 0,
  });

  final double total;
  final List<TypeAllocation> types;
  final List<PositionSlice> topSlices;
  final int topLimit;

  /// 「其余」的逐只明细（第 topLimit+1 只起，按市值降序），供界面展开查看。
  final List<PositionSlice> restSlices;
  final int restCount;
  final double restValue;
  final List<PnlBucket> buckets;
  final List<AccountSlice> accounts;
  final List<IndexSlice> indexes;
  final int unclassifiedCount;
  final double unclassifiedValue;

  /// 按赛道聚合（v0.9.2）：有标签时按市值降序（有归属标签 + 未分类）；无标签时为空。
  final List<TagAllocation> tags;

  /// 是否配置了至少一个赛道标签（= `tags.isNotEmpty`）。
  final bool hasTaxonomy;

  /// 非空目标合计（百分点）。
  final double targetTotalPct;
}

class PortfolioPoint {
  const PortfolioPoint({
    required this.date,
    required this.marketValue,
    required this.investCost,
    required this.index,
    required this.drawdown,
  });

  final String date;
  final double marketValue;
  final double investCost;

  /// 资金流调整收益指数（区间首日 = 1.0）。
  final double index;
  final double drawdown;
}

/// 组合走势（资金流调整 TWR + 回撤）。
class PortfolioHistory {
  const PortfolioHistory({
    required this.from,
    required this.lastDate,
    required this.points,
    required this.periodReturn,
    required this.currentDrawdown,
    required this.maxDrawdown,
    required this.maxDrawdownDate,
    required this.peakDate,
    required this.near20,
    required this.near60,
    required this.near250,
    required this.skippedDays,
  });

  static const PortfolioHistory empty = PortfolioHistory(
    from: '',
    lastDate: null,
    points: [],
    periodReturn: null,
    currentDrawdown: null,
    maxDrawdown: null,
    maxDrawdownDate: null,
    peakDate: null,
    near20: null,
    near60: null,
    near250: null,
    skippedDays: 0,
  );

  final String from;
  final String? lastDate;
  final List<PortfolioPoint> points;

  /// 区间收益（末 / 首 − 1）。
  final double? periodReturn;
  final double? currentDrawdown;
  final double? maxDrawdown;
  final String? maxDrawdownDate;
  final String? peakDate;
  final double? near20;
  final double? near60;
  final double? near250;

  /// 因市值缺失（>5% 账户无行情）被跳过的交易日数。
  final int skippedDays;

  bool get isEmpty => points.isEmpty;

  /// 按区间天数裁剪（0 表示全部）。
  PortfolioHistory window(int days) {
    if (days <= 0 || points.length <= 2) return this;
    final start = points.length - 1 - days;
    final sub = points.sublist(start < 0 ? 0 : start);
    return PortfolioHistory(
      from: sub.isEmpty ? from : sub.first.date,
      lastDate: lastDate,
      points: sub,
      periodReturn: sub.length < 2 ? null : sub.last.index / sub.first.index - 1,
      currentDrawdown: currentDrawdown,
      maxDrawdown: maxDrawdown,
      maxDrawdownDate: maxDrawdownDate,
      peakDate: peakDate,
      near20: near20,
      near60: near60,
      near250: near250,
      skippedDays: skippedDays,
    );
  }
}

/// 一项健康度检查。
class PortfolioCheck {
  const PortfolioCheck({
    required this.key,
    required this.title,
    required this.level,
    required this.valueText,
    required this.ruleText,
    required this.detail,
    required this.target,
  });

  final String key;
  final String title;
  final PortfolioLevel level;

  /// 现状值（人话，如「10.0%（688999 示例科技）」）。
  final String valueText;

  /// 阈值说明（如「≤10% 良好 · 10–15% 留意 · >15% 预警」）。
  final String ruleText;
  final String? detail;
  final PortfolioTarget target;
}

class PortfolioSuggestion {
  const PortfolioSuggestion({required this.text, required this.target});

  final String text;
  final PortfolioTarget target;
}

class PortfolioHealth {
  const PortfolioHealth({required this.checks, required this.suggestions});

  final List<PortfolioCheck> checks;
  final List<PortfolioSuggestion> suggestions;

  int get alertCount => checks.where((c) => c.level == PortfolioLevel.alert).length;
  int get watchCount => checks.where((c) => c.level == PortfolioLevel.watch).length;
  int get goodCount => checks.where((c) => c.level == PortfolioLevel.good).length;
  int get missingCount => checks.where((c) => c.level == PortfolioLevel.missing).length;

  /// 一句话概览（预警 · 留意 · 良好 · 待补数据）。
  String get summary {
    final parts = <String>[];
    if (alertCount > 0) parts.add('$alertCount 预警');
    if (watchCount > 0) parts.add('$watchCount 留意');
    if (goodCount > 0) parts.add('$goodCount 良好');
    if (missingCount > 0) parts.add('$missingCount 待补数据');
    return parts.isEmpty ? '暂无检查结果' : parts.join(' · ');
  }
}

class ChangeContribution {
  const ChangeContribution({
    required this.code,
    required this.name,
    required this.delta,
    required this.changePct,
  });

  final String code;
  final String name;

  /// 今日涨跌额 × 持仓数量（元）。
  final double delta;
  final double? changePct;
}

/// 今日关注的一条（值得看一眼，不是买卖信号）。
class WatchItem {
  const WatchItem({
    required this.kind,
    required this.text,
    required this.target,
    this.code,
    this.name,
  });

  final String kind;
  final String text;
  final PortfolioTarget target;
  final String? code;
  final String? name;
}

/// 今日变化与今日关注。
class PortfolioChanges {
  const PortfolioChanges({
    required this.asOf,
    required this.prevDate,
    required this.todayPnl,
    required this.todayPct,
    required this.gainers,
    required this.losers,
    required this.tradeCount,
    required this.tradeAmount,
    required this.tradeSources,
    required this.addedCodes,
    required this.removedCodes,
    required this.watchItems,
  });

  final String? asOf;
  final String? prevDate;
  final double? todayPnl;
  final double? todayPct;
  final List<ChangeContribution> gainers;
  final List<ChangeContribution> losers;
  final int tradeCount;
  final double tradeAmount;
  final List<String> tradeSources;
  final List<String> addedCodes;
  final List<String> removedCodes;
  final List<WatchItem> watchItems;

  bool get hasTrades => tradeCount > 0;
}

/// 组合页一次加载的全部数据（页面只订阅这一个 Future）。
class PortfolioView {
  const PortfolioView({
    required this.snapshot,
    required this.holdings,
    required this.allocation,
    required this.history,
    required this.health,
    required this.changes,
  });

  final PortfolioSnapshot snapshot;
  final List<HoldingRow> holdings;
  final PortfolioAllocation allocation;
  final PortfolioHistory history;
  final PortfolioHealth health;
  final PortfolioChanges changes;
}

// ────────────────────────────── 查询 ──────────────────────────────

class PortfolioQueries {
  PortfolioQueries(this.db, {PortfolioRules? rules}) : _rules = rules ?? PortfolioRules.defaults;

  final AppDatabase db;

  /// 注入的阈值（给了就不再读 `app_meta`，便于测试与后续设置页）。
  final PortfolioRules _rules;

  static const String healthRulesMetaKey = 'portfolio.health_rules';

  double _d(Object? v) => v is num ? v.toDouble() : 0;

  double? _dn(Object? v) => v is num ? v.toDouble() : null;

  /// 数据新鲜度（v1.0 需求 3：流水 / 行情 / 决策三级；只读）。
  Future<Freshness> freshness({String? today}) => loadFreshness(db, today: today);

  /// 最新持仓日（`fact_position_daily` 的 MAX(date)）。
  Future<String?> latestPositionDate() async {
    final rows = await db.customSelect(
      'SELECT MAX(date) AS d FROM fact_position_daily',
      readsFrom: {db.factPositionDaily},
    ).get();
    final v = rows.isEmpty ? null : rows.first.data['d'];
    return v is String && v.isNotEmpty ? v : null;
  }

  Future<String?> _prevDate(String asOf) async {
    final rows = await db.customSelect(
      'SELECT MAX(date) AS d FROM fact_position_daily WHERE date < ?',
      variables: [Variable<String>(asOf)],
      readsFrom: {db.factPositionDaily},
    ).get();
    final v = rows.isEmpty ? null : rows.first.data['d'];
    return v is String && v.isNotEmpty ? v : null;
  }

  /// 读默认阈值（允许 `app_meta['portfolio.health_rules']` JSON 覆盖）。
  Future<PortfolioRules> resolveRules() async {
    if (_rules != PortfolioRules.defaults) return _rules;
    try {
      final rows = await db.customSelect(
        'SELECT value FROM app_meta WHERE key = ?',
        variables: [Variable<String>(healthRulesMetaKey)],
        readsFrom: {db.appMeta},
      ).get();
      final raw = rows.isEmpty ? null : rows.first.data['value'] as String?;
      if (raw == null || raw.isEmpty) return _rules;
      final json = jsonDecode(raw);
      if (json is Map<String, dynamic>) return PortfolioRules.fromJson(json);
    } catch (_) {
      // 配置坏了就用默认阈值，不影响页面。
    }
    return _rules;
  }

  /// 一次加载组合页所需的全部数据（快照 / 明细 / 分布 / 走势 / 健康 / 今日变化）。
  Future<PortfolioView> load({String? asOf, String? historyFrom}) async {
    final rules = await resolveRules();
    final date = asOf ?? await latestPositionDate();
    final from = historyFrom ?? rules.historyStart;
    if (date == null) {
      return PortfolioView(
        snapshot: _emptySnapshot(),
        holdings: const [],
        allocation: _emptyAllocation(),
        history: PortfolioHistory.empty,
        health: _emptyHealth(),
        changes: _emptyChanges(),
      );
    }
    final base = await _loadBase(date);
    final history = await _history(date, from);
    final health = _health(base, history, await _decisionCounts(date), rules);
    final changes = await _changes(base, health, rules);
    return PortfolioView(
      snapshot: base.snapshot,
      holdings: base.holdings,
      allocation: base.allocation,
      history: history,
      health: health,
      changes: changes,
    );
  }

  /// 只算总览（决策台 / 简报顶部的「组合快照条」用，避免拉全量明细）。
  Future<PortfolioSnapshot> snapshot({String? asOf}) async {
    final date = asOf ?? await latestPositionDate();
    if (date == null) return _emptySnapshot();
    return (await _loadBase(date, light: true, withTaxonomy: false)).snapshot;
  }

  /// 明细（按代码聚合，市值降序）。
  Future<List<HoldingRow>> holdings({String? asOf}) async {
    final date = asOf ?? await latestPositionDate();
    if (date == null) return const [];
    return (await _loadBase(date, light: true)).holdings;
  }

  /// 分布（类型 / Top N / 盈亏分桶 / 账户 / 指数）。
  Future<PortfolioAllocation> allocation({String? asOf}) async {
    final date = asOf ?? await latestPositionDate();
    if (date == null) return _emptyAllocation();
    return (await _loadBase(date, light: true)).allocation;
  }

  /// 组合走势（资金流调整 TWR + 回撤）。
  Future<PortfolioHistory> history({String? from}) async =>
      _history(null, from ?? _rules.historyStart);

  /// 健康度体检。
  Future<PortfolioHealth> health({String? asOf}) async {
    final rules = await resolveRules();
    final date = asOf ?? await latestPositionDate();
    if (date == null) return _emptyHealth();
    final base = await _loadBase(date, light: true);
    final history = await _history(date, rules.historyStart);
    return _health(base, history, await _decisionCounts(date), rules);
  }

  /// 今日变化与今日关注。
  Future<PortfolioChanges> changes({String? asOf}) async {
    final rules = await resolveRules();
    final date = asOf ?? await latestPositionDate();
    if (date == null) return _emptyChanges();
    final base = await _loadBase(date);
    final history = await _history(date, rules.historyStart);
    final health = _health(base, history, await _decisionCounts(date), rules);
    return _changes(base, health, rules);
  }

  // ────────── 单只详情（v1.0 需求 7.2） ──────────

  /// 单只持仓详情：持仓行 + 最近 10 笔流水 + 近 60 日成本线 + 今日网格区间。
  ///
  /// 一次查询返回抽屉所需全部数据；[code] 在当日没有持仓（`holding_qty > 0`）时返回 null。
  Future<HoldingDetail?> holdingDetail(String code, {String? asOf}) async {
    final c = code.trim().toUpperCase();
    final date = asOf ?? await latestPositionDate();
    if (date == null) return null;
    final base = await _loadBase(date, light: true);
    HoldingRow? row;
    for (final h in base.holdings) {
      if (h.code == c) {
        row = h;
        break;
      }
    }
    if (row == null) return null;
    final recent = await TradeLedgerQueries(db).recent(code: c, limit: 10);
    final costLine = await _costLine(c, date);
    final grid = await _gridRange(c);
    return HoldingDetail(
      asOf: date,
      row: row,
      recentTrades: recent,
      costLine: costLine,
      gridRange: grid,
    );
  }

  /// 近 60 个有持仓交易日的单位成本（投入成本 ÷ 持仓数量，跨账户汇总）与当日原始收盘价。
  Future<List<HoldingCostPoint>> _costLine(String code, String asOf) async {
    final rows = await db.customSelect(
      '''SELECT p.date AS date, SUM(p.invest_cost) AS cost, SUM(p.holding_qty) AS qty
         FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
         WHERE a.code = ? AND p.date <= ? AND p.holding_qty > 0
         GROUP BY p.date ORDER BY p.date DESC LIMIT 60''',
      variables: [Variable<String>(code), Variable<String>(asOf)],
      readsFrom: {db.factPositionDaily, db.dimAccounts},
    ).get();
    if (rows.isEmpty) return const [];
    final byDate = <String, ({double cost, double qty})>{
      for (final r in rows)
        r.read<String>('date'): (cost: _d(r.data['cost']), qty: _d(r.data['qty'])),
    };
    final dates = byDate.keys.toList()..sort();
    final q = await db.customSelect(
      'SELECT date, raw_close AS c FROM fact_quote_adj WHERE code = ? AND date >= ? AND date <= ?',
      variables: [Variable<String>(code), Variable<String>(dates.first), Variable<String>(dates.last)],
      readsFrom: {db.factQuoteAdj},
    ).get();
    final prices = <String, double>{};
    for (final r in q) {
      final v = _dn(r.data['c']);
      if (v != null && v > 0) prices[r.read<String>('date')] = v;
    }
    return [
      for (final d in dates)
        HoldingCostPoint(
          date: d,
          cost: byDate[d]!.qty.abs() < 1e-9 ? null : byDate[d]!.cost / byDate[d]!.qty,
          price: prices[d],
        ),
    ];
  }

  /// 该只最近一条决策的日期、每涨 / 每跌与收盘价 → 参考买入价 / 卖出价 / 建底仓基准价。
  /// 缺决策 / 缺阈值 / 缺收盘价时给 [HoldingGridRange.missingReason]。
  Future<HoldingGridRange> _gridRange(String code) async {
    final decRows = await db.customSelect(
      'SELECT date, up_step, down_step, payload_json FROM fact_decision_daily '
      'WHERE code = ? ORDER BY date DESC LIMIT 1',
      variables: [Variable<String>(code)],
      readsFrom: {db.factDecisionDaily},
    ).get();
    if (decRows.isEmpty) {
      return const HoldingGridRange(missingReason: '该只还没有决策数据（不在追踪范围，或还没点「同步行情并计算」）');
    }
    final dec = decRows.first;
    final date = dec.read<String>('date');
    final thrRows = await db.customSelect(
      'SELECT code FROM fact_threshold_daily WHERE code = ? AND date = ?',
      variables: [Variable<String>(code), Variable<String>(date)],
      readsFrom: {db.factThresholdDaily},
    ).get();
    if (thrRows.isEmpty) {
      return HoldingGridRange(date: date, missingReason: '该只 $date 没有阈值数据（可能不在追踪范围）');
    }
    final qRows = await db.customSelect(
      'SELECT raw_close AS c FROM fact_quote_adj WHERE code = ? AND date = ?',
      variables: [Variable<String>(code), Variable<String>(date)],
      readsFrom: {db.factQuoteAdj},
    ).get();
    final closeRaw = qRows.isEmpty ? null : _dn(qRows.first.data['c']);
    final close = (closeRaw != null && closeRaw > 0) ? closeRaw : null;
    final down = _dn(dec.data['down_step']);
    final up = _dn(dec.data['up_step']);
    final basePrice = _payloadNum(dec.data['payload_json'] as String?, 'basePositionPrice');
    if (close == null) {
      return HoldingGridRange(
        date: date,
        downStep: down,
        upStep: up,
        buildBasePrice: basePrice,
        missingReason: '该只 $date 缺收盘价，算不出参考买入价 / 卖出价',
      );
    }
    return HoldingGridRange(
      date: date,
      close: close,
      downStep: down,
      upStep: up,
      buyPrice: down == null ? null : close * (1 + down),
      sellPrice: up == null ? null : close * (1 + up),
      buildBasePrice: basePrice,
    );
  }

  static double? _payloadNum(String? raw, String key) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is Map && j[key] is num) return (j[key] as num).toDouble();
    } catch (_) {
      // 载荷坏了就当没有
    }
    return null;
  }

  // ────────── 口径自检（v0.9.1） ──────────

  /// 累计总收益 / 已实现+分红的口径自检：A 现金流恒等式 vs B 账本清仓收益 + 股息净额。
  ///
  /// 只读；`load()` 不带它（弹窗打开时单独调用）。空库 / 无持仓 / 无流水返回
  /// `PnlAuditConclusion.insufficient`，不抛异常。
  Future<PnlAudit> pnlAudit({String? asOf}) async {
    final date = asOf ?? await latestPositionDate();
    if (date == null) {
      return const PnlAudit.insufficient('', ['还没有持仓记录，无法交叉核对']);
    }

    // 持仓总市值 / 投入成本（与 _loadBase 同口径：最新持仓日、holding_qty > 0、按代码聚合）
    final posRows = await db.customSelect(
      '''SELECT COALESCE(SUM(p.balance), 0) AS mv,
                COALESCE(SUM(p.invest_cost), 0) AS cost,
                COUNT(DISTINCT a.code) AS codes
         FROM fact_position_daily p
         JOIN dim_accounts a ON a.id = p.account_id
         WHERE p.date = ? AND p.holding_qty > 0''',
      variables: [Variable<String>(date)],
      readsFrom: {db.factPositionDaily, db.dimAccounts},
    ).get();
    final mv = _d(posRows.isEmpty ? 0 : posRows.first.data['mv']);
    final cost = _d(posRows.isEmpty ? 0 : posRows.first.data['cost']);
    final holdingCodes = (posRows.isEmpty ? 0 : (posRows.first.data['codes'] as num?)?.toInt()) ?? 0;

    // 全部流水：Σ amount、笔数、最早日期（资金视角：买负卖正、分红正、红利税负）
    final tradeRows = await db.customSelect(
      'SELECT COUNT(*) AS c, COALESCE(SUM(amount), 0) AS a, MIN(date) AS mi FROM fact_trades WHERE date <= ?',
      variables: [Variable<String>(date)],
      readsFrom: {db.factTrades},
    ).get();
    final tradeCount = (tradeRows.isEmpty ? 0 : (tradeRows.first.data['c'] as num?)?.toInt()) ?? 0;
    final flowAll = _d(tradeRows.isEmpty ? 0 : tradeRows.first.data['a']);
    final firstTrade = tradeRows.isEmpty ? null : tradeRows.first.data['mi'] as String?;

    // B1：账本里的售出/清仓收益（只取非零行）
    final sellRows = await db.customSelect(
      '''SELECT COUNT(*) AS c, COALESCE(SUM(sell_profit), 0) AS s, MIN(date) AS mi, MAX(date) AS ma
         FROM fact_position_daily
         WHERE date <= ? AND sell_profit IS NOT NULL AND ABS(sell_profit) > 1e-9''',
      variables: [Variable<String>(date)],
      readsFrom: {db.factPositionDaily},
    ).get();
    final sellProfitRows = (sellRows.isEmpty ? 0 : (sellRows.first.data['c'] as num?)?.toInt()) ?? 0;
    final sellProfitSum = _d(sellRows.isEmpty ? 0 : sellRows.first.data['s']);
    final sellFirst = sellRows.isEmpty ? null : sellRows.first.data['mi'] as String?;
    final sellLast = sellRows.isEmpty ? null : sellRows.first.data['ma'] as String?;

    // B2：股息净额（现金股息 + 红利税）
    final divRows = await db.customSelect(
      "SELECT COALESCE(SUM(amount), 0) AS s FROM fact_trades "
      "WHERE date <= ? AND trade_class IN ('cashDividend', 'dividendTax')",
      variables: [Variable<String>(date)],
      readsFrom: {db.factTrades},
    ).get();
    final dividendNet = _d(divRows.isEmpty ? 0 : divRows.first.data['s']);

    const insufficient = PnlAuditConclusion.insufficient;
    if (holdingCodes == 0) {
      return PnlAudit(
        asOf: date,
        totalPnlIdentity: null,
        realizedIdentity: null,
        sellProfitSum: sellProfitSum,
        sellProfitRows: sellProfitRows,
        sellProfitFirstDate: sellFirst,
        sellProfitLastDate: sellLast,
        dividendNet: dividendNet,
        realizedLedger: null,
        diff: null,
        conclusion: insufficient,
        reasons: const ['当前没有持仓，无法交叉核对'],
      );
    }
    if (tradeCount == 0) {
      return PnlAudit(
        asOf: date,
        totalPnlIdentity: null,
        realizedIdentity: null,
        sellProfitSum: sellProfitSum,
        sellProfitRows: sellProfitRows,
        sellProfitFirstDate: sellFirst,
        sellProfitLastDate: sellLast,
        dividendNet: dividendNet,
        realizedLedger: null,
        diff: null,
        conclusion: insufficient,
        reasons: const ['还没有交易流水，无法交叉核对'],
      );
    }

    final a1 = mv + flowAll;
    final a2 = cost + flowAll;
    final b = sellProfitSum + dividendNet;
    final diff = a2 - b;
    final PnlAuditConclusion conclusion;
    final List<String> reasons;
    if (diff.abs() <= kPnlAuditTolerance) {
      conclusion = PnlAuditConclusion.consistent;
      reasons = const [];
    } else {
      conclusion = PnlAuditConclusion.differs;
      reasons = buildPnlAuditReasons(
        diff: diff,
        dividendNet: dividendNet,
        sellProfitRows: sellProfitRows,
        sellProfitFirstDate: sellFirst,
        firstTradeDate: firstTrade,
      );
    }
    return PnlAudit(
      asOf: date,
      totalPnlIdentity: a1,
      realizedIdentity: a2,
      sellProfitSum: sellProfitSum,
      sellProfitRows: sellProfitRows,
      sellProfitFirstDate: sellFirst,
      sellProfitLastDate: sellLast,
      dividendNet: dividendNet,
      realizedLedger: b,
      diff: diff,
      conclusion: conclusion,
      reasons: reasons,
    );
  }

  // ────────── 基础聚合 ──────────

  Future<_PortfolioBase> _loadBase(String asOf, {bool light = false, bool withTaxonomy = true}) async {
    final prev = await _prevDate(asOf);

    final posRows = await db.customSelect(
      '''SELECT a.code AS code,
                COALESCE(i.name, a.code) AS name,
                COALESCE(i.invest_type, '') AS invest_type,
                COALESCE(i.invest_way, '') AS invest_way,
                COALESCE(i.index_name, '') AS index_name,
                SUM(p.holding_qty) AS qty,
                SUM(p.balance) AS bal,
                SUM(p.invest_cost) AS cost,
                COUNT(DISTINCT p.account_id) AS accounts,
                SUM(CASE WHEN p.balance IS NULL THEN p.holding_qty ELSE 0 END) AS unpriced_qty
         FROM fact_position_daily p
         JOIN dim_accounts a ON a.id = p.account_id
         LEFT JOIN dim_instruments i ON i.code = a.code
         WHERE p.date = ? AND p.holding_qty > 0
         GROUP BY a.code
         ORDER BY bal DESC''',
      variables: [Variable<String>(asOf)],
      readsFrom: {db.factPositionDaily, db.dimAccounts, db.dimInstruments},
    ).get();

    final quotes = await _twoDayQuotes(asOf);
    final lastTrades = await _lastTradeDates(asOf);
    final valuations = await _latestValuations();
    // 「忽略的证券代码」（导入设置里那一份）同时是不取行情的清单：这类标的缺行情不算异常，
    // 不计入缺行情只数（手动添加过的代码仍会取行情，按正常口径计）。
    final excludedCodes = await TrackingService(db).notQuotedCodes();

    // 分类与目标（v0.9.2）：读取失败 / 坏 JSON → 空设置（不覆盖原值、不抛错）。
    // snapshot() 不加载（保持轻量），其余入口（load / holdings / allocation / health / holdingDetail）加载。
    TaxonomySettings taxonomy = const TaxonomySettings();
    if (withTaxonomy) {
      try {
        taxonomy = await TaxonomyService(db).load();
      } catch (_) {
        taxonomy = const TaxonomySettings();
      }
    }

    final holdings = <HoldingRow>[];
    var total = 0.0;
    var totalCost = 0.0;
    var stockCount = 0;
    var fundCount = 0;
    var otherCount = 0;
    var unpricedCount = 0;
    for (final r in posRows) {
      final qty = _d(r.data['qty']);
      final bal = _d(r.data['bal']);
      final cost = _d(r.data['cost']);
      final unpricedQty = _d(r.data['unpriced_qty']);
      final unpriced = unpricedQty.abs() > 1e-9 && unpricedQty.abs() >= qty.abs() - 1e-9;
      final code = r.read<String>('code');
      final type = r.read<String>('invest_type');
      final way = r.read<String>('invest_way');
      final q = quotes[code];
      total += bal;
      totalCost += cost;
      if (unpriced && !excludedCodes.contains(code)) unpricedCount++;
      if (type == '股票') {
        stockCount++;
      } else if (type == '基金') {
        fundCount++;
      } else {
        otherCount++;
      }
      holdings.add(HoldingRow(
        code: code,
        name: r.read<String>('name'),
        type: type,
        way: way,
        indexName: r.read<String>('index_name'),
        qty: qty,
        marketValue: bal,
        investCost: cost,
        weight: 0,
        todayPct: q?.changePct,
        lastTradeDate: lastTrades[code],
        accountCount: (r.data['accounts'] as num?)?.toInt() ?? 1,
        unpriced: unpriced,
        tagId: taxonomy.tagIdFor(code),
        tagName: taxonomy.tagNameFor(code),
      ));
    }

    // 权重（合计为 0 时全 0，避免 NaN）。
    final priced = <HoldingRow>[];
    if (total.abs() > 1e-9) {
      for (final h in holdings) {
        priced.add(HoldingRow(
          code: h.code,
          name: h.name,
          type: h.type,
          way: h.way,
          indexName: h.indexName,
          qty: h.qty,
          marketValue: h.marketValue,
          investCost: h.investCost,
          weight: h.marketValue / total,
          todayPct: h.todayPct,
          lastTradeDate: h.lastTradeDate,
          accountCount: h.accountCount,
          unpriced: h.unpriced,
          tagId: h.tagId,
          tagName: h.tagName,
        ));
      }
      priced.sort((a, b) => b.marketValue.compareTo(a.marketValue));
    } else {
      priced.addAll(holdings);
    }

    final sortedWeights = [for (final h in priced) h.weight]..sort((a, b) => b.compareTo(a));
    double sumTop(int n) => sortedWeights.take(n).fold<double>(0, (s, w) => s + w);
    final hhi = sortedWeights.fold<double>(0, (s, w) => s + w * w);

    // 今日资金流（资金视角：买负卖正）
    final flowRows = await db.customSelect(
      'SELECT COALESCE(SUM(amount), 0) AS a FROM fact_trades WHERE date = ?',
      variables: [Variable<String>(asOf)],
      readsFrom: {db.factTrades},
    ).get();
    final dayFlow = _d(flowRows.isEmpty ? 0 : flowRows.first.data['a']);

    // 上一持仓日市值（用于今日盈亏）
    double? prevMv;
    final prevPos = <String, ({double mv, double cost})>{};
    if (prev != null) {
      final prevRows = await db.customSelect(
        '''SELECT a.code AS code, SUM(p.balance) AS bal, SUM(p.invest_cost) AS cost
           FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
           WHERE p.date = ? AND p.holding_qty > 0 GROUP BY a.code''',
        variables: [Variable<String>(prev)],
        readsFrom: {db.factPositionDaily, db.dimAccounts},
      ).get();
      var sum = 0.0;
      for (final r in prevRows) {
        final bal = _d(r.data['bal']);
        sum += bal;
        prevPos[r.read<String>('code')] = (mv: bal, cost: _d(r.data['cost']));
      }
      prevMv = sum;
    }

    // 累计口径
    final cumRows = await db.customSelect(
      'SELECT COALESCE(SUM(amount), 0) AS a, MIN(date) AS mi FROM fact_trades',
      readsFrom: {db.factTrades},
    ).get();
    final flowAll = _d(cumRows.isEmpty ? 0 : cumRows.first.data['a']);
    final firstTrade = cumRows.isEmpty ? null : cumRows.first.data['mi'] as String?;

    // 数据新鲜度：交易日历最新交易日与持仓日之差
    final calRows = await db.customSelect(
      'SELECT MAX(date) AS d FROM dim_calendar WHERE is_trading_day = 1',
      readsFrom: {db.dimCalendar},
    ).get();
    final calLatest = calRows.isEmpty ? null : calRows.first.data['d'] as String?;
    var staleDays = 0;
    if (calLatest != null && calLatest.compareTo(asOf) > 0) {
      final staleRows = await db.customSelect(
        'SELECT COUNT(*) AS c FROM dim_calendar WHERE is_trading_day = 1 AND date > ? AND date <= ?',
        variables: [Variable<String>(asOf), Variable<String>(calLatest)],
        readsFrom: {db.dimCalendar},
      ).get();
      staleDays = (staleRows.isEmpty ? 0 : (staleRows.first.data['c'] as num?)?.toInt()) ?? 0;
    }

    // 现金快照（v0.10）：只派生展示值，不参与上面的任何既有口径。
    // 读取失败 / 坏 JSON → CashSettings.empty（不覆盖原值、不抛错）。
    CashSettings cash = CashSettings.empty;
    try {
      cash = await CashService(db).load();
    } catch (_) {
      cash = CashSettings.empty;
    }
    final double? cashBalance = cash.hasCash ? cash.totalAmount : null;
    final double? totalAssets = cashBalance == null ? null : total + cashBalance;
    final double? positionRatio = (totalAssets != null && totalAssets > 0) ? total / totalAssets : null;
    final double? cashRatio = (totalAssets != null && totalAssets > 0) ? cashBalance! / totalAssets : null;

    final snapshot = PortfolioSnapshot(
      asOf: asOf,
      prevDate: prev,
      calendarLatest: calLatest,
      staleTradingDays: staleDays,
      marketValue: total,
      investCost: totalCost,
      holdingsCount: priced.length,
      stockCount: stockCount,
      fundCount: fundCount,
      otherCount: otherCount,
      top1Weight: sortedWeights.isEmpty ? 0 : sortedWeights.first,
      top5Weight: sumTop(5),
      top10Weight: sumTop(10),
      hhi: hhi,
      todayPnl: prevMv == null ? null : total - prevMv + dayFlow,
      todayPct: (prevMv == null || prevMv.abs() < 1e-9) ? null : (total - prevMv + dayFlow) / prevMv,
      cumulativeNetInvest: -flowAll,
      cumulativeTotalPnl: total + flowAll,
      firstTradeDate: firstTrade,
      unpricedCount: unpricedCount,
      cashBalance: cashBalance,
      totalAssets: totalAssets,
      positionRatio: positionRatio,
      cashRatio: cashRatio,
      cashAsOf: cashBalance == null ? null : cash.asOf,
    );

    final allocation = _buildAllocation(priced, total, taxonomy);

    return _PortfolioBase(
      asOf: asOf,
      prevDate: prev,
      snapshot: snapshot,
      holdings: priced,
      allocation: allocation,
      quotes: quotes,
      prevPos: prevPos,
      dayFlow: dayFlow,
      prevMarketValue: prevMv,
      valuations: valuations,
      taxonomy: taxonomy,
    );
  }

  /// 各指数最新一条估值记录的低估比例 V（`fact_valuations` 每个 `index_name` 取最新 date；
  /// v1.1：与 CalcPipeline / 回测同一口径 `resolveValuationLowRate`（`CalcMode.v2` + 当前 algo），
  /// 旧 manual/导入行三新分位为空时回退旧公式）。另用 `dim_indices` 的 `name → valuation_name` 补别名键。
  Future<Map<String, double>> _latestValuations() async {
    final out = <String, double>{};
    try {
      final rows = await db.customSelect(
        '''SELECT v.index_name AS name, v.undervalue_ratio AS r,
                  v.pe_pb_pct AS pe, v.roe AS roe, v.prosperity AS p,
                  v.pe_pct AS pe_pct, v.pb_pct AS pb_pct, v.div_pct AS div_pct
           FROM fact_valuations v
           JOIN (SELECT index_name, MAX(date) AS d FROM fact_valuations GROUP BY index_name) m
             ON m.index_name = v.index_name AND m.d = v.date''',
        readsFrom: {db.factValuations},
      ).get();
      if (rows.isEmpty) return out;
      final algo = await ValuationAlgoSetting.read(db);
      final ctx = await loadValuationKeyContext(db);
      final aliasRows = await db.customSelect(
        "SELECT code, name, valuation_name FROM dim_indices "
        "WHERE name IS NOT NULL AND name <> ''",
        readsFrom: {db.dimIndices},
      ).get();
      final codeByValName = <String, String>{};
      final nameByCode = <String, String>{};
      for (final row in aliasRows) {
        final code = (row.data['code'] as String? ?? '').trim().toUpperCase();
        final name = (row.data['name'] as String? ?? '').trim();
        final vn = (row.data['valuation_name'] as String? ?? '').trim();
        if (code.isEmpty) continue;
        nameByCode[code] = name.isEmpty ? code : name;
        if (name.isNotEmpty) codeByValName.putIfAbsent(name, () => code);
        if (vn.isNotEmpty) codeByValName.putIfAbsent(vn, () => code);
        codeByValName.putIfAbsent(code, () => code);
      }
      for (final row in rows) {
        final name = (row.data['name'] as String?)?.trim() ?? '';
        if (name.isEmpty) continue;
        final raw = row.data['r'];
        final idxCode = codeByValName[name] ?? name.toUpperCase();
        final pbPrimary = isPbPrimaryIndex(
          code: idxCode,
          name: nameByCode[idxCode] ?? name,
          pbFlag: ctx.djPbFlags[normalizeDanjuanIndexCode(idxCode)],
          overrideCodes: ctx.pbPrimaryOverride,
        );
        final v = resolveValuationLowRate(
          mode: CalcMode.v2,
          algo: algo,
          lowRate: raw is num ? raw.toDouble() : null,
          pePbPct: (row.data['pe'] as num?)?.toDouble(),
          roe: (row.data['roe'] as num?)?.toDouble(),
          prosperity: (row.data['p'] as num?)?.toDouble(),
          pePct: (row.data['pe_pct'] as num?)?.toDouble(),
          pbPct: (row.data['pb_pct'] as num?)?.toDouble(),
          divPct: (row.data['div_pct'] as num?)?.toDouble(),
          pbPrimary: pbPrimary,
        );
        if (v != null) out[name] = v;
      }
      for (final row in aliasRows) {
        final name = (row.data['name'] as String?)?.trim() ?? '';
        final vn = (row.data['valuation_name'] as String?)?.trim() ?? '';
        if (name.isEmpty || vn.isEmpty) continue;
        if (!out.containsKey(name) && out.containsKey(vn)) out[name] = out[vn]!;
      }
    } catch (_) {
      // 估值表缺失 / 查询失败不影响其它健康项。
    }
    return out;
  }

  PortfolioAllocation _buildAllocation(List<HoldingRow> holdings, double total, TaxonomySettings taxonomy) {
    // 按类型
    final typeMap = <String, _TypeAcc>{};
    for (final h in holdings) {
      final key = h.typeLabel;
      final acc = typeMap.putIfAbsent(key, _TypeAcc.new);
      acc.count++;
      acc.mv += h.marketValue;
      acc.cost += h.investCost;
    }
    final types = [
      for (final e in typeMap.entries)
        TypeAllocation(
          label: e.key,
          count: e.value.count,
          marketValue: e.value.mv,
          investCost: e.value.cost,
          weight: total.abs() < 1e-9 ? 0 : e.value.mv / total,
        ),
    ]..sort((a, b) => b.marketValue.compareTo(a.marketValue));

    // Top N + 其余
    const topLimit = 15;
    final topSlices = [
      for (final h in holdings.take(topLimit))
        PositionSlice(
          code: h.code,
          name: h.name,
          marketValue: h.marketValue,
          weight: h.weight,
          pnlRate: h.pnlRate,
        ),
    ];
    final rest = [
      for (final h in holdings.skip(topLimit))
        PositionSlice(
          code: h.code,
          name: h.name,
          marketValue: h.marketValue,
          weight: h.weight,
          pnlRate: h.pnlRate,
        ),
    ];
    final restValue = rest.fold<double>(0, (s, h) => s + h.marketValue);

    // 盈亏分桶
    final bucketDefs = <({String key, String label, bool Function(double) test})>[
      (key: 'profit', label: '盈利', test: (r) => r > 0),
      (key: 'loss0to10', label: '浮亏 0~10%', test: (r) => r <= 0 && r >= -0.10),
      (key: 'loss10to20', label: '浮亏 10~20%', test: (r) => r < -0.10 && r >= -0.20),
      (key: 'lossOver20', label: '浮亏 >20%', test: (r) => r < -0.20),
    ];
    final buckets = <PnlBucket>[];
    for (final def in bucketDefs) {
      var count = 0;
      var mv = 0.0;
      for (final h in holdings) {
        final r = h.pnlRate;
        if (r == null) continue;
        if (def.test(r)) {
          count++;
          mv += h.marketValue;
        }
      }
      buckets.add(PnlBucket(
        key: def.key,
        label: def.label,
        count: count,
        marketValue: mv,
        weight: total.abs() < 1e-9 ? 0 : mv / total,
      ));
    }

    // 按账户：账户维度单独由 [accountAllocation] 提供（同一结果页展示，避免重复聚合）
    const accounts = <AccountSlice>[];

    // 按指数
    final indexMap = <String, _IndexAcc>{};
    var unclassifiedCount = 0;
    var unclassifiedValue = 0.0;
    for (final h in holdings) {
      if (h.indexName.isEmpty) {
        unclassifiedCount++;
        unclassifiedValue += h.marketValue;
        continue;
      }
      final acc = indexMap.putIfAbsent(h.indexName, _IndexAcc.new);
      acc.count++;
      acc.mv += h.marketValue;
    }
    final indexes = [
      for (final e in indexMap.entries)
        IndexSlice(
          indexName: e.key,
          count: e.value.count,
          marketValue: e.value.mv,
          weight: total.abs() < 1e-9 ? 0 : e.value.mv / total,
        ),
    ]..sort((a, b) => b.marketValue.compareTo(a.marketValue));

    final hasTaxonomy = taxonomy.tags.isNotEmpty;
    return PortfolioAllocation(
      total: total,
      types: types,
      topSlices: topSlices,
      topLimit: topLimit,
      restSlices: rest,
      restCount: rest.length,
      restValue: restValue,
      buckets: buckets,
      accounts: accounts,
      indexes: indexes,
      unclassifiedCount: unclassifiedCount,
      unclassifiedValue: unclassifiedValue,
      tags: hasTaxonomy ? buildTagAllocations(holdings, totalMarketValue: total, settings: taxonomy) : const [],
      hasTaxonomy: hasTaxonomy,
      targetTotalPct: taxonomy.targetTotalPct,
    );
  }

  /// 账户分布（异步，单独提供；`allocation()` 里不含账户维度）。
  Future<List<AccountSlice>> accountAllocation({String? asOf}) async {
    final date = asOf ?? await latestPositionDate();
    if (date == null) return const [];
    final rows = await db.customSelect(
      '''SELECT COALESCE(a.holder, '') AS holder, COALESCE(a.channel, '') AS channel,
                SUM(p.balance) AS bal, COUNT(DISTINCT a.code) AS codes
         FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
         WHERE p.date = ? AND p.holding_qty > 0 GROUP BY a.holder, a.channel''',
      variables: [Variable<String>(date)],
      readsFrom: {db.factPositionDaily, db.dimAccounts},
    ).get();
    var total = 0.0;
    final raw = <({String label, int count, double mv})>[];
    for (final r in rows) {
      final holder = r.read<String>('holder');
      final channel = r.read<String>('channel');
      final label = [holder, channel].where((s) => s.isNotEmpty).join(' · ');
      final mv = _d(r.data['bal']);
      final codes = (r.data['codes'] as num?)?.toInt() ?? 0;
      total += mv;
      raw.add((label: label.isEmpty ? '未命名账户' : label, count: codes, mv: mv));
    }
    return [
      for (final a in raw)
        AccountSlice(
          label: a.label,
          count: a.count,
          marketValue: a.mv,
          weight: total.abs() < 1e-9 ? 0 : a.mv / total,
        ),
    ]..sort((a, b) => b.marketValue.compareTo(a.marketValue));
  }

  // ────────── 走势 ──────────

  Future<PortfolioHistory> _history(String? asOf, String from) async {
    final mvRows = await db.customSelect(
      'SELECT date, SUM(balance) AS mv, SUM(invest_cost) AS cost FROM fact_account_daily '
      'WHERE date >= ? GROUP BY date ORDER BY date',
      variables: [Variable<String>(from)],
      readsFrom: {db.factAccountDaily},
    ).get();
    if (mvRows.isEmpty) return PortfolioHistory.empty;

    final nullRows = await db.customSelect(
      '''SELECT p.date AS d, COUNT(*) AS total,
                SUM(CASE WHEN p.balance IS NULL AND p.holding_qty > 0 THEN 1 ELSE 0 END) AS nulls
         FROM fact_position_daily p WHERE p.date >= ? GROUP BY p.date''',
      variables: [Variable<String>(from)],
      readsFrom: {db.factPositionDaily},
    ).get();
    final nullRatio = <String, double>{};
    for (final r in nullRows) {
      final total = (r.data['total'] as num?)?.toDouble() ?? 0;
      final nulls = (r.data['nulls'] as num?)?.toDouble() ?? 0;
      nullRatio[r.read<String>('d')] = total <= 0 ? 0 : nulls / total;
    }

    final flowRows = await db.customSelect(
      'SELECT date, SUM(amount) AS a FROM fact_trades WHERE date >= ? GROUP BY date',
      variables: [Variable<String>(from)],
      readsFrom: {db.factTrades},
    ).get();
    final flows = {for (final r in flowRows) r.read<String>('date'): _d(r.data['a'])};

    final points = <PortfolioPoint>[];
    var index = 1.0;
    var peak = 1.0;
    var peakDate = '';
    var maxDd = 0.0;
    String? maxDdDate;
    double? prevMv;
    var skipped = 0;

    for (final r in mvRows) {
      final date = r.read<String>('date');
      final mv = _d(r.data['mv']);
      final cost = _d(r.data['cost']);
      // 空仓日：不计收益、不改变基准
      if (mv <= 0) continue;
      // 当天 >5% 账户缺行情 → 跳过（曲线留缺口，不用假市值算收益）
      final nr = nullRatio[date] ?? 0;
      if (nr > 0.05) {
        skipped++;
        continue;
      }
      if (prevMv == null) {
        // 首个有效交易日：指数从 1.0 起，不产生收益
        prevMv = mv;
        peakDate = date;
        points.add(PortfolioPoint(date: date, marketValue: mv, investCost: cost, index: 1, drawdown: 0));
        continue;
      }
      final flow = flows[date] ?? 0;
      final ret = prevMv.abs() < 1e-9 ? 0.0 : (mv - prevMv + flow) / prevMv;
      index *= 1 + ret;
      if (index > peak) {
        peak = index;
        peakDate = date;
      }
      final dd = peak.abs() < 1e-12 ? 0.0 : 1 - index / peak;
      if (dd > maxDd) {
        maxDd = dd;
        maxDdDate = date;
      }
      points.add(PortfolioPoint(date: date, marketValue: mv, investCost: cost, index: index, drawdown: dd));
      prevMv = mv;
    }

    if (points.isEmpty) return PortfolioHistory.empty;

    double? near(int back) {
      final i = points.length - 1 - back;
      if (i < 0) return null;
      final base = points[i].index;
      return base.abs() < 1e-12 ? null : points.last.index / base - 1;
    }

    return PortfolioHistory(
      from: points.first.date,
      lastDate: points.last.date,
      points: points,
      periodReturn: points.first.index.abs() < 1e-12 ? null : points.last.index / points.first.index - 1,
      currentDrawdown: points.last.drawdown,
      maxDrawdown: points.length < 2 ? null : maxDd,
      maxDrawdownDate: maxDdDate,
      peakDate: peakDate.isEmpty ? null : peakDate,
      near20: near(20),
      near60: near(60),
      near250: near(250),
      skippedDays: skipped,
    );
  }

  // ────────── 决策汇总与今日变化 ──────────

  Future<({int buy, int sell, int build, int hold, int total})> _decisionCounts(String date) async {
    final rows = await db.customSelect(
      '''SELECT
           SUM(CASE WHEN COALESCE(buy_order_qty, 0) > 0 THEN 1 ELSE 0 END) AS buy,
           SUM(CASE WHEN COALESCE(sell_order_qty, 0) > 0 THEN 1 ELSE 0 END) AS sell,
           SUM(CASE WHEN build_base_flag = 1 THEN 1 ELSE 0 END) AS build,
           COUNT(*) AS total
         FROM fact_decision_daily WHERE date = ?''',
      variables: [Variable<String>(date)],
      readsFrom: {db.factDecisionDaily},
    ).get();
    int n(String k) => rows.isEmpty ? 0 : ((rows.first.data[k] as num?)?.toInt() ?? 0);
    final total = n('total');
    final act = n('buy') + n('sell') + n('build');
    return (buy: n('buy'), sell: n('sell'), build: n('build'), hold: math.max(0, total - act), total: total);
  }

  Future<Map<String, ({double? changePct, double? close, double? prevClose})>> _twoDayQuotes(
    String asOf,
  ) async {
    final rows = await db.customSelect(
      '''SELECT code, date, qfq_close, raw_close FROM fact_quote_adj q
         WHERE date <= ?
           AND date >= (SELECT MAX(date) FROM fact_quote_adj q2 WHERE q2.code = q.code AND q2.date < ?)
         ORDER BY code, date''',
      variables: [Variable<String>(asOf), Variable<String>(asOf)],
      readsFrom: {db.factQuoteAdj},
    ).get();
    final cur = <String, ({double qfq, double raw})>{};
    final prev = <String, ({double qfq, double raw})>{};
    for (final r in rows) {
      final code = r.read<String>('code');
      final date = r.read<String>('date');
      final qfq = _d(r.data['qfq_close']);
      final raw = _d(r.data['raw_close']);
      if (date == asOf) {
        cur[code] = (qfq: qfq, raw: raw);
      } else {
        prev[code] = (qfq: qfq, raw: raw);
      }
    }
    final out = <String, ({double? changePct, double? close, double? prevClose})>{};
    for (final e in cur.entries) {
      final p = prev[e.key];
      final changePct = (p == null || p.qfq.abs() < 1e-12) ? null : e.value.qfq / p.qfq - 1;
      out[e.key] = (changePct: changePct, close: e.value.raw, prevClose: p?.raw);
    }
    return out;
  }

  Future<Map<String, String>> _lastTradeDates(String asOf) async {
    final rows = await db.customSelect(
      'SELECT code, MAX(date) AS d FROM fact_trades WHERE date <= ? GROUP BY code',
      variables: [Variable<String>(asOf)],
      readsFrom: {db.factTrades},
    ).get();
    return {
      for (final r in rows)
        if (r.data['d'] is String) r.read<String>('code'): r.read<String>('d'),
    };
  }

  Future<PortfolioChanges> _changes(
    _PortfolioBase base,
    PortfolioHealth health,
    PortfolioRules rules,
  ) async {
    final asOf = base.asOf;
    // 涨跌贡献：复权收盘两日差 × 数量
    final contributions = <ChangeContribution>[];
    for (final h in base.holdings) {
      final q = base.quotes[h.code];
      if (q == null || q.changePct == null) continue;
      final close = q.close;
      final prevClose = q.prevClose;
      if (close == null || prevClose == null) continue;
      final delta = (close - prevClose) * h.qty;
      contributions.add(ChangeContribution(
        code: h.code,
        name: h.name,
        delta: delta,
        changePct: q.changePct,
      ));
    }
    contributions.sort((a, b) => b.delta.compareTo(a.delta));
    final gainers = contributions.where((c) => c.delta > 0).take(3).toList();
    final losers = (contributions.where((c) => c.delta < 0).toList()..sort((a, b) => a.delta.compareTo(b.delta)))
        .take(3)
        .toList();

    // 今日成交
    final tradeRows = await db.customSelect(
      '''SELECT COUNT(*) AS c, COALESCE(SUM(ABS(amount)), 0) AS amt,
                GROUP_CONCAT(DISTINCT import_batch) AS batches
         FROM fact_trades WHERE date = ?''',
      variables: [Variable<String>(asOf)],
      readsFrom: {db.factTrades},
    ).get();
    final count = (tradeRows.isEmpty ? 0 : (tradeRows.first.data['c'] as num?)?.toInt()) ?? 0;
    final amount = _d(tradeRows.isEmpty ? 0 : tradeRows.first.data['amt']);
    final batches = (tradeRows.isEmpty ? null : tradeRows.first.data['batches'] as String?) ?? '';
    final sources = <String>{};
    for (final b in batches.split(',')) {
      final t = b.trim();
      if (t.isEmpty) continue;
      final prefix = tradeSourceOf(t);
      sources.add(tradeSourceLabel(prefix));
    }

    // 持仓变化：较上一持仓日的新增 / 清仓
    final current = {for (final h in base.holdings) h.code};
    final previous = base.prevPos.keys.toSet();
    final added = [...current.difference(previous)]..sort();
    final removed = [...previous.difference(current)]..sort();

    // 今日关注
    final watch = <WatchItem>[];
    // 1) 临近买卖阈值：当日涨跌已达到每涨/每跌比例的 70%
    final decRows = await db.customSelect(
      'SELECT code, up_step, down_step FROM fact_decision_daily WHERE date = ?',
      variables: [Variable<String>(asOf)],
      readsFrom: {db.factDecisionDaily},
    ).get();
    final steps = <String, ({double? up, double? down})>{};
    for (final r in decRows) {
      steps[r.read<String>('code')] = (
        up: _dn(r.data['up_step']),
        down: _dn(r.data['down_step']),
      );
    }
    for (final h in base.holdings) {
      final pct = h.todayPct;
      final s = steps[h.code];
      if (pct == null || s == null) continue;
      final up = s.up;
      final down = s.down;
      if (up != null && up.abs() > 1e-9 && pct >= up.abs() * 0.7) {
        watch.add(WatchItem(
          kind: '临近卖出阈值',
          code: h.code,
          name: h.name,
          text: '${h.code} ${h.name} 今日 ${_pct(pct)}，已达每涨比例 ${_pct(up.abs())} 的 70%',
          target: PortfolioTarget.decisionPage,
        ));
      } else if (down != null && down.abs() > 1e-9 && pct <= -down.abs() * 0.7) {
        watch.add(WatchItem(
          kind: '临近买入阈值',
          code: h.code,
          name: h.name,
          text: '${h.code} ${h.name} 今日 ${_pct(pct)}，已达每跌比例 ${_pct(down.abs())} 的 70%',
          target: PortfolioTarget.decisionPage,
        ));
      }
    }
    // 2) 单日异动 |≥5%|
    for (final c in contributions) {
      final pct = c.changePct;
      if (pct == null) continue;
      if (pct.abs() >= 0.05 && watch.length < 8) {
        watch.add(WatchItem(
          kind: '单日异动',
          code: c.code,
          name: c.name,
          text: '${c.code} ${c.name} 今日 ${_pct(pct)}（涨跌额 ${_money(c.delta)}）',
          target: PortfolioTarget.holdingsAll,
        ));
      }
    }
    // 3) 浮亏首次突破 20% / 30%
    for (final h in base.holdings) {
      final p = base.prevPos[h.code];
      final rate = h.pnlRate;
      if (p == null || rate == null || p.cost.abs() < 1e-9) continue;
      final prevRate = (p.mv - p.cost) / p.cost;
      for (final t in const [0.20, 0.30]) {
        if (prevRate > -t && rate <= -t) {
          watch.add(WatchItem(
            kind: '浮亏加深',
            code: h.code,
            name: h.name,
            text: '${h.code} ${h.name} 浮亏首次超过 ${(t * 100).round()}%（现 ${_pct(rate)}）',
            target: PortfolioTarget.holdingsLoss,
          ));
        }
      }
    }
    // 4) 集中度越限 / 数据落后（引用体检结论）
    for (final c in health.checks) {
      if (c.level != PortfolioLevel.alert) continue;
      if (c.key == 'top1') {
        watch.add(WatchItem(kind: '集中度越限', text: c.valueText, target: PortfolioTarget.holdingsAll));
      } else if (c.key == 'freshness') {
        watch.add(WatchItem(kind: '数据落后', text: c.valueText, target: PortfolioTarget.sync));
      }
    }

    return PortfolioChanges(
      asOf: asOf,
      prevDate: base.prevDate,
      todayPnl: base.snapshot.todayPnl,
      todayPct: base.snapshot.todayPct,
      gainers: gainers,
      losers: losers,
      tradeCount: count,
      tradeAmount: amount,
      tradeSources: sources.toList()..sort(),
      addedCodes: added,
      removedCodes: removed,
      watchItems: watch.take(8).toList(),
    );
  }

  // ────────── 健康度 ──────────

  PortfolioHealth _health(
    _PortfolioBase base,
    PortfolioHistory history,
    ({int buy, int sell, int build, int hold, int total}) decisions,
    PortfolioRules rules,
  ) {
    final s = base.snapshot;
    final holdings = base.holdings;
    final checks = <PortfolioCheck>[];

    PortfolioLevel band(double v, double good, double watch) =>
        v <= good ? PortfolioLevel.good : (v <= watch ? PortfolioLevel.watch : PortfolioLevel.alert);

    // 1. 单一集中度
    final top1Code = holdings.isEmpty ? null : holdings.first;
    checks.add(PortfolioCheck(
      key: 'top1',
      title: '单一集中度',
      level: holdings.isEmpty ? PortfolioLevel.missing : band(s.top1Weight, rules.top1Good, rules.top1Watch),
      valueText: holdings.isEmpty
          ? '无持仓'
          : '${_pct(s.top1Weight)}${top1Code == null ? '' : '（${top1Code.code} ${top1Code.name}）'}',
      ruleText: '≤${_pct(rules.top1Good)} 良好 · ≤${_pct(rules.top1Watch)} 留意 · >${_pct(rules.top1Watch)} 预警',
      detail: holdings.isEmpty ? null : '最大一只的市值占全组合的比例；集中度越高，单只波动对整体影响越大。',
      target: PortfolioTarget.holdingsAll,
    ));

    // 2. 前五集中度
    checks.add(PortfolioCheck(
      key: 'top5',
      title: '前五集中度',
      level: holdings.isEmpty ? PortfolioLevel.missing : band(s.top5Weight, rules.top5Good, rules.top5Watch),
      valueText: holdings.isEmpty ? '无持仓' : _pct(s.top5Weight),
      ruleText: '≤${_pct(rules.top5Good)} 良好 · ≤${_pct(rules.top5Watch)} 留意 · >${_pct(rules.top5Watch)} 预警',
      detail: '前五大持仓市值合计占比。',
      target: PortfolioTarget.holdingsAll,
    ));

    // 3. 浮亏深度
    var deepCount = 0;
    var deepValue = 0.0;
    for (final h in holdings) {
      final r = h.pnlRate;
      if (r != null && r < -rules.deepLossRate) {
        deepCount++;
        deepValue += h.marketValue;
      }
    }
    final deepRatio = s.marketValue.abs() < 1e-9 ? 0.0 : deepValue / s.marketValue;
    checks.add(PortfolioCheck(
      key: 'deepLoss',
      title: '浮亏深度',
      level: holdings.isEmpty ? PortfolioLevel.missing : band(deepRatio, rules.deepLossGood, rules.deepLossWatch),
      valueText: holdings.isEmpty ? '无持仓' : '$deepCount 只市值 ${_money(deepValue)}（${_pct(deepRatio)}）',
      ruleText:
          '浮亏 >${_pct(rules.deepLossRate)} 的市值占比：≤${_pct(rules.deepLossGood)} 良好 · ≤${_pct(rules.deepLossWatch)} 留意 · >${_pct(rules.deepLossWatch)} 预警',
      detail: '深亏仓位占用的资金越重，越难靠网格小步摊薄回本。',
      target: PortfolioTarget.holdingsLoss,
    ));

    // 4. 亏损面
    var lossCount = 0;
    for (final h in holdings) {
      final r = h.pnlRate;
      if (r != null && r < 0) lossCount++;
    }
    final breadth = holdings.isEmpty ? 0.0 : lossCount / holdings.length;
    checks.add(PortfolioCheck(
      key: 'lossBreadth',
      title: '亏损面',
      level: holdings.isEmpty ? PortfolioLevel.missing : band(breadth, rules.lossBreadthGood, rules.lossBreadthWatch),
      valueText: holdings.isEmpty ? '无持仓' : '$lossCount / ${holdings.length} 只浮亏（${_pct(breadth)}）',
      ruleText: '浮亏只数占比：≤${_pct(rules.lossBreadthGood)} 良好 · ≤${_pct(rules.lossBreadthWatch)} 留意 · >${_pct(rules.lossBreadthWatch)} 预警',
      detail: '面广说明整体处在浮亏区间，而不是个别标的走坏。',
      target: PortfolioTarget.holdingsLoss,
    ));

    // 5. 组合回撤（资金流调整）
    final dd = history.currentDrawdown;
    checks.add(PortfolioCheck(
      key: 'drawdown',
      title: '组合回撤',
      level: dd == null ? PortfolioLevel.missing : band(dd, rules.drawdownGood, rules.drawdownWatch),
      valueText: dd == null
          ? '暂无历史数据'
          : '${_pct(dd)}（高点 ${history.peakDate ?? '—'}）',
      ruleText: '≤${_pct(rules.drawdownGood)} 良好 · ≤${_pct(rules.drawdownWatch)} 留意 · >${_pct(rules.drawdownWatch)} 预警',
      detail: history.maxDrawdown == null
          ? '按资金流调整后的收益指数计算（剔除买卖资金进出）。'
          : '按资金流调整后的收益指数计算；区间最大回撤 ${_pct(history.maxDrawdown)}'
              '${history.maxDrawdownDate == null ? '' : '（${history.maxDrawdownDate}）'}。',
      target: PortfolioTarget.none,
    ));

    // 6. 数据新鲜度
    final unpriced = s.unpricedCount;
    final stale = s.staleTradingDays;
    final freshLevel = s.calendarLatest == null
        ? PortfolioLevel.missing
        : (unpriced > 0
            ? PortfolioLevel.alert
            : (stale <= rules.freshnessWatchDays
                ? (stale == 0 ? PortfolioLevel.good : PortfolioLevel.watch)
                : (stale <= rules.freshnessAlertDays ? PortfolioLevel.watch : PortfolioLevel.alert)));
    checks.add(PortfolioCheck(
      key: 'freshness',
      title: '数据新鲜度',
      level: freshLevel,
      valueText: s.calendarLatest == null
          ? '无交易日历'
          : (stale == 0
              ? '已同步到 ${s.asOf}'
              : '落后 $stale 个交易日（数据 ${s.asOf} · 日历 ${s.calendarLatest}）')
          + (unpriced > 0 ? ' · $unpriced 只缺行情' : ''),
      ruleText: '同步为良好 · 落后 ≤${rules.freshnessWatchDays} 个交易日留意 · ≥${rules.freshnessAlertDays} 个交易日或存在缺行情预警',
      detail: '数据日早于最新交易日时，今日盈亏与决策都可能是旧的。',
      target: PortfolioTarget.sync,
    ));

    // 7. 指数 / 估值关联覆盖
    var linked = 0;
    for (final h in holdings) {
      if (h.indexName.isNotEmpty) linked++;
    }
    final coverage = holdings.isEmpty ? 0.0 : linked / holdings.length;
    checks.add(PortfolioCheck(
      key: 'indexCoverage',
      title: '指数关联覆盖',
      level: holdings.isEmpty
          ? PortfolioLevel.missing
          : (coverage >= rules.indexCoverageGood
              ? PortfolioLevel.good
              : (coverage > 0 ? PortfolioLevel.watch : PortfolioLevel.alert)),
      valueText: holdings.isEmpty ? '无持仓' : '$linked / ${holdings.length} 只已绑定指数',
      ruleText: '≥${_pct(rules.indexCoverageGood)} 良好 · >0 留意 · 0 预警（数据待补）',
      detail: linked == 0
          ? '数据待补：还没有给持仓绑定对应指数与参考比例，估值相关的健康项与决策修正暂时用不上。'
          : '绑定后可按指数看分布，并用估值分位修正决策。',
      target: PortfolioTarget.indexLink,
    ));

    // 8. 估值分位（低估比例 V 的持仓市值加权；分母为全部持仓）
    var valued = 0;
    var valuedMv = 0.0;
    var vWeighted = 0.0;
    var vSum = 0.0;
    for (final h in holdings) {
      if (h.indexName.isEmpty) continue;
      final v = base.valuations[h.indexName];
      if (v == null) continue;
      valued++;
      valuedMv += h.marketValue;
      vWeighted += v * h.marketValue;
      vSum += v;
    }
    final weightedV = valued == 0 ? null : (valuedMv.abs() < 1e-9 ? vSum / valued : vWeighted / valuedMv);
    checks.add(PortfolioCheck(
      key: 'valuation',
      title: '估值分位',
      level: holdings.isEmpty || weightedV == null
          ? PortfolioLevel.missing
          : (weightedV >= rules.valuationGood
              ? PortfolioLevel.good
              : (weightedV >= rules.valuationWatch ? PortfolioLevel.watch : PortfolioLevel.alert)),
      valueText: holdings.isEmpty
          ? '无持仓'
          : (weightedV == null
              ? '已绑定 $linked 只，其中 0 只有估值记录'
              : 'V ${weightedV.toStringAsFixed(2)}（$valued/${holdings.length} 只有估值）'),
      ruleText: '加权 V ≥ ${rules.valuationGood.toStringAsFixed(2)} 良好（低估） · '
          '≥ ${rules.valuationWatch.toStringAsFixed(2)} 留意（合理） · '
          '< ${rules.valuationWatch.toStringAsFixed(2)} 预警（偏高）',
      detail: weightedV == null
          ? (linked == 0
              ? '数据待补：还没有给持仓绑定对应指数；在「指数关联」批量补齐后，录入指数估值即可汇总估值分位。'
              : '数据待补：已绑定指数的持仓还没有估值记录；到「数据管理 → 手工录入股指估值」录入后即可计算估值分位。')
          : '低估比例 V 越高越低估（0–1）：取每个指数最近一次录入的估值，按持仓市值加权；只统计已绑定指数且有估值的持仓。',
      target: PortfolioTarget.dataPage,
    ));

    // 9. 网格行动信号（汇总，非红黄绿）
    checks.add(PortfolioCheck(
      key: 'actionSignal',
      title: '网格行动信号',
      level: decisions.total == 0 ? PortfolioLevel.missing : PortfolioLevel.info,
      valueText: decisions.total == 0
          ? '最新交易日还没有决策'
          : '可买 ${decisions.buy} · 可卖 ${decisions.sell} · 建底仓 ${decisions.build} · 持有/暂无 ${decisions.hold}',
      ruleText: '汇总最新决策日的委托信号（${decisions.total} 只），不是买卖建议',
      detail: '具体数量与参考价到决策台看。',
      target: PortfolioTarget.decisionPage,
    ));

    // 10. 目标偏离（仅当至少配置了一个目标占比且组合有持仓时出现，v0.9.2）
    final tagAllocations = base.allocation.tags;
    final targetTags = [for (final t in tagAllocations) if (t.targetPct != null) t];
    if (base.taxonomy.hasTargets && holdings.isNotEmpty && targetTags.isNotEmpty) {
      final worstLevel = worstTargetLevel(targetTags);
      // 最差等级里 |偏离| 最大的那条（同级按名称）；用于 valueText / 建议文案。
      TagAllocation worstTag = targetTags.first;
      for (final t in targetTags) {
        if (t.level.severity > worstTag.level.severity ||
            (t.level.severity == worstTag.level.severity &&
                (t.deviationPp?.abs() ?? 0) > (worstTag.deviationPp?.abs() ?? 0))) {
          worstTag = t;
        }
      }
      final detailLines = [
        for (final t in targetTags)
          '${t.name} · 实际 ${t.actualPct.toStringAsFixed(1)}% / 目标 ${t.targetPct!.toStringAsFixed(1)}% / '
              '${t.deviationText} / ${t.level.label}',
      ];
      checks.add(PortfolioCheck(
        key: 'targets',
        title: '目标偏离',
        level: _portfolioLevelOf(worstLevel),
        valueText: '最差：${worstTag.name} ${worstTag.deviationText}',
        ruleText: '偏离 ≤±容差 良好 · ≤±2×容差 留意 · >±2×容差 预警（每标签容差见明细）',
        detail: detailLines.join('\n'),
        target: PortfolioTarget.taxonomy,
      ));
    }

    final suggestions = _suggestions(checks, s, dd, holdings.length, deepCount, lossCount, linked, weightedV, valued);
    // 目标偏离建议（仅预警 / 留意时产生），追加到末尾，不截断既有顺序。
    if (base.taxonomy.hasTargets && holdings.isNotEmpty && targetTags.isNotEmpty) {
      final worstLevel = worstTargetLevel(targetTags);
      if (worstLevel == TargetDeviationLevel.alert || worstLevel == TargetDeviationLevel.watch) {
        final over = [
          for (final t in targetTags)
            if (t.count > 0 && (t.deviationPp ?? 0) > 0) '${t.name} 超配 +${(t.deviationPp ?? 0).abs().toStringAsFixed(1)} 个百分点',
        ];
        final under = [
          for (final t in targetTags)
            if (t.count == 0) '${t.name} 当前无持仓'
            else if ((t.deviationPp ?? 0) < 0) '${t.name} 低配 −${(t.deviationPp ?? 0).abs().toStringAsFixed(1)} 个百分点',
        ];
        final parts = [...over, ...under];
        suggestions.add(PortfolioSuggestion(
          text: '查看目标偏离（${parts.join(' / ')}）',
          target: PortfolioTarget.taxonomy,
        ));
      }
    }

    return PortfolioHealth(checks: checks, suggestions: suggestions);
  }

  /// 偏离等级 → 健康度等级（同名映射）。
  static PortfolioLevel _portfolioLevelOf(TargetDeviationLevel level) => switch (level) {
        TargetDeviationLevel.alert => PortfolioLevel.alert,
        TargetDeviationLevel.watch => PortfolioLevel.watch,
        TargetDeviationLevel.good => PortfolioLevel.good,
        TargetDeviationLevel.missing => PortfolioLevel.missing,
      };

  List<PortfolioSuggestion> _suggestions(
    List<PortfolioCheck> checks,
    PortfolioSnapshot s,
    double? drawdown,
    int holdingsCount,
    int deepCount,
    int lossCount,
    int linked,
    double? weightedV,
    int valuedCount,
  ) {
    final problem = [for (final c in checks) if (c.level.isProblem) c]..sort((a, b) => a.level.rank.compareTo(b.level.rank));
    final out = <PortfolioSuggestion>[];
    for (final c in problem) {
      if (out.length >= 3) break;
      final text = switch (c.key) {
        'freshness' => '数据落后 ${s.staleTradingDays} 个交易日（${s.asOf}），去同步行情并重算',
        'indexCoverage' => '指数关联 $linked/$holdingsCount 只未绑定，去批量补齐指数与参考比例',
        'valuation' =>
          '估值加权 V=${weightedV?.toStringAsFixed(2) ?? '—'} 偏高（$valuedCount/$holdingsCount 只有估值），去核对或补录估值',
        'deepLoss' => '$deepCount 只持仓浮亏超过 20%，查看清单',
        'lossBreadth' => '$lossCount/$holdingsCount 只持仓处于浮亏，查看全部持仓',
        'top1' => '最大单一持仓 ${_pct(s.top1Weight)}，查看权重分布',
        'top5' => '前五持仓合计 ${_pct(s.top5Weight)}，查看权重分布',
        'drawdown' => '组合回撤 ${_pct(drawdown)}，看走势确认位置',
        _ => null,
      };
      if (text == null) continue;
      out.add(PortfolioSuggestion(text: text, target: c.target));
    }
    return out;
  }

  // ────────── 空态 ──────────

  PortfolioSnapshot _emptySnapshot() => const PortfolioSnapshot(
        asOf: null,
        prevDate: null,
        calendarLatest: null,
        staleTradingDays: 0,
        marketValue: 0,
        investCost: 0,
        holdingsCount: 0,
        stockCount: 0,
        fundCount: 0,
        otherCount: 0,
        top1Weight: 0,
        top5Weight: 0,
        top10Weight: 0,
        hhi: 0,
        todayPnl: null,
        todayPct: null,
        cumulativeNetInvest: null,
        cumulativeTotalPnl: null,
        firstTradeDate: null,
        unpricedCount: 0,
      );

  PortfolioAllocation _emptyAllocation() => const PortfolioAllocation(
        total: 0,
        types: [],
        topSlices: [],
        topLimit: 15,
        restSlices: [],
        restCount: 0,
        restValue: 0,
        buckets: [],
        accounts: [],
        indexes: [],
        unclassifiedCount: 0,
        unclassifiedValue: 0,
      );

  PortfolioHealth _emptyHealth() {
    final s = _emptySnapshot();
    return _health(
      _PortfolioBase(
        asOf: '',
        prevDate: null,
        snapshot: s,
        holdings: const [],
        allocation: _emptyAllocation(),
        quotes: const {},
        prevPos: const {},
        dayFlow: 0,
        prevMarketValue: null,
        valuations: const {},
      ),
      PortfolioHistory.empty,
      (buy: 0, sell: 0, build: 0, hold: 0, total: 0),
      _rules,
    );
  }

  PortfolioChanges _emptyChanges() => const PortfolioChanges(
        asOf: null,
        prevDate: null,
        todayPnl: null,
        todayPct: null,
        gainers: [],
        losers: [],
        tradeCount: 0,
        tradeAmount: 0,
        tradeSources: [],
        addedCodes: [],
        removedCodes: [],
        watchItems: [],
      );

  // ────────── 小工具 ──────────

  static String _pct(double? v) => v == null ? '—' : '${(v * 100).toStringAsFixed(1)}%';

  static String _money(double v) {
    final neg = v < 0;
    final s = v.abs().toStringAsFixed(2);
    final parts = s.split('.');
    final intPart = parts[0];
    final b = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) b.write(',');
      b.write(intPart[i]);
    }
    return '${neg ? '-' : ''}¥$b.${parts[1]}';
  }
}

class _PortfolioBase {
  const _PortfolioBase({
    required this.asOf,
    required this.prevDate,
    required this.snapshot,
    required this.holdings,
    required this.allocation,
    required this.quotes,
    required this.prevPos,
    required this.dayFlow,
    required this.prevMarketValue,
    this.valuations = const {},
    this.taxonomy = const TaxonomySettings(),
  });

  final String asOf;
  final String? prevDate;
  final PortfolioSnapshot snapshot;
  final List<HoldingRow> holdings;
  final PortfolioAllocation allocation;
  final Map<String, ({double? changePct, double? close, double? prevClose})> quotes;
  final Map<String, ({double mv, double cost})> prevPos;
  final double dayFlow;
  final double? prevMarketValue;

  /// 指数名 → 最新低估比例 V（见 [_PortfolioQueries._latestValuations]）。
  final Map<String, double> valuations;

  /// 分类与目标设置（v0.9.2，来自 `app_meta['portfolio.taxonomy']`；缺失 / 损坏回落空设置）。
  final TaxonomySettings taxonomy;
}

class _TypeAcc {
  int count = 0;
  double mv = 0;
  double cost = 0;
}

class _IndexAcc {
  int count = 0;
  double mv = 0;
}
