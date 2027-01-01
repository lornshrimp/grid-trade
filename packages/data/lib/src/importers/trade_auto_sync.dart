// 同步交易流水（v0.8）：检查 家庭资产数据.xlsx（只读其中的交易流水工作表）与 交割单 文件夹，
// 有新流水时并入本地库，并按需增量重算。
//
// 触发时机（v0.9 起）：打开软件时检查一次 + 用户手动点「立即检查并同步 / 同步并计算」，不做定时轮询
// —— 交割单一天只更新一次，定时扫描没有收益。
//
// 规则：
//  - Excel：只调用 [ExcelImporters.parseTrades]（自动定位交易流水表，其它工作表一概不读）；
//          解析结果与库内 交割单 来源（import_batch 前缀 `jt-`）语义去重后入库（批次前缀仍为 `tr-`）。
//  - 交割单：文件夹内 .xls/.csv/.txt（跳过 `~$` 与隐藏文件）逐个解析；文件间按 dedupKey（内容 + 成交编号
//          + 文件内同内容序号）去重；入库批次前缀 `jt-`；
//          对库内全部已有流水做跨来源语义去重（与 Excel 重合的一笔只留一条）。
//  - 忽略代码（v1.0.6）：设置里的 excludedCodes 对 Excel 与交割单同样生效——命中即整行忽略、不入库
//          （不写 fact_trades、不建 dim_accounts；ImportService.importTrades 统一过滤）。已在库里的残留由
//          IgnoredCodesService.purge 在打开软件/保存忽略清单时清掉。
//  - 只增不删：Excel 里删掉某行、或交割单文件被移走，都不会删除库里已有流水（避免误删历史）。
//  - 文件被其它程序占用/读取失败：记入 warnings 并把指纹置空，用户关掉占用程序后再点一次即可重试。
//  - 指纹 = Excel 的 大小+修改时间 + 交割单目录内候选文件的 名称/大小/修改时间 列表哈希；未变则整轮跳过。
//  - 有新流水时调用 [TrackingService.invalidateLedgerAndCalc] 清 L2–L6，由调用方触发增量重算。
//
// 设置与状态存 `app_meta`（JSON）：`trade_autosync.settings` / `trade_autosync.state`。

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../calc/tracking_service.dart';
import '../database.dart';
import '../import_service.dart';
import '../ledger/trade_ledger.dart' show kBrokerBatchPrefix, kImportBatchPrefix;
import 'broker_statement.dart';
import 'excel_importers.dart';
import 'xlsx_reader.dart' show fnv1a64Hex;

/// 自动同步设置。默认值面向自用开箱即用（路径由 app 层按「家庭财务」目录补全），
/// 其它券商/目录结构不同的用户可在「数据管理」里改路径、忽略代码、持有人/渠道名称。
class TradeAutoSyncSettings {
  const TradeAutoSyncSettings({
    this.enabled = true,
    this.excelPath = '',
    this.brokerDir = '',
    this.excludedCodes = const {'949999'},
    this.holder = BrokerStatementParser.defaultHolder,
    this.channel = BrokerStatementParser.defaultChannel,
  });

  /// 是否在打开软件时自动检查一次（关掉后仍可手动「立即检查并同步」）。
  final bool enabled;

  /// 家庭资产数据.xlsx 的绝对路径（只读其交易流水工作表）。
  final String excelPath;

  /// 交割单文件夹的绝对路径。
  final String brokerDir;

  /// 整行忽略、不入库的证券代码（大写；默认 949999 闲置资金理财）。v1.0.6 起同时作用于 Excel 与交割单：
  /// 命中这份清单的行在导入时整行跳过（不写 fact_trades、不建 dim_accounts）。
  final Set<String> excludedCodes;

  /// 交割单无「持有人 / 投资渠道」列时补齐账户维度的默认值。
  final String holder;
  final String channel;

