// 只读诊断：定位「账本持仓数量 ≠ Σ流水数量」从哪一天开始、由哪几行流水引起。
//   dart run tool/diag_ledger_qty.dart <db_path> <CODE> [<CODE> ...]
import 'dart:io';

import 'package:data/data.dart';

String _n(double v) =>
    (v - v.roundToDouble()).abs() < 1e-6 ? v.roundToDouble().toStringAsFixed(0) : v.toStringAsFixed(2);

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('用法: dart run tool/diag_ledger_qty.dart <db_path> <CODE> [<CODE> ...]');
    exitCode = 64;
    return;
  }
  final dbPath = args[0].trim();
  final codes = args.skip(1).map((s) => s.trim().toUpperCase()).toList();
  final src = File(dbPath);
  if (!src.existsSync()) {
    stderr.writeln('数据库文件不存在');
    exitCode = 66;
    return;
  }
  String? key;
  if (!isPlaintextSqliteFile(dbPath)) {
    key = await readStoredDatabaseKey(dbPath);
  }
  final tmpDir = Directory.systemTemp.createTempSync('grid_trade_diag2_');
  AppDatabase? app;
  try {
    final copyPath = '${tmpDir.path}${Platform.pathSeparator}copy.sqlite';
    src.copySync(copyPath);
    for (final suffix in const ['-wal', '-shm']) {
      final side = File('$dbPath$suffix');
      if (side.existsSync()) side.copySync('$copyPath$suffix');
    }
    app = openAppDatabase(DbOpenConfig(path: copyPath, key: key));

    for (final code in codes) {
      stdout.writeln('=== $code ===');
      final trades = await app.customSelect(
        'SELECT date, trade_class, qty, amount, import_batch, source_row FROM fact_trades WHERE code = $code ORDER BY date, id',
      ).get();
      final pos = await app.customSelect(
        '''SELECT p.date AS date, SUM(p.holding_qty) AS q FROM fact_position_daily p
           JOIN dim_accounts a ON a.id = p.account_id
           WHERE a.code = $code GROUP BY p.date ORDER BY p.date''',
      ).get();
      final posQ = <String, double>{};
      for (final p in pos) {
        final q = (p.data['q'] as num?)?.toDouble();
        if (q != null) posQ[p.read<String>('date')] = q;
      }
      final ledgerDates = posQ.keys.toList()..sort();
      var firstMismatch = '';
      var mismatchDays = 0;
      var runningTrade = 0.0;
      var tIdx = 0;
      for (final d in ledgerDates) {
        while (tIdx < trades.length && trades[tIdx].read<String>('date').compareTo(d) <= 0) {
          runningTrade += (trades[tIdx].data['qty'] as num?)?.toDouble() ?? 0;
          tIdx++;
        }
        final pq = posQ[d]!;
        if ((pq - runningTrade).abs() > 1e-6) {
          mismatchDays++;
          if (firstMismatch.isEmpty) firstMismatch = d;
        }
      }
      if (firstMismatch.isEmpty) {
        stdout.writeln('  账本与流水累计全程一致（${ledgerDates.length} 个持仓日）');
        continue;
      }
      stdout.writeln('  不一致持仓日共 $mismatchDays 天；首次不一致日期：$firstMismatch');
      stdout.writeln('  首次不一致日账本持仓 ${_n(posQ[firstMismatch]!)}；该日前后 7 天流水：');
      for (final t in trades) {
        final d = t.read<String>('date');
        if (d.compareTo(_shift(firstMismatch, -7)) >= 0 && d.compareTo(_shift(firstMismatch, 1)) <= 0) {
          stdout.writeln('    $d ${t.read<String>('trade_class')} qty=${_n((t.data['qty'] as num?)?.toDouble() ?? 0)} '
              'amt=${_n((t.data['amount'] as num?)?.toDouble() ?? 0)} 批次=${t.read<String>('import_batch')} 源行=${t.data['source_row'] ?? '—'}');
        }
      }
      stdout.writeln('  各类流水汇总：');
      final byCls = <String, List<double>>{};
      for (final t in trades) {
        final c = t.read<String>('trade_class');
        final l = byCls.putIfAbsent(c, () => [0, 0]);
        l[0] += 1;
        l[1] += (t.data['qty'] as num?)?.toDouble() ?? 0;
      }
      byCls.forEach((k, v) => stdout.writeln('    $k: ${v[0].round()} 行，qty 合计 ${_n(v[1])}'));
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

String _shift(String date, int days) {
  final d = DateTime.parse(date).add(Duration(days: days));
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$m-$day';
}
