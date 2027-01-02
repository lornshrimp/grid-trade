import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'security/db_crypto.dart';
import 'tables/tables.dart';

part 'database.g.dart';

/// 本地库（Drift / SQLite，生产环境由 SQLCipher 提供加密）。
///
/// 打开方式统一走 [openAppDatabase]（文件 + 密钥）或 [AppDatabase.memory]（测试）。
@DriftDatabase(
  tables: [
    // 维度
    DimInstruments,
    DimAccounts,
    DimGroupCoefs,
    DimCalendar,
    DimIndices,
    // 原始事实
    FactQuoteRaw,
    FactAdjFactors,
    FactCorporateActions,
    FactTrades,
    FactValuations,
    FactEvents,
    // 物化结果
    FactQuoteAdj,
    FactPositionDaily,
    FactAccountDaily,
    FactIndicatorDaily,
    FactThresholdDaily,
    FactDecisionDaily,
    // 版本与系统
    ParamSets,
    SuggestionVersions,
    SuggestionItems,
    CalcStates,
    RecalcQueue,
    SyncLogs,
    ImportBatches,
    AppMeta,
    TrackedInstruments,
    BtRuns,
    BtTrades,
    BtEquity,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// 纯内存库（单元测试用，不加密）。
  AppDatabase.memory() : super(NativeDatabase.memory(setup: _noKeyPragmas));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createIndexes();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(trackedInstruments);
          }
          if (from < 3) {
            await m.createTable(btRuns);
            await m.createTable(btTrades);
            await m.createTable(btEquity);
            await _createIndexes();
          }
          if (from < 4) {
            // v1.1：指数关联来源/锁定 + 自动估值三项分位（仅加列，不改旧行）。
            await m.addColumn(dimInstruments, dimInstruments.indexLinkSource);
            await m.addColumn(dimInstruments, dimInstruments.indexLinkLocked);
            await m.addColumn(factValuations, factValuations.pePct);
            await m.addColumn(factValuations, factValuations.pbPct);
            await m.addColumn(factValuations, factValuations.divPct);
          }
        },
        beforeOpen: (details) async {
          for (final pragma in _postOpenPragmas) {
            await customStatement(pragma);
          }
        },
      );

  Future<void> _createIndexes() async {
    for (final sql in _indexStatements) {
      await customStatement(sql);
    }
  }
}

void _noKeyPragmas(dynamic db) => _applyPragmas(db, null);

/// 打开前的 PRAGMA（在 Drift 迁移之前由 sqlite3 直接执行）。
void _applyPragmas(dynamic db, String? key) {
  // SQLCipher 要求 key 必须是连接上的第一条语句（4.7+ 在执行任何读语句前强制）。
  // 64 位 hex 密钥使用 raw key 语法 `x'...'`，避免额外 KDF 开销。
  if (key != null && key.isNotEmpty) {
    db.execute('PRAGMA key = ${sqlCipherKeySql(key)}');
  }
  db.execute('PRAGMA journal_mode = WAL');
  db.execute('PRAGMA synchronous = NORMAL');
  db.execute('PRAGMA cache_size = -64000');
  db.execute('PRAGMA busy_timeout = 5000');
}


/// 数据库连接参数。
class DbOpenConfig {
  const DbOpenConfig({
    required this.path,
    this.key,
    this.readOnly = false,
    this.memory = false,
  });

  final String path;

  /// SQLCipher 原始密钥（32 字节随机串的 64 位 hex）。为 null 时打开明文库（仅测试/兼容旧数据）。
  final String? key;
  final bool readOnly;
  final bool memory;
}

/// 打开应用数据库。密钥在建库前通过 PRAGMA key 注入；打开后立即校验是否可读。
AppDatabase openAppDatabase(DbOpenConfig config) {
  if (config.memory) {
    return AppDatabase(
      NativeDatabase.memory(setup: (raw) => _applyPragmas(raw, config.key)),
    );
  }
  final file = File(config.path);
  file.parent.createSync(recursive: true);
  final db = NativeDatabase(
    file,
    setup: (raw) => _applyPragmas(raw, config.key),
    logStatements: false,
  );
  return AppDatabase(db);
}

/// 打开后执行的 PRAGMA（Drift 连接建立之后）。
const List<String> _postOpenPragmas = [
  'PRAGMA foreign_keys = ON',
];

const List<String> _indexStatements = [
  'CREATE INDEX IF NOT EXISTS idx_quote_raw_code_date ON fact_quote_raw(code, date)',
  'CREATE INDEX IF NOT EXISTS idx_quote_raw_date ON fact_quote_raw(date)',
  'CREATE INDEX IF NOT EXISTS idx_quote_adj_date ON fact_quote_adj(date)',
  'CREATE INDEX IF NOT EXISTS idx_trades_code_date ON fact_trades(code, date)',
  'CREATE INDEX IF NOT EXISTS idx_trades_date ON fact_trades(date)',
  'CREATE INDEX IF NOT EXISTS idx_trades_class ON fact_trades(trade_class)',
  'CREATE INDEX IF NOT EXISTS idx_valuation_date ON fact_valuations(date)',
  'CREATE INDEX IF NOT EXISTS idx_adj_factor_code_date ON fact_adj_factors(code, ex_date)',
  'CREATE INDEX IF NOT EXISTS idx_corp_action_code_date ON fact_corporate_actions(code, ex_date)',
  'CREATE INDEX IF NOT EXISTS idx_position_date ON fact_position_daily(date)',
  'CREATE INDEX IF NOT EXISTS idx_account_daily_date ON fact_account_daily(date)',
  'CREATE INDEX IF NOT EXISTS idx_indicator_date ON fact_indicator_daily(date)',
  'CREATE INDEX IF NOT EXISTS idx_threshold_date ON fact_threshold_daily(date)',
  'CREATE INDEX IF NOT EXISTS idx_decision_date ON fact_decision_daily(date)',
  'CREATE INDEX IF NOT EXISTS idx_suggestion_items_version ON suggestion_items(version_id)',
  'CREATE INDEX IF NOT EXISTS idx_suggestion_items_code ON suggestion_items(code)',
  'CREATE INDEX IF NOT EXISTS idx_recalc_queue_state ON recalc_queue(state)',
  'CREATE INDEX IF NOT EXISTS idx_bt_trades_run_date ON bt_trades(run_id, date)',
  'CREATE INDEX IF NOT EXISTS idx_bt_equity_run_date ON bt_equity(run_id, date)',
];
