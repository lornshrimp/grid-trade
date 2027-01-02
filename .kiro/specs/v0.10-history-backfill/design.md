# v0.10 历史清仓标的行情回补（history-backfill）— 设计（design）

> 状态：**设计完成，待实施**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–5，共 22 条验收标准）；任务见 `tasks.md`（3 个 Wave，9 项任务）。
> 设计基线（2027-01-02）：`MarketSyncService`（`packages/data/lib/src/market/market_sync.dart`，`kQuoteHistoryStart = 2019-05-01`、`syncSymbol(code, {start, fetchAdj})`、qfq 对账/尾段/完整日边界/重试与源兜底）；`PortfolioQueries._history`（`fact_account_daily` + `fact_position_daily.balance IS NULL` 缺失比 >5% 跳过）、`PortfolioRules.historyStart` 默认 `'2022-01-04'`；数据管理页 `app/lib/src/pages/data_page.dart` 的「高级 / 维护与配置（按需）」折叠区；`AppController` 后台任务/状态条/取消链路。
> 脱敏：示例代码、日期、名称均为公开代码或合成值。

## 1. 设计原则

1. **只补行情，不碰业务数据**：回补只写行情相关表（`fact_quote_raw` / `fact_quote_adj` 及既有复权因子/公司行为伴随数据）和 `sync_logs`；不改 `tracked_instruments` / `dim_instruments` / `ignored` / 账本 / 决策；不自动跑 `CalcPipeline`。当前被追踪且行情扩展的代码只记 `needsRecalcCodes` 并在界面提示手动「同步行情并计算」。
2. **复用现有行情管线**：不新写请求/重试/限速/qfq 算法；`HistoryBackfillService` 通过抽象 `BackfillQuoteFetcher` 调 `MarketSyncService` 的完整窗口同步，测试注入假 fetcher 不触网。必要时给 `MarketSyncService` 加一个薄公共方法 `syncBackfillFull(code, {required DateTime start})`（复用 `_locked` + `_syncSymbolLocked`，把 `start` 固定为 `kQuoteHistoryStart` 并要求 qfq 全量覆盖），不改变现有追踪同步默认行为。
3. **不改 schema**：候选从现有表实时计算（`fact_position_daily` + `dim_accounts` + `fact_quote_adj` + `dim_instruments`），报告仅内存持有，`sync_logs` 记录批次；不加表/键。
4. **走势起点自动、可覆盖**：`PortfolioRules.historyStart` 默认改为空串自动模式；`resolveHistoryStart()` 用与 `_history` 相同的缺失阈值（单日 `balance IS NULL 且 holding_qty > 0` 占比 >5% 的日期为坏日）找最后一个坏日之后的最早持仓日。无回补时自然解析为 `2022-01-04`（基线不变），回补后自动前移；显式配置非空 `historyStart` 仍作为硬下限。
5. **可取消、可重试、幂等**：串行逐只、代码边界检查取消；每只失败不影响其余；再次运行只处理仍缺的候选；部分已有 qfq 必须全窗口覆盖而非仅补尾段。
6. **不新增依赖**：沿用 `http_retry`、`FallbackMarketDataProvider`、`redactErrorMessage`。

## 2. 数据模型（`packages/data/lib/src/market/history_backfill.dart`，`data.dart` 导出）

```dart
class BackfillCandidate {
  const BackfillCandidate({
    required this.code, required this.name,
    required this.firstHoldingDate, required this.lastHoldingDate,
    required this.holdingDays, required this.coveredDays, required this.missingDays,
    required this.missingFrom, required this.missingTo,
    this.lastQuoteDate, required this.reason, required this.tracked,
  });
  final String code; final String name;
  final String firstHoldingDate; final String lastHoldingDate;
  final int holdingDays; final int coveredDays; final int missingDays;
  final String missingFrom; final String missingTo;
  final String? lastQuoteDate;
  final String reason;   // '持有期内无行情' | '行情覆盖不足'
  final bool tracked;
}

class BackfillCandidates {
  const BackfillCandidates({required this.candidates, this.currentHistoryStart});
  final List<BackfillCandidate> candidates;
  final String? currentHistoryStart; // 组合走势当前起点（resolveHistoryStart 或显式配置）
  int get totalMissingCodes => candidates.length;
}

class BackfillFetchResult {
  const BackfillFetchResult({required this.rowsWritten, this.qfqOutcome, this.recalcQueued = 0});
  final int rowsWritten; final QfqSyncOutcome? qfqOutcome; final int recalcQueued;
}

abstract class BackfillQuoteFetcher {
  /// 拉取 code 的 [start, end] 完整行情并写库（含 qfq 全量对账），返回写入摘要。
  Future<BackfillFetchResult> fetchFullHistory(String code, {required DateTime start, required DateTime end});
}

class BackfillItemResult {
  const BackfillItemResult({required this.code, required this.name, required this.ok, required this.rowsWritten, this.error, this.needsRecalc = false});
  final String code; final String name; final bool ok; final int rowsWritten;
  final String? error; // 已脱敏中文
  final bool needsRecalc;
}

class BackfillReport {
  const BackfillReport({
    required this.items, required this.cancelled, required this.durationMs,
    required this.startedAt, required this.finishedAt,
  });
  final List<BackfillItemResult> items;
  final bool cancelled; final int durationMs;
  final String startedAt; final String finishedAt;

  List<BackfillItemResult> get succeeded => [for (final i in items) if (i.ok) i];
  List<BackfillItemResult> get failed => [for (final i in items) if (!i.ok && !i.cancelledSkip) i];
  List<String> get failedCodes => [for (final i in failed) i.code];
  List<String> get needsRecalcCodes => [for (final i in items) if (i.needsRecalc) i.code];
  int get rowsWritten => items.fold(0, (s, i) => s + i.rowsWritten);
  int get recalcQueued => items.fold(0, (s, i) => s + i.recalcQueued);
  String get summary => ...; // 脱敏中文摘要（成功/失败/取消、写入行数、耗时）
}
```

> `BackfillItemResult` 可带 `recalcQueued`、`skipped`（被取消未开始的不进 `failedCodes`）；实现时以测试断言为准，保持 `failedCodes` 只含真正尝试且失败者。

## 3. 候选识别算法

### 3.1 查询步骤（只读，固定 SQL）

1. **忽略集合**：`final ignored = await IgnoredCodesService(db).codes();`（唯一清单；命中代码直接排除）。
2. **持仓聚合**（`fact_position_daily` 行级 `holding_qty > 0`，按代码合并多账户）：
   ```sql
   SELECT a.code AS code, MIN(p.date) AS first_d, MAX(p.date) AS last_d,
          COUNT(DISTINCT p.date) AS holding_days
   FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
   WHERE COALESCE(p.holding_qty, 0) > 0
   GROUP BY a.code
   ```
3. **已覆盖持有日**：
   ```sql
   SELECT a.code AS code, COUNT(DISTINCT p.date) AS covered_days
   FROM fact_position_daily p
   JOIN dim_accounts a ON a.id = p.account_id
   JOIN fact_quote_adj q ON q.code = a.code AND q.date = p.date AND q.qfq_close > 0
   WHERE COALESCE(p.holding_qty, 0) > 0
   GROUP BY a.code
   ```
4. **缺失区间**：
   ```sql
   SELECT a.code AS code, MIN(p.date) AS missing_from, MAX(p.date) AS missing_to
   FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
   WHERE COALESCE(p.holding_qty, 0) > 0
     AND NOT EXISTS (SELECT 1 FROM fact_quote_adj q
                     WHERE q.code = a.code AND q.date = p.date AND q.qfq_close > 0)
   GROUP BY a.code
   ```
5. **已有行情最晚日**：`SELECT code, MAX(date) AS last_q FROM fact_quote_adj GROUP BY code`。
6. **名称**：`SELECT code, name FROM dim_instruments`；缺失回退 `code`。
7. **追踪集合**：`await TrackingService(db).trackedCodes()`（复用既有追踪范围），生成 `tracked` 布尔。
8. 过滤：`ignored.contains(code)` 排除；`missingDays = holdingDays − coveredDays`；候选条件：`coveredDays == 0`（reason `持有期内无行情`）或（`missingDays >= minMissingDays` 且 `missingDays / holdingDays >= minMissingRatio`，默认 `5` 天、`0.20`，reason `行情覆盖不足`）。
9. 排序：`missingDays desc, firstHoldingDate asc, code asc`；`currentHistoryStart` 由 `PortfolioQueries(db).resolveHistoryStart()` 或显式配置解析；构造 `BackfillCandidates`。

- 边界：`ignored` 永不出现；无持仓/无 `fact_position_daily` → 空；名称/行情缺失不抛错；`holdingDays` 为 0 的代码不会出现。
- 阈值常量通过构造函数可注入：`HistoryBackfillService(db, {required BackfillQuoteFetcher fetcher, int minMissingDays = 5, double minMissingRatio = 0.20, String? historyStartOverride, DateTime Function()? clock})`。

## 4. 回补执行

### 4.1 服务 API

```dart
class HistoryBackfillService {
  HistoryBackfillService(this.db, {
    required this.fetcher,
    this.minMissingDays = 5,
    this.minMissingRatio = 0.20,
    this.historyStart = kQuoteHistoryStart, // DateTime(2019, 5, 1)
    DateTime Function()? clock,
  });

  Future<BackfillCandidates> candidates();
  Future<BackfillReport> run({
    List<String>? codes, // null = 当前全部候选；重试失败项传 failedCodes
    void Function(int done, int total, String code)? onProgress,
    bool Function()? isCancelled,
  });
}
```

### 4.2 默认 Fetcher（生产实现）

`MarketSyncHistoryFetcher(MarketSyncService sync)`：
- `fetchFullHistory(code, {required start, required end})` 调用 `MarketSyncService` 新增薄方法：
  ```dart
  Future<SyncSummary> syncBackfillFull(String code, {required DateTime start}) async {
    // 在 _locked(code) 内复用 _syncSymbolLocked：
    //  - fetchStart = start（不按 syncTailDays 截尾）
    //  - 强制 qfq 全量对账（从 start 起整窗口重算/替换，不沿用尾段；不能只补尾段）
    //  - 保留既有 write raw、adj_factor、qfq 指纹、sync_logs、失败返回语义
  }
  ```
- `rowsWritten = summary.barsWritten + (summary.qfqRows ?? 0)`（或现有字段等价口径，测试断言用摘要字段）；`qfqOutcome = summary.qfqOutcome`；`recalcQueued` 取 `SyncSummary` 中可得的入队计数/或该次 qfq 刷新时入队行数（现有 `SyncSummary` 无字段则在 `syncBackfillFull` 中读取 `recalc_queue` 增量或返回扩展摘要；不得改现有 `syncSymbol` 行为）。
- 写库事务与 qfq 逻辑完全复用现有 `_syncSymbolLocked` / `_syncQfq`；`end` 用 `completeEndDate()` 既有完整日边界；源兜底/限速/重试由现有 `MarketSyncService` + `FallbackMarketDataProvider` 负责。
- 对已清仓未追踪代码：现有 qfq 刷新不应触发 `qfq_alert` 噪音（若现有逻辑会写告警，需在 `syncBackfillFull` 中跳过对未追踪代码的告警；追踪代码保留既有 qfq 行为）。

### 4.3 `run()` 流程

1. 若 `codes == null` 先 `candidates()` 取全部；否则以传入代码为列表（并校验代码在当前候选中或至少不是 ignored；若已被忽略则跳过）。无项 → 返回空 `BackfillReport(cancelled:false, items:[], ...)`。
2. 逐只串行：
   - 安全检查：`isCancelled?.call() == true` → 置 `cancelled=true`，停止后续（未开始项不加入 `items` 或不作为 failed，按实现固定并测试）。
   - `onProgress(index, total, code)`（开始）；调 `fetcher.fetchFullHistory(code, start: historyStart, end: completeEndDate())`；
   - 记录 `BackfillItemResult(code, name, ok: true, rowsWritten, recalcQueued)`；`needsRecalc = tracked && (rowsWritten > 0 或 qfqOutcome == fullRefreshed/baseline)`（对当前追踪且行情范围/复权有变化者）；
   - 捕获异常：`error = redactErrorMessage(e.toString())`（去堆栈、截断 240 字、掩码），`ok=false`，继续下一只；
   - `onProgress(index+1, total, code)`（完成）。
   - 每只完成后检查一次取消（取消则后续不开始）。
3. 记录 `sync_logs`（`kind='backfill'`, `target='batch'` 或每只一条；`ok` 依据批次是否全部成功/取消；`message` 为 `report.summary` 脱敏文本）；写入失败忽略不影响返回。
4. `BackfillReport` 包含 `startedAt/finishedAt/durationMs`（注入时钟可测）；排序保持候选顺序（或 `codes` 传入顺序）。重复运行同一代码由既有行情 upsert 与 qfq 全量替换保证幂等不重复。

## 5. 组合走势起点自动解析

### 5.1 `PortfolioRules` 调整

- `PortfolioRules.historyStart` 默认值 `''`（空串 = 自动解析）；`toJson`/`fromJson` 保留该字段，缺省或空串 = `''`；显式填 `YYYY-MM-DD` 仍作为硬下限（覆盖自动起点，行为与过去“固定起点”一致）。
- 同步更新默认值相关注释；`PortfolioQueries.load/history/health/changes` 使用统一解析函数 `resolveHistoryStart()`。

### 5.2 `PortfolioQueries.resolveHistoryStart()`（公开、可测）

```dart
Future<String?> resolveHistoryStart() async
```

算法（与 `_history` 的缺失口径一致）：

1. 若 `rules.historyStart` 非空（显式配置）直接返回它（硬下限；不自动前移）。
2. 否则查按日缺失比（全历史，不设 from 下限）：
   ```sql
   SELECT p.date AS d,
          COUNT(*) AS total,
          SUM(CASE WHEN p.balance IS NULL AND p.holding_qty > 0 THEN 1 ELSE 0 END) AS nulls,
          SUM(CASE WHEN p.holding_qty > 0 THEN 1 ELSE 0 END) AS held
   FROM fact_position_daily p GROUP BY p.date ORDER BY p.date
   ```
   - 坏日：`total > 0 && nulls / total > 0.05`（与 `_history` 完全同判据；`mv <= 0` 空仓日不算坏日但也不会成为起点）。
3. 查 `fact_account_daily` 按日 `SUM(balance) AS mv`，取有 `mv > 0` 的日期序列。
4. `lastBadDate` = 最后一个坏日；返回 `mv > 0` 日期中 `date > lastBadDate` 的最早日期；若不存在坏日则返回最早 `mv > 0` 日期；无任何 `mv > 0` 返回 `null`。
5. 调用点：`_history(asOf, from)` 的 `from` 由 `resolveHistoryStart()` 结果替代默认 `'2022-01-04'`；`history()` / `load()` / `changes()` / `health()` 内 `_history` 调用传同一解析结果；若解析为 null → 返回 `PortfolioHistory.empty` / 空历史（与无数据一致）；为了性能，`load()` 只解析一次并复用（`resolveRules` 时缓存局部变量），不重复扫描。
6. 性能：两条聚合 SQL + 内存扫描（示例 60 只 × ~1500 日 <50ms）；有索引 `fact_position_daily(date)`（主键）即可。

### 5.3 预期结果（验收）

- 无回补、当前示例数据：2021 年存在 `balance IS NULL` 缺失 >5% 的日期 → `lastBadDate` 落在 2021 → 最早有效日 = `2022-01-04`，与现状 `PortfolioHistory.from`、区间收益、回撤、skippedDays 完全一致。
- 回补全部覆盖后：2020–2021 持有日不再缺行情 → 无坏日或坏日消失 → 起点前移到最早 `mv > 0` 的持仓日（≥ `kQuoteHistoryStart`）；TWR 从该日起连续计算。
- 回补后仍有长期停牌导致个别日缺失 >5%：起点落在最后一个坏日之后，但期间的坏日仍按原逻辑跳过计入 `skippedDays`。
- 显式配置 `historyStart='2022-01-04'` 的用户：行为与过去一致，不被自动前移。

## 6. 界面与控制器

### 6.1 `AppController`

```dart
Future<BackfillCandidates> loadBackfillCandidates(); // HistoryBackfillService(db, fetcher: MarketSyncHistoryFetcher(...)).candidates()
Future<BackfillReport> backfillHistory({List<String>? codes});
BackfillReport? lastBackfillReport; // 内存持有，切库/重启清空
```

- `backfillHistory`：若当前 `busy` 直接抛/返回提示「有任务进行中，请稍后再试」；否则进入 `busy`（复用 `_run`/`JobProgress` 机制，`stage` 可用一个 `'backfill'` 阶段或按 `i/N` 更新 `busyStageDetail`），调 `service.run(codes: codes, onProgress: ..., isCancelled: () => cancelRequested)`；`cancelBusy()` 置取消标志（代码边界生效）；完成写 `lastBackfillReport`、`revision++`、`notifyListeners()`、`showTopToast` 摘要（成功/失败/取消、写入行数）；**不调用** `_runJob('calc')` / 同步 / 建议生成；若 `needsRecalcCodes` 非空，状态条或结果卡提示「有 N 只追踪标的行情区间扩展，建议稍后点『同步行情并计算』」。
- 控制器构造可注入 fetcher/服务工厂（`@visibleForTesting`），测试用假 fetcher 不触网；`_bind` 换库时清空 `lastBackfillReport`。

### 6.2 `DataPage` 卡片（`app/lib/src/pages/data_page.dart`）

- 位置：「高级 / 维护与配置（按需）」折叠区（`Key('advanced-maintenance')` 或既有折叠容器）内，新增「历史行情回补」卡片 `Key('backfill-card')`：
  - 标题 + 说明句：「历史持有过、现已清仓的标的若缺早期行情，会让组合走势从较晚日期开始。回补只补行情，不改持仓与决策。」
  - 状态行：`当前组合走势起点：YYYY-MM-DD`（`Key('backfill-history-start')`）+ 候选汇总 `N 只历史持仓缺早期行情`；加载候选时 `FutureBuilder`/state 管理 + 加载态。
  - 候选清单：`TextButton`「查看清单（N）」展开表格（`Key('backfill-list')`）：代码/名称/首次持有/最后持有/持有天数/已有/缺失/缺失区间/原因/追踪中；默认前 20 行 + 「显示全部 N 只」；空候选显示「历史持仓行情已完整，无需回补」。
  - 按钮：`FilledButton.icon`「回补历史行情（N 只）」`Key('backfill-run')`；N=0、加载中、忙碌、回补中禁用；`busy` 时其他操作让路。
  - 回补中：进度条/文字 `Key('backfill-progress')`（`i/N` + 当前代码 + 已用时/可估剩余）+「取消」`Key('backfill-cancel')`；取消后按钮恢复。
  - 结果摘要卡：完成/取消/失败状态、成功/失败只数、写入行数、耗时；失败代码列表与错误（`fmtError`）；「重试失败项」`Key('backfill-retry')`（仅当有失败项可点）；`needsRecalcCodes` 提示行（不是自动计算按钮，可附「去同步行情并计算」跳转到数据管理顶部同步入口，沿用 `SyncMenuButton`/既有入口）；完成后重新加载候选（成功项消失）并 `revision++` 触发组合页刷新。
  - 响应式：1440×900 与 800×600 不溢出；表格横向滚动；不要 `SnackBar(`；卡片外不新增导航。

## 7. 文件与改动清单

| 文件 | 改动 |
|---|---|
| `packages/data/lib/src/market/history_backfill.dart`（新） | `BackfillCandidate(s)`、`BackfillQuoteFetcher`、`BackfillFetchResult`、`BackfillItemResult`、`BackfillReport`、`HistoryBackfillService`、`MarketSyncHistoryFetcher` |
| `packages/data/lib/src/market/market_sync.dart` | 新增薄方法 `syncBackfillFull(code, {required DateTime start})`（复用既有锁/完成日/qfq 全量管线，不改变默认追踪同步）；如需返回入队计数扩展内部摘要（不破坏既有 `SyncSummary` 调用方） |
| `packages/data/lib/src/portfolio/portfolio_queries.dart` | `PortfolioRules.historyStart` 默认改 `''`（自动）；新增 `resolveHistoryStart()`；`_history`/`history`/`load`/`health`/`changes` 统一使用解析起点（一次解析复用）；注释与 json 兼容 |
| `packages/data/lib/data.dart` | 导出 `src/market/history_backfill.dart` |
| `app/lib/src/app_controller.dart` | `loadBackfillCandidates`、`backfillHistory`、`lastBackfillReport`、busy/JobProgress/取消接入、toast、`revision++`（不自动 calc）；`@visibleForTesting` 注入 |
| `app/lib/src/pages/data_page.dart` | 「高级 / 维护与配置」区新增历史行情回补卡片（候选、清单、进度、取消、结果、重试失败、needsRecalc 提示） |
| `packages/data/test/history_backfill_test.dart`（新） | 候选/回补/取消/失败重试/幂等/needsRecalc/`resolveHistoryStart` 单测 |
| `app/test/history_backfill_test.dart`（新）或 `data_page_test.dart` 更新 | 卡片、进度、取消、重试、toast、无自动计算、布局测试 |
| 文档 | `docs/07`、`docs/12`、`docs/decision-log.md`、`README.md`、`CHANGELOG.md`、`AGENTS.md`、`docs/README.md` |

## 8. 测试计划

### 8.1 数据层（`packages/data/test/history_backfill_test.dart`）

1. **候选**：无行情清仓代码 → `coveredDays=0`、reason `持有期内无行情`；部分覆盖边界：缺失 4 天不列、缺失 5 天且 ≥20% 列、缺失 5 天但 <20%（如 30 天缺 5 天=16.7%）不列、完整不列；被忽略代码不列；当前追踪但缺早期行情列入且 `tracked=true`；多账户同代码合并且 `holdingDays` 去重；名称缺失回退 code；空库/无 `fact_position_daily` 返回空；`currentHistoryStart` 正确；排序 `missingDays desc, firstHoldingDate asc, code asc`。
2. **回补执行（假 fetcher）**：全部成功 items 顺序/rowsWritten 汇总/durationMs；单只抛异常 → 继续后续、错误脱敏（无路径/堆栈）、`failedCodes` 仅失败；`codes` 传失败子集只请求这些；`onProgress` 序列（开始/完成）符合；取消（在开始前/某只完成后触发）→ `cancelled=true`、已成功项保留、未开始不计失败；重跑同代码幂等（假 fetcher 记录调用次数、写库不重复）；`needsRecalc` 仅 `tracked && (rowsWritten>0 || qfqOutcome full/baseline)`；忽略并发变化跳过。
3. **`syncBackfillFull` 生产适配**（可选轻量测试）：用假 provider 验证走 `_locked` 且 `start=kQuoteHistoryStart`、全窗口写 raw/qfq、不改变现有 `syncSymbol` 尾段行为（可用既有 mock provider 夹具，或仅测薄包装调用参数）。
4. **`resolveHistoryStart()`**：合成 `fact_position_daily`/`fact_account_daily`：无坏日 → 最早 `mv>0` 日；有坏日 → 最后坏日之后最早 `mv>0` 日；坏日恰在最后（之后无 mv）→ null/空历史；5% 边界（nulls/total = 0.05 不坏、>0.05 坏）；空仓日跳过不影响；显式 `historyStart` 直接返回不被自动覆盖；无数据返回 null；性能（60 只 × 250 日）耗时记录；现有示例基线（无回补）解析为 `2022-01-04`（由现有 `portfolio_queries_test` 的夹具/样例断言覆盖，若样本数据不在单测则用合成数据构造 2021 坏日 + 2022 有效验证）。
5. **只读/边界**：`candidates()` 前后表行数不变；回补执行不写 `tracked_instruments`/`dim_instruments`/`fact_trades`/`fact_position_daily`/`fact_decision_daily`（假 fetcher 只返回摘要时零写入非行情表）；`sync_logs` 写入失败（如禁用插入模拟）不影响 report。

### 8.2 界面（`app/test`）

