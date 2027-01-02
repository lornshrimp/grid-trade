# v1.3 暗色主题与收尾（dark-and-polish）— 任务（tasks）

> 状态：**已完成（12/12）**，2027-01-02（定时开发 Wave 1–4）。`flutter analyze` 0 · `flutter test` 192 passed · `flutter build windows --release` 成功（`5b46ab1`）；文档 `docs/design/DARK_MODE.md`、`docs/handoff/2027-01-02-v1.3-dark.md`。遗留（无对应任务编号）：真实显示器 6 页浅/暗人工点检、窄屏视觉走查、Ardot 暗色正式稿（D-08）。
> 前置：`v1.2-visual-system`（18/18）、`v1.2-design-closure`（15/15、V4 复验 1 通过）——**均不重开**。
> 执行约定：中文路径下 Flutter 命令先 `subst X:` 到仓库（`cd X:/app && flutter ...`）或用 `pwsh -File tools/build_windows.ps1`；`app/lib` 内 UI 用 `import 'package:material_ui/material_ui.dart';`；禁止 `SnackBar(`；进度指示只走 `widgets/loading/track_loading.dart`；**不新增第三方依赖**；**不改 `packages/`**；**不改任何既有 `Key(...)` 名称**（唯一新增 `Key('theme-mode-toggle')`）；不再执行 `flutter clean`。
> 验收引用：每项任务末尾 `_Requirements: N.M_` 指向 `requirements.md` 的验收标准；**每项完成后跑 `flutter analyze` 与 `flutter test` 再勾选**（勾选由项目经理按 QA 结论做，工程师不得自勾）。

## Wave 1：暗色 token 与主题（需求 1）

- [x] 1.1 新增 `V2DarkColors`（`tokens.dart`）+ `StatusColors` 暗色变体与 `StatusColors.of(context)` 入口；暗色 token 逐对对比度 ≥4.5（`dark_theme_test` 的常量断言）
  _Requirements: 1.1, 1.4_
  - 值见 `design.md` §2.1 / §2.2；浅色常量**不动**、逐字节不变。

- [x] 1.2 `appTheme({brightness})` 全部分支到 `cs.*`（card / divider / dataTable / button / input / tooltip / focus / scaffold）；`_darkScheme()` 补 `errorContainer` / `onErrorContainer` / `secondaryContainer` / `onSecondaryContainer`
  _Requirements: 1.2, 1.3_
  - 验证：`appTheme(brightness: Brightness.dark).colorScheme.brightness == Brightness.dark`、`cardTheme.color == V2DarkColors.surface`；浅色逐项不变（既有测试绿）。

- [x] 1.3 `TradeColors.resolve(scheme, cs)` 按 `cs.brightness` 取组；暗色组含 `up/down/upBg/downBg/upOnSoft/downOnSoft`；`intl` 对调
  _Requirements: 1.1, 1.4_
  - 验证：暗色 `contrastRatio(upOnSoft, upBg) >= 4.5` 等；浅色既有 6 条 hex 断言不变。

## Wave 2：接线、偏好与硬编码收敛（需求 2、3）

- [x] 2.1 `UiSettings` 新增 `themeMode`（`ui.theme_mode`；坏值回落 `system`）+ `setThemeMode`；`main.dart` 三处 `MaterialApp` 接 `darkTheme` / `themeMode`；更多页「显示设置」三档控件（`Key('theme-mode-toggle')`）+ toast
  _Requirements: 2.1, 2.2, 2.4_
  - 验证：widget 测试 `setThemeMode(ThemeMode.dark)` 后 `Theme.of(context).brightness == dark`；坏值回落；持久化读写一次。

- [x] 2.2 首帧不闪：启动读取 `ui.theme_mode` 的时序（`AppController.ui.load()` 先于/同步于首帧），widget 测试断言首帧 brightness
  _Requirements: 2.3_

- [x] 2.3 22 处 `StatusColors.*` → `context.statusColors`（8 个文件：`brief_page` / `dashboard_page` / `portfolio_page` / `widgets/freshness_bar` / `widgets/health_card` / `widgets/recent_jobs_card` / `widgets/status_bar` / `widgets/stat_pill`）
  _Requirements: 3.1_
  - 浅色取值不变（既有测试绿）。

- [x] 2.4 24 处 `V2Colors.*` 收敛（`main.dart` 侧栏 / `import_mapping_page` / `brief_page` / `review_page` / `stat_pill`）：改 `cs.*` 或按 brightness 分支；`review_page` 的 `chartSeries4` 例外处理（见 design §6 #4）
  _Requirements: 3.2, 3.4_

## Wave 3：收尾与守卫（需求 4、5、6）

- [x] 3.1 UI-03：`chipTheme` 统一抬高 chip 可点高度 → ≥28；加断言 `tester.getSize(find.byKey(Key('filter-unlinked'))).height >= 28`
  _Requirements: 4.1, 4.2, 4.3_

- [x] 3.2 UI-07：`ErrorPanel` 两分支包 `Semantics(liveRegion: true, container: true)`；`ui_error_test` 加 `liveRegion` 断言
  _Requirements: 5.1, 5.2_

- [x] 3.3 新增 `app/test/dark_theme_test.dart`：暗色主题 / 暗色对比度 / 源码守卫（`V2Colors.`、`StatusColors.` 白名单）；`flutter analyze` 0、`flutter test` 全绿、`flutter build windows --release` 成功
  _Requirements: 6.1, 6.2, 6.3_

## Wave 4：文档与台账（需求 7）

- [x] 4.1 新增 `docs/design/DARK_MODE.md`（暗色 token 表 + 实测对比度表 + 切换规则 + 组件处理说明）与 `docs/handoff/2027-01-02-v1.3-dark.md`（全景态势 / 四道闸门 / 遗留）
  _Requirements: 7.1_

- [x] 4.2 `docs/decision-log.md` DEC-048 + 索引；`DECISIONS.md` D-07 → 用户拍板·已执行；`README.md` / `CHANGELOG.md` / `AGENTS.md` / `.kiro/steering/structure.md` 同步；`review-v1.2.md` §3 的 UI-06 / UI-03 / UI-07 状态回填
  _Requirements: 7.2, 7.3_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4"] },
    { "wave": 3, "tasks": ["3.1", "3.2", "3.3"] },
    { "wave": 4, "tasks": ["4.1", "4.2"] }
  ]
}
```

## 交付顺序

- 建议提交：`feat(theme): v1.3 暗色 token/主题/偏好接线（Wave 1–2）` → `fix(ui): v1.3 UI-03 chip 高度 + UI-07 liveRegion + 守卫测试（Wave 3）` → `docs(design): DARK_MODE + 交接 + DEC-048（Wave 4）`。
- 每批后跑 `flutter analyze` / `flutter test`；`packages/` 必须保持零改动。
