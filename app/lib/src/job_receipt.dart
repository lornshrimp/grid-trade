// 后台任务的阶段、收据与最近动作（v1.0 需求 2.2–2.3）。
//
// - [JobStage]：一段任务的 id / 中文名 / 权重，用来算加权总进度与「约剩 N 秒」。
// - [JobReceipt]：一次任务结束的收据（分段耗时、新增流水、行情只数、决策覆盖到哪天），
//   汇总成一句「流水 +3 笔 · 行情 60 只 · 决策到 2026-12-31 · 用时 41 秒」；
//   持久化在 app_meta 的 `ops.recent`（最近 10 条 JSON），不新增表。

import 'dart:convert';

/// 任务阶段。
class JobStage {
  const JobStage(this.id, this.name, {this.weight = 1});
  final String id;
  final String name;
  final double weight;
}

/// 一段的耗时（毫秒）。
class StageElapsed {
  const StageElapsed(this.id, this.name, this.ms);
  final String id;
  final String name;
  final int ms;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'ms': ms};

  static StageElapsed? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = '${j['id'] ?? ''}';
    if (id.isEmpty) return null;
    return StageElapsed(
      id,
      '${j['name'] ?? id}',
      (j['ms'] as num?)?.round() ?? 0,
    );
  }
}

/// 任务动作 key → 中文名（收据与「最近动作」列表共用）。
const Map<String, String> kJobActionLabels = {
  'syncAndCalc': '同步行情并计算',
  'full': '全量重算',
  'tradesOnly': '检查交易流水',
  'calc': '增量计算',
  'calcFull': '全量计算',
};

/// 任务收据。
class JobReceipt {
  const JobReceipt({
    required this.action,
    required this.label,
    required this.ok,
    required this.cancelled,
    required this.startedAt,
    required this.finishedAt,
    required this.totalMs,
    this.stages = const [],
    this.tradesInserted = 0,
    this.quotesWritten,
    this.decisionDate,
    this.message = '',
  });

  /// 动作 key（[kJobActionLabels] 的键）。
  final String action;

  /// 动作中文名。
  final String label;
  final bool ok;
  final bool cancelled;

  /// ISO 本地时间。
  final String startedAt;
  final String finishedAt;
  final int totalMs;
  final List<StageElapsed> stages;

  /// 本任务新增入库的交易流水笔数。
  final int tradesInserted;

  /// 本任务同步成功的行情只数（未跑行情段则为 null）。
  final int? quotesWritten;

  /// 计算覆盖到的交易日（未跑计算段则为 null）。
  final String? decisionDate;
  final String message;

  bool get failed => !ok && !cancelled;

  /// 「用时 41 秒」/「用时 1 分 12 秒」。
  String get durationText {
    final s = (totalMs / 1000).round();
    if (s < 60) return '$s 秒';
    final m = s ~/ 60;
    final r = s % 60;
    return r == 0 ? '$m 分' : '$m 分 $r 秒';
  }

  /// 一句汇总：`流水 +3 笔 · 行情 60 只 · 决策到 2026-12-31 · 用时 41 秒`（取消时前缀「已取消 · 」）。
  String get summary {
    final parts = <String>[];
    if (cancelled) parts.add('已取消');
    if (tradesInserted > 0) parts.add('流水 +$tradesInserted 笔');
    if ((quotesWritten ?? 0) > 0) parts.add('行情 $quotesWritten 只');
    if (decisionDate != null && decisionDate!.isNotEmpty) parts.add('决策到 $decisionDate');
    parts.add('用时 $durationText');
    return parts.join(' · ');
  }

  Map<String, Object?> toJson() => {
        'action': action,
        'label': label,
        'ok': ok,
        'cancelled': cancelled,
        'startedAt': startedAt,
        'finishedAt': finishedAt,
        'totalMs': totalMs,
        'stages': [for (final s in stages) s.toJson()],
        'tradesInserted': tradesInserted,
        'quotesWritten': quotesWritten,
        'decisionDate': decisionDate,
        'message': message,
      };

  static JobReceipt? fromJson(Object? j) {
    if (j is! Map) return null;
    final action = '${j['action'] ?? ''}';
    if (action.isEmpty) return null;
    final stages = <StageElapsed>[];
    final rawStages = j['stages'];
    if (rawStages is List) {
      for (final x in rawStages) {
        final s = StageElapsed.fromJson(x);
        if (s != null) stages.add(s);
      }
    }
    return JobReceipt(
      action: action,
      label: '${j['label'] ?? kJobActionLabels[action] ?? action}',
      ok: j['ok'] == true,
      cancelled: j['cancelled'] == true,
      startedAt: '${j['startedAt'] ?? ''}',
      finishedAt: '${j['finishedAt'] ?? ''}',
      totalMs: (j['totalMs'] as num?)?.round() ?? 0,
      stages: stages,
      tradesInserted: (j['tradesInserted'] as num?)?.round() ?? 0,
      quotesWritten: (j['quotesWritten'] as num?)?.round(),
      decisionDate: j['decisionDate'] == null ? null : '${j['decisionDate']}',
      message: '${j['message'] ?? ''}',
    );
  }

  static List<JobReceipt> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final j = jsonDecode(raw);
      if (j is! List) return const [];
      final out = <JobReceipt>[];
      for (final x in j) {
        final r = fromJson(x);
        if (r != null) out.add(r);
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}

/// 同步行情并计算的四个阶段（权重按实测耗时大致分配：流水 ~4s、日历 ~2s、行情 ~22s、计算 ~13s）。
const List<JobStage> kSyncAndCalcStages = [
  JobStage('trades', '检查流水', weight: 1),
  JobStage('calendar', '交易日历', weight: 1),
  JobStage('quotes', '同步行情', weight: 2),
  JobStage('calc', '计算', weight: 3),
];

/// 只检查交易流水（有新流水才进入计算段）。
const List<JobStage> kTradesOnlyStages = [
  JobStage('trades', '检查流水', weight: 1),
  JobStage('calc', '重算决策', weight: 3),
];

/// 单独计算。
const List<JobStage> kCalcStages = [
  JobStage('calc', '计算', weight: 1),
];
