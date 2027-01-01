// 冒烟：仅导入交易流水（Excel）→ 自动建账户/品种维度 → 在线解析补全品种类型与方式。
//
// 运行（packages/data 目录）：
//   dart run tool/smoke_onboarding.dart [输出库路径]
// 默认输出库：../../_analysis/onboarding_smoke.sqlite（覆盖重建，不影响默认库）。

import 'dart:io';

import 'package:data/data.dart';

Future<void> main(List<String> args) async {
  final outPath = args.isNotEmpty
      ? args.first
      : (Platform.isWindows ? r'X:\_analysis\onboarding_smoke.sqlite' : '../../_analysis/onboarding_smoke.sqlite');
  final financeDir = Platform.environment['GRID_TRADE_FINANCE_DIR'] ??
      (() {
        final oneDrive = Platform.environment['OneDrive'];
        if (oneDrive != null && oneDrive.isNotEmpty) {
          return '$oneDrive${Platform.pathSeparator}Documents${Platform.pathSeparator}家庭财务';
        }
        final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
        return home.isEmpty ? '' : '$home${Platform.pathSeparator}OneDrive${Platform.pathSeparator}Documents${Platform.pathSeparator}家庭财务';
      })();
  final xlsx = '$financeDir${Platform.pathSeparator}家庭资产数据.xlsx';
  final f = File(xlsx);
  if (!f.existsSync()) {
    stderr.writeln('找不到交易 Excel：$xlsx');
    exit(2);
  }
  final out = File(outPath);
  for (final suffix in ['', '-wal', '-shm']) {
    final x = File('$outPath$suffix');
    if (x.existsSync()) x.deleteSync();
  }
  if (out.parent.existsSync() == false) out.parent.createSync(recursive: true);

  final db = openAppDatabase(DbOpenConfig(path: outPath));
  final sw = Stopwatch()..start();
  try {
    // 1) 解析交易流水（只取交易表，不导网格历史 / 估值）
    final parsed = ExcelImporters.parseTrades(f.readAsBytesSync());
    final swParse = sw.elapsedMilliseconds;
    final s = await ImportService(db).importTrades(parsed.rows, sourceFile: '家庭资产数据.xlsx');
    stdout.writeln('解析交易 ${parsed.rows.length} 行（${swParse}ms，错误 ${parsed.errors.length}）；'
        '导入：新增 ${s.inserted} / 已存在 ${s.skipped}');
    final accN = await db.select(db.dimAccounts).get();
    final ins0 = await db.select(db.dimInstruments).get();
    stdout.writeln('自动建立：dim_accounts=${accN.length}，dim_instruments=${ins0.length}（名称来自流水）');

    // 2) 在线解析补全品种类型/方式
    final provider = EastMoneyProvider(minInterval: const Duration(milliseconds: 120));
    final catalog = InstrumentCatalogService(db);
    final t0 = DateTime.now();
    final rr = await catalog.resolveMissing(provider);
    provider.close();
    final sec = DateTime.now().difference(t0).inMilliseconds / 1000;
    final ins = await db.select(db.dimInstruments).get();
    final byType = <String, int>{};
    for (final r in ins) {
      final k = '${r.investType ?? '?'}/${r.investWay ?? '?'}';
      byType[k] = (byType[k] ?? 0) + 1;
    }
    stdout.writeln('在线解析：resolved=${rr.resolved} unresolved=${rr.unresolved.length}（${sec.toStringAsFixed(1)}s）'
        '${rr.unresolved.isEmpty ? '' : ' 未解析示例：${rr.unresolved.take(8).join(', ')}'}');
    stdout.writeln('dim_instruments 类型分布：$byType');
    final held = await TrackingService(db).heldQuantities();
    stdout.writeln('当前持仓（自动纳入追踪）=${held.length} 只；总耗时 ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)}s');
  } finally {
    await db.close();
  }
}