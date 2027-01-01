// 只读验证：在真实库副本上全量重算，检查「账本持仓数量 == Σ流水数量」是否逐只成立（修 T+0 同日买卖后）。
//   dart run tool/verify_ledger_qty.dart <db_path> [--no-calc]
// 副本先拷到系统临时目录再打开，不写原库；只输出代码与数字。
import 'dart:io';

import 'package:data/data.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('用法：dart run tool/verify_ledger_qty.dart <db_path> [--no-calc]');
    exitCode = 64;
    return;
  }
  final dbPath = args.first.trim();
  final calc = !args.contains('--no-calc');
  final src = File(dbPath);
  var key = await readStoredDatabaseKey(dbPath);
  if (key == null) {
    stderr.writeln('无本机密钥（只能读本机加密库）');
    exitCode = 1;
    return;
  }
  key = key.trim();
  final tmpDir = Directory.systemTemp.createTempSync('grid_trade_verify_');
  AppDatabase? app;
  try {
    final copyPath = '${tmpDir.path}${Platform.pathSeparator}copy.sqlite';
    src.copySync(copyPath);
    for (final suffix in const ['-wal', '-shm']) {
      final side = File('$dbPath$suffix');
      if (side.existsSync()) side.copySync('$copyPath$suffix');
    }
    app = openAppDatabase(DbOpenConfig(path: copyPath, key: key));

    Future<({int mismatches, int codes, double totalMv, double totalCost})> snapshot(String label) async {
      final rows = await app!.customSelect('''
        WITH last_pos AS (
          SELECT a.code AS code, SUM(p.holding_qty) AS q, SUM(p.balance) AS mv, SUM(p.invest_cost) AS cost
          FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
          WHERE p.date = (SELECT MAX(date) FROM fact_position_daily) AND p.holding_qty > 0
          GROUP BY a.code
        ), sums AS (
          SELECT code, SUM(qty) AS q FROM fact_trades GROUP BY code
        )
        SELECT COALESCE(l.code, s.code) AS code, COALESCE(l.q, 0) AS lq, COALESCE(s.q, 0) AS sq,
               COALESCE(l.mv, 0) AS mv, COALESCE(l.cost, 0) AS cost
        FROM last_pos l LEFT JOIN sums s ON s.code = l.code
      ''').get();
      final bad = <String>[];
      var mv = 0.0;
      var cost = 0.0;
      for (final r in rows) {
        final code = r.read<String>('code');
        final lq = (r.data['lq'] as num?)?.toDouble() ?? 0;
        final sq = (r.data['sq'] as num?)?.toDouble() ?? 0;
        mv += (r.data['mv'] as num?)?.toDouble() ?? 0;
        cost += (r.data['cost'] as num?)?.toDouble() ?? 0;
        if ((lq - sq).abs() > 1e-6) {
          bad.add('$code 账本=${lq.toStringAsFixed(0)} 流水=${sq.toStringAsFixed(0)} 差=${(lq - sq).toStringAsFixed(0)}');
        }
      }
      stdout.writeln('[$label] 持仓 ${rows.length} 只，不一致 ${bad.length} 只；总市值 ${mv.toStringAsFixed(2)}，总成本 ${cost.toStringAsFixed(2)}');
      for (final b in bad) {
        stdout.writeln('   $b');
      }
      return (mismatches: bad.length, codes: rows.length, totalMv: mv, totalCost: cost);
    }

    // 也检查「有流水但不在持仓列表」的代码（负持仓 / 被漏掉：对账全部代码）
    Future<void> fullCheck(String label) async {
      final rows = await app!.customSelect('''
        WITH last_pos AS (
          SELECT a.code AS code, SUM(p.holding_qty) AS q
          FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
          WHERE p.date = (SELECT MAX(date) FROM fact_position_daily) AND p.holding_qty > 0
          GROUP BY a.code
        ), sums AS (SELECT code, SUM(qty) AS q FROM fact_trades GROUP BY code)
        SELECT COALESCE(l.code, s.code) AS code, COALESCE(l.q, 0) AS lq, COALESCE(s.q, 0) AS sq
        FROM last_pos l LEFT JOIN sums s ON s.code = l.code
        WHERE ABS(COALESCE(l.q, 0) - COALESCE(s.q, 0)) > 1e-6
      ''').get();
      stdout.writeln('[$label] 全部代码逐只对账：不一致 ${rows.length} 只');
      for (final r in rows) {
        stdout.writeln('   ${r.read<String>('code')} 账本=${(r.data['lq'] as num).toDouble().toStringAsFixed(0)} '
            '流水=${(r.data['sq'] as num).toDouble().toStringAsFixed(0)}');
      }
    }

    final before = await snapshot('重算前');
    await fullCheck('重算前');
    if (calc) {
      final sw = Stopwatch()..start();
      final rep = await CalcPipeline(app).run(full: true);
      stdout.writeln('全量重算完成（${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} 秒）：$rep');
      final after = await snapshot('重算后');
      await fullCheck('重算后');
      stdout.writeln('市值变化：${(after.totalMv - before.totalMv).toStringAsFixed(2)}'
          '（${before.totalMv.toStringAsFixed(2)} → ${after.totalMv.toStringAsFixed(2)}）');
      stdout.writeln('成本变化：${(after.totalCost - before.totalCost).toStringAsFixed(2)}'
          '（${before.totalCost.toStringAsFixed(2)} → ${after.totalCost.toStringAsFixed(2)}）');
    }
  } finally {
    try {
      await app?.close();
    } catch (_) {}
    try {
      tmpDir.deleteSync(recursive: true);
    } catch (_) {}
  }
}
