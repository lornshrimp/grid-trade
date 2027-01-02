# 交接报告：v0.10-cash-position 任务 1.1（现金快照模型与校验）

> 定位 / 状态 / 日期：自动开发工作包交付记录 · **已完成（任务 1.1 勾选，spec 1/9）** · 2027-01-02。
> 执行方式：Kiro 定时开发 · 盘后网格 · 每小时（无人值守，按 W1 流程以最小必要角色执行：架构落点核对 → 实现 → 独立测试验证 → PM 勾选）。
> 脱敏：本文与测试夹具只含合成名称 / 金额，不含真实账户、余额、本机路径或机器名。

## 1. 本轮工作包

| 项 | 内容 |
| --- | --- |
| Spec | `.kiro/specs/v0.10-cash-position`（现金与仓位比例） |
| 任务 | **1.1** 新增 `packages/data/lib/src/portfolio/cash.dart`：`CashKind` / `CashItem` / `CashSettings` 模型与 JSON 编解码、`normalized()`、`validate({required String today})`、`totalAmount`、`isStale(latestPositionDate)`、`tryDecode` |
| 需求锚点 | AC 1.1（模型 + JSON 往返 + `version=1`）、AC 1.2（校验规则与中文错误）、AC 1.3（空明细 = 清空语义、坏 JSON 不覆盖、`totalAmount`、`isStale`） |
| 粒度 | 单任务（Wave 1 首项；与 1.2 / 1.3 有先后依赖，未打包） |
| 结论 | **勾选**（QA 判定通过） |

### 1.1 改动文件

| 文件 | 改动 |
| --- | --- |
| `packages/data/lib/src/portfolio/cash.dart`（新） | `CashKind`（bank / moneyFund / cash / other + 中文标签 + 宽松 `parse` 回退 `other`）；`CashItem`（id / label / kind / amount / note?，JSON 往返）；`CashSettings`（`version` / `asOf` / `items` / `note` / `updatedAt`，`metaKey='portfolio.cash'`，`empty`，`hasCash`，`totalAmount`，`isStale`，`validate(today:)`，`normalized()`，`toJson`/`fromJson`，`tryDecode`）；`makeCashId`（FNV-1a 短 id）；常量 `kCashMaxItems=50` / `kCashLabelMaxLength=24` / `kCashNoteMaxLength=120` / `kCashAmountMax=1e12` |
| `packages/data/lib/data.dart` | 导出 `src/portfolio/cash.dart`（`CashKind` / `CashItem` / `CashSettings` / `makeCashId` 与 4 个上限常量） |
| `packages/data/test/cash_test.dart`（新） | 19 条单测：JSON 往返、缺省字段、未知 kind 回退、4 个标签、坏 JSON（null / 空串 / 非对象）→ `tryDecode` 返回 null、字段类型错误宽松解析、校验全部错误与边界（今天/未来/非法日历日/空名/超长名/重名不区分大小写/负金额/NaN/∞/超上限/0 与 1e12 通过/50 与 51 条/备注 121 字/多错误同时返回/空明细允许）、`normalized`、`totalAmount`、`isStale`、`metaKey` |
| `.kiro/specs/v0.10-cash-position/tasks.md` | 勾选 1.1；状态行改为「进行中（1/9）」 |

### 1.2 关键实现说明（与 design.md §2 的对照）

- 校验文案与 `design.md` §2.3 表格逐条一致（日期格式 / 未来日期 / 空名 / 超长名 / 重名 / 金额 / 条数 / 备注）；新增一条「现金设置备注超过 120 字」（整体 `note` 超长，属 AC 1.2「`note` ≤120 字」的合理落点，不改变既有文案）。
- 重名检测只报第一次冲突（带该条去空白后的名称，大小写不敏感）；**仅当名称非空且不超长时参与重名检测**，避免空名 / 超长名重复刷屏。
- 金额用严格「非有限 / 负数 / >1e12」判断；`fromJson` 中金额非数字保持 `NaN` 交给 `validate` 拦截（读取不抛，保存必拦截）。
- `asOf` 严格 `YYYY-MM-DD` 且为真实日历日（`DateTime.utc` 回算核对，拒绝 `2026-02-30` / `2027/01/02` / 空串），年份限定 1990–2100。
- `items.isEmpty` 时不校验日期（等同清空）；整体 `note` 长度仍校验。
- 缺少 `id` 的明细行在 `fromJson` 中按「名称 + 位置」补稳定 `cash-xxxxxxxx` 短 id（界面删除 / 编辑行定位用）。
- 未触及 Drift 表、`schemaVersion`（仍 4）、`pubspec*` 依赖；未新增第三方依赖（仅复用 `xlsx_reader.dart` 的 `fnv1a64Hex`）。

### 1.3 追溯矩阵

| 需求 | 用例（`packages/data/test/cash_test.dart`） | 类型 | 结果 |
| --- | --- | --- | --- |
| AC 1.1 模型 / JSON 往返 / `version=1` | 「完整设置 toJson → jsonEncode → tryDecode 往返相等」「缺省字段 / 空串 / 只有部分字段 不抛异常」 | 单元 | 通过 |
| AC 1.1 `kind` 4 取值 + 未知回退 | 「未知 kind 回退 other…」「4 个 kind 的中文标签齐全且互不相同」 | 单元 | 通过 |
| AC 1.2 日期规则 | 「非法日期：格式错误 / 非法日历日 / 空日期」「未来日期报错；今天与昨天通过」 | 单元 | 通过 |
| AC 1.2 名称 / 重名 / 条数 / 金额 / 备注 | 「名称：空名 / 超长 / 重名（不区分大小写）」「金额：负数 / 非有限 / 超过上限报错，0 与 1e12 通过」「明细条数：50 通过，51 报错」「备注：单条 121 字报错并带序号；整体备注 121 字报错」「多条错误同时返回」「合法：今天、0 金额、50 条、24 字名称、120 字备注 → 空列表」 | 单元 | 通过 |
| AC 1.3 空明细 = 清空 / 坏 JSON / 合计 / 过期 | 「空明细不校验日期且允许（等同清空）」「坏 JSON / 顶层非对象 / null / 空串 → tryDecode 返回 null」「totalAmount…」「isStale…」 | 单元 | 通过 |

### 1.4 验证命令与结果（2027-01-02，本地）

- `cd packages/data && dart analyze lib test` → **No issues found**（全包）。
- `cd packages/data && dart test test/cash_test.dart` → **19 passed**。
- `cd packages/data && dart test`（全量）→ **250 passed / 3 skipped**（3 条实盘用例按约定跳过）。
- `check_spec.py . --spec v0.10-cash-position` → 校验通过（9 任务，已完成 1，下一波次 1.2 / 1.3）。
- 未跑 `app`（本轮无 `app/` 改动）；未做 Windows 构建（纯 Dart 数据层新增文件，不触及界面与构建配置）。
- 备注：开工时 `packages/data/.dart_tool/package_config.json` 指向的 pub 缓存条目缺失，`dart test` 无法解析依赖；已执行 `dart pub get` 修复本地解析（`pubspec.lock` 无变化、未新增依赖）。

### 1.5 安全审计四道闸门结论（本轮涉及：闸门二 · 开发中）

| 闸门 | 结论 | 依据 |
| --- | --- | --- |
| 一 · 设计时 | 已通过（规格阶段既有结论，本轮复核无偏离） | 落点与 `design.md` §2 一致；纯数据模型，无网络外发、无密钥、无新增依赖 |
| 二 · 开发中 | **通过（自审）** | 无硬编码密钥 / 凭据；无日志输出；无文件 IO；无网络调用；坏数据只回落不崩溃、不覆盖原值；测试夹具只用合成名称 / 金额 |
| 三 · 测试时 | 未独立执行（下包含于 QA 验证） | 本轮非安全类需求，无密钥 / 鉴权 / 越权 / 数据隔离类验收标准 |
| 四 · 发布前 | 未涉及 | 本轮无构建产物、无发布 |

### 1.6 项目全景一行摘要

当前位置：`v0.10-cash-position` 1/9（Wave 1 首项完成）｜剩余：现金服务 1.2、组合查询 1.3、Wave 2/3 共 8 项｜下一里程碑：v0.10 四 spec 实施｜下一步：`v0.10-cash-position` 任务 1.2（`CashService`）。

### 1.7 需用户决策与待办

- 无新增需用户决策事项（AC 3.1 措辞已由 DEC-041 按 v1.2 改为「信息项一致」，与本轮无冲突）。
- 下一轮建议顺序：1.2 `CashService`（`load` / `save` / `clear` + 注入时钟）→ 1.3 `PortfolioQueries` 集成 → Wave 2 控制器 / 弹窗 / 组合页。
- 提示（流程）：本轮开工时工作区存在另一会话的未提交改动（`docs/design/` 下 v1.2 设计闭环产物、`.kiro/specs/v1.2-design-closure/`、`docs/handoff/DECISIONS.md` 等）并持续写入中；按协议未做 stash / reset / checkout，也**未执行 `git add -A` 提交**（会把另一会话的半成品一并入库）。本轮改动文件相对仓库基线独立成组，由用户或该会话择机提交；下次若工作区已干净，可正常执行 pull --ff-only → 提交 → push。
