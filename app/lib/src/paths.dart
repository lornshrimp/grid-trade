// 本机默认路径（家庭财务只读目录 / PBIX 迁移数据目录）。

import 'dart:io';

/// 默认「家庭财务」目录（只读）：可用环境变量 GRID_TRADE_FINANCE_DIR 覆盖；否则探测常见位置（存在才填）。
String defaultFinanceDir() {
  final env = Platform.environment['GRID_TRADE_FINANCE_DIR'];
  if (env != null && env.isNotEmpty) return env;
  final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
  final oneDrive = Platform.environment['OneDrive'] ?? '';
  final candidates = <String>[
    if (oneDrive.isNotEmpty) '$oneDrive${Platform.pathSeparator}Documents${Platform.pathSeparator}家庭财务',
    if (home.isNotEmpty) '$home${Platform.pathSeparator}OneDrive${Platform.pathSeparator}Documents${Platform.pathSeparator}家庭财务',
    if (home.isNotEmpty) '$home${Platform.pathSeparator}Documents${Platform.pathSeparator}家庭财务',
  ];
  for (final p in candidates) {
    if (Directory(p).existsSync()) return p;
  }
  return '';
}

/// 默认「家庭资产数据.xlsx」路径（家庭财务目录下；目录探测不到时返回空串，用户可在数据管理里手填）。
String defaultFamilyAssetsExcelPath() {
  final dir = defaultFinanceDir();
  return dir.isEmpty ? '' : '$dir${Platform.pathSeparator}家庭资产数据.xlsx';
}

/// 默认「交割单」文件夹路径（券商导出的文本 .xls 交割单；同上，探测不到时返回空串）。
String defaultBrokerStatementsDirPath() {
  final dir = defaultFinanceDir();
  return dir.isEmpty ? '' : '$dir${Platform.pathSeparator}交割单';
}

/// 从当前目录 / 可执行文件位置向上找 tools/migration_data。
String defaultMigrationDir() {
  final env = Platform.environment['GRID_TRADE_MIGRATION_DIR'];
  if (env != null && env.isNotEmpty) return env;
  var dir = Directory.current;
  for (var i = 0; i < 10; i++) {
    final cand = Directory(dir.uri.resolve('tools/migration_data/').toFilePath());
    if (cand.existsSync()) return cand.path.replaceFirst(RegExp(r'[\\/]$'), '');
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  try {
    var dir2 = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 10; i++) {
      final cand = Directory(dir2.uri.resolve('tools/migration_data/').toFilePath());
      if (cand.existsSync()) return cand.path.replaceFirst(RegExp(r'[\\/]$'), '');
      final parent = dir2.parent;
      if (parent.path == dir2.path) break;
      dir2 = parent;
    }
  } catch (_) {}
  return '';
}