// 加密备份 / 恢复：`.gtbackup` = AES-256-GCM(PBKDF2-HMAC-SHA256) 加密的 zip，
// zip 内含 manifest.json 与 gzip 压缩后的 database.sqlite.gz。
//
// 格式（v1）：
//   magic "GTBKP001"(8) | salt(16) | nonce(12) | mac(16) | ciphertext
// 其中 ciphertext/mac 为对 zip 字节的 AES-256-GCM 加密结果，AAD = magic|salt|nonce。
// 快照阶段通过 `sqlcipher_export` 导出**明文**独立数据库再放入备份（外层由口令 AES-256-GCM 加密），
// 这样备份可在新机器/新密钥下恢复（恢复时按目标机本地密钥重新加密入库）。
// 本文件不打印/不记录口令与任何业务金额。

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sq;

import '../database.dart';
import '../security/db_crypto.dart';
import '../security/sensitive_redactor.dart';

/// 备份进度回调（阶段文案 + 0..1 进度，未知阶段为 null）。
typedef BackupProgress = Future<void> Function(String label, double? progress);

/// 备份/恢复业务异常：消息可直接展示给用户（不含口令）。
class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 本地备份文件信息。
class BackupInfo {
  const BackupInfo({
    required this.path,
    required this.name,
    required this.modifiedAt,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final DateTime modifiedAt;
  final int sizeBytes;
}

/// 备份内 manifest.json 的解析结果。
class BackupManifest {
  const BackupManifest({
    required this.createdAt,
    required this.formatVersion,
    this.dbBytes,
    this.note,
  });

  final String createdAt;
  final int formatVersion;
  final int? dbBytes;
  final String? note;

  DateTime? get createdAtLocal => DateTime.tryParse(createdAt)?.toLocal();
}

class BackupService {
  BackupService(this.db);

  final AppDatabase db;

  static const String fileExtension = '.gtbackup';
  static const String formatName = 'grid_trade.backup';
  static const int formatVersion = 1;
  static const int minPasswordLength = 6;

  static const int _pbkdf2Iterations = 210000;
  static const String _magic = 'GTBKP001';
  static const int _saltLen = 16;
  static const int _nonceLen = 12;
  static const int _macLen = 16;
  static const int _headerLen = 8 + _saltLen + _nonceLen + _macLen;

  /// 备份目录：与数据库同级的 `backups/`；`GRID_TRADE_DB` 自定义路径时自动随之变化。
  static String defaultBackupDir(String dbPath) => p.join(p.dirname(dbPath), 'backups');

  /// 列出现有 `.gtbackup` 文件（按修改时间倒序）。
  static Future<List<BackupInfo>> listBackups(String backupDir) async {
    final dir = Directory(backupDir);
    if (!await dir.exists()) return const [];
    final out = <BackupInfo>[];
    await for (final e in dir.list(followLinks: false)) {
      if (e is! File || !e.path.toLowerCase().endsWith(fileExtension)) continue;
      final st = await e.stat();
      out.add(BackupInfo(
        path: e.path,
        name: p.basename(e.path),
        modifiedAt: st.modified.toLocal(),
        sizeBytes: st.size,
      ));
    }
    out.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return out;
  }

  /// 生成一份加密备份并返回文件信息。
  Future<BackupInfo> createBackup({
    required String password,
    required String backupDir,
    String? note,
    BackupProgress? onProgress,
  }) async {
    if (password.length < minPasswordLength) {
      throw const BackupException('备份口令至少 $minPasswordLength 位');
    }
    final tmpDir = await Directory.systemTemp.createTemp('grid_trade_backup_');
    try {
      await onProgress?.call('生成数据库一致性快照…', 0.03);
      final snap = File(p.join(tmpDir.path, 'database.sqlite'));
      // 用当前连接（已带 key）执行 sqlcipher_export 导出明文快照；
      // 这样无论源库是否 SQLCipher 加密，快照都是可移植的明文 SQLite（外层仍加密）。
      final escaped = snap.path.replaceAll("'", "''");
      await db.customStatement("ATTACH DATABASE '$escaped' AS backup_plain KEY ''");
      try {
        await db.customSelect("SELECT sqlcipher_export('backup_plain')").get();
      } finally {
        await db.customStatement('DETACH DATABASE backup_plain');
      }
      final dbBytes = await snap.length();

      await onProgress?.call('压缩快照…', 0.10);
      final gz = File(p.join(tmpDir.path, 'database.sqlite.gz'));
      await _gzipFile(snap, gz, onProgress: (r) {
        if (onProgress != null) {
          // 0.10 .. 0.55
          onProgress('压缩快照…', 0.10 + 0.45 * r.clamp(0.0, 1.0));
        }
      });
      final gzBytes = await gz.readAsBytes();

      final manifest = <String, Object?>{
        'format': formatName,
        'formatVersion': formatVersion,
        'app': 'grid_trade',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'dbBytes': dbBytes,
        'gzBytes': gzBytes.length,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      };
      final manifestBytes = utf8.encode(jsonEncode(manifest));
      final archive = Archive()
        ..addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes))
        ..addFile(ArchiveFile('database.sqlite.gz', gzBytes.length, gzBytes));
      await onProgress?.call('打包备份…', 0.58);
      // 已经 gzip 过，zip 层用 store 避免无意义的二次压缩与额外 CPU。
      final zipBytes = ZipEncoder().encode(archive, level: 0);
      if (zipBytes == null) throw const BackupException('打包备份失败');

      await onProgress?.call('加密备份（AES-256-GCM）…', 0.68);
      final envelope = await _encrypt(zipBytes, password);

      await onProgress?.call('写入备份文件…', 0.95);
      await Directory(backupDir).create(recursive: true);
      final outPath = await _uniquePath(backupDir);
      final tmpOut = File('$outPath.tmp');
      await tmpOut.writeAsBytes(envelope, flush: true);
      await tmpOut.rename(outPath);
      final st = await File(outPath).stat();
      await onProgress?.call('备份完成', 1.0);
      return BackupInfo(
        path: outPath,
        name: p.basename(outPath),
        modifiedAt: st.modified.toLocal(),
        sizeBytes: st.size,
      );
    } finally {
      try {
        await tmpDir.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// 解密 `.gtbackup`、校验并写出恢复用的 SQLite 文件；失败抛出 [BackupException]。
  ///
  /// [targetKey] 非空时，把备份内的明文 SQLite 按目标机本地密钥重新加密后写入 [outSqlitePath]
  /// （支持在新机器/新密钥上恢复）；为空则直接写出明文库（仅测试/兼容）。
  static Future<BackupManifest> restoreToFile({
    required String backupPath,
    required String password,
    required String outSqlitePath,
    String? targetKey,
    BackupProgress? onProgress,
  }) async {
    if (password.isEmpty) throw const BackupException('请输入备份口令');
    final file = File(backupPath);
    if (!await file.exists()) throw BackupException('备份文件不存在：$backupPath');
    final bytes = await file.readAsBytes();
    if (bytes.length < _headerLen) throw const BackupException('备份文件无效或已损坏');

    await onProgress?.call('校验备份口令并解密…', 0.15);
    final zipBytes = await _decrypt(bytes, password);

    await onProgress?.call('解包备份…', 0.45);
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes, verify: true);
    } catch (_) {
      throw const BackupException('备份文件无效或已损坏');
    }
    ArchiveFile? manifestFile;
    ArchiveFile? dbFile;
    for (final f in archive.files) {
      if (f.name == 'manifest.json') manifestFile = f;
      if (f.name == 'database.sqlite.gz') dbFile = f;
    }
    if (manifestFile == null || dbFile == null) {
      throw const BackupException('备份文件内容不完整（缺少 manifest 或数据库）');
    }
    final manifest = _parseManifest(_fileBytes(manifestFile));

    await onProgress?.call('还原数据库文件…', 0.55);
    final gzBytes = _fileBytes(dbFile);
    final out = File(outSqlitePath);
    await out.parent.create(recursive: true);
    if (await out.exists()) await out.delete();
    final encrypt = targetKey != null && targetKey.isNotEmpty;
    final plain = encrypt ? File('$outSqlitePath.plain.tmp') : out;
    if (await plain.exists()) await plain.delete();
    try {
      await _gunzipToFile(gzBytes, plain, onProgress: (r) {
        if (onProgress != null) {
          // 0.55 .. 0.85
          onProgress('还原数据库文件…', 0.55 + 0.30 * r.clamp(0.0, 1.0));
        }
      });
      await onProgress?.call('校验数据库完整性…', 0.9);
      _validateSqlite(plain);
      if (encrypt) {
        await onProgress?.call('按本机密钥重新加密数据库…', 0.93);
        try {
          await encryptPlaintextDatabase(path: plain.path, keyHex: targetKey);
        } on DatabaseKeyException catch (e) {
          throw BackupException('按本机密钥加密恢复库失败：${e.message}');
        }
        if (await out.exists()) await out.delete();
        await plain.rename(out.path);
      }
    } catch (e) {
      for (final f in [out, plain]) {
        try {
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
      if (e is BackupException) rethrow;
      throw BackupException('还原失败：${redactErrorMessage(e)}');
    } finally {
      if (encrypt) {
        try {
          if (await plain.exists()) await plain.delete();
        } catch (_) {}
      }
    }
    await onProgress?.call('备份校验通过', 1.0);
    return manifest;
  }

  static BackupManifest _parseManifest(List<int> bytes) {
    try {
      final m = jsonDecode(utf8.decode(bytes));
      if (m is! Map) throw const FormatException('manifest 不是对象');
      if (m['format'] != formatName) throw const FormatException('格式不匹配');
      final fv = m['formatVersion'];
      final version = fv is num ? fv.toInt() : 0;
      if (version < 1 || version > formatVersion) {
        throw FormatException('不支持的备份版本：$fv');
      }
      final created = m['createdAt'];
      final dbBytes = m['dbBytes'];
      final note = m['note'];
      return BackupManifest(
        createdAt: created is String ? created : '',
        formatVersion: version,
        dbBytes: dbBytes is num ? dbBytes.toInt() : null,
        note: note is String ? note : null,
      );
    } catch (e) {
      if (e is BackupException) rethrow;
      throw const BackupException('备份清单无效或已损坏');
    }
  }

  static void _validateSqlite(File f) {
    if (!f.existsSync() || f.lengthSync() == 0) {
      throw const BackupException('备份内数据库为空');
    }
    sq.Database? restored;
    try {
      restored = sq.sqlite3.open(f.path);
      final qc = restored.select('PRAGMA quick_check');
      final first = qc.isEmpty ? null : qc.first.values.first;
      if (first != 'ok') throw const BackupException('备份内数据库完整性校验失败');
      final meta = restored.select(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'app_meta'",
      );
      if (meta.isEmpty) throw const BackupException('备份内不是有效的网格交易数据库');
    } on BackupException {
      rethrow;
    } catch (e) {
      throw BackupException('备份内数据库无法读取：${redactErrorMessage(e)}');
    } finally {
      restored?.close();
    }
  }

  static Future<Uint8List> _encrypt(List<int> plain, String password) async {
    final salt = _randomBytes(_saltLen);
    final nonce = _randomBytes(_nonceLen);
    final key = await _deriveKey(password, salt);
    final header = <int>[...utf8.encode(_magic), ...salt, ...nonce];
    final gcm = AesGcm.with256bits();
    final box = await gcm.encrypt(plain, secretKey: key, nonce: nonce, aad: header);
    final b = BytesBuilder(copy: false)
      ..add(header)
      ..add(box.mac.bytes)
      ..add(box.cipherText);
    return b.toBytes();
  }

  static Future<List<int>> _decrypt(List<int> envelope, String password) async {
    final head = envelope.sublist(0, 8);
    if (utf8.decode(head, allowMalformed: true) != _magic) {
      throw const BackupException('不是有效的 .gtbackup 备份文件');
    }
    final salt = envelope.sublist(8, 8 + _saltLen);
    final nonce = envelope.sublist(8 + _saltLen, 8 + _saltLen + _nonceLen);
    final mac = envelope.sublist(8 + _saltLen + _nonceLen, _headerLen);
    final cipher = envelope.sublist(_headerLen);
    final header = envelope.sublist(0, 8 + _saltLen + _nonceLen);
    final key = await _deriveKey(password, salt);
    final gcm = AesGcm.with256bits();
    try {
      final clear = await gcm.decrypt(
        SecretBox(cipher, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
        aad: header,
      );
      return clear;
    } on SecretBoxAuthenticationError {
      throw const BackupException('口令错误或备份文件已损坏');
    } catch (_) {
      throw const BackupException('口令错误或备份文件已损坏');
    }
  }

  static Future<SecretKey> _deriveKey(String password, List<int> salt) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _pbkdf2Iterations,
      bits: 256,
    );
    return pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
  }

  static List<int> _randomBytes(int n) {
    final r = Random.secure();
    return List<int>.generate(n, (_) => r.nextInt(256));
  }

  static List<int> _fileBytes(ArchiveFile f) {
    final c = f.content;
    if (c is List<int>) return c;
    if (c is Uint8List) return c;
    throw const BackupException('备份文件内容无法读取');
  }

  static Future<void> _gzipFile(File src, File dst, {void Function(double)? onProgress}) async {
    final total = await src.length();
    final sink = dst.openWrite();
    final enc = gzip.encoder.startChunkedConversion(sink);
    var read = 0;
    try {
      await for (final chunk in src.openRead()) {
        enc.add(chunk);
        read += chunk.length;
        if (total > 0) onProgress?.call(read / total);
      }
      enc.close();
      await sink.close();
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      rethrow;
    }
  }

  static Future<void> _gunzipToFile(List<int> gz, File dst, {void Function(double)? onProgress}) async {
    final sink = dst.openWrite();
    final dec = gzip.decoder.startChunkedConversion(sink);
    const step = 1 << 20;
    try {
      for (var i = 0; i < gz.length; i += step) {
        final end = i + step > gz.length ? gz.length : i + step;
        dec.add(gz.sublist(i, end));
        if (gz.isNotEmpty) onProgress?.call(end / gz.length);
      }
      dec.close();
      await sink.close();
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      rethrow;
    }
  }

  static Future<String> _uniquePath(String backupDir) async {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
    var path = p.join(backupDir, 'grid_trade_$stamp$fileExtension');
    var i = 2;
    while (await File(path).exists()) {
      path = p.join(backupDir, 'grid_trade_${stamp}_$i$fileExtension');
      i++;
    }
    return path;
  }
}