// 「忽略的证券代码」——唯一的一份排除清单（数据管理 → 自动同步交易流水的设置里那一栏）。
//
// v1.0.6 口径：忽略 = 导入交易流水时整行忽略、不入库。
//  - 导入阶段（Excel / 交割单 / 列映射 / 历史迁移，统一走 ImportService.importTrades）命中忽略清单的行直接跳过，
//    不写 fact_trades、不建 dim_accounts，也不产生账本 / 指标 / 决策 / 行情；
//  - 已经在库里的忽略代码（历史上导入过、后来才加进忽略清单），由 [IgnoredCodesService.purge] 从库里清掉：
//    交易流水、账户维度、持仓/账户日级账本、指标/阈值/决策、行情与复权因子、公司行为、待重算队列一并删除；
//    dim_instruments（品种目录）保留，tracked_instruments（手动添加）保留——手动添加仍可在追踪页照常取行情，
//    但不会再把它在忽略清单期间的流水导回来；
//  - 清理后该标的自然不在组合持仓、市值、复盘看板、决策台、追踪范围里，也不再取行情；
//  - 清理不改表结构，也不触碰其它账户的账本行（账本按账户独立，其余行仍然有效）。
//
// 存储复用 `app_meta.trade_autosync.settings`（见 TradeAutoSyncSettings），不改表结构。

import 'package:drift/drift.dart';

import '../database.dart';
import '../importers/trade_auto_sync.dart';

/// 按忽略清单清理库内残留数据的结果（面向界面提示与测试断言）。
class IgnoredPurgeResult {
  const IgnoredPurgeResult({
    this.codes = const {},
    this.trades = 0,
    this.accounts = 0,
    this.positions = 0,
    this.accountDays = 0,
    this.quotes = 0,
  });

  /// 真的被清掉数据的代码（大写、排序）。
  final Set<String> codes;

  /// 删掉的交易流水笔数。
  final int trades;

  /// 删掉的账户维度行（dim_accounts，每个 投资人×券商×代码 一行）。
  final int accounts;

  /// 删掉的持仓日志行（fact_position_daily）。
  final int positions;

  /// 删掉的账户日级行（fact_account_daily）。
  final int accountDays;

  /// 删掉的行情行（fact_quote_raw + fact_quote_adj）。
  final int quotes;

  static const empty = IgnoredPurgeResult();

  bool get changed => trades > 0 || accounts > 0 || positions > 0 || accountDays > 0 || quotes > 0;

  /// 面向用户的一句话摘要（没有变化时为空串）。
  String get summary {
    if (!changed) return '';
    final parts = <String>[
      if (trades > 0) '交易流水 $trades 笔',
      if (accounts > 0) '账户 $accounts 个',
      if (positions + accountDays > 0) '账本 ${positions + accountDays} 行',
      if (quotes > 0) '行情 $quotes 行',
    ];
    return '已按忽略清单从库里清除 ${codes.join('、')}：${parts.join('、')}';
  }
}

class IgnoredCodesService {
  IgnoredCodesService(this.db);

  final AppDatabase db;

  /// 忽略清单（大写）。从未保存过设置 → 用默认值（`949999`）。
  Future<Set<String>> codes() async {
    final s = await TradeAutoSyncService(db).loadSettings(const TradeAutoSyncSettings());
    return {for (final c in s.excludedCodes) if (c.trim().isNotEmpty) c.trim().toUpperCase()};
  }

