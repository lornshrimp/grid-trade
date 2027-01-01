// 后台任务：行情同步 + 计算可以在独立 isolate 中运行，主 isolate 只负责刷新进度和界面。
//
// 注意：Dart isolate 之间不能共享 Drift 数据库连接，因此后台 isolate 会用同一个数据库文件
// 重新打开一个连接（SQLite WAL 模式允许读写并发）；主线程连接只做界面查询，不执行写操作。

import 'dart:async';
import 'dart:isolate';

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';

typedef JobProgress = Future<void> Function(String label, double? progress, [String? stage]);

/// 后台任务取消句柄（v1.0 需求 2.4）：任务运行器把「通知后台 isolate 取消」的闭包装进来，
/// 控制器只调 [cancel]；后台在段边界 / 标的边界读到标志后抛 [JobCancelled]。
class BackgroundJobControl {
  void Function()? _cancel;
  bool _requested = false;

  /// 取消请求是否已发出（运行器在 isolate 握手完成后会补发一次）。
  bool get requested => _requested;

  /// 运行器挂接实际发送通道。
  void attach(void Function() fn) {
    _cancel = fn;
    if (_requested) fn();
  }

  void cancel() {
    _requested = true;
    _cancel?.call();
  }
}

FallbackMarketDataProvider _openProvider() {
  final em = EastMoneyProvider(minInterval: const Duration(milliseconds: 350));
  final tc = TencentProvider(minInterval: const Duration(milliseconds: 300));
  return FallbackMarketDataProvider([tc, em]);
}

Future<void> _saveMarketSource(AppDatabase db, MarketDataProvider provider) async {
  final name = provider.name;
  if (name != 'eastmoney' && name != 'tencent') return;
  await db.customStatement(
    'INSERT INTO app_meta (key, value) VALUES (?, ?) '
    'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
    ['market_source', name],
  );
}

Future<String> runSyncCalendarJob(AppDatabase db, JobProgress progress) async {
  await progress('同步交易日历（2019-05 起）…', null);
  final provider = _openProvider();
  try {
    final svc = MarketSyncService(db, provider);
    final n = await svc.syncCalendar();
    await _saveMarketSource(db, provider);
    return '交易日历同步完成：共 $n 个交易日（2019-05 起，完整交易日截止 ${svc.completeEndDate()}）';
  } finally {
    provider.close();
  }
}

Future<String> runCalcJob(
  AppDatabase db,
  JobProgress progress, {
  required bool full,
  bool Function()? isCancelled,
  Map<String, Object?>? metrics,
  CalcScope? scope,
}) async {
  await progress(
    scope != null
        ? '按受影响范围重算…'
        : (full ? '全量重算中（约 1–2 分钟）…' : '增量计算中…'),
    null,
    'calc',
  );
  final p = await ParamSetService(db).loadDefault();
  final rep = await CalcPipeline(
    db,
    params: p,
    onProgress: (label, pr) => progress(label, pr, 'calc'),
    isCancelled: isCancelled,
    scope: scope,
  ).run(full: full);
  metrics?['decisionDate'] = rep.upToDate;
  metrics?['tradingDays'] = rep.tradingDays;
  final how = rep.scoped ? '局部（只重写受影响账户与日期）' : (full ? '全量' : '增量');
  return '计算完成（${rep.mode == CalcMode.v2 ? 'v2 交易日口径' : 'compat 自然日口径'}，$how）：'
      '交易日 ${rep.tradingDays}（${rep.fromDate ?? '—'} .. ${rep.upToDate ?? '—'}）；'
      '写入 持仓 ${rep.positionRows} / 账户日级 ${rep.accountDailyRows} / 指标 ${rep.indicatorRows} / '
      '阈值 ${rep.thresholdRows} / 决策 ${rep.decisionRows} 行，耗时 ${(rep.elapsedMs / 1000).toStringAsFixed(1)} 秒';
}

