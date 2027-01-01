// 历史网格（已采纳网格）→ 决策「需调整（adjust_flag）」的对比基准。
//
// 数据来源：suggestion_versions 中 status 为 adopted（在决策台采纳的版本）或 migrated（从旧版 PBIX
// 迁移来的历史网格）的版本 + suggestion_items。CalcPipeline（L6 逐日计算）与
// SuggestionService.adoptDecision（采纳后即时刷新 adjust_flag）共用这里的读取与取用逻辑，
// 保证「刚采纳后看到的需调整」与「下次重算写入的需调整」是同一口径。

import 'package:core_calc/core_calc.dart' as cc;
import 'package:drift/drift.dart';

import '../database.dart';

/// 一条历史网格记录：某品种在某个生效日的委托量与每涨 / 每跌（对应 core_calc 的 GridRecord）。
typedef GridRecordEntry = ({String date, cc.GridRecord rec});

/// 每品种按生效日升序的历史网格记录；只收被采纳（adopted）或迁移（migrated）的版本。
Future<Map<String, List<GridRecordEntry>>> loadGridHistory(AppDatabase db) async {
  final out = <String, List<GridRecordEntry>>{};
  final versions = await (db.select(db.suggestionVersions)
        ..where((t) => t.status.equals('adopted') | t.status.equals('migrated')))
      .get();
  if (versions.isEmpty) return out;
  final verById = {for (final v in versions) v.id: v};
  final items = await db.select(db.suggestionItems).get();
  for (final it in items) {
    final v = verById[it.versionId];
    if (v == null) continue;
    if (it.buyOrderQty == null && it.sellOrderQty == null) continue;
    out.putIfAbsent(it.code, () => []).add((
          date: v.effectiveDate,
          rec: cc.GridRecord(
            buyQty: it.buyOrderQty ?? 0,
            sellQty: it.sellOrderQty ?? 0,
            upRatio: it.upStep ?? 0,
            downRatio: it.downStep ?? 0,
          ),
        ));
  }
  for (final list in out.values) {
    list.sort((a, b) => a.date.compareTo(b.date));
  }
  return out;
}

/// 某个交易日的「上期网格」：生效日不晚于 [date] 的最近一条；没有则 null。
cc.GridRecord? gridAsOf(List<GridRecordEntry>? list, String date) {
  if (list == null || list.isEmpty) return null;
  var lo = 0, hi = list.length - 1, ans = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (list[mid].date.compareTo(date) <= 0) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans < 0 ? null : list[ans].rec;
}
