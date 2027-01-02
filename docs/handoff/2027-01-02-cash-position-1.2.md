# 交接报告：v0.10-cash-position 任务 1.2（CashService 持久化服务）

> 定位 / 状态 / 日期：自动开发工作包交付记录 · **已完成（任务 1.2 勾选，spec 2/9）** · 2027-01-02。
> 执行方式：Kiro 定时开发 · 盘后网格 · 每小时（无人值守；本任务由上一轮半成品经用户确认交接后验收，本轮以最小必要角色执行：实现复核 → 独立测试验证 → PM 勾选）。
> 脱敏：本文与测试夹具只含合成名称 / 金额，不含真实账户、余额、本机路径或机器名。

## 1. 本轮工作包

| 项 | 内容 |
| --- | --- |
| Spec | `.kiro/specs/v0.10-cash-position`（现金与仓位比例） |
| 任务 | **1.2** 实现 `CashService`（`load` / `save` / `clear`，支持注入时钟）+ `data.dart` 导出 |
| 需求锚点 | AC 1.3（坏 JSON 不覆盖原值、缺失回落空）、AC 1.4（保存校验失败不写库、空明细 = 清空、写 `version=1` 与 `updatedAt`）、AC 4.2（缺失/损坏不崩） |
| 粒度 | 单任务 |
| 结论 | **勾选**（验收通过） |

### 1.1 改动文件

| 文件 | 改动 |
| --- | --- |
| `packages/data/lib/src/portfolio/cash.dart` | 新增 `CashService(Database db, {DateTime Function()? clock})`：`load()`（缺键 / 坏 JSON → `CashSettings.empty`，不抛、不覆盖原值，并记录 `loadError` 文案「现金配置已损坏，已按未配置处理」）、`save(CashSettings)`（`normalized()` → `validate(today: _cashYmd(now))` → 空明细走 `clear()` → 单条 `INSERT … ON CONFLICT(key) DO UPDATE` 写 `app_meta['portfolio.cash']`，附 `version=1` 与 `updatedAt`）、`clear()`（删除键）；校验失败抛中文 `ArgumentError` 且不写库；常量 `kCashSettingsVersion = 1`、`kCashLoadErrorText` |
| `packages/data/lib/data.dart` | 导出 `CashService`、`kCashSettingsVersion` 等 |
| `packages/data/test/cash_test.dart` | 追加 11 条 `CashService` 单测：保存往返、非法不写库（原值保持）、空明细保存 = 清空、清空删键、坏 JSON 读取回落且原值保留、注入时钟下 `asOf=今天` 通过 / 明天报错、`updatedAt` 写入、`loadError` 文案等 |

### 1.2 关键实现说明

- 不建表、不改 `schemaVersion`（仍 4）、不新增依赖；全部状态存于 `app_meta` 单键 `portfolio.cash`（JSON，`version: 1`），与 `design.md` §2 一致。
- 校验失败的 `ArgumentError` 在 SQL 执行前抛出，测试以数据库行内容前后比对确认「不写库」。
- 坏 JSON 读取只回落不自动修复：原值保留，等用户再次保存时才覆盖。

### 1.3 追溯矩阵

| 需求 | 用例（`packages/data/test/cash_test.dart`） | 类型 | 结果 |
| --- | --- | --- | --- |
| AC 1.2 / 1.4 校验失败不写库 | CashService 组：非法设置保存抛中文 `ArgumentError` 且 `app_meta` 原值不变 | 单元 | 通过 |
| AC 1.4 保存写 `version=1` / `updatedAt`、往返 | 「保存后 load 往返相等」「写入 version 与 updatedAt」 | 单元 | 通过 |
| AC 1.3 空明细 = 清空 / 清空删键 | 「空明细保存等同清空（删键）」「clear 删除键」 | 单元 | 通过 |
| AC 1.3 / 4.2 坏 JSON 不覆盖 | 「坏 JSON load 返回 empty、原值保持、loadError 文案」 | 单元 | 通过 |
| AC 1.2 日期边界（注入时钟） | 「注入时钟 asOf=今天通过 / 明天抛错」 | 单元 | 通过 |

### 1.4 验证命令与结果（2027-01-02，本地）

- `cd packages/data && dart analyze lib/src/portfolio/cash.dart lib/data.dart test/cash_test.dart` → **No issues found**。
- `cd packages/data && dart test test/cash_test.dart` → **30 passed**（模型 19 + 服务 11）。
- `cd packages/data && dart test`（全量）→ **267 passed / 3 skipped**。
- 未跑 `app`（本轮无 `app/` 改动）；未做 Windows 构建。

### 1.5 安全审计四道闸门结论（本轮涉及：闸门二 · 开发中）

| 闸门 | 结论 | 依据 |
| --- | --- | --- |
| 一 · 设计时 | 已通过（规格阶段既有结论） | 仅读写在本地 `app_meta`，无网络外发、无密钥 |
| 二 · 开发中 | **通过（自审）** | 无硬编码密钥；无日志输出；`app_meta` 为本地库，不涉及外传；坏数据只回落不覆盖；测试夹具只用合成值 |
| 三 · 测试时 | 未独立执行 | 非安全类需求 |
| 四 · 发布前 | 未涉及 | 无构建产物、无发布 |

### 1.6 项目全景一行摘要

当前位置：`v0.10-cash-position` 2/9（Wave 1 前两项完成）｜剩余：组合查询 1.3、Wave 2/3 共 7 项｜下一里程碑：v0.10 四 spec 实施｜下一步：1.3 `PortfolioQueries` 集成。

### 1.7 需用户决策与待办

- 无新增需用户决策事项。
- 说明：1.2 的实现与测试由上一轮定时任务写入工作区但未提交（上一轮疑似中断）；本轮接管后经只读复核与全量测试通过，再提交（`e9db10d`）并推送。
- 下一步：1.3 `PortfolioQueries` 集成（同一轮接续完成，见 1.3 报告）。
