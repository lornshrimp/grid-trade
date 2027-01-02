# v0.10 现金与仓位比例（cash-position）— 任务（tasks）

> 状态：**进行中（8/9，Wave 1 任务 1.1–1.3、Wave 2 任务 2.1–2.4 与 3.1 已完成；剩 3.2 文档与台账收尾）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit` / `v1.0-ux-craft` 已交付；不依赖 `v1.1-valuation-autolink` 实施顺序（本 spec 不改表结构）。
> 执行约定：中文路径 Flutter 命令按 `.kiro/steering/tech.md` 走 `subst X:` 或 `tools/build_windows.ps1`；`app/lib` 用 `package:material_ui/material_ui.dart`，禁止 `SnackBar(`（统一 `showTopToast`）；`Wrap` 内输入框/下拉必须有界宽；不新增依赖、不改计算口径与 Drift schema。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.10-cash-position`

## Wave 1：现金快照模型、服务与组合查询口径

- [x] 1.1 新增 `packages/data/lib/src/portfolio/cash.dart`：`CashKind` / `CashItem` / `CashSettings` 模型与 JSON 编解码、`normalized()`、`validate({required String today})`、`totalAmount`、`isStale(latestPositionDate)`、`tryDecode`
  _Requirements: 1.1, 1.2, 1.3_
  - 存 `app_meta['portfolio.cash']` 版本 1；坏 JSON / 缺省 / 未知 kind 回退安全；单测 `packages/data/test/cash_test.dart` 覆盖往返、全部校验错误与边界（今天/未来、0 金额、50/51 条、重名不区分大小写、非法日历日、非有限/负数/超上限）。

- [x] 1.2 实现 `CashService`（`load` / `save` / `clear`，支持注入时钟）+ `data.dart` 导出：校验失败抛中文 `ArgumentError` 不写库；空明细保存 = 清空；缺失/损坏不覆盖原值；写 `version=1` 与 `updatedAt`
  _Requirements: 1.3, 1.4, 4.2_
  - 单测覆盖保存往返、非法不写库、清空删键、损坏读取回落且原值保留、注入时钟下 asOf=今天通过 / 明天报错。

- [x] 1.3 `PortfolioQueries` 集成：`PortfolioSnapshot` 加可选 `cashBalance` / `totalAssets` / `positionRatio` / `cashRatio` / `cashAsOf` 与 `hasCash`；`_loadBase` 读 `CashService` 计算派生值（`totalAssets=marketValue+cashBalance`，总资产>0 才算比例）；`_emptySnapshot` 默认全 null；`marketValue`/成本/盈亏/健康/TWR/changes 保持不变
  _Requirements: 2.1, 2.2, 4.1, 4.2_
  - `portfolio_queries_test.dart` 追加：无现金全 null 且既有数字不变；有现金（合成值）总资产/仓位/现金比例与 `cashAsOf`；总资产 0 比率为 null；`snapshot()` 轻量路径同样返回；`changes`/`history`/`health` 值不受影响。

## Wave 2：控制器、弹窗与组合页呈现

- [x] 2.1 `AppController` 增 `loadCashSettings()` 与 `saveCashSettings(CashSettings)`：成功写 `app_meta`、`revision++`、`notifyListeners()`、顶部 toast「已保存现金余额 ¥X（截至 asOf）」/「已清除现金设置」；失败抛出中文错误；不调用 `_run` / `_runJob`，不触发同步、导入、计算或备份
  _Requirements: 3.4, 4.1_
  - 控制器测试：保存后 revision 增、toast 文案正确、未触发任何 job/同步；异常路径不修改原配置。

- [x] 2.2 新增 `app/lib/src/widgets/cash_dialog.dart`（`CashDialog` / `showCashDialog`）：日期（`Key('cash-asof')`，默认今天 + 今天快捷）、明细行（名称/类型/金额/备注/删除，有界宽）、加一条（`Key('cash-add-item')`）、清空（`Key('cash-clear')` 二次确认）、实时合计与错误列表、保存禁用逻辑（`Key('cash-save')`）、取消
  _Requirements: 3.4, 3.5_
  - `app/test/cash_dialog_test.dart`：预填、增删行、类型切换、实时合计、非法日期/负金额/重名报错并禁用保存、保存成功关闭与 toast、清空二次确认、取消不改配置、800×600 不溢出。

- [x] 2.3 `PortfolioPage` 集成：口径条按 `snapshot.hasCash` 切换文案（无现金沿用原文；有现金显示「场内持仓 + 手工录入现金（截至 X，合计 ¥Y）；未含其他场外资产；现金只用于计算仓位比例，不参与收益与决策」）；口径条加 `Key('cash-edit')` 入口（无现金「录入现金与仓位」/有现金「编辑现金与仓位」）；「更多指标 ▾」追加「含现金总资产」「仓位比例」两张卡（副标题按 3.2）；`cashAsOf` 早于持仓日时显示过期提示；`PortfolioSnapshotBar` 不变
  _Requirements: 2.2, 2.3, 3.1, 3.2, 3.3_
  - 数字格式复用 `format.dart`（两位小数/百分比），口径条与卡片在宽/窄窗换行不溢出；四张主数字卡不变。

- [x] 2.4 更新/补充 widget 测试：未配置现金时组合页基线不变（无两张卡、口径文案原样、健康计数/分布/走势断言不变）；录入保存后卡片与数字一致、入口文案切换；清空后回基线；过期提示出现与消失；1440×900 与 800×600 无溢出
  _Requirements: 3.1, 3.5_
  - 复用现有 `portfolio_page_test` 的测试库夹具，金额用合成值。

## Wave 3：回归验证与文档收尾

- [x] 3.1 全量回归：`packages/data` `dart analyze lib test` + `dart test`、`app` `flutter analyze` + `flutter test` 全绿；确认 Drift 表定义、`schemaVersion`、`pubspec*` 未改；校验 `.gtbackup` 备份/恢复后现金快照一致（`app_meta` 随库往返）
  _Requirements: 4.1, 4.3_
  - 记录测试计数与新增用例到 `docs/07`；如遇既有断言需改动，仅限组合页新增字段且需说明原因（无现金基线不应变化）。

- [ ] 3.2 文档与台账收尾：`docs/07-M4桌面界面说明.md` 新增本节（口径/界面/验证）、`docs/12` 第 4.2/7/8 节改状态、`docs/decision-log.md` 登记 DEC-031 及索引、`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；脱敏扫描后提交
  _Requirements: 4.4_
  - 文档与测试夹具只用合成金额/名称，不出现真实账户、余额、本机绝对路径或机器名。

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
