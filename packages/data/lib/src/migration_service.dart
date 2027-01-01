import 'dart:convert';
import 'dart:io';

import 'database.dart';
import 'import_service.dart';
import 'importers/csv_reader.dart';
import 'importers/excel_importers.dart';

/// 一次性迁移总结果。
class MigrationResult {
  MigrationResult({
    required this.instruments,
    required this.groupCoefs,
    required this.events,
    required this.trades,
    required this.valuations,
    required this.gridItems,
    required this.elapsedMs,
  });

  final int instruments;
  final int groupCoefs;
  final int events;
  final int trades;
  final int valuations;
  final int gridItems;
  final int elapsedMs;

  Map<String, dynamic> toJson() => {
        'instruments': instruments,
        'groupCoefs': groupCoefs,
        'events': events,
        'trades': trades,
        'valuations': valuations,
        'gridItems': gridItems,
        'elapsedMs': elapsedMs,
      };

  @override
  String toString() =>
      'MigrationResult(instruments=$instruments, groupCoefs=$groupCoefs, events=$events, '
      'trades=$trades, valuations=$valuations, gridItems=$gridItems, ${elapsedMs}ms)';
}

/// 历史数据迁移：PBIX 维度资产（CSV）+ 原始 Excel（交易流水 / 网格历史 / 股指估值）。
///
/// 全部导入均为幂等操作，可重复执行。
class MigrationService {
  MigrationService(this.db, [ImportService? imports]) : imports = imports ?? ImportService(db);

  final AppDatabase db;
  final ImportService imports;

  /// [excelDir]：只读源目录（家庭财务），[migrationDataDir]：export_pbix_assets.py 的输出目录。
  Future<MigrationResult> run({
    required String excelDir,
    required String migrationDataDir,
    String assetsXlsxName = '家庭资产数据.xlsx',
    String investXlsxName = '家庭投资数据.xlsx',
  }) async {
    final sw = Stopwatch()..start();
    String read(String path) => File(path).readAsStringSync(encoding: utf8);

    final instRows = parseCsv(read('$migrationDataDir/dim_instruments.csv'));
    final sInst = await imports.importInstruments(instRows);
    final coefRows = parseCsv(read('$migrationDataDir/dim_group_coefs.csv'));
    final sCoef = await imports.importGroupCoefs(coefRows);
    final evtRows = parseCsv(read('$migrationDataDir/family_events.csv'));
    final sEvt = await imports.importEvents(evtRows);

    final assetsPath = '$excelDir/$assetsXlsxName';
    final investPath = '$excelDir/$investXlsxName';
    final tradesPrev = ExcelImporters.parseTrades(File(assetsPath).readAsBytesSync());
    if (tradesPrev.errors.isNotEmpty) {
      throw StateError('交易流水解析有 ${tradesPrev.errors.length} 行错误，首条：${tradesPrev.errors.first}');
    }
    final sTrades = await imports.importTrades(tradesPrev.rows, sourceFile: assetsXlsxName);

    final valPrev = ExcelImporters.parseValuations(File(investPath).readAsBytesSync());
    if (valPrev.errors.isNotEmpty) {
      throw StateError('股指估值解析有 ${valPrev.errors.length} 行错误，首条：${valPrev.errors.first}');
    }
    final sVal = await imports.importValuations(valPrev.rows, sourceFile: investXlsxName, source: 'migration');

    final gridPrev = ExcelImporters.parseGridHistory(File(assetsPath).readAsBytesSync());
    if (gridPrev.errors.isNotEmpty) {
      throw StateError('家庭投资网格解析有 ${gridPrev.errors.length} 行错误，首条：${gridPrev.errors.first}');
    }
    final sGrid = await imports.importGridHistory(gridPrev.rows);

    // 重要：历史估值迁移完成后登记 L0 水位线（最新行情日期由行情同步维护）
    return MigrationResult(
      instruments: sInst.inserted,
      groupCoefs: sCoef.inserted,
      events: sEvt.inserted,
      trades: sTrades.inserted,
      valuations: sVal.inserted + sVal.skipped,
      gridItems: sGrid.inserted,
      elapsedMs: sw.elapsedMilliseconds,
    );
  }
}