  TradeAutoSyncSettings copyWith({
    bool? enabled,
    String? excelPath,
    String? brokerDir,
    Set<String>? excludedCodes,
    String? holder,
    String? channel,
  }) =>
      TradeAutoSyncSettings(
        enabled: enabled ?? this.enabled,
        excelPath: excelPath ?? this.excelPath,
        brokerDir: brokerDir ?? this.brokerDir,
        excludedCodes: excludedCodes ?? this.excludedCodes,
        holder: holder ?? this.holder,
        channel: channel ?? this.channel,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'excelPath': excelPath,
        'brokerDir': brokerDir,
        'excludedCodes': excludedCodes.toList()..sort(),
        'holder': holder,
        'channel': channel,
      };

  factory TradeAutoSyncSettings.fromJson(Map<String, dynamic> j) {
    final codes = (j['excludedCodes'] as List?)?.map((e) => '$e'.trim().toUpperCase()).where((e) => e.isNotEmpty).toSet();
    return TradeAutoSyncSettings(
      enabled: j['enabled'] is bool ? j['enabled'] as bool : true,
      excelPath: '${j['excelPath'] ?? ''}',
      brokerDir: '${j['brokerDir'] ?? ''}',
      excludedCodes: codes ?? {'949999'},
      holder: '${j['holder'] ?? ''}'.trim().isEmpty ? BrokerStatementParser.defaultHolder : '${j['holder']}'.trim(),
      channel: '${j['channel'] ?? ''}'.trim().isEmpty ? BrokerStatementParser.defaultChannel : '${j['channel']}'.trim(),
    );
  }
}

/// 上次自动同步的状态（用于指纹比对与界面「上次检查」展示）。
class TradeAutoSyncState {
  const TradeAutoSyncState({this.fingerprint, this.lastRunAt, this.lastResult, this.lastInserted = 0});

  /// 上次成功扫描时的来源指纹（空 = 需要下一轮重试）。
  final String? fingerprint;

  /// 上次运行时间（UTC ISO8601）。
  final String? lastRunAt;

  /// 上次结果摘要（面向用户的中文）。
  final String? lastResult;

  /// 上次新增流水笔数。
  final int lastInserted;

  Map<String, dynamic> toJson() => {
        'fingerprint': fingerprint,
        'lastRunAt': lastRunAt,
        'lastResult': lastResult,
        'lastInserted': lastInserted,
      };

  factory TradeAutoSyncState.fromJson(Map<String, dynamic> j) => TradeAutoSyncState(
        fingerprint: j['fingerprint'] == null ? null : '${j['fingerprint']}',
        lastRunAt: j['lastRunAt'] == null ? null : '${j['lastRunAt']}',
        lastResult: j['lastResult'] == null ? null : '${j['lastResult']}',
        lastInserted: j['lastInserted'] is num ? (j['lastInserted'] as num).toInt() : 0,
      );
}

/// 一轮自动同步的结果。
class TradeAutoSyncResult {
  const TradeAutoSyncResult({
    required this.ran,
    this.unchanged = false,
    this.inserted = 0,
    this.excelInserted = 0,
    this.brokerInserted = 0,
    this.duplicatesSkipped = 0,
    this.excludedRows = 0,
    this.filesScanned = 0,
    this.warnings = const [],
    this.retryable = false,
    this.summary = '',
  });

  /// 是否真正执行了扫描（false 表示指纹未变直接跳过）。
  final bool ran;
  final bool unchanged;

  /// 新增入库总笔数 = [excelInserted] + [brokerInserted]。
  final int inserted;
  final int excelInserted;
  final int brokerInserted;

  /// 因重复 / 库内已存在（语义相同）而跳过的笔数。
  final int duplicatesSkipped;

  /// 命中忽略代码被整行忽略的行数（v1.0.6 起 Excel 与交割单都计入）。
  final int excludedRows;

  /// 扫描的交割单文件数。
  final int filesScanned;

  /// 非阻断的警告（未找到路径、个别文件解析失败等）。
  final List<String> warnings;

