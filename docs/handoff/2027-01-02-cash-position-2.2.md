# 交接报告：v0.10-cash-position 任务 2.2（CashDialog 现金余额弹窗）

> 定位 / 状态 / 日期：自动开发工作包交付记录 · **已完成（任务 2.2 勾选，spec 5/9）** · 2027-01-02。
> 执行方式：Kiro 定时开发 · 盘后网格 · 每小时（无人值守，按 W1 流程以最小必要角色执行：规格核对 → 实现 → 独立测试验证 → PM 勾选）。
> 脱敏：本文与测试夹具只含合成名称 / 金额，不含真实账户、余额、本机路径或机器名。

## 1. 本轮工作包

| 项 | 内容 |
| --- | --- |
| Spec | `.kiro/specs/v0.10-cash-position`（现金与仓位比例） |
| 任务 | **2.2** 新增 `app/lib/src/widgets/cash_dialog.dart`（`CashDialog` / `showCashDialog`） |
| 需求锚点 | AC 3.4 / 3.5（弹窗结构、Key、校验、保存 / 清空 / 取消、窄窗不溢出） |
| 粒度 | 单任务（Wave 2 第二项；2.3 组合页集成依赖本弹窗，未打包） |
| 结论 | **勾选**（验收通过） |

### 1.1 改动文件

| 文件 | 改动 |
| --- | --- |
| `app/lib/src/widgets/cash_dialog.dart`（新） | `CashDialog`（StatefulWidget，`Key('cash-dialog')`）与 `showCashDialog(context, controller, {today})`：`Dialog` + `ConstrainedBox(maxWidth: 760, maxHeight: 0.86×屏高)`；头部说明「手工快照、只用于含现金总资产与仓位比例、不参与收益 / 回测 / 决策」；「数据截至」`TextField(Key('cash-asof'))` 默认今天 + 「今天」快捷按钮（`Key('cash-asof-today')`）；明细行 `_CashRowEditor`：名称 `cash-label-$i`、类型 `DropdownButtonFormField<CashKind>` `cash-kind-$i`（4 个中文标签）、金额 `cash-amount-$i`、备注 `cash-note-$i`、删除图标 `cash-remove-$i`，宽窗单行、窄窗（<860）分行且各项有界宽；「加一条」`Key('cash-add-item')`、「清空现金设置」`Key('cash-clear')`（无配置 / 无内容时禁用；二次确认 `Key('cash-clear-confirm')`）、实时合计 `Key('cash-total')`、错误区 `Key('cash-errors')`、保存 `Key('cash-save')`、取消。打开时 `controller.loadCashSettings()` 预填；**无配置时默认今天 + 一条空行**。保存 / 清空成功后 `Navigator.pop(文案)` 关闭，由宿主用 `showTopToast` 显示（见 §1.2）；失败保留弹窗与输入、错误区显示中文错误。 |
| `app/test/cash_dialog_test.dart`（新） | 5 条 widget 测试：① 新建流程（默认今天、保存禁用且不提前亮红、加条 / 删行、类型切换、千分位金额、实时合计、保存写库、关闭、toast「已保存现金余额 ¥80,000.50（截至 2026-12-25）」、未触发任何 job）；② 已有配置预填 + 未来日期 / 非法日期 / 负金额 / 非数字金额 / 重名中文错误且保存禁用 + 取消不改库；③ 清空（无配置禁用；二次确认取消不清空；确认后清空、关闭、toast「已清除现金设置」）；④ 控制器抛错保留弹窗与输入并显示错误；⑤ 800×600 不溢出、可点到保存。 |
| `.kiro/specs/v0.10-cash-position/tasks.md` | 勾选 2.2；状态行「进行中（5/9）」 |

### 1.2 关键实现说明（与 design.md §4.1 的对照与偏差）