  /// 按忽略清单清理库里已经存在的数据（[only] 为空 = 整份忽略清单；保存设置时传「新增忽略」的代码即可）。
  ///
  /// 删除范围：`dim_accounts`（该代码的账户）→ 这些账户的 `fact_position_daily` / `fact_account_daily` →
  /// `fact_trades` → `fact_indicator_daily` / `fact_threshold_daily` / `fact_decision_daily` →
  /// `fact_quote_raw` / `fact_quote_adj` / `fact_adj_factors` / `fact_corporate_actions` → `recalc_queue`。
  /// 保留：`dim_instruments`（品种目录）、`tracked_instruments`（手动添加）、历史建议版本 `suggestion_items`。
  /// 全部在一个事务里完成；没有命中任何数据时什么都不写、返回 [IgnoredPurgeResult.empty]。
  Future<IgnoredPurgeResult> purge({Set<String>? only}) async {
    final target = only == null
        ? await codes()
        : {
            for (final c in only)
              if (c.trim().isNotEmpty) c.trim().toUpperCase(),
          };
    if (target.isEmpty) return IgnoredPurgeResult.empty;
    final list = target.toList()..sort();
    final ph = List.filled(list.length, '?').join(', ');
    final vars = [for (final c in list) Variable<String>(c)];

    Future<List<QueryRow>> q(String sql, [List<Variable> v = const []]) => db.customSelect(sql, variables: v).get();

    // 先盘点命中了哪些代码 / 行数（只读），再决定是否需要写
    final tradeRows = await q(
      'SELECT UPPER(code) AS c, COUNT(*) AS n FROM fact_trades WHERE UPPER(code) IN ($ph) GROUP BY UPPER(code)',
      vars,
    );
    final accRows = await q(
      'SELECT id, UPPER(code) AS c FROM dim_accounts WHERE UPPER(code) IN ($ph)',
      vars,
    );
    final quoteRows = await q(
      'SELECT c, COUNT(*) AS n FROM ('
      'SELECT UPPER(code) AS c FROM fact_quote_raw WHERE UPPER(code) IN ($ph) '
      'UNION ALL SELECT UPPER(code) AS c FROM fact_quote_adj WHERE UPPER(code) IN ($ph)'
      ') GROUP BY c',
      [...vars, ...vars],
    );
    final codeSet = <String>{
      for (final r in tradeRows) r.read<String>('c'),
      for (final r in accRows) r.read<String>('c'),
      for (final r in quoteRows) r.read<String>('c'),
    };
    final tradeCount = tradeRows.fold<int>(0, (a, r) => a + (r.data['n'] as num).toInt());
    final quoteCount = quoteRows.fold<int>(0, (a, r) => a + (r.data['n'] as num).toInt());
    final accIds = [for (final r in accRows) r.read<int>('id')];
    final phAcc = accIds.isEmpty ? '' : List.filled(accIds.length, '?').join(', ');
    final accVars = [for (final id in accIds) Variable<int>(id)];
    final posRows = accIds.isEmpty
        ? const <QueryRow>[]
        : await q('SELECT COUNT(*) AS n FROM fact_position_daily WHERE account_id IN ($phAcc)', accVars);
    final dayRows = accIds.isEmpty
        ? const <QueryRow>[]
        : await q('SELECT COUNT(*) AS n FROM fact_account_daily WHERE account_id IN ($phAcc)', accVars);
    final posCount = posRows.isEmpty ? 0 : (posRows.first.data['n'] as num).toInt();
    final dayCount = dayRows.isEmpty ? 0 : (dayRows.first.data['n'] as num).toInt();

    if (codeSet.isEmpty && posCount == 0 && dayCount == 0) return IgnoredPurgeResult.empty;

    // customStatement 的参数是原始值（customSelect 才用 Variable 包装）
    final rawVars = <Object?>[...list];
    final rawAccIds = <Object?>[...accIds];
    await db.transaction(() async {
      if (accIds.isNotEmpty) {
        await db.customStatement('DELETE FROM fact_position_daily WHERE account_id IN ($phAcc)', rawAccIds);
        await db.customStatement('DELETE FROM fact_account_daily WHERE account_id IN ($phAcc)', rawAccIds);
      }
      await db.customStatement('DELETE FROM dim_accounts WHERE UPPER(code) IN ($ph)', rawVars);
      await db.customStatement('DELETE FROM fact_trades WHERE UPPER(code) IN ($ph)', rawVars);
      for (final table in const [
        'fact_indicator_daily',
        'fact_threshold_daily',
        'fact_decision_daily',
        'fact_quote_raw',
        'fact_quote_adj',
        'fact_adj_factors',
        'fact_corporate_actions',
      ]) {
        await db.customStatement('DELETE FROM $table WHERE UPPER(code) IN ($ph)', rawVars);
      }
      // 待重算队列里点名这些代码的任务已无意义（scope = 'all' 的全量任务保留）
      await db.customStatement('DELETE FROM recalc_queue WHERE UPPER(scope) IN ($ph)', rawVars);
    });

    return IgnoredPurgeResult(
      codes: codeSet,
      trades: tradeCount,
      accounts: accRows.length,
      positions: posCount,
      accountDays: dayCount,
      quotes: quoteCount,
    );
  }
}