  /// 是否有「暂时性失败」（文件被占用 / 读取异常），需要用户处理后再点一次（无定时轮询）。
  final bool retryable;

  /// 面向用户的一句话结果。
  final String summary;
}

/// 自动同步服务（纯数据层，不依赖 Flutter；定时器与界面在 app 层）。
class TradeAutoSyncService {
  TradeAutoSyncService(this.db);

  static const String settingsKey = 'trade_autosync.settings';
  static const String stateKey = 'trade_autosync.state';

  final AppDatabase db;

  Future<String?> _getMeta(String key) async {
    final safe = key.replaceAll("'", "''");
    final rows = await db.customSelect("SELECT value FROM app_meta WHERE key = '$safe'").get();
    if (rows.isEmpty) return null;
    final v = rows.first.data['value'];
    return v == null ? null : '$v';
  }

  Future<void> _setMeta(String key, String value) async {
    await db.customStatement(
      'INSERT INTO app_meta (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [key, value],
    );
  }

  /// 读取设置；从未保存过或内容损坏时返回 [fallback]。
  Future<TradeAutoSyncSettings> loadSettings(TradeAutoSyncSettings fallback) async {
    final raw = await _getMeta(settingsKey);
    if (raw == null || raw.trim().isEmpty) return fallback;
    try {
      final j = jsonDecode(raw);
      if (j is Map<String, dynamic>) return TradeAutoSyncSettings.fromJson(j);
    } catch (_) {
      // 损坏 → 回退默认
    }
    return fallback;
  }

  Future<void> saveSettings(TradeAutoSyncSettings s) => _setMeta(settingsKey, jsonEncode(s.toJson()));

  Future<TradeAutoSyncState> loadState() async {
    final raw = await _getMeta(stateKey);
    if (raw == null || raw.trim().isEmpty) return const TradeAutoSyncState();
    try {
      final j = jsonDecode(raw);
      if (j is Map<String, dynamic>) return TradeAutoSyncState.fromJson(j);
    } catch (_) {
      // ignore
    }
    return const TradeAutoSyncState();
  }

  Future<void> _saveState(TradeAutoSyncState s) => _setMeta(stateKey, jsonEncode(s.toJson()));

  /// 候选交割单文件：.xls / .csv / .txt，跳过 Office 临时文件 `~$…` 与隐藏文件（`.` 开头）。
  static bool isBrokerFile(String name) {
    final lower = name.toLowerCase();
    if (lower.startsWith('~\$') || lower.startsWith('.')) return false;
    return lower.endsWith('.xls') || lower.endsWith('.csv') || lower.endsWith('.txt');
  }

  static String _baseName(String path) {
    final i = path.lastIndexOf(Platform.pathSeparator);
    final j = path.lastIndexOf('/');
    final k = i > j ? i : j;
    return k < 0 ? path : path.substring(k + 1);
  }

  /// 来源指纹：Excel（存在 + 大小 + 修改时间）与交割单目录内候选文件（文件名/大小/修改时间，排序）的哈希。
  /// 只做 stat，不读文件内容；未变即可跳过整轮同步。
  Future<String> fingerprintFor(TradeAutoSyncSettings s) async {
    final b = StringBuffer();
    final excelPath = s.excelPath.trim();
    if (excelPath.isNotEmpty) {
      try {
        final f = File(excelPath);
        if (await f.exists()) {
          final st = await f.stat();
          b.write('x|${st.size}|${st.modified.millisecondsSinceEpoch};');
        } else {
          b.write('x|-;');
        }
      } catch (_) {
        b.write('x|-;');
      }
    } else {
      b.write('x|-;');
    }
    final dirPath = s.brokerDir.trim();
    if (dirPath.isNotEmpty) {
      try {
        final dir = Directory(dirPath);
        if (await dir.exists()) {
          final entries = <String>[];
          await for (final e in dir.list(followLinks: false)) {
            if (e is! File) continue;
            final name = _baseName(e.path);
            if (!isBrokerFile(name)) continue;
            try {
              final st = await e.stat();
              entries.add('$name|${st.size}|${st.modified.millisecondsSinceEpoch}');
            } catch (_) {
              // 文件刚消失：忽略，下一轮指纹自然变化
            }
          }
          entries.sort();
          b.write('d|${entries.join(',')};');
        } else {
          b.write('d|-;');
        }
      } catch (_) {
        b.write('d|-;');
      }
    } else {
      b.write('d|-;');
    }
    // 忽略代码/默认账户变化也应触发一次重扫（例如用户新加了要剔除的代码）。
    b.write('e|${(s.excludedCodes.toList()..sort()).join(',')}|${s.holder}|${s.channel};');
    return fnv1a64Hex(b.toString());
  }