- **toast 时机（偏差，已实测锁定）**：弹窗内直接 `showTopToast` 会被弹窗路由关闭一起带走（widget 测试里找不到提示）。改为 `showCashDialog` 返回 `Future<String?>`——保存 / 清空把控制器返回的文案（`AppController.saveCashSettings` 的返回值，2.1 约定的 toast 文案）作为 `pop` 结果交给调用方，由宿主在 `await` 之后 `showTopToast(ctx, msg)`；2.3 组合页接入时照此写。`showCashDialog` 的可选参数 `today` 仅测试注入固定「今天」。
- **空行不提前亮红（界面细化）**：模型把留空金额视为 NaN 报错；界面新建空行 / 填名称但未填金额时不显示错误，但保存按钮始终禁用；动过金额、删过行或点过保存后才亮红。「名称为空」同样在改过名称后才显示。保存可用性以模型 `validate(today)` 为准。
- 金额输入接受千分位逗号 / 空格；非数字或负数立即报错。
- 不改既有 `top_toast.dart`、不新增依赖、不改 Drift 表与 `schemaVersion`；`app/lib` 无 `SnackBar(`（源码守卫测试通过）。

### 1.3 追溯矩阵

| 需求 | 用例（`app/test/cash_dialog_test.dart`） | 类型 | 结果 |
| --- | --- | --- | --- |
| AC 3.4 日期输入 `cash-asof` 默认今天 + 今天快捷 | ① | Widget | 通过 |
| AC 3.4 明细行增删、类型切换、备注、实时合计 | ① | Widget | 通过 |
| AC 3.4 错误列表与保存禁用（日期 / 负金额 / 非数字 / 重名） | ② | Widget | 通过 |
| AC 3.4 保存写库、关闭、toast 文案；不触发同步 / 计算 / 备份 | ①（`debugJobOverride` 记录为空） | Widget | 通过 |
| AC 3.4 失败保留弹窗与输入、显示中文错误 | ④ | Widget | 通过 |
| AC 3.4 清空二次确认、取消不改配置 | ② / ③ | Widget | 通过 |
| AC 3.5 800×600 不溢出 | ⑤ | Widget | 通过 |

### 1.4 验证命令与结果（2027-01-02，经 `subst X:` 盘符映射运行）

- `flutter analyze lib/src/widgets/cash_dialog.dart test/cash_dialog_test.dart` → **No issues found**；全量 `flutter analyze` → **No issues found**。
- `flutter test test/cash_dialog_test.dart` → **5 passed**。
- 全量 `flutter test`（app）→ **171 passed**（原 166 + 新增 5）；`loading_and_toast_source_test` 3 条通过。
- 本轮未改 `packages/data`，未重跑其测试（上一轮 267 passed / 3 skipped）；未跑 Windows 构建（未改构建配置）。

### 1.5 安全审计四道闸门结论（本轮涉及：闸门二 · 开发中）

| 闸门 | 结论 | 依据 |
| --- | --- | --- |
| 一 · 设计时 | 已通过（规格阶段既有结论） | 仅本地 `app_meta`，无网络、无密钥 |
| 二 · 开发中 | **通过（自审）** | 无硬编码密钥；无日志输出；错误文案经 `CashService` 校验；测试夹具为合成名称 / 金额（「活期存款」「货币基金」等） |
| 三 · 测试时 | 未独立执行 | 非安全类需求 |
| 四 · 发布前 | 未涉及 | 无构建产物、无发布 |

### 1.6 项目全景一行摘要

当前位置：`v0.10-cash-position` 5/9（Wave 1 完成 + Wave 2 2.1–2.2）｜剩余：2.3 组合页集成、2.4 widget 测试、3.1–3.2 收尾｜下一里程碑：v0.10 四 spec 实施｜下一步：2.3 `PortfolioPage` 集成。

### 1.7 需用户决策与待办

- 无新增需用户决策事项。
- 下一轮建议：2.3 `PortfolioPage` 集成——口径条按 `snapshot.hasCash` 切换文案（含现金文案用 `fmtMoney` / `fmtPct`）、加 `Key('cash-edit')` 入口调用 `showCashDialog(context, widget.controller)` 并在 `await` 返回文案后 `showTopToast`（见 §1.2）、「更多指标 ▾」追加「含现金总资产」「仓位比例」两卡、`cashAsOf` 早于持仓日时显示过期提示；四张主数字卡与 `PortfolioSnapshotBar` 不变。
