/// 盘后网格 · 本地数据层（M1：Drift 表、SQLCipher 接入、行情适配器、Excel / PBIX 迁移导入）。
library;

export 'src/backtest/backtest_repository.dart';
export 'src/backtest/backtest_service.dart';
export 'src/backup/backup_service.dart';
export 'src/brief/brief_queries.dart';
export 'src/calc/auto_index_link_service.dart';
export 'src/calc/calc_pipeline.dart';
export 'src/calc/calc_queries.dart';
export 'src/calc/grid_history.dart';
export 'src/calc/instrument_catalog.dart';
export 'src/calc/link_providers.dart';
export 'src/calc/ignored_codes.dart';
export 'src/calc/suggestion_service.dart';
export 'src/calc/tracking_service.dart';
export 'src/database.dart';
export 'src/export/export_service.dart';
export 'src/health/health_queries.dart';
export 'src/import_service.dart';
export 'src/importers/broker_statement.dart';
export 'src/importers/csv_reader.dart' show parseCsv;
export 'src/importers/excel_importers.dart';
export 'src/importers/mapping_store.dart';
export 'src/importers/trade_auto_sync.dart';
export 'src/importers/trade_mapping.dart';
export 'src/importers/trade_template.dart';
export 'src/importers/xlsx_reader.dart'
    show XlsxWorkbook, excelSerialToDate, normalizeDateText, fnv1a64Hex;
export 'src/job_cancel.dart';
export 'src/ledger/trade_ledger.dart';
export 'src/market/eastmoney_provider.dart';
export 'src/market/http_retry.dart';
export 'src/market/market_fallback.dart';
export 'src/market/market_models.dart';
export 'src/market/market_sync.dart';
export 'src/market/tencent_provider.dart';
export 'src/migration_service.dart';
export 'src/portfolio/cash.dart'
    show
        CashKind,
        CashItem,
        CashSettings,
        CashService,
        makeCashId,
        kCashSettingsVersion,
        kCashMaxItems,
        kCashLabelMaxLength,
        kCashNoteMaxLength,
        kCashAmountMax;
export 'src/portfolio/freshness.dart';
export 'src/portfolio/pnl_audit.dart';
export 'src/portfolio/taxonomy.dart'
    show
        TaxonomyTag,
        TaxonomySettings,
        TargetDeviationLevel,
        TargetDeviationLevelX,
        TagAllocation,
        TaxonomyService,
        buildTagAllocations,
        classifyTargetDeviation,
        worstTargetLevel,
        suggestTaxonomyFromIndexes,
        taxonomySlugify,
        kTaxonomyVersion,
        kTaxonomyDefaultTolerancePp,
        kUnclassifiedTagId,
        kUnclassifiedTagName;
export 'src/portfolio/portfolio_queries.dart';
export 'src/review/review_queries.dart';
export 'src/valuation/valuation_sync_service.dart';
export 'src/valuation/auto_valuation_service.dart';
export 'src/valuation/danjuan_provider.dart';
export 'src/valuation/valuation_algo_settings.dart';
export 'src/security/db_crypto.dart';
export 'src/security/sensitive_redactor.dart';
export 'src/tables/tables.dart';

const String kDataPackageVersion = '0.1.0-m3';
