# 交接报告：v0.10-cash-position 任务 2.1（AppController 现金读写接口）

> 定位 / 状态 / 日期：自动开发工作包交付记录 · **已完成（任务 2.1 勾选，spec 4/9）** · 2027-01-02。
> 执行方式：Kiro 定时开发 · 盘后网格 · 每小时（无人值守，按 W1 流程以最小必要角色执行：架构落点核对 → 实现 → 独立测试验证 → PM 勾选）。
> 脱敏：本文与测试夹具只含合成名称 / 金额，不含真实账户、余额、本机路径或机器名。

## 1. 本轮工作包

| 项 | 内容 |
| --- | --- |
| Spec | `.kiro/specs/v0.10-cash-position`（现金与仓位比例） |
| 任务 | **2.1** `AppController` 增 `loadCashSettings()` 与 `saveCashSettings(CashSettings)` |
| 需求锚点 | AC 3.4（保存写 `app_meta`、`revision++`、`notifyListeners()`、顶部 toast 文案；失败保留中文错误） |
| 粒度 | 单任务（Wave 2 首项；2.2 弹窗与 2.3 组合页依赖本接口，未打包） |
| 结论 | **勾选**（验收通过） |

### 1.1 改动文件

| 文件 | 改动 |
| --- | --- |
| `app/lib/src/app_controller.dart` | 新增 `cashClock`（`@visibleForTesting` 注入时钟，默认 `DateTime.now`）、私有 getter `_cash => CashService(db, clock: cashClock)`；`Future<CashSettings> loadCashSettings()` 直接调 `_cash.load()`；`Future<String> saveCashSettings(CashSettings)` 调 `_cash.save()`：成功后 `revision++`、`notifyListeners()`，返回 toast 文案——空明细（已清空）为「已清除现金设置」，否则「已保存现金余额 {fmtMoney(totalAmount)}（截至 {asOf}）」；校验失败由 `CashService` 抛中文 `ArgumentError` 原样上抛（不写库、不增 revision、不通知）。引入 `format.dart` 的 `fmtMoney`。**不调用 `_run` / `_runJob`**，不置 `busy`、不写 `message`。 |
| `app/test/cash_controller_test.dart`（新） | 8 条控制器测试：未配置返回空；保存成功（toast 文案、`revision++`、通知、`app_meta` 含 `version=1` 与 `updatedAt`、未跑任何 job、`busy=false`、无收据）；保存不改 `busy`；校验失败（日期晚于注入今天）抛中文 `ArgumentError`、不改原配置、不增 revision、不通知；负金额 / 空名 / 重名均中文报错且不写库；空明细保存等同清空（toast「已清除现金设置」、键删除）；坏 JSON 回落空且不覆盖原值（随后合法保存覆盖）；组合快照同步反映现金派生值（合成夹具：市值 21000 + 现金 9000 → 总资产 30000、仓位 0.7、现金 0.3、`cashAsOf`，清空后回基线）。 |
| `.kiro/specs/v0.10-cash-position/tasks.md` | 勾选 2.1；状态行改为「进行中（4/9）」 |

### 1.2 关键实现说明（与 design.md §4.2 的对照）

- 接口返回 `Future<String>`（toast 文案）而非 `void`：design 要求成功后 `showTopToast(...)`，但 toast 需要 `BuildContext`，控制器不持有界面；由调用方（2.2 弹窗）拿到返回值后 `showTopToast(context, msg)`。语义与 design 一致（控制器负责生成文案与状态广播）。
- 金额格式复用 `format.dart` 的 `fmtMoney`（2 位小数 + 千分位 + `¥`），与组合页展示一致。
- 依赖 `db`（可变，`_bind` 恢复/换库后自动指向新库）；测试用 `AppDatabase.memory()` 注入。
- 未改 Drift 表 / `schemaVersion` / 依赖；未改 `app_meta` 之外任何存储。

### 1.3 追溯矩阵

| 需求 | 用例（`app/test/cash_controller_test.dart`） | 类型 | 结果 |
| --- | --- | --- | --- |
| AC 3.4 保存写 `app_meta` / `revision++` / 通知 / toast | 「保存成功：写 app_meta、revision++、notifyListeners、toast 文案」 | 单元 | 通过 |
| AC 3.4 不触发同步、计算、备份 | 同上（`debugJobOverride` 记录 job 调用为空）+「不改变 busy 状态，也不跑 job」 | 单元 | 通过 |
| AC 3.4 失败保留中文错误、不改原配置 | 「校验失败：抛中文 ArgumentError、不改原配置、不增 revision、不通知」「负金额 / 空名 / 重名 → 中文错误且不写库」 | 单元 | 通过 |
| AC 1.3 / 3.4 清空 | 「空明细保存等同清空：toast『已清除现金设置』、键被删除」 | 单元 | 通过 |
| AC 4.2 损坏回落不覆盖 | 「坏 JSON 时 loadCashSettings 回落空设置且不覆盖原值」 | 单元 | 通过 |
| AC 2.1 / 2.2 组合页可见派生值 | 「组合快照同步反映现金派生值」 | 集成 | 通过 |

### 1.4 验证命令与结果（2027-01-02，本地，经 `subst X:` 盘符映射运行）

- `flutter analyze lib/src/app_controller.dart test/cash_controller_test.dart` → **No issues found**。
- `flutter test test/cash_controller_test.dart` → **8 passed**。
- 前序 `packages/data` 全量（本轮开始的 1.3 验证）：**267 passed / 3 skipped**。
- 未跑 Windows 构建（本轮只改控制器与测试，不改构建配置）；未跑全量 `flutter test`（本轮仅动 2.1 范围，未触及界面层代码）。

### 1.5 安全审计四道闸门结论（本轮涉及：闸门二 · 开发中）

| 闸门 | 结论 | 依据 |
| --- | --- | --- |
| 一 · 设计时 | 已通过（规格阶段既有结论） | 只写本地 `app_meta`，无网络、无密钥 |
| 二 · 开发中 | **通过（自审）** | 无硬编码密钥；无日志输出；错误文案已由 `CashService` 校验；toast 文案只含合计金额（滴入的合成值）；测试夹具全为合成值 |
| 三 · 测试时 | 未独立执行 | 非安全类需求 |
| 四 · 发布前 | 未涉及 | 无构建产物、无发布 |

### 1.6 项目全景一行摘要

当前位置：`v0.10-cash-position` 4/9（Wave 1 完成 + Wave 2 首项）｜剩余：2.2 弹窗、2.3 组合页、2.4 widget 测试、3.1–3.2 收尾｜下一里程碑：v0.10 四 spec 实施｜下一步：2.2 `CashDialog`。

### 1.7 需用户决策与待办

- 无新增需用户决策事项。
- 下一轮建议：2.2 新增 `app/lib/src/widgets/cash_dialog.dart`（`CashDialog` / `showCashDialog`，`Key('cash-dialog')` 等）——按 design §4.1 实现表单、实时校验与保存/清空/取消，调用本轮新增的 `controller.saveCashSettings` 并在成功后用其返回值 `showTopToast`。
- 说明：本任务于 17:33–17:43 完成，在 ~50 分钟时间窗内（T0=17:17）。
