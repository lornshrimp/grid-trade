import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// 「家庭财务」目录：环境变量 `GRID_TRADE_FINANCE_DIR` → `%OneDrive%\Documents\家庭财务` → `%USERPROFILE%\OneDrive\Documents\家庭财务`。
String _financeDir() {
  final env = Platform.environment['GRID_TRADE_FINANCE_DIR'];
  if (env != null && env.isNotEmpty) return env;
  final sep = Platform.pathSeparator;
  final oneDrive = Platform.environment['OneDrive'] ?? '';
  if (oneDrive.isNotEmpty) {
    final p = '$oneDrive$sep' 'Documents' '$sep' '家庭财务';
    if (Directory(p).existsSync()) return p;
  }
  final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
  if (home.isNotEmpty) {
    final p = '$home$sep' 'OneDrive' '$sep' 'Documents' '$sep' '家庭财务';
    if (Directory(p).existsSync()) return p;
  }
  return '';
}

/// tools/migration_data（PBIX 资产导出，不入库）：环境变量 `GRID_TRADE_MIGRATION_DIR` → 从当前目录逐级向上找。
String _migrationDir() {
  final env = Platform.environment['GRID_TRADE_MIGRATION_DIR'];
  if (env != null && env.isNotEmpty) return env;
  var dir = Directory.current;
  for (var i = 0; i < 8; i++) {
    final cand = Directory(dir.uri.resolve('tools/migration_data/').toFilePath());
    if (cand.existsSync()) return cand.path.replaceFirst(RegExp(r'[\\/]$'), '');
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  return '';
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('parseCsv：BOM、引号、逗号、转义', () {
    final rows = parseCsv('\uFEFFa,b,c\r\n1,"x,y","he said ""hi"""\r\n2,,z\r\n');
    expect(rows.length, 2);
    expect(rows[0]['b'], 'x,y');
    expect(rows[0]['c'], 'he said "hi"');
    expect(rows[1]['b'], '');
  });

  test('全量迁移（只读本地源目录）：维度 + 流水 + 估值 + 网格历史（不变量校验）', () async {
    if (_financeDir().isEmpty || _migrationDir().isEmpty || !Directory(_financeDir()).existsSync() || !File('${_migrationDir()}/dim_instruments.csv').existsSync()) {
      markTestSkipped('源数据不在本机');
      return;
    }
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = MigrationService(db);
    final r = await svc.run(excelDir: _financeDir(), migrationDataDir: _migrationDir());
    // ignore: avoid_print
    print(r.toString());

    expect(r.instruments, greaterThan(0));
    expect(r.trades, greaterThan(0));
    expect(r.valuations, greaterThan(0));
    expect(r.gridItems, greaterThan(0));

    final instrumentCount = await db.dimInstruments.count().getSingle();
    expect(instrumentCount, r.instruments);
    final invested = await (db.select(db.dimInstruments)..where((t) => t.isInvested.equals(true))).get();
    // ignore: avoid_print
    print('是否投资=是：${invested.length} 只；场内：${invested.where((i) => i.investWay == '场内').length} 只');
    expect(invested, isNotEmpty);

    final tradeCount = await db.factTrades.count().getSingle();
    expect(tradeCount, r.trades);
    expect(await db.factValuations.count().getSingle(), r.valuations);
    expect(await db.factEvents.count().getSingle(), r.events);
    final versions = await db.suggestionVersions.count().getSingle();
    expect(versions, greaterThan(1));
    expect(await db.suggestionItems.count().getSingle(), greaterThanOrEqualTo(r.gridItems));

    // 幂等：再跑一遍不新增
    final r2 = await svc.run(excelDir: _financeDir(), migrationDataDir: _migrationDir());
    expect(r2.trades, 0);
    expect(await db.factTrades.count().getSingle(), tradeCount);
    expect(await db.suggestionVersions.count().getSingle(), versions);
    // 估值 upsert：不新增行
    expect(await db.factValuations.count().getSingle(), r.valuations);
  }, timeout: const Timeout(Duration(minutes: 8)));
}