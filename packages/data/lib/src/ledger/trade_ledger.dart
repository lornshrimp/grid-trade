// 交易流水的来源派生与只读列表（v0.7 记录成交一笔；v0.8 增交割单来源）。
//
// 来源判断只看 `import_batch` 前缀：
//  - `manual-…` → 手工录入（v0.7 应用内记一笔）
//  - `jt-…`     → 交割单自动同步（v0.8 监视 交割单 文件夹）
//  - `tr-…`     → Excel 导入（v0.5 起的交易流水导入 / 自动同步 Excel 变动）
//  - 其它/空    → 历史迁移（旧版 PBIX 迁移或更早的批次）
// 不改表结构：来源是派生列，不落库。

import 'package:drift/drift.dart';

import '../database.dart';

/// 流水来源。
enum TradeSource { manual, excel, broker, migrated }

/// 手工录入批次 id 前缀（与 [ImportService.addManualTrade] 一致）。
const String kManualBatchPrefix = 'manual-';

/// Excel 导入批次 id 前缀（与 [ImportService.importTrades] 默认保持一致）。
const String kImportBatchPrefix = 'tr-';

/// 交割单自动同步批次 id 前缀（v0.8；[TradeAutoSyncService] 使用）。
const String kBrokerBatchPrefix = 'jt-';

/// 按批次 id 前缀判断流水来源。
TradeSource tradeSourceOf(String? importBatch) {
  final b = (importBatch ?? '').trim();
  if (b.startsWith(kManualBatchPrefix)) return TradeSource.manual;
  if (b.startsWith(kBrokerBatchPrefix)) return TradeSource.broker;
  if (b.startsWith(kImportBatchPrefix)) return TradeSource.excel;
  return TradeSource.migrated;
}

/// 来源中文名（流水列表「来源」列）。
String tradeSourceLabel(TradeSource s) => switch (s) {
      TradeSource.manual => '手工录入',
      TradeSource.excel => 'Excel 导入',
      TradeSource.broker => '交割单',
      TradeSource.migrated => '历史迁移',
    };

/// 流水列表的一行（含派生来源）。
class TradeRowView {
  TradeRowView(this.trade) : source = tradeSourceOf(trade.importBatch);

  final FactTrade trade;
  final TradeSource source;

  String get sourceLabel => tradeSourceLabel(source);

  /// 只有手工录入的记录允许在界面里删除（Excel / 交割单记录应修源文件后重新导入）。
  bool get deletable => source == TradeSource.manual;
}

/// 语义查重命中的候选记录（数量 ±0.001、金额差 < 1 元）。
class DuplicateTrade {
  DuplicateTrade(this.trade) : source = tradeSourceOf(trade.importBatch);

  final FactTrade trade;
  final TradeSource source;

  /// 面向用户的来源描述：`Excel 导入 第 N 行` / `手工录入 2026-12-26` / `交割单 2026-12-23` / `历史迁移`。
  String get describe {
    switch (source) {
      case TradeSource.manual:
        return '手工录入 ${trade.date}';
      case TradeSource.excel:
        final row = trade.sourceRow;
        return row == null ? 'Excel 导入' : 'Excel 导入 第 $row 行';
      case TradeSource.broker:
        return '交割单 ${trade.date}';
      case TradeSource.migrated:
        return '历史迁移';
    }
  }
}

/// 交易流水只读查询（列表、来源筛选与计数、某代码最近一条流水）。
class TradeLedgerQueries {
  TradeLedgerQueries(this.db);

  final AppDatabase db;

  /// 最近的流水（按日期倒序，同日按写入顺序倒序）；[source] 非空时只返回该来源。
  /// [code]（v1.0 需求 7.2）非空时只返回该代码（去空格转大写）的流水；
  /// [date]（v1.0 需求 7.3 组合页「今日成交」直达）非空时只返回该日期的流水。
  Future<List<TradeRowView>> recent({TradeSource? source, String? code, String? date, int limit = 200}) async {
    final c = code?.trim().toUpperCase();
    final d = date?.trim();
    final q = db.select(db.factTrades)
      ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]);
    if (c != null && c.isNotEmpty) q.where((t) => t.code.equals(c));
    if (d != null && d.isNotEmpty) q.where((t) => t.date.equals(d));
    final all = await q.get();
    final out = <TradeRowView>[];
    for (final t in all) {
      final v = TradeRowView(t);
      if (source != null && v.source != source) continue;
      out.add(v);
      if (out.length >= limit) break;
    }
    return out;
  }

  /// 各来源的流水条数（筛选条上的计数）。
  Future<Map<TradeSource, int>> sourceCounts() async {
    final rows = await db.customSelect(
      "SELECT CASE WHEN import_batch LIKE 'manual-%' THEN 'manual' "
      "WHEN import_batch LIKE 'jt-%' THEN 'broker' "
      "WHEN import_batch LIKE 'tr-%' THEN 'excel' ELSE 'migrated' END AS src, COUNT(*) AS c "
      'FROM fact_trades GROUP BY src',
      readsFrom: {db.factTrades},
    ).get();
    final out = {for (final s in TradeSource.values) s: 0};
    for (final r in rows) {
      final s = switch (r.read<String>('src')) {
        'manual' => TradeSource.manual,
        'excel' => TradeSource.excel,
        'broker' => TradeSource.broker,
        _ => TradeSource.migrated,
      };
      out[s] = r.read<int>('c');
    }
    return out;
  }

  /// 某代码最近一条流水（记账表单的持有人 / 渠道默认值来源）。
  Future<FactTrade?> latestOfCode(String code) async {
    final rows = await (db.select(db.factTrades)
          ..where((t) => t.code.equals(code.trim().toUpperCase()))
          ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : rows.first;
  }
}