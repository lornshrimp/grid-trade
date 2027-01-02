# v0.10 历史清仓标的行情回补（history-backfill）— 需求（requirements）

> 定位：把「已经不持有、但历史上曾持有过」的标的缺失的早期行情补齐，让组合走势（TWR/回撤）与复盘行情能自动从更早的日期开始，而不是被写死在 2022-01-04；只补行情，不动持仓、不自动重算决策。状态：**已立项，待实施（三件套齐备，任务 0/9）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit` / `v0.9.1-health-deepening` / `v1.0-ux-craft` 已交付；行情源与兜底重试体系（`MarketSyncService`、`FallbackMarketDataProvider`、`TencentProvider` + `EastMoneyProvider`、qfq 指纹对账与 `kQuoteHistoryStart = 2019-05-01`）已存在。本 spec **不改表结构、不新增依赖、不改账本/计算/决策口径**；不依赖其他 v0.10 / v1.1 spec 的实施顺序。
> 定位依据：自用为最高准则（`.kiro/steering/product.md`）；`docs/12` 第 4.2 节将「历史清仓标的行情回补」列为 P2 按需项（现状：行情只覆盖当前追踪 60 只，2020–2021 历史清仓标的缺行情，走势被迫从 2022-01-04 起）。本 spec 按需立项并记入 `docs/decision-log.md`。
> 脱敏约束：本文与同目录文档中的代码、名称、日期、耗时均为公开信息或合成示例，不含真实流水、持仓、账号、姓名或本机绝对路径。

## 背景与问题

1. **走势起点被数据缺口卡住**：组合页 TWR/回撤目前默认从 `2022-01-04` 起（`PortfolioRules.historyStart` 写死 + 更早期持仓的已清仓标的没有行情，按 5% 缺失阈值被整天跳过），2020–2021 的持仓历史在走势里看不到。
2. **行情同步只覆盖当前追踪范围**：`MarketSyncService` 按追踪标的+关联指数同步，已清仓标的不再追踪 → 永远不会补它们历史持有期的日线；复盘看板查这些已清仓标的的历史行情也会缺数据。
3. **补数据≠改决策**：回补的是历史行情，只服务于组合走势、复盘与单只历史价格图；不应该自动把已清仓标的加入追踪、不应该改追踪/忽略清单、不应该自动重跑 L4–L6 或生成新建议。对当前仍在追踪且行情区间被扩大的代码，只提示用户手动「同步行情并计算」。
4. **不能碰忽略清单与隐私**：忽略的证券代码（如 940018）不拉行情（其流水本就不入库）；失败信息必须经脱敏（`redactErrorMessage`），不把本机路径/账户信息写进日志或界面。

## 需求 1：候选识别与覆盖口径

**用户故事**：我打开数据管理，能看到「有哪些历史持有过的标的缺早期行情、缺多少天、大概缺哪段」，并且忽略清单里的代码不会被列进来。

**验收标准**

1.1 新增只读服务 `HistoryBackfillService`（`packages/data/lib/src/market/history_backfill.dart`）。`candidates()` 从历史持仓中识别候选：数据源为 `fact_position_daily`（`holding_qty > 0` 的账户行）经 `dim_accounts` 关联出的 `code` 集合；**排除** `IgnoredCodesService.codes()` 中的忽略代码；当前仍在追踪且缺早期行情的代码**可以**成为候选；空库/无持仓返回空列表。查询只读，不写任何表。

1.2 覆盖口径：对每个代码统计 `firstHoldingDate`、`lastHoldingDate`（有持仓的交易日最早/最晚）、`holdingDays`（有 `holding_qty > 0` 的不同日期数）、`coveredDays`（上述日期中在 `fact_quote_adj` 存在对应日期且 `qfq_close > 0` 的天数）、`missingDays = holdingDays − coveredDays`、`missingFrom`/`missingTo`（缺失区间首末持有日）、`lastQuoteDate`（该代码已有行情的最晚日期，可空）。判定为候选的条件：`coveredDays == 0`（持有期内完全没有行情），或（`missingDays ≥ 5` 且 `missingDays ÷ holdingDays ≥ 0.20`）；完整覆盖或仅零星停牌缺口的代码不列为候选。阈值（5 天 / 20%）为 `HistoryBackfillService` 可注入常量，默认值固定并写进文档。

1.3 候选模型 `BackfillCandidate{code,name,firstHoldingDate,lastHoldingDate,holdingDays,coveredDays,missingDays,missingFrom,missingTo,lastQuoteDate,reason,tracked}`：`reason` 为中文（`持有期内无行情` / `行情覆盖不足`）；`tracked` 表示当前是否在追踪范围；排序按 `missingDays` 降序、再 `firstHoldingDate` 升序、再 `code` 升序；另提供汇总 `BackfillCandidates{candidates, totalMissingCodes, currentHistoryStart?}`，`currentHistoryStart` 取组合走势当前起点（`PortfolioQueries` 解析后的起点）。名称从 `dim_instruments.name` 取，缺失回退代码；多个账户同一代码只算一只。

1.4 幂等与边界：回补成功后再次调用 `candidates()` 该代码不再满足条件（从列表中消失）；全部完整时返回空列表；数据只有清仓流水、没有任何 `fact_position_daily` 持仓行时不出候选；`dim_instruments` 缺名称不抛错；被忽略代码即使历史上存在残留持仓行也绝不出候选。

## 需求 2：回补执行、失败隔离与取消

**用户故事**：点一下「回补历史行情」就按顺序把候选逐只补全，某只失败不影响其他只，能中途取消、能只重试失败的，而且只改行情不做别的。

**验收标准**

2.1 `HistoryBackfillService.run({List<String>? codes, void Function(int done, int total, String code)? onProgress, bool Function()? isCancelled})`：按候选顺序逐只回补（传入 `codes` 时只处理这些，通常用于重试失败项）；每只固定拉取全窗口 `kQuoteHistoryStart`（2019-05-01）到最近完整交易日（复用 `MarketSyncService` 现有完整日边界）；行情获取必须走现有源兜底/限速/重试/切换体系（`FallbackMarketDataProvider` 或等价注入），并复用现有 qfq 全量对账管线写 `fact_quote_raw` / `fact_quote_adj` / 相关复权因子数据；**不修改** `tracked_instruments`、`dim_instruments`、`ignored` 配置、`fact_trades`、`fact_position_daily`、`fact_decision_daily`；不自动运行 `CalcPipeline` 或建议生成。

2.2 失败隔离与结果模型 `BackfillReport` / `BackfillItemResult`：单只失败（无数据、接口失败、代码不支持如场外基金等）记录 `ok=false` 与脱敏后的中文 `error`（经 `redactErrorMessage`，无路径/账号），继续处理其余代码；`rowsWritten` 汇总实际写入行情行数；`failedCodes` 可单独重试；重复运行同一代码不产生重复行（upsert 幂等）且已完整代码不再处理；结果按代码稳定排序，含 `durationMs`。

2.3 取消语义：每只代码开始前与结束后检查 `isCancelled()`（不在 HTTP 请求中途打断）；取消时返回已完成部分的结果并置 `cancelled=true`；已成功的代码保留、未开始的不动；再次点回补时按最新 `candidates()` 从剩余项继续（无需额外断点表）。

2.4 追踪标的的复权变化与重算标记：对当前仍在追踪的候选代码，若回补使其行情区间向前扩展或触发既有 qfq 全量对账，不得自动执行 L4–L6 重算；`BackfillReport.needsRecalcCodes` 列出「当前被追踪且行情范围发生扩展/复权刷新」的代码，`recalcQueued` 记录既有 qfq 管线按原逻辑入队的任务数（若有），界面提示用户可手动点「同步行情并计算」；对已清仓未追踪代码不应产生 qfq 告警噪音。

2.5 进度与日志：`onProgress(done, total, code)` 在每只开始/完成时回调；使用既有 `sync_logs` 记录 `kind='backfill'` 的批次结果（成功/失败数、写入行数、耗时，不写敏感信息）；`sync_logs` 写入失败不影响回补结果；不新增表或 `app_meta` 键（报告在内存/控制器持有，重新打开页面可由 `candidates()` 与最近 `sync_logs` 复算）。

2.6 性能与稳健：串行逐只（尊重限速），一次运行 50–60 只的时间以源端限速为准、进度可见可取消；单元测试用注入的假数据源/假 MarketSync 不访问网络；回补时若代码在 `fact_quote_adj` 已有部分数据，必须完整覆盖为全窗口（不能只补尾段）；若某只期间被加入忽略清单（并发变化）应跳过并从失败/完成中剔除。

## 需求 3：组合走势起点自动扩展

**用户故事**：补完历史行情后，组合页走势自动从更早的持仓日画起，不需要我改参数；没补之前页面和现在一模一样。

**验收标准**

3.1 `PortfolioRules.historyStart` 默认值改为自动模式（空字符串 `''` 表示自动解析）；`PortfolioQueries` 新增 `resolveHistoryStart()`（可被测试直接调用）：从最早持仓日（`fact_position_daily` 中最早有 `holding_qty > 0` 的日期）起向后扫描，取最早的日期 `D`，使得从 `D` 到最新持仓日之间的每个交易日都满足既有缺失阈值（缺行情市值占比 ≤5%，与 `_history` 现有跳过规则同一阈值，且当天至少有一只持仓）；找不到满足条件的日期时回落到最新可算起点（或返回 null 时按既有逻辑处理）。若 `PortfolioRules`/`app_meta['portfolio.health_rules']` 显式配置了非空 `historyStart` 日期，则作为硬下限覆盖自动解析（兼容旧配置）。

3.2 无回补基线不变：对当前示例数据（2020–2021 清仓标的缺行情）`resolveHistoryStart()` 必须解析为 `2022-01-04`，组合走势的起点、区间收益、当前/最大回撤、`skippedDays` 与改造前完全一致（既有 `portfolio_queries_test` 断言不改或仅调整构造默认值断言）。

3.3 回补后自动前移：补齐早期行情后，无需改参数或清缓存，重新加载组合页时 `PortfolioHistory.from` 自动前移到最早可用持仓日（不早于 `kQuoteHistoryStart` 或数据中最早持仓日），TWR/回撤按新起点连续计算；`PortfolioQueries.history()` / `load()` / 健康度中依赖历史的项使用同一新起点；组合页走势标题/摘要显示的起点日期同步变化；若回补后仍存在个别早期缺口（如长期停牌），按 5% 阈值自动跳过并在 `skippedDays` 中体现，不强行画假点。

3.4 口径边界：走势自动扩展不改 `PortfolioSnapshot` 当前值、四张主数字卡、持仓明细、健康度其它项、今日变化、现金/归因口径；复盘看板与持仓详情对已回补代码的历史行情查询自然可用（无需额外改动，只回归验证）；`resolveHistoryStart()` 在合成 60 只 × 约 250 交易日数据上耗时目标 <50ms（一次加载调用）。

## 需求 4：数据管理页入口、进度与控制器

**用户故事**：入口放在数据管理的维护区，点开能看到缺哪些、当前走势从哪天开始，回补时能看到进度、能取消、失败能重试；不打扰平时主流程。

**验收标准**

4.1 数据管理页「高级 / 维护与配置（按需）」折叠区内新增「历史行情回补」卡片（`Key('backfill-card')`）：说明一句（已清仓的历史持仓若缺早期行情，会让组合走势从较晚日期开始；回补只补行情、不改持仓与决策）；显示当前组合走势起点与候选汇总（`N 只历史持仓缺早期行情`）；「查看清单」展开候选表（代码/名称/首次持有/最后持有/持有天数/已有行情天数/缺失天数/原因/是否在追踪，默认前 20 行 + 展开全部）；主按钮「回补历史行情（N 只）」（`Key('backfill-run')`，N=0 或忙碌时禁用并显示「历史持仓行情已完整，无需回补」）；回补中显示进度（`Key('backfill-progress')`，`i/N` + 当前代码 + 阶段）、取消按钮（`Key('backfill-cancel')`）；完成后显示结果摘要（成功/失败/取消、写入行数、耗时、失败代码列表与「重试失败项」`Key('backfill-retry')`）；失败原因经 `fmtError`/脱敏展示；1440×900 与 800×600 无溢出。

4.2 `AppController` 新增：`Future<BackfillCandidates> loadBackfillCandidates()`、`Future<BackfillReport> backfillHistory({List<String>? codes})`、`BackfillReport? lastBackfillReport`；回补走既有 `busy` / `JobProgress` / 状态条（`AppStatusBar`）与 `cancelBusy()` 取消链路（在代码边界生效）；开始前若已有任务在忙则拒绝（提示先等当前任务结束）；完成后 `revision++`、`notifyListeners()`、顶部 toast「历史行情回补完成：成功 X 只、失败 Y 只，新增 Z 行行情」或取消/失败文案；**不自动触发**计算/建议/同步；候选列表与组合页数据随 `revision` 刷新；回补不改变 `lastIgnoredPurge` 等其他状态。

4.3 错误与安全：控制器/服务对外只返回脱敏后的中文错误；取消与失败均不抛出未捕获异常导致界面卡死；页面不出现真实账户/姓名/本机路径；不写 `SnackBar(`（统一 `showTopToast` 或卡片内状态）；测试用假数据源可注入到控制器（`@visibleForTesting` 或构造注入）。

4.4 交互细节：回补进行中不可重复点击开始/重试；取消后按钮恢复可点且「候选」按剩余重新计算；重试失败项只请求失败代码，成功后对应项消失；折叠区收起/展开不丢结果；不新增一级导航与页号。

## 需求 5：回归、测试与文档

**用户故事**：补数据功能只动行情与走势起点，不能影响已有计算、组合数字与测试；文档记录清楚。

**验收标准**

5.1 不改 Drift 表结构（`schemaVersion` 保持当前值）与 `pubspec*` 依赖；不改账本 L2–L6 / 指标 / 阈值 / 决策 / 回测 / 健康度口径；除 `MarketSyncService` 既有 qfq 对账副作用外不写非行情表；忽略清单代码不被拉取；既有 `data` / `app` 测试基线保持通过（无回补数据时走势起点与数字不变）。

5.2 数据层单测 `packages/data/test/history_backfill_test.dart`：候选识别（无行情、部分覆盖边界：缺失 4 天不列/5 天且 20% 列/低于 20% 不列、完整不列、忽略代码不列、当前追踪含缺早期行情的代码列入、多账户同代码合并、名称缺失回退、`currentHistoryStart`、空库）；注入假行情源的回补执行（成功写行数、失败隔离与脱敏错误、取消返回部分结果、重试仅失败项、幂等重跑不重复、忽略代码并发变化跳过、已部分数据全窗口覆盖、`needsRecalcCodes` 标记且不自动计算、`onProgress` 回调序列、`sync_logs` 写入失败不影响结果）；`resolveHistoryStart()`（基线解析为 `2022-01-04`、回补后前移、显式配置 `historyStart` 覆盖、缺口/停牌 5% 跳过、最早持仓日边界、性能记录）。

5.3 界面测试（`app/test/history_backfill_test.dart` 或更新 `data_page_test`）：候选卡片空态/非空显示与清单展开、点击回补进度/取消/结果摘要/失败重试、按钮禁用规则、toast、`revision` 刷新与不触发计算/同步、800×600/1440×900 无溢出、`SnackBar(` 与颜色字面量扫描保持通过。

5.4 文档收尾：`docs/07-M4桌面界面说明.md` 新增本节（候选口径、回补边界、走势起点规则、界面与验证），`docs/12` 第 4.2/7/8 节更新状态，`docs/decision-log.md` 登记本 spec 的默认决定，`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；文档与测试夹具只用公开代码与合成日期/数字，不出现真实账户、金额、本机绝对路径或机器名。

## 非目标（Out of Scope）

- 不自动把历史清仓标的加入追踪或生成决策；不自动重算 L4–L6 / 指标 / 阈值 / 建议版本。
- 不补指数、场外基金、贵金属基准等非持仓标的；不修历史复权因子业务口径（沿用现有 qfq 管线）。
- 不做定时后台自动回补、不做增量逐日补历史（每次按代码全窗口覆盖，幂等）。
- 不做行情源商业化/缓存服务，不改 `MarketSyncService` 的限速与兜底策略；不改表结构、不新增依赖。
