// 本地数据库加密支持：SQLCipher 密钥管理（Windows DPAPI / macOS Keychain / 受限文件兜底）、
// 密钥生成与明文旧库加密迁移。
//
// 约束：
//  - 32 字节随机密钥以 64 位 hex 字符串表示，通过 SQLCipher raw key 语法
//    `PRAGMA key = "x'<64hex>'"` 注入，避免二次口令 KDF 开销。
//  - 密钥本身永不写入日志/异常信息/备份文件。
//  - 明文旧库迁移：checkpoint WAL → sqlcipher_export 到临时加密库 → quick_check 校验
//    → 原子替换原库并删除旧明文文件；任何步骤失败均保留/恢复原明文库。

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:sqlite3/sqlite3.dart' as sq;

/// 数据库密钥/加密相关错误（消息可直接展示，不含密钥）。
class DatabaseKeyException implements Exception {
  const DatabaseKeyException(this.message);
  final String message;
  @override
  String toString() => message;
}

const String _sqliteHeader = 'SQLite format 3\u0000';
const String _keySuffix = '.key';
const String _keychainService = 'grid_trade.database';

/// 密钥文件路径（Windows DPAPI 密文 / 非 Windows 兜底文件）。
String databaseKeyFilePath(String dbPath) => '$dbPath$_keySuffix';

/// 是否为明文 SQLite 文件（读取文件头 16 字节）。
bool isPlaintextSqliteFile(String path) {
  final f = File(path);
  if (!f.existsSync()) return false;
  final raf = f.openSync();
  try {
    if (raf.lengthSync() < 16) return false;
    final bytes = raf.readSync(16);
    return String.fromCharCodes(bytes) == _sqliteHeader;
  } finally {
    raf.closeSync();
  }
}