  static String _brief(Object e) {
    final t = '$e'.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length > 80 ? '${t.substring(0, 80)}…' : t;
  }

  /// 执行一轮同步。
  ///
  /// [force] 为 false 且指纹与上次成功扫描一致时直接返回 `ran:false, unchanged:true`；
  /// 用户点「立即检查并同步」可传 true 强制重扫（仍靠幂等/语义去重保证不会重复入库）。
  Future<TradeAutoSyncResult> sync({bool force = false, TradeAutoSyncSettings? settingsOverride}) async {
    final s = settingsOverride ?? await loadSettings(const TradeAutoSyncSettings());
    final prev = await loadState();
    final fp = await fingerprintFor(s);
    if (!force && prev.fingerprint != null && prev.fingerprint!.isNotEmpty && prev.fingerprint == fp) {
      return TradeAutoSyncResult(
        ran: false,
        unchanged: true,
        summary: prev.lastResult ?? '没有变化',
      );
    }

    final warnings = <String>[];
    var retryable = false;
    var excelInserted = 0;
    var brokerInserted = 0;
    var dupSkipped = 0;
    var excluded = 0;
    var filesScanned = 0;
    final svc = ImportService(db);

    // 1) 家庭资产数据.xlsx → 只读交易流水工作表（其它表一概不读）
    final excelPath = s.excelPath.trim();
    if (excelPath.isNotEmpty) {
      final f = File(excelPath);
      if (!await f.exists()) {
        warnings.add('未找到 Excel：${_baseName(excelPath)}');
      } else {
        try {
          final bytes = Uint8List.fromList(await f.readAsBytes());
          final pre = ExcelImporters.parseTrades(bytes);
          if (pre.rows.isEmpty) {
            warnings.add('Excel 未解析到交易流水${pre.errors.isEmpty ? '' : '：${pre.errors.first.message}'}');
          } else {
            final sum = await svc.importTrades(
              pre.rows,
              sourceFile: _baseName(excelPath),
              note: '自动同步（${_baseName(excelPath)} 变动）',
              semanticSkip: true,
              semanticSkipBatchPrefix: kBrokerBatchPrefix,
              batchPrefix: kImportBatchPrefix.replaceAll('-', ''),
              excludedCodes: s.excludedCodes,
            );
            excelInserted = sum.inserted;
            excluded += sum.excludedByIgnore; // v1.0.6：Excel 命中忽略代码同样整行不入库
            dupSkipped += pre.rows.length - sum.inserted - sum.excludedByIgnore;
            if (pre.errors.isNotEmpty) {
              warnings.add('Excel 有 ${pre.errors.length} 行无法解析（首条：${pre.errors.first}）');
            }
          }
        } catch (e) {
          retryable = true;
          warnings.add('Excel 读取失败（可能正被占用，关掉 Excel 后再点「立即检查并同步」即可）：${_brief(e)}');
        }
      }
    }

    // 2) 交割单文件夹 → 逐个解析 → 跨文件按 dedupKey 去重 → 整批入库（批次前缀 jt-）
    final brokerDir = s.brokerDir.trim();
    if (brokerDir.isNotEmpty) {
      final dir = Directory(brokerDir);
      if (!await dir.exists()) {
        warnings.add('未找到交割单文件夹：${_baseName(brokerDir)}');
      } else {
        final files = <File>[];
        await for (final e in dir.list(followLinks: false)) {
          if (e is File && isBrokerFile(_baseName(e.path))) files.add(e);
        }
        files.sort((a, b) => _baseName(a.path).compareTo(_baseName(b.path)));
        final drafts = <TradeDraft>[];
        final seenKeys = <String>{};
        for (final f in files) {
          filesScanned++;
          final name = _baseName(f.path);
          final Uint8List bytes;
          try {
            bytes = Uint8List.fromList(await f.readAsBytes());
          } catch (e) {
            // 被其它程序独占 / 刚被移走：稍后重试，不影响其它文件
            retryable = true;
            warnings.add('交割单「$name」暂时无法读取（关掉占用它的程序后再点一次）');
            continue;
          }
          final r = BrokerStatementParser.parseBytes(
            bytes,
            fileName: name,
            excludedCodes: s.excludedCodes,
            defaultHolder: s.holder,
            defaultChannel: s.channel,
          );
          excluded += r.excludedRows;
          for (final d in r.rows) {
            // 跨文件去重：同一笔交易出现在多份交割单（后导出的文件含前一日尾部行）同键只留一条。
            if (seenKeys.add(d.dedupKey)) drafts.add(d);
          }
          if (r.errors.isNotEmpty) {
            warnings.add('交割单「$name」有 ${r.errors.length} 处未导入（首条：${r.errors.first}）');
          }
        }
        if (drafts.isNotEmpty) {
          final sum = await svc.importTrades(
            drafts,
            sourceFile: '交割单（自动同步）',
            note: '自动同步（交割单 $filesScanned 个文件）',
            semanticSkip: true,
            batchPrefix: kBrokerBatchPrefix.replaceAll('-', ''),
            excludedCodes: s.excludedCodes,
          );
          brokerInserted = sum.inserted;
          excluded += sum.excludedByIgnore;
          dupSkipped += drafts.length - sum.inserted - sum.excludedByIgnore;
        }
      }
    }

    final inserted = excelInserted + brokerInserted;
    final parts = <String>[
      if (inserted > 0) '新增 $inserted 笔（Excel $excelInserted / 交割单 $brokerInserted）',
      if (dupSkipped > 0) '跳过重复或已存在 $dupSkipped 笔',
      if (excluded > 0) '剔除忽略代码 $excluded 行',
      if (filesScanned > 0) '扫描交割单 $filesScanned 个文件',
    ];
    final head = inserted > 0
        ? '已自动同步交易流水'
        : (warnings.isEmpty ? '已检查，无新增流水' : '已检查，无新增流水');
    final warnText = warnings.isEmpty
        ? ''
        : '（${warnings.take(3).join('；')}${warnings.length > 3 ? ' 等 ${warnings.length} 条' : ''}）';
    final summary = '$head${parts.isEmpty ? '' : '：${parts.join('，')}'}$warnText';

    await _saveState(
      TradeAutoSyncState(
        fingerprint: retryable ? '' : fp,
        lastRunAt: DateTime.now().toUtc().toIso8601String(),
        lastResult: summary,
        lastInserted: inserted,
      ),
    );

    if (inserted > 0) {
      // 交易流水变化 → 清 L2–L6 物化与水位（保留行情/指标可复用部分由管线增量处理），由调用方触发重算。
      await TrackingService(db).invalidateLedgerAndCalc();
    }

    return TradeAutoSyncResult(
      ran: true,
      inserted: inserted,
      excelInserted: excelInserted,
      brokerInserted: brokerInserted,
      duplicatesSkipped: dupSkipped,
      excludedRows: excluded,
      filesScanned: filesScanned,
      warnings: warnings,
      retryable: retryable,
      summary: summary,
    );
  }
}