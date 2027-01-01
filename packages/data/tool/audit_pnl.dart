// v0.9.1 口径自检只读审计脚本（不参与生产，仅开发/核对时使用）：
//   dart run tool/audit_pnl.dart <db_path> [<key_hex_path>]
// 缺省读环境变量 GRID_TRADE_DB；密钥文件可选（64 位 hex 文本），缺省时尝试读本机凭据
// （Windows DPAPI 的 `<db>.key`）。数据库先连同 -wal/-shm 拷到系统临时目录再打开，**不写原库**；
// 输出只有汇总数字（A1 / A2 / B1 / B2 / B / diff / 结论 / 原因），不打印账户名、姓名等个人信息。
import 'dart:io';

import 'package:data/data.dart';

Future<void> main(List<String> args) async {
  final envDb = Platform.environment['GRID_TRADE_DB'];
  final dbPath = args.isNotEmpty && args[0].trim().isNotEmpty
      ? args[0].trim()
      : (envDb == null || envDb.trim().isEmpty ? null : envDb.trim());
  if (dbPath == null) {
    stderr.writeln('用法: dart run tool/audit_pnl.dart <db_path> [<key_hex_path>]（或设置 GRID_TRADE_DB）');
    exitCode = 64;
    return;
  }
  final src = File(dbPath);
  if (!src.existsSync()) {
    stderr.writeln('数据库文件不存在');
    exitCode = 66;
    return;
  }

  String? key;
  if (args.length >= 2 && args[1].trim().isNotEmpty) {
    final kf = File(args[1].trim());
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
    try {
      key = await readStoredDatabaseKey(dbPath);
    } catch (_) {
      stderr.writeln('读取本机数据库密钥失败（请确认当前用户与库所属用户一致）');
      exitCode = 1;
      return;
    }
    if (key == null) {
      stderr.writeln('未找到本机密钥，无法打开加密库（可用第二个参数传入密钥 hex 文件）');
      exitCode = 1;
      return;
    }
  }

  // 拷贝到临时目录：原库（含 WAL/SHM）全程只读，不被打开写入。
  final tmpDir = Directory.systemTemp.createTempSync('grid_trade_audit_');
  AppDatabase? app;
  try {
    final copyPath = '${tmpDir.path}${Platform.pathSeparator}copy.sqlite';
    src.copySync(copyPath);
    for (final suffix in const ['-wal', '-shm']) {
      final side = File('$dbPath$suffix');
      if (side.existsSync()) side.copySync('$copyPath$suffix');
    }
    app = openAppDatabase(DbOpenConfig(path: copyPath, key: key));
    final audit = await PortfolioQueries(app).pnlAudit();
    _printAudit(audit);
  } catch (_) {
    stderr.writeln('审计失败：数据库无法读取或结构不匹配（不输出底层异常以避泄露）');
    exitCode = 1;
  } finally {
    try {
      await app?.close();
    } catch (_) {}
    try {
      tmpDir.deleteSync(recursive: true);
    } catch (_) {}
  }
}

String _m(double? v) => v == null ? '—' : formatPnlAuditMoney(v);

void _printAudit(PnlAudit a) {
  final out = StringBuffer()
    ..writeln('=== 口径自检（只读副本） ===')
    ..writeln('数据截止日: ${a.asOf.isEmpty ? '—' : a.asOf}')
    ..writeln('[A] 现金流恒等式（组合页显示口径）')
    ..writeln('  A1 累计总收益   = ${_m(a.totalPnlIdentity)}')
    ..writeln('  A2 已实现+分红  = ${_m(a.realizedIdentity)}')
    ..writeln('[B] 账本路径')
    ..writeln('  B1 Σ sell_profit = ${_m(a.sellProfitSum)}'
        '（${a.sellProfitRows} 行'
        '${a.sellProfitFirstDate == null ? '' : '，${a.sellProfitFirstDate} ~ ${a.sellProfitLastDate}'}）')
    ..writeln('  B2 股息净额      = ${_m(a.dividendNet)}')
    ..writeln('  B  = B1 + B2     = ${_m(a.realizedLedger)}')
    ..writeln('差额 diff = A2 − B = ${_m(a.diff)}')
    ..writeln('结论: ${a.conclusion.name}（${a.conclusion.label}）');
  if (a.reasons.isEmpty) {
    out.writeln('原因: 无');
  } else {
    out.writeln('原因:');
    for (final r in a.reasons) {
      out.writeln('  - $r');
    }
  }
  // ignore: avoid_print
  print(out.toString());
}