/// 创建加密备份（在后台 isolate 中执行：VACUUM INTO 快照 → gzip → zip → AES-256-GCM）。
Future<String> runBackupJob(AppDatabase db, String dbPath, JobProgress progress, {required String password}) async {
  final dir = BackupService.defaultBackupDir(dbPath);
  final info = await BackupService(db).createBackup(
    password: password,
    backupDir: dir,
    onProgress: progress,
  );
  return '已创建加密备份：${info.name}（${_fmtBytes(info.sizeBytes)}，AES-256-GCM，目录：$dir）';
}

/// 解密并校验备份到临时 SQLite 文件，供主线程关闭旧连接后原子替换。
Future<String> runRestorePrepareJob(
  JobProgress progress, {
  required String backupPath,
  required String password,
  required String outPath,
  String? targetKey,
}) async {
  final m = await BackupService.restoreToFile(
    backupPath: backupPath,
    password: password,
    outSqlitePath: outPath,
    targetKey: targetKey,
    onProgress: progress,
  );
  final t = m.createdAtLocal;
  String when = '未知时间';
  if (t != null) {
    String two(int n) => n.toString().padLeft(2, '0');
    when = '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }
  return '备份校验通过（备份时间 $when）';
}

String _fmtBytes(int n) {
  if (n < 1024) return '$n B';
  if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  if (n < 1024 * 1024 * 1024) return '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(n / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// 参数变更后的自动重算：L4–L6 已在保存参数时原子清空并写入 recalc_queue；
/// 这里按新默认参数执行增量计算（L4–L6 水位已清空 → 自动重建 L4–L6，保留 L2/L3 账本），并回写队列状态。
Future<String> runParamsRecalcJob(AppDatabase db, JobProgress progress) async {
  final svc = ParamSetService(db);
  final pending = await svc.pendingParamRecalcIds();
  try {
    await progress('参数已变更：按新参数重算指标/阈值/决策（L4–L6）…', null);
    final p = await svc.loadDefault();
    final rep = await CalcPipeline(db, params: p, onProgress: progress).run();
    await svc.completeParamRecalc(pending);
    return '已按新参数自动重算（L4–L6）：写入 指标 ${rep.indicatorRows} / 阈值 ${rep.thresholdRows} / 决策 ${rep.decisionRows} 行'
        '（${(rep.elapsedMs / 1000).toStringAsFixed(1)} 秒）';
  } catch (e) {
    await svc.failParamRecalc(pending);
    rethrow;
  }
}

typedef _MarketSyncOutcome = ({
  String message,
  bool needRebuild,
  int ok,
  int skipped,
  int total,
  bool cancelled,
});

Future<_MarketSyncOutcome> _syncTrackedMarket(
  AppDatabase db,
  MarketSyncService svc,
  JobProgress progress, {
  bool Function()? isCancelled,
}) async {
  final ins = await CalcQueries(db).instruments();
  final tracking = TrackingService(db);
  final tracked = await tracking.trackedCodes();
  // 「忽略的证券代码」里、且没被手动添加的标的：不在同步范围，也不计入「缺行情」。
  final notQuoted = await tracking.notQuotedCodes();
  if (tracked.isEmpty) {
    return (
      message: '尚未追踪任何标的（导入交易流水或点「添加标的」后当前持仓会自动纳入）',
      needRebuild: false,
      ok: 0,
      skipped: 0,
      total: 0,
      cancelled: false,
    );
  }
  final targets = <(String code, bool isIndex)>[];
  final seen = <String>{};
  for (final code in tracked) {
    final r = ins.where((e) => e.code == code).firstOrNull;
    if (r == null) continue;
    final isIdxInst = (r.investType ?? '') == '指数' || (r.investWay ?? '') == '指数';
    if (seen.add('S:$code')) targets.add((code, isIdxInst));
    if (isIdxInst) continue;
    String? idxCode = r.indexCode;
    if (idxCode == null || idxCode.isEmpty) {
      final nm = r.indexName;
      if (nm != null && nm.isNotEmpty) {
        for (final x in ins) {
          if (((x.investType ?? '') == '指数' || (x.investWay ?? '') == '指数') && x.name == nm) {
            idxCode = x.code;
            break;
          }
        }
      }
    }
    if (idxCode != null && idxCode.isNotEmpty && seen.add('I:$idxCode')) targets.add((idxCode, true));
  }
  var ok = 0, fail = 0;
  var skipped = 0;
  var needRebuild = false;
  var aborted = false;
  String? abortReason;
  final errs = <String>[];
  for (var i = 0; i < targets.length; i++) {
    // 取消只在标的一批边界检查（正在拉的那一只照常落库，已写入的行情保留、可重拉）。
    if (isCancelled?.call() ?? false) {
      return (
        message: '已取消：已同步 $ok / ${targets.length} 只（已写入的行情保留，未重新计算）',
        needRebuild: needRebuild,
        ok: ok,
        skipped: skipped,
        total: targets.length,
        cancelled: true,
      );
    }
    final (code, isIndex) = targets[i];
    await progress('同步行情 $code（${i + 1}/${targets.length}）…', (i + 1) / targets.length, 'quotes');
    String? errMsg;
    try {
      final s = await svc.syncSymbol(code, isIndex: isIndex);
      if (s.ok) {
        if (s.message == '已是最新，跳过') skipped++;
        ok++;
        if (s.qfqOutcome == QfqSyncOutcome.baseline || s.qfqOutcome == QfqSyncOutcome.fullRefreshed) {
          needRebuild = true;
        }
      } else {
        fail++;
        errMsg = s.message ?? '失败';
        errs.add('$code: $errMsg');
      }
    } catch (e) {
      fail++;
      errMsg = redactErrorMessage(e);
      errs.add('$code: $errMsg');
    }
    // 数据源被限流/全部不可用时立即中断，剩余标的留给下次增量补拉（已成功的已入库）
    if (errMsg != null && (errMsg.contains('限流') || errMsg.contains('均不可用'))) {
      aborted = true;
      abortReason = errMsg;
      break;
    }
  }
  if (aborted) {
    final remaining = targets.length - ok - fail;
    return (
      message: '行情源临时限流，已同步 $ok 只、失败 $fail 只、剩余 $remaining 只未同步'
          '（共 ${targets.length} 个标的；$abortReason；已成功的已入库，请稍后再点一次增量补拉）',
      needRebuild: needRebuild,
      ok: ok,
      skipped: skipped,
      total: targets.length,
      cancelled: false,
    );
  }
  final skipNote = skipped > 0 ? '，其中 $skipped 只近期已同步跳过' : '';
  final excludedNote = notQuoted.isEmpty ? '' : '；已按「忽略的证券代码」跳过 ${notQuoted.length} 只（${(notQuoted.toList()..sort()).join('、')}）';
  final tail = errs.isEmpty ? '' : '；失败示例：${errs.take(3).join('；')}';
  return (
    message: '行情同步完成：成功 $ok / 失败 $fail（共 ${targets.length} 个标的$skipNote）$excludedNote$tail',
    needRebuild: needRebuild,
    ok: ok,
    skipped: skipped,
    total: targets.length,
    cancelled: false,
  );
}

Future<String> runSyncMarketJob(AppDatabase db, JobProgress progress) async {
  final provider = _openProvider();
  try {
    final svc = MarketSyncService(db, provider);
    final r = await _syncTrackedMarket(db, svc, progress);
    await _saveMarketSource(db, provider);
    if (r.needRebuild) {
      await TrackingService(db).invalidateLedgerAndCalc();
    }
    final note = r.needRebuild ? '；检测到新增基准/复权变化，已清理账本与 L4–L6 水位待重算' : '';
    return '${r.message}（完整交易日截止 ${svc.completeEndDate()}）$note。同步后请点「增量计算」';
  } finally {
    provider.close();
  }
}

Future<String> runSyncAndCalcJob(
  AppDatabase db,
  JobProgress progress, {
  required bool full,
  bool Function()? isCancelled,
  Map<String, Object?>? metrics,
}) async {
  final provider = _openProvider();
  try {
    final svc = MarketSyncService(db, provider);
    // 段边界：日历段
    if (isCancelled?.call() ?? false) {
      throw const JobCancelled('已取消 · 数据仍是上一次计算的结果');
    }
    await progress('同步交易日历（2019-05 起）…', null, 'calendar');
    final cal = await svc.syncCalendar();
    metrics?['calendarDays'] = cal;
    await progress('交易日历 $cal 天', 1.0, 'calendar');
    // 段边界：行情段
    if (isCancelled?.call() ?? false) {
      throw const JobCancelled('已取消 · 交易日历已保留，未同步行情');
    }
    final r = await _syncTrackedMarket(db, svc, progress, isCancelled: isCancelled);
    metrics?['quotes'] = r.ok;
    metrics?['quotesTotal'] = r.total;
    await _saveMarketSource(db, provider);
    if (r.cancelled) {
      // 行情是缓存：已写入的保留，不进入计算。
      throw const JobCancelled('已取消 · 已同步的行情保留，未重新计算');
    }
    if (r.needRebuild) {
      await progress('行情基准/复权变化：重置账本与指标/决策（L2–L6）…', null, 'quotes');
      await TrackingService(db).invalidateLedgerAndCalc();
    }
    // 段边界：计算段
    if (isCancelled?.call() ?? false) {
      throw const JobCancelled('已取消 · 已同步的行情保留，未重新计算');
    }
    final p = await ParamSetService(db).loadDefault();
    final rep = await CalcPipeline(
      db,
      params: p,
      onProgress: (label, pr) => progress(label, pr, 'calc'),
      isCancelled: isCancelled,
    ).run(full: full);
    metrics?['decisionDate'] = rep.upToDate;
    metrics?['tradingDays'] = rep.tradingDays;
    final src = provider.name == 'tencent' ? '腾讯行情' : '东方财富';
    return '交易日历 $cal 天；${r.message}（完整交易日 ${svc.completeEndDate()}；数据源：$src）；计算完成：写入 指标 ${rep.indicatorRows} / 阈值 ${rep.thresholdRows} / '
        '决策 ${rep.decisionRows} 行（${(rep.elapsedMs / 1000).toStringAsFixed(1)} 秒）';
  } finally {
    provider.close();
  }
}

/// 在独立 isolate 中运行一项后台任务
/// （`syncAndCalc` / `syncMarket` / `syncCalendar` / `calc` / `paramsRecalc` / `backup` / `restorePrepare`）。
Future<String> runBackgroundJob({
  required String dbPath,
  String? dbKey,
  required String kind,
  required bool full,
  required JobProgress onProgress,
  Map<String, Object?> extra = const {},
  BackgroundJobControl? control,
  void Function(Map<String, Object?> metrics)? onMetrics,
}) async {
  final receive = ReceivePort();
  final ctrl = ReceivePort();
  SendPort? workerCtrl;
  void sendCancel() => workerCtrl?.send('cancel');
  ctrl.listen((m) {
    if (m == 'cancel') sendCancel();
  });
  control?.attach(sendCancel);
  final done = Completer<String>();
  final sub = receive.listen((msg) {
    if (msg is List) {
      // Isolate.spawn onError 回传 [error, stackTrace]
      if (!done.isCompleted) {
        done.completeError(msg.isEmpty ? '后台任务异常' : '${msg.first}');
      }
      return;
    }
    if (msg is! Map) return;
    final type = msg['type'];
    if (type == 'control') {
      // 后台 isolate 握手：拿到它的控制端口；若取消请求先到，这里补发。
      workerCtrl = msg['sendPort'] as SendPort?;
      if (control?.requested ?? false) sendCancel();
    } else if (type == 'progress') {
      final label = (msg['label'] as String?) ?? '';
      final progress = (msg['progress'] as num?)?.toDouble();
      final stage = msg['stage'] as String?;
      // 仅更新状态条，主 isolate 不被阻塞，所以无需 await
      unawaited(onProgress(label, progress, stage));
    } else if (type == 'done') {
      final m = msg['metrics'];
      if (m is Map) onMetrics?.call(m.cast<String, Object?>());
      if (!done.isCompleted) done.complete((msg['message'] as String?) ?? '');
    } else if (type == 'cancelled') {
      if (!done.isCompleted) {
        done.completeError(JobCancelled((msg['message'] as String?) ?? '已取消'));
      }
    } else if (type == 'error') {
      if (!done.isCompleted) done.completeError(redactErrorMessage(msg['error'] ?? '后台任务失败'));
    }
  });
  Isolate? isolate;
  try {
    isolate = await Isolate.spawn(
      _backgroundWorkerEntry,
      <String, Object?>{
        'port': receive.sendPort,
        'control': ctrl.sendPort,
        'dbPath': dbPath,
        'dbKey': dbKey,
        'kind': kind,
        'full': full,
        'extra': extra,
      },
      onError: receive.sendPort,
      errorsAreFatal: true,
    );
    return await done.future;
  } finally {
    isolate?.kill(priority: Isolate.immediate);
    await sub.cancel();
    receive.close();
    ctrl.close();
  }
}

Future<void> _backgroundWorkerEntry(Map<String, Object?> args) async {
  final send = args['port'] as SendPort;
  final mainCtrl = args['control'] as SendPort?;
  final dbPath = args['dbPath'] as String;
  final dbKey = args['dbKey'] as String?;
  final kind = args['kind'] as String;
  final full = (args['full'] as bool?) ?? false;
  final extra = (args['extra'] as Map?)?.cast<String, Object?>() ?? const <String, Object?>{};
  // 控制通道：主 isolate 发 'cancel' → 本端置标志；只在段边界 / 标的边界被读到。
  var cancelled = false;
  ReceivePort? ctrlPort;
  StreamSubscription<dynamic>? ctrlSub;
  if (mainCtrl != null) {
    ctrlPort = ReceivePort();
    ctrlSub = ctrlPort.listen((m) {
      if (m == 'cancel') cancelled = true;
    });
    mainCtrl.send(<String, Object?>{'type': 'control', 'sendPort': ctrlPort.sendPort});
  }
  bool isCancelled() => cancelled;
  AppDatabase? db;
  AppDatabase openDb() => db ??= openAppDatabase(DbOpenConfig(path: dbPath, key: dbKey));
  try {
    Future<void> progress(String label, double? p, [String? stage]) async {
      send.send(<String, Object?>{'type': 'progress', 'label': label, 'progress': p, 'stage': stage});
    }

    final metrics = <String, Object?>{};
    final String message;
    switch (kind) {
      case 'syncAndCalc':
        message = await runSyncAndCalcJob(
          openDb(),
          progress,
          full: full,
          isCancelled: isCancelled,
          metrics: metrics,
        );
      case 'syncMarket':
        message = await runSyncMarketJob(openDb(), progress);
      case 'syncCalendar':
        message = await runSyncCalendarJob(openDb(), progress);
      case 'calc':
        message = await runCalcJob(
          openDb(),
          progress,
          full: full,
          isCancelled: isCancelled,
          metrics: metrics,
          scope: CalcScope.fromJson(extra['scope']),
        );
      case 'paramsRecalc':
        message = await runParamsRecalcJob(openDb(), progress);
      case 'backup':
        message = await runBackupJob(
          openDb(),
          dbPath,
          progress,
          password: (extra['password'] as String?) ?? '',
        );
      case 'restorePrepare':
        message = await runRestorePrepareJob(
          progress,
          backupPath: (extra['backupPath'] as String?) ?? '',
          password: (extra['password'] as String?) ?? '',
          outPath: (extra['outPath'] as String?) ?? '',
          targetKey: dbKey,
        );
      default:
        throw StateError('未知后台任务：$kind');
    }
    send.send(<String, Object?>{'type': 'done', 'message': message, 'metrics': metrics});
  } on JobCancelled catch (e) {
    send.send(<String, Object?>{'type': 'cancelled', 'message': e.message});
  } catch (e) {
    send.send(<String, Object?>{'type': 'error', 'error': redactErrorMessage(e)});
  } finally {
    await ctrlSub?.cancel();
    ctrlPort?.close();
    await db?.close();
  }
}