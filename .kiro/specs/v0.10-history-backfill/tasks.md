# v0.10 历史清仓标的行情回补（history-backfill）— 任务（tasks）

> 状态：**待实施（0/9）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit` / `v0.9.1-health-deepening` / `v1.0-ux-craft` 已交付；不依赖其他 v0.10 / v1.1 spec 的实施顺序（本 spec 不改表结构）。
> 执行约定：中文路径 Flutter 命令按 `.kiro/steering/tech.md` 走 `subst X:` 或 `tools/build_windows.ps1`；`app/lib` 用 `package:material_ui/material_ui.dart`，禁止 `SnackBar(`；颜色只用 `StatusColors`/`context.trade`，不新增色值字面量；`Wrap` 内控件有界宽；不新增依赖、不改表结构与计算口径；回补测试一律注入假 fetcher，不访问真实网络。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.10-history-backfill`

## Wave 1：候选识别、回补执行与走势起点（数据层）

- [ ] 1.1 新增 `packages/data/lib/src/market/history_backfill.dart`：`BackfillCandidate` / `BackfillCandidates` / `BackfillFetchResult` / `BackfillItemResult` / `BackfillReport` 模型与 `HistoryBackfillService.candidates()`：基于 `fact_position_daily`×`dim_accounts` 聚合持仓日、`fact_quote_adj` 覆盖日、缺失区间、已有最晚行情日、名称/追踪映射；排除 `IgnoredCodesService.codes()`；默认候选条件（`coveredDays == 0` 或缺失 ≥5 天且 ≥20%，可注入）；排序与 `currentHistoryStart`；`data.dart` 导出
  _Requirements: 1.1, 1.2, 1.3, 1.4, 5.2_
  - 单测 `packages/data/test/history_backfill_test.dart` 覆盖无行情/部分覆盖边界（4 天不列、5 天且 20% 列、30 天缺 5 天不列、完整不列）、忽略代码不列、当前追踪代码列入且 `tracked=true`、多账户合并、名称回退、空库、排序、`currentHistoryStart`、只读（前后表行数不变）。

- [ ] 1.2 实现回补执行：`BackfillQuoteFetcher` 抽象与生产适配 `MarketSyncHistoryFetcher`（`MarketSyncService.syncBackfillFull(code, {required DateTime start})` 薄包装，复用 `_locked` 与既有完整窗口/qfq 全量对账，不改变默认 `syncSymbol` 行为；未追踪代码不产生 qfq 告警噪音）；`HistoryBackfillService.run({codes, onProgress, isCancelled})`：串行全窗口（`kQuoteHistoryStart` → 完整日）、代码边界取消、失败隔离与 `redactErrorMessage` 脱敏、`failedCodes`、`needsRecalcCodes`（仅 tracked 且行情扩展/复权刷新）、`recalcQueued`、`sync_logs` 写入
  _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6_
  - 假 fetcher 单测覆盖：成功/部分失败继续/错误脱敏/取消（开始前与某只后）仅保留已成功且不把未开始算失败/重试失败子集只请求这些代码/幂等重跑/进度回调序列/`needsRecalc` 条件/同步日志写失败不影响结果/忽略并发变化跳过/不写非行情表；断言不自动调用 calc。

- [ ] 1.3 走势起点自动解析：`PortfolioRules.historyStart` 默认改 `''`（自动）；`PortfolioQueries.resolveHistoryStart()` 按 `_history` 同口径（`fact_position_daily.balance IS NULL` 且 `holding_qty>0` 占比 >5% 为坏日）取最后坏日之后最早 `mv>0` 日；`_history`/`history`/`load`/`health`/`changes` 统一使用并避免重复扫描；显式非空 `historyStart` 作为硬下限；更新 `toJson/fromJson` 与注释
  _Requirements: 3.1, 3.2, 3.3, 3.4_
  - 单测覆盖：无坏日取最早有效日；2021 坏日 + 2022 有效→解析为 2022-01-04（基线口径不变）；回补后前移；坏日边界 0.05 不坏 / >0.05 坏；空仓日跳过；显式配置不被覆盖；无数据 null；性能记录（60 只 × 250 日目标 <50ms）。

## Wave 2：控制器、数据管理页与走势联动（界面层）

- [ ] 2.1 `AppController` 新增 `loadBackfillCandidates()`、`backfillHistory({codes})`、`lastBackfillReport`：回补走既有 `busy`/`JobProgress`/状态条与 `cancelBusy()`（代码边界生效），忙时拒绝新任务；完成后 `revision++`、`notifyListeners()`、toast 成功/失败/取消摘要；**不自动触发**计算/建议/同步；失败与 `needsRecalcCodes` 提示；测试可注入假服务/fetcher；`_bind` 时清空 `lastBackfillReport`
  _Requirements: 4.2, 4.3_
  - 控制器测试：候选加载、回补成功/失败/取消路径、revision 递增、toast 文案、未触发 calc/sync、忙时拒绝、失败提示不泄露路径/账号。

- [ ] 2.2 `DataPage`「高级 / 维护与配置（按需）」新增「历史行情回补」卡片（`Key('backfill-card')`）：说明、当前走势起点（`backfill-history-start`）、候选汇总 N、可展开候选清单（默认 20 行 + 展开全部）、空候选提示与按钮禁用、`backfill-run`、回补中进度 `backfill-progress` 与取消 `backfill-cancel`、结果摘要（成功/失败/取消、写入行数、耗时）、失败列表与 `backfill-retry`（仅失败项）、`needsRecalcCodes` 提示；完成后重新加载候选并联动 `revision` 刷新组合页；1440×900/800×600 不溢出
  _Requirements: 4.1, 4.4_
  - 只用 `showTopToast`；折叠区收起/展开不丢结果；回补中按钮不可重复点击。

- [ ] 2.3 组合走势界面联动与回归：确认 `PortfolioHistory.from` 前移后组合页走势标题/摘要起点自动更新、TWR/回撤按新起点显示；复盘看板与持仓详情对回补代码的历史行情查询正常；无回补时页面断言与现状一致
  _Requirements: 3.3, 3.4_
  - 更新组合页相关 widget 测试（如有固定起点断言），新增回补后起点前移的用例（用测试库注入早期行情或直接测 `PortfolioHistory.from` 展示）。

- [ ] 2.4 界面测试：新增 `app/test/history_backfill_test.dart`（或扩充 `data_page_test`），覆盖卡片空态/非空、清单展开、进度/取消、结果摘要、失败重试、按钮禁用、toast、`revision` 刷新且不触发计算/同步、800×600/1440×900 无溢出；扫描无 `SnackBar(` 与新增色值字面量
  _Requirements: 4.1, 4.3, 5.3_
  - 使用假控制器/测试库，不访问网络。

## Wave 3：全量回归与文档收尾

- [ ] 3.1 全量回归：`packages/data` `dart analyze lib test` + `dart test`、`app` `flutter analyze` + `flutter test` 全绿；确认 Drift 表定义/`schemaVersion`/`pubspec*` 未改；确认回补（假 fetcher）前后 `tracked_instruments`/`dim_instruments`/`fact_trades`/`fact_position_daily`/`fact_decision_daily` 行数与内容不变；性能冒烟结果与测试计数写入 `docs/07`
  _Requirements: 5.1, 5.2_
  - 既有测试基线（data 209 passed / 3 skipped、app 134 passed 起）只增不破；如有断言因走势起点默认值调整需说明并确保数值不变。

- [ ] 3.2 文档与台账收尾：`docs/07-M4桌面界面说明.md` 新增本节（候选口径与阈值、回补边界、走势起点规则、界面与验证）、`docs/12` 第 4.2/7/8 节改状态、`docs/decision-log.md` 登记 DEC-034 及索引、`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；脱敏扫描后提交
  _Requirements: 5.4_
  - 文档与测试夹具只用公开代码与合成日期/数字，不出现真实账户、金额、本机绝对路径或机器名。

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4"] },
    { "wave": 3, "tasks": ["3.1", "3.2"] }
  ]
}
```