/// 生成 32 字节随机密钥（64 位 hex）。
String generateDatabaseKeyHex() {
  final r = Random.secure();
  final bytes = List<int>.generate(32, (_) => r.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

bool _isHexKey(String key) => RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(key);

/// 构造 SQLCipher 的 PRAGMA key 值（hex 密钥用 raw key，否则按口令转义）。
String sqlCipherKeySql(String key) {
  if (_isHexKey(key)) return '"x\'${key.toLowerCase()}\'"';
  final escaped = key.replaceAll("'", "''");
  return "'$escaped'";
}

/// 确认当前进程加载的是 SQLCipher 原生库（避免静默回落到明文 SQLite）。
String assertSqlCipherAvailable() {
  final db = sq.sqlite3.openInMemory();
  try {
    final rows = db.select('PRAGMA cipher_version');
    final version = rows.isEmpty ? '' : '${rows.first.values.first ?? ''}';
    if (version.trim().isEmpty) {
      throw const DatabaseKeyException('当前 SQLite 原生库未启用 SQLCipher 加密，拒绝打开本地数据库');
    }
    return version.trim();
  } finally {
    db.close();
  }
}

/// 查询已打开数据库的 SQLCipher 版本（空串说明未启用加密库）。
Future<String> databaseCipherVersion(dynamic db) async {
  final rows = await db.customSelect('PRAGMA cipher_version').get();
  if (rows.isEmpty) return '';
  final v = rows.first.data.values.first;
  return v is String ? v.trim() : '';
}

/// 读取系统凭据保护存储中的数据库密钥。
///
/// - Windows：DPAPI（`CryptProtectData`，当前用户 + 应用固定 entropy），密文存 `<db>.key`。
/// - macOS：系统 Keychain（`security` CLI，通用密码条目，service=`grid_trade.database`）。
/// - 其它平台：`<db>.key`（仅密钥 hex，依赖应用私有目录/文件权限；待平台接入系统凭据库）。
Future<String?> readStoredDatabaseKey(String dbPath) async {
  if (Platform.isWindows) {
    final f = File(databaseKeyFilePath(dbPath));
    if (!f.existsSync()) return null;
    try {
      final plain = _dpapiUnprotect(f.readAsBytesSync());
      final key = utf8.decode(plain).trim();
      if (!_isHexKey(key)) throw const FormatException('密钥格式无效');
      return key.toLowerCase();
    } catch (e) {
      throw DatabaseKeyException('读取数据库密钥失败（系统凭据数据损坏或不属于当前用户）：$e');
    }
  }
  if (Platform.isMacOS) {
    final r = await Process.run('security', [
      'find-generic-password',
      '-a',
      dbPath,
      '-s',
      _keychainService,
      '-w',
    ]);
    if (r.exitCode != 0) {
      final err = '${r.stderr}';
      if (err.contains('could not be found') || err.contains('The specified item could not be found')) return null;
      throw DatabaseKeyException('读取 macOS Keychain 数据库密钥失败：${err.trim()}');
    }
    final key = '${r.stdout}'.trim();
    return _isHexKey(key) ? key.toLowerCase() : null;
  }
  final f = File(databaseKeyFilePath(dbPath));
  if (!f.existsSync()) return null;
  return f.readAsStringSync().trim().toLowerCase();
}

/// 保存数据库密钥到系统凭据保护存储。
Future<void> storeDatabaseKey(String dbPath, String keyHex) async {
  if (Platform.isWindows) {
    final protected = _dpapiProtect(utf8.encode(keyHex));
    final f = File(databaseKeyFilePath(dbPath));
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(protected, flush: true);
    if (await f.exists()) await f.delete();
    await tmp.rename(f.path);
    return;
  }
  if (Platform.isMacOS) {
    final r = await Process.run('security', [
      'add-generic-password',
      '-U',
      '-a',
      dbPath,
      '-s',
      _keychainService,
      '-w',
      keyHex,
    ]);
    if (r.exitCode != 0) {
      throw DatabaseKeyException('写入 macOS Keychain 数据库密钥失败：${'${r.stderr}'.trim()}');
    }
    return;
  }
  final f = File(databaseKeyFilePath(dbPath));
  await f.parent.create(recursive: true);
  await f.writeAsString(keyHex, flush: true);
  if (!Platform.isWindows) {
    try {
      await Process.run('chmod', ['600', f.path]);
    } catch (_) {}
  }
}

/// 删除已保存的密钥（仅用于“新建密钥但初始化失败”的回滚）。
Future<void> deleteStoredDatabaseKey(String dbPath) async {
  if (Platform.isWindows || (!Platform.isMacOS)) {
    final f = File(databaseKeyFilePath(dbPath));
    if (await f.exists()) {
      try {
        await f.delete();
      } catch (_) {}
    }
    return;
  }
  await Process.run('security', ['delete-generic-password', '-a', dbPath, '-s', _keychainService]);
}

/// 获取或创建本地数据库密钥，并在需要时自动把明文旧库迁移为加密库。
///
/// 安全策略：
///  - 已有密钥文件/条目：直接使用；若数据库仍是明文（上次迁移中断），继续完成迁移。
///  - 无密钥且数据库文件已存在但不是明文 SQLite：说明密钥丢失，**拒绝**生成新密钥（避免误以为空库）。
///  - 无密钥且库不存在/为空：生成新密钥并保存。
///  - 无密钥且库为明文：生成密钥 → 保存 → 迁移；迁移失败则删除刚生成的密钥并抛错。
Future<String> loadOrCreateDatabaseKey(String dbPath) async {
  final file = File(dbPath);
  final exists = await file.exists();
  final hasData = exists && await file.length() > 0;
  final plaintext = hasData && isPlaintextSqliteFile(dbPath);

  final existing = await readStoredDatabaseKey(dbPath);
  if (existing != null) {
    if (plaintext) {
      await encryptPlaintextDatabase(path: dbPath, keyHex: existing);
    }
    return existing;
  }

  if (hasData && !plaintext) {
    throw const DatabaseKeyException('检测到加密数据库但找不到本机密钥（密钥文件丢失或数据库不属于当前用户），已停止打开以避免覆盖数据');
  }

  final key = generateDatabaseKeyHex();
  await storeDatabaseKey(dbPath, key);
  if (plaintext) {
    try {
      await encryptPlaintextDatabase(path: dbPath, keyHex: key);
    } catch (_) {
      await deleteStoredDatabaseKey(dbPath);
      rethrow;
    }
  }
  return key;
}

/// 将明文 SQLite 旧库加密迁移为 SQLCipher 库（原地原子替换）。
///
/// 步骤：checkpoint WAL → `sqlcipher_export` 到 `<db>.encrypting` → 用密钥打开校验
/// `quick_check` 与表数量 → 原子替换原库 → 清理旧明文与 WAL/SHM。
Future<void> encryptPlaintextDatabase({
  required String path,
  required String keyHex,
}) async {
  if (!_isHexKey(keyHex)) {
    throw const DatabaseKeyException('数据库密钥格式无效（应为 64 位 hex）');
  }
  if (!File(path).existsSync() || !isPlaintextSqliteFile(path)) {
    throw const DatabaseKeyException('待加密的数据库不是有效的明文 SQLite 文件');
  }
  final tmpPath = '$path.encrypting';
  final oldPath = '$path.migrate_old';
  final tmpFile = File(tmpPath);
  if (tmpFile.existsSync()) tmpFile.deleteSync();

  sq.Database? src;
  try {
    src = sq.sqlite3.open(path);
    // 把 WAL 中已提交的数据合并回主库，确保导出的快照包含全部数据。
    try {
      src.select('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {
      // 非 WAL 模式或 checkpoint 失败时导出仍会读取当前连接可见数据
    }
    final escTmp = tmpPath.replaceAll("'", "''");
    src.execute("ATTACH DATABASE '$escTmp' AS encrypted KEY ${sqlCipherKeySql(keyHex)}");
    src.execute("SELECT sqlcipher_export('encrypted')");
    src.execute('DETACH DATABASE encrypted');
  } finally {
    src?.close();
  }

  // 校验临时加密库可读、完整且表结构可用。
  sq.Database? check;
  try {
    check = sq.sqlite3.open(tmpPath);
    check.execute('PRAGMA key = ${sqlCipherKeySql(keyHex)}');
    final qc = check.select('PRAGMA quick_check');
    final first = qc.isEmpty ? null : qc.first.values.first;
    if (first != 'ok') {
      throw const DatabaseKeyException('明文旧库加密后完整性校验失败');
    }
    check.select('SELECT COUNT(*) FROM sqlite_master');
  } catch (e) {
    check?.close();
    check = null;
    try {
      if (tmpFile.existsSync()) tmpFile.deleteSync();
    } catch (_) {}
    if (e is DatabaseKeyException) rethrow;
    throw DatabaseKeyException('明文旧库加密失败：$e');
  } finally {
    check?.close();
  }

  // 原子替换：原库先改名，失败时回滚；成功后删除明文旧库与 WAL/SHM。
  final oldFile = File(oldPath);
  final dbFile = File(path);
  final wal = File('$path-wal');
  final shm = File('$path-shm');
  try {
    if (oldFile.existsSync()) oldFile.deleteSync();
    dbFile.renameSync(oldPath);
    try {
      tmpFile.renameSync(path);
    } catch (_) {
      // 新库改名为失败则恢复原库
      if (!dbFile.existsSync() && oldFile.existsSync()) oldFile.renameSync(path);
      rethrow;
    }
    for (final f in [wal, shm, oldFile]) {
      try {
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
  } catch (e) {
    try {
      if (!dbFile.existsSync() && oldFile.existsSync()) oldFile.renameSync(path);
    } catch (_) {}
    try {
      if (tmpFile.existsSync()) tmpFile.deleteSync();
    } catch (_) {}
    if (e is DatabaseKeyException) rethrow;
    throw DatabaseKeyException('明文旧库替换为加密库失败：$e');
  }
}

// ---------------------------------------------------------------------------
// Windows DPAPI（crypt32.dll）—— 不依赖 Flutter 插件，密钥密文绑定当前 Windows 用户
// ---------------------------------------------------------------------------

final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;
  external Pointer<Uint8> pbData;
}

typedef _CryptProtectNative = Int32 Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Utf16> szDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  Uint32 dwFlags,
  Pointer<_DataBlob> pDataOut,
);
typedef _CryptProtectDart = int Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Utf16> szDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  int dwFlags,
  Pointer<_DataBlob> pDataOut,
);

typedef _LocalFreeNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef _LocalFreeDart = Pointer<Void> Function(Pointer<Void> hMem);

const int _cryptProtectUiForbidden = 0x1;
const String _dpapiEntropyText = 'grid_trade.db_key.v1';

({_CryptProtectDart protect, _CryptProtectDart unprotect, _LocalFreeDart localFree})? _dpapiFns;

void _ensureDpapi() {
  if (_dpapiFns != null) return;
  final crypt32 = DynamicLibrary.open('crypt32.dll');
  final kernel32 = DynamicLibrary.open('kernel32.dll');
  _dpapiFns = (
    protect: crypt32.lookupFunction<_CryptProtectNative, _CryptProtectDart>('CryptProtectData'),
    unprotect: crypt32.lookupFunction<_CryptProtectNative, _CryptProtectDart>('CryptUnprotectData'),
    localFree: kernel32.lookupFunction<_LocalFreeNative, _LocalFreeDart>('LocalFree'),
  );
}

Uint8List _dpapiCall(List<int> data, {required bool encrypt}) {
  if (!Platform.isWindows) {
    throw UnsupportedError('DPAPI 仅在 Windows 上可用');
  }
  _ensureDpapi();
  final fns = _dpapiFns!;
  final inputPtr = calloc<Uint8>(data.isEmpty ? 1 : data.length);
  final entropyBytes = utf8.encode(_dpapiEntropyText);
  final entropyPtr = calloc<Uint8>(entropyBytes.length);
  final inBlob = calloc<_DataBlob>();
  final entropyBlob = calloc<_DataBlob>();
  final outBlob = calloc<_DataBlob>();
  try {
    for (var i = 0; i < data.length; i++) {
      inputPtr[i] = data[i];
    }
    for (var i = 0; i < entropyBytes.length; i++) {
      entropyPtr[i] = entropyBytes[i];
    }
    inBlob.ref
      ..cbData = data.length
      ..pbData = inputPtr;
    entropyBlob.ref
      ..cbData = entropyBytes.length
      ..pbData = entropyPtr;
    final fn = encrypt ? fns.protect : fns.unprotect;
    final rc = fn(
      inBlob,
      nullptr,
      entropyBlob,
      nullptr,
      nullptr,
      _cryptProtectUiForbidden,
      outBlob,
    );
    if (rc == 0) {
      throw DatabaseKeyException(encrypt ? 'Windows DPAPI 加密数据库密钥失败' : 'Windows DPAPI 解密数据库密钥失败');
    }
    try {
      return Uint8List.fromList(outBlob.ref.pbData.asTypedList(outBlob.ref.cbData));
    } finally {
      if (outBlob.ref.pbData != nullptr) {
        fns.localFree(outBlob.ref.pbData.cast());
      }
    }
  } finally {
    calloc
      ..free(inputPtr)
      ..free(entropyPtr)
      ..free(inBlob)
      ..free(entropyBlob)
      ..free(outBlob);
  }
}

Uint8List _dpapiProtect(List<int> plain) => _dpapiCall(plain, encrypt: true);
Uint8List _dpapiUnprotect(List<int> cipher) => _dpapiCall(cipher, encrypt: false);