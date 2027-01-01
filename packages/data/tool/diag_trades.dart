// 只读诊断脚本：把 家庭资产数据.xlsx 的交易流水（人工核对过的基准）与库里 fact_trades
// 按代码逐只对账，找出「持仓数量不一致」的证券并列出差异来源（各批次、行级明细）。
//   dart run tool/diag_trades.dart <db_path> <excel_path> [<key_hex_path>] [--detail=CODE,CODE]
// 数据库先连同 -wal/-shm 拷到系统临时目录再打开，不写原库；输出不含持有人 / 账户等个人信息。
import 'dart:io';
import 'dart:typed_data';

import 'package:data/data.dart';

class _Row {
  _Row(this.date, this.cls, this.qty, this.amount, this.batch, this.sourceRow, this.key);
  final String date;
  final String cls;
  final double qty;
  final double amount;
  final String batch;
  final int? sourceRow;
  final String key;
}

String _n(double v) =>
    (v - v.roundToDouble()).abs() < 1e-6 ? v.roundToDouble().toStringAsFixed(0) : v.toStringAsFixed(2);

Future<void> main(List<String> args) async {
  final positional = args.where((a) => !a.startsWith('--')).toList();
  final detailArg = args.where((a) => a.startsWith('--detail=')).map((a) => a.substring(9)).firstOrNull ?? '';
  final detailCodes = detailArg.split(',').where((s) => s.trim().isNotEmpty).map((s) => s.trim().toUpperCase()).toSet();
  if (positional.length < 2) {
    stderr.writeln('用法: dart run tool/diag_trades.dart <db_path> <excel_path> [<key_hex_path>] [--detail=CODE,CODE]');
    exitCode = 64;
    return;
  }
  final dbPath = positional[0].trim();
  final excelPath = positional[1].trim();
  final src = File(dbPath);
  if (!src.existsSync()) {
    stderr.writeln('数据库文件不存在');
    exitCode = 66;
    return;
  }
  final excelFile = File(excelPath);
  if (!excelFile.existsSync()) {
    stderr.writeln('Excel 不存在');
    exitCode = 66;
    return;
  }

  String? key;
  if (positional.length >= 3 && positional[2].trim().isNotEmpty) {
    final kf = File(positional[2].trim());
    if (!kf.existsSync()) {
      stderr.writeln('密钥文件不存在');
      exitCode = 66;
      return;
    }
    final hex = kf.readAsStringSync().trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hex)) {
      stderr.writeln('密钥文件内容不是 64 位 hex');
      exitCode = 65;
      return;
    }
    key = hex;
  } else if (!isPlaintextSqliteFile(dbPath)) {
    key = await readStoredDatabaseKey(dbPath);
    if (key == null) {
      stderr.writeln('未找到本机密钥');
      exitCode = 1;
      return;
    }
  }

  // 1) Excel 基准
  final bytes = Uint8List.fromList(excelFile.readAsBytesSync());
  final pre = ExcelImporters.parseTrades(bytes);
  stdout.writeln('=== Excel 基准 ===');
  stdout.writeln('解析：rows=${pre.rows.length}，errors=${pre.errors.length}');
  for (final e in pre.errors.take(5)) {
    stdout.writeln('  err: $e');
  }
  final xRows = <String, List<_Row>>{};
  for (final r in pre.rows) {
    xRows.putIfAbsent(r.code, () => []).add(
          _Row(r.date, r.tradeClass.name, r.qty, r.amount, 'excel', r.sourceRow, r.dedupKey),
        );
  }
  final xDates = pre.rows.map((r) => r.date).toList()..sort();
  if (xDates.isNotEmpty) stdout.writeln('日期范围：${xDates.first} .. ${xDates.last}');

  // 2) 库
  final tmpDir = Directory.systemTemp.createTempSync('grid_trade_diag_');
  AppDatabase? app;
  try {
    final copyPath = '${tmpDir.path}${Platform.pathSeparator}copy.sqlite';
    src.copySync(copyPath);
    for (final suffix in const ['-wal', '-shm']) {
      final side = File('$dbPath$suffix');
      if (side.existsSync()) side.copySync('$copyPath$suffix');
    }
    app = openAppDatabase(DbOpenConfig(path: copyPath, key: key));

    final dbRows = <String, List<_Row>>{};
    final rows = await app.customSelect(
      'SELECT code, date, trade_class, qty, amount, import_batch, source_row, dedup_key FROM fact_trades ORDER BY code, date, id',
    ).get();
    for (final r in rows) {
      final code = r.read<String>('code');
      dbRows.putIfAbsent(code, () => []).add(
            _Row(
              r.read<String>('date'),
              r.read<String>('trade_class'),
              (r.data['qty'] as num?)?.toDouble() ?? 0,
              (r.data['amount'] as num?)?.toDouble() ?? 0,
              r.read<String>('import_batch'),
              (r.data['source_row'] as num?)?.toInt(),
              r.read<String>('dedup_key'),
            ),
          );
    }
    stdout.writeln('=== 库 fact_trades ===');
    stdout.writeln('总行数 ${rows.length}，代码数 ${dbRows.length}');

    final batches = await app.customSelect(
      'SELECT import_batch, COUNT(*) AS c, MIN(date) AS mi, MAX(date) AS ma FROM fact_trades GROUP BY import_batch ORDER BY import_batch',
    ).get();
    stdout.writeln('批次（import_batch）共 ${batches.length} 个：');
    for (final b in batches) {
      final id = b.read<String>('import_batch');
      stdout.writeln('  $id  rows=${b.data['c']}  ${b.data['mi']}..${b.data['ma']}');
    }

    // 账本持仓（最新持仓日）
    final posRows = await app.customSelect(
      '''SELECT a.code AS code, SUM(p.holding_qty) AS q FROM fact_position_daily p
         JOIN dim_accounts a ON a.id = p.account_id
         WHERE p.date = (SELECT MAX(date) FROM fact_position_daily) AND p.holding_qty > 0 GROUP BY a.code''',
    ).get();
    final posQty = <String, double>{for (final p in posRows) p.read<String>('code'): (p.data['q'] as num?)?.toDouble() ?? 0};
    final posDate = await app.customSelect('SELECT MAX(date) AS d FROM fact_position_daily').get();
    stdout.writeln('最新持仓日：${posDate.isEmpty ? '—' : posDate.first.data['d']}');

    // 3) 逐只对账
    final codes = <String>{...xRows.keys, ...dbRows.keys}..removeAll({'949999'});
    final diffs = <({String code, double xq, double dq, double p})>[];
    for (final code in codes) {
      final xq = (xRows[code] ?? const <_Row>[]).fold<double>(0, (s, r) => s + r.qty);
      final dq = (dbRows[code] ?? const <_Row>[]).fold<double>(0, (s, r) => s + r.qty);
      final p = posQty[code] ?? 0;
      if ((dq - xq).abs() > 1e-6 || (p - xq).abs() > 1e-6) {
        diffs.add((code: code, xq: xq, dq: dq, p: p));
      }
    }
    diffs.sort((a, b) => (b.dq - b.xq).abs().compareTo((a.dq - a.xq).abs()));
    stdout.writeln('=== 不一致 ${diffs.length} 只（Excel 基准 vs 库流水 vs 账本持仓）===');
    for (final d in diffs) {
      final xr = xRows[d.code] ?? const <_Row>[];
      final dr = dbRows[d.code] ?? const <_Row>[];
      final byBatch = <String, List<_Row>>{};
      for (final r in dr) {
        final p = r.batch.split('-').first;
        byBatch.putIfAbsent(p, () => []).add(r);
      }
      final batchText = byBatch.entries
          .map((e) => '${e.key}:${e.value.length}行/${_n(e.value.fold<double>(0, (s, r) => s + r.qty))}')
          .join(' ');
      stdout.writeln('  ${d.code}  Excel ${_n(d.xq)}（${xr.length} 行） | 库 ${_n(d.dq)}（${dr.length} 行） | 账本 ${_n(d.p)}'
          ' | 差 ${_n(d.dq - d.xq)} | $batchText');
    }

    // 4) 逐只明细
    if (detailCodes.isNotEmpty) {
      for (final code in detailCodes) {
        stdout.writeln('=== 明细 $code ===');
        stdout.writeln('  [Excel] ${(xRows[code] ?? const <_Row>[]).length} 行');
        for (final r in xRows[code] ?? const <_Row>[]) {
          stdout.writeln('    ${r.date} ${r.cls} qty=${_n(r.qty)} amt=${_n(r.amount)} 行${r.sourceRow} key=${r.key}');
        }
        stdout.writeln('  [库] ${(dbRows[code] ?? const <_Row>[]).length} 行');
        for (final r in dbRows[code] ?? const <_Row>[]) {
          stdout.writeln('    ${r.date} ${r.cls} qty=${_n(r.qty)} amt=${_n(r.amount)} 批次=${r.batch} 源行=${r.sourceRow ?? '—'} key=${r.key}');
        }
      }
    }

    // 5) 按日期粗查：库里流水行数多于 Excel 的日期（可能是重复）
    final xByDay = <String, int>{};
    for (final r in pre.rows) {
      xByDay[r.date] = (xByDay[r.date] ?? 0) + 1;
    }
    final dByDay = <String, int>{};
    for (final r in rows) {
      final d = r.read<String>('date');
      dByDay[d] = (dByDay[d] ?? 0) + 1;
    }
    final days = <String>{...xByDay.keys, ...dByDay.keys}.toList()..sort();
    stdout.writeln('=== 按日期行数（仅列不一致的日期）===');
    for (final d in days) {
      final x = xByDay[d] ?? 0;
      final y = dByDay[d] ?? 0;
      if (x != y) stdout.writeln('  $d  Excel $x 行 | 库 $y 行');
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