1. 数据管理页高级区展开可见 `backfill-card`；候选为空显示已完整且按钮禁用；有候选显示 N、起点、清单展开/折叠与前 20 行/显示全部。
2. 点击回补（注入假服务/控制器）：进度文字出现、忙碌时其他操作让路、取消按钮触发 `cancelBusy`；完成后结果摘要/成功失败数/写入行数/耗时、toast、`revision` 递增、候选重新加载成功项消失、未调用 calc/sync。
3. 失败项显示错误与「重试失败项」，点击只对失败 codes 调用；`needsRecalcCodes` 提示显示且不自动计算。
4. 空态/加载/异常（`fmtError`）；800×600 与 1440×900 无溢出；`SnackBar(` 与颜色字面量扫描保持通过。

### 8.3 验收命令

- `cd packages/data; dart analyze lib test; dart test`（基线 209 passed / 3 skipped + 新增）
- `cd app; flutter analyze; flutter test`（基线 134 passed + 新增）
- `check-spec.ps1 -SpecDir .kiro/specs/v0.10-history-backfill`：0 错误 0 警告，22 项验收标准全部被任务引用。
- 确认 Drift 表定义 / `schemaVersion` / `pubspec*` 未改。

## 9. 风险、边界与回滚

| 风险 | 处理 |
|---|---|
| 回补强制全窗口导致已追踪代码 qfq 刷新并影响决策 | 仅标记 `needsRecalcCodes` 不自动重算；保留既有 qfq 管线与告警语义；用户手动同步计算后才更新 L4–L6；测试断言不自动 calc |
| 历史数据源本身只有近年数据（东财/腾讯窗口限制） | 单只失败/部分返回按结果如实记录，不伪造；候选保留并可在失败原因中看到；不影响其他代码 |
| 已清仓代码 qfq 产生告警噪音 | `syncBackfillFull` 对未追踪代码跳过告警写入（若现有管线会写）；测试覆盖/记录 |
| 走势起点自动前移改变历史收益口径 | 只用与 `_history` 相同的 5% 缺失判据；无回补基线解析结果仍为 2022-01-04（测试锁死）；显式配置 `historyStart` 仍生效 |
| 扫描 `fact_position_daily` 全历史性能 | 两条聚合 SQL，有日期主键索引；`load()` 内只解析一次；目标 <50ms |
| 回补中途取消/取消后状态残留 | 代码边界取消；未开始项不进 `failedCodes`；再来一次按 `candidates()` 续做；busy/取消状态复位测试覆盖 |
| 长耗时阻塞主界面 | 复用后台/状态条 `busy` + 进度 + 取消（如现有 job 模式在 isolate 中，则 `HistoryBackfillService` 可在 isolate 运行或串行 await + 异步让出）；界面不阻塞（进度更新） |

**回滚**：纯新增只读候选/回补服务与 UI；数据上回补只增补行情行，不影响账本与决策；如需回退，删除新卡片/服务/方法与 `resolveHistoryStart` 改动并恢复 `historyStart` 默认值即可（行情表保留无害）。**不涉及 schema 迁移。**

## 10. 记录到决策日志的默认决定（DEC-034）

1. 回补候选 = 历史持仓（`fact_position_daily.holding_qty > 0`）中持有期行情覆盖为 0 或缺失 ≥5 天且 ≥20% 的代码，排除忽略清单；当前追踪标的也可作为候选，只补行情不自动重算。
2. 回补按代码全窗口（`kQuoteHistoryStart` → 最新完整日）覆盖写 qfq，复用现有行情源兜底/重试/qfq 管线；串行、可取消、失败隔离、重试失败项、幂等；不新增表/配置键。
3. 组合走势起点改为自动解析（`PortfolioRules.historyStart` 默认空串 = 自动），规则为「最后一个缺失比 >5% 的坏日之后的最早有效持仓日」；无回补时仍解析为 2022-01-04；显式配置 `historyStart` 仍作硬下限。
4. 回补后若当前追踪代码行情扩展，不自动计算，只提示用户手动「同步行情并计算」。
5. 入口放数据管理「高级 / 维护与配置」，不新增一级导航；回补报告仅内存持有，可用 `sync_logs` 查历史批次。
