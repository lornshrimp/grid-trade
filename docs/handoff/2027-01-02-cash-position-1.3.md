# 交接报告：v0.10-cash-position 任务 1.3（PortfolioQueries 现金派生口径）

> 定位 / 状态 / 日期：自动开发工作包交付记录 · **已完成（任务 1.3 勾选，spec 3/9）** · 2027-01-02。
> 执行方式：Kiro 定时开发 · 盘后网格 · 每小时（无人值守，按 W1 流程以最小必要角色执行：架构落点核对 → 实现 → 独立测试验证 → PM 勾选）。
> 脱敏：本文与测试夹具只含合成名称 / 金额，不含真实账户、余额、本机路径或机器名。

## 1. 本轮工作包

| 项 | 内容 |
| --- | --- |
| Spec | `.kiro/specs/v0.10-cash-position`（现金与仓位比例） |
| 任务 | **1.3** `PortfolioQueries` 集成：`PortfolioSnapshot` 增加现金派生字段；`_loadBase` 读 `CashService` 计算；`_emptySnapshot` 默认全 null |
| 需求锚点 | AC 2.1（`totalAssets = marketValue + cashBalance`）、AC 2.2（仓位比例 / 现金比例仅在总资产 > 0 时计算）、AC 4.1（既有指标不变）、AC 4.2（缺失 / 损坏默认全 null） |
| 粒度 | 单任务 |
| 结论 | **勾选**（验收通过） |

### 1.1 改动文件

| 文件 | 改动 |
| --- | --- |
| `packages/data/lib/src/portfolio/portfolio_queries.dart` | 引入 `cash.dart`；`PortfolioSnapshot` 新增可选字段 `cashBalance` / `totalAssets` / `positionRatio` / `cashRatio` / `cashAsOf` 与 getter `hasCash => cashBalance != null`；`_loadBase` 内读取 `CashService(db).load()`（异常回退 `CashSettings.empty`）并按 `totalAssets = total + cashBalance`、总资产 > 0 才算 `positionRatio = total / totalAssets` 与 `cashRatio = cashBalance / totalAssets`、`cashAsOf` 仅在有现金时带上；构造快照时传入。`_emptySnapshot` 不变（可选字段默认 null）。 |
| `packages/data/test/portfolio_queries_test.dart` | 新增分组「现金与仓位比例（v0.10-cash-position）」6 条：未配置现金 5 字段全 null 且既有数字不变；有现金（市值 67000 + 现金 33000）→ 总资产 100000、仓位 0.67、现金 0.33、`cashAsOf`；总资产为 0 → 两比率 null；`load()` 与 `snapshot()` 轻量路径一致且 `marketValue` / `investCost` / `todayPnl` / `hhi` / `changes` / `health.checks` / `health.goodCount` / `history.maxDrawdown` / `history.periodReturn` / `history.points` 不变；坏 JSON → 全 null 且原值保持；空明细设置等同未配置。 |
| `.kiro/specs/v0.10-cash-position/tasks.md` | 勾选 1.3；状态行改为「进行中（3/9）」 |

### 1.2 关键实现说明（与 design.md §3 的对照）

- 现金只派生展示口径，不进入 TWR、健康度、决策、回测、`todayPnl`、`cumulativeTotalPnl` 等既有指标（测试逐项断言不变）。
- 总资产为 0 时 `totalAssets` 仍返回 0（表示有现金且合计为 0），两比例返回 null 避免除零。
- 无现金时 `cashAsOf` 为 null；有现金时带 `asOf`（即使比例为 null）。
- `snapshot()` 轻量路径来自同一 `_loadBase`，无需单独改动即带上现金字段。
- 未触及 Drift 表、`schemaVersion`（仍 4）、依赖。

### 1.3 追溯矩阵

| 需求 | 用例（`packages/data/test/portfolio_queries_test.dart`） | 类型 | 结果 |
| --- | --- | --- | --- |
| AC 2.1 `totalAssets = marketValue + cashBalance` | 「有现金：总资产 = 市值 + 现金，比例正确」 | 单元 | 通过 |
| AC 2.2 总资产 > 0 才算比例 | 「总资产为 0 时两比例为 null，cashBalance=0 与 cashAsOf 有值」 | 单元 | 通过 |
| AC 4.1 既有指标不变 | 「load 与 snapshot 均带现金字段，既有数字不变」 | 单元 | 通过 |
| AC 4.2 缺失 / 损坏默认全 null | 「未配置现金全 null 且 hasCash=false」「坏 JSON 全 null 且原值保持」「空明细等同未配置」 | 单元 | 通过 |

### 1.4 验证命令与结果（2027-01-02，本地）

- `cd packages/data && dart analyze lib/src/portfolio/portfolio_queries.dart lib/src/portfolio/cash.dart test/portfolio_queries_test.dart` → **No issues found**（实现中首版 `cashBalance!` 的多余断言已按 analyze 提示修正）。
- `cd packages/data && dart test test/portfolio_queries_test.dart test/cash_test.dart` → **51 passed**（组合查询 21 + 现金 30）。
- `cd packages/data && dart test`（全量）→ **267 passed / 3 skipped**。
- 未跑 `app`（本轮无 `app/` 改动）；未做 Windows 构建。

### 1.5 安全审计四道闸门结论（本轮涉及：闸门二 · 开发中）

| 闸门 | 结论 | 依据 |
| --- | --- | --- |
| 一 · 设计时 | 已通过（规格阶段既有结论） | 仅本地只读派生，无网络、无密钥 |
| 二 · 开发中 | **通过（自审）** | 只读本地 `app_meta`；无日志输出、无外传；坏数据回退不抛；测试夹具只用合成值 |
| 三 · 测试时 | 未独立执行 | 非安全类需求 |
| 四 · 发布前 | 未涉及 | 无构建产物、无发布 |

### 1.6 项目全景一行摘要

当前位置：`v0.10-cash-position` 3/9（Wave 1 全部完成）｜剩余：Wave 2 的 2.1–2.4（控制器 / 弹窗 / 组合页 / widget 测试）与 Wave 3 的 3.1–3.2｜下一里程碑：v0.10 四 spec 实施｜下一步：2.1 `AppController.loadCashSettings / saveCashSettings`。

### 1.7 需用户决策与待办

- 无新增需用户决策事项。
- 下一步：Wave 2 任务 2.1（`AppController` 增 `loadCashSettings()` / `saveCashSettings()`，不触发 `_run` / `_runJob`），随后 2.2 弹窗、2.3 组合页、2.4 widget 测试。
