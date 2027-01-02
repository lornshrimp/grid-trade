# v1.2 视觉体系全量重设计（visual-system）— 任务（tasks）

> 状态：**已实施（18/18）**，2027-01-03。
> 前置：`v1.1-valuation-autolink` 已交付（2027-01-02）。
> 执行约定：中文路径下 Flutter 命令先 `subst X:` 到仓库或用 `pwsh -File tools/build_windows.ps1`；`app/lib` 内 UI 用 `import 'package:material_ui/material_ui.dart';`，禁止 `SnackBar(`（统一 `showTopToast`）；`setState(() { _future = ...; })` 块内不直接返回 Future；**不新增第三方依赖**；**不改 `packages/`**；**不改任何 `Key(...)` 名称**。
> 验收引用：每项任务末尾 `_Requirements: N.M_` 指向 `requirements.md` 的验收标准；完成子任务后运行 `app` 的 `flutter test` 并勾选对应子任务，Wave 完成后再勾父任务。
> 设计来源：`docs/design/2027-01-02-direction.md`、`docs/design/v1.2-design-system.md`、`docs/ux-guidelines.md`、Ardot <https://ardot.tencent.com/file/764588482904985>。

## Wave 0：规范补齐与 token（需求 1、8）

- [x] 0.1 创建 `docs/ux-guidelines.md`（本 spec 第一交付物）
  _Requirements: 8.1_
  - 内容四段：颜色语义三组（涨跌 / 状态 / 动作）与「颜色不单独承载信息」、数字与格式（金额/百分比/日期/缺失、tabular 与右对齐）、反馈与空态（单一 `showTopToast`、危险操作二次确认、空态统一组件）、可用性基线（对比度 ≥4.5:1、字号 6 档、间距 6 档、圆角 3 档、键盘 `Ctrl+1..6`/`F5`/`Ctrl+F`/`Esc`、焦点可见、触达 ≥32、动效 120/180/240、100ms 反馈、一屏一个主 CTA）。
  - 校验：`trade_colors.dart:8`、DEC-008、DEC-012、v1.0 design §1.2 引用的路径都指向它；文件内不出现真实资产数字。

- [x] 0.2 落盘设计文档并回填台账
  _Requirements: 8.2, 8.3_
  - `docs/design/2027-01-02-direction.md`、`docs/design/v1.2-design-system.md` 标记为「已实施」并写清 Ardot 链接；`AGENTS.md`、`CHANGELOG.md`、`.kiro/steering/structure.md` 目录地图新增 `app/lib/src/theme/`。
  - `docs/decision-log.md` 新增 DEC-040 / DEC-041 / DEC-042 并同步索引表。

- [x] 0.3 新建 `app/lib/src/theme/tokens.dart`
  _Requirements: 1.1_
  - 定义 primitive/semantic 颜色常量（含 `up #B4541F`、`down #2E7D4F`、`warn #9C2B4E`、`watch #8A5A00`、`good #1F6B45`、`flat #5B6570` 及各自 `*Soft`）、间距 6 档、圆角 3 档、字号 6 档。
  - 提供纯 Dart 工具函数 `relativeLuminance(Color)` 与 `contrastRatio(Color, Color)`（不引第三方依赖）。

- [x] 0.4 新建 `app/lib/src/theme/app_theme.dart` 并收口 3 处 `ThemeData`
  _Requirements: 1.2, 1.3, 3.1_
  - 实现 `appTheme({Brightness brightness = Brightness.light})`：显式 `ColorScheme`（不从种子色推导）、`textTheme` 6 档 + `fontFamilyFallback: ['Segoe UI', 'Microsoft YaHei UI']`、`cardTheme`（r8 + 1px border）、按钮/输入/TabBar/Divider/Tooltip 主题；`surfaceContainer*` 五档对到 `surface`/`bg`/`surfaceAlt`。
  - `main.dart` 3 处 `ThemeData`（加载态、错误态、主 `MaterialApp`）改用 `appTheme()`。

- [x] 0.5 清掉硬编码色与 `fontSize` 字面量
  _Requirements: 1.4, 3.2_
  - 替换 `Colors.grey`（4 处）、`Colors.orange/blue`（7 处）为 token；`app/lib` 内（`theme/` 除外）移除所有 `fontSize:` 字面量改用 `textTheme` 档位。
  - 新增测试断言：`app/lib` 的页面/组件目录不再含 `fontSize:` 字面量（读源文件断言，测试在 `app/test`）。

## Wave 1：语义色重排与排版（需求 2、3）

- [x] 1.1 改造 `trade_colors.dart` 的 `TradeColors` 与 `StatusColors`
  _Requirements: 2.1, 2.2_
  - `_red`→`#B4541F`、`_green`→`#2E7D4F`、`_redBg`→`#FBEEE6`、`_greenBg`→`#E9F3EC`；`StatusColors` 按设计系统 §4 更新为 `good #1F6B45/#E8F3EC`、`watch #8A5A00/#FBF1DE`、`warn #9C2B4E/#F7E8E6`、`info #1565C0`。
  - 保持 `forValue(0/null)` 用 `flat`；`intl` 只做对调。

- [x] 1.2 更新 `trade_colors_test.dart` 6 条 hex 断言并补对比度/色相断言
  _Requirements: 2.3, 2.4_
  - `trade_colors_test.dart:51-56` 的 6 条 hex 按新值更新（提交说明写明属 DEC-040 的预期变更）。
  - 新增：`up` 与 `warn` 不同色且色相 Δ ≥ 20°；9 对前景/背景对比度 ≥ 4.5:1（用 tokens 的纯函数计算）。

- [x] 1.3 数字排版：`tabularFigures` 与数值列右对齐
  _Requirements: 3.3_
  - 数值组件（`format.dart` 及持仓/决策/复盘表的数值列）显式带 `FontFeature.tabularFigures()`，数值列右对齐；不改表格列定义与 `Key`。

- [x] 1.4 组合页主数字层级
  _Requirements: 3.4_
  - `_MainKpi` / `_KpiCard` 主数字改 `displayLarge`（30/600）、标签 `bodySmall`、副行 `bodySmall`；保留 `Semantics(container: true, label: ...)` 与既有 Key。

## Wave 2：外壳与首屏（需求 4、5）

- [x] 2.1 侧栏与页头样式（宽屏 `NavigationRail`、窄屏 `NavigationBar`）
  _Requirements: 4.1, 4.2, 4.3_
  - `NavigationRail` 宽 68、白底、右侧 border、图标 20/标签 11、选中左 3px `primary` 指示条；`NavigationBar` 仅改配色；6 项与顺序不变、快捷键不变。

- [x] 2.2 六页统一页头 + 复盘页补标题区
  _Requirements: 4.4_
  - 6 页 `AppBar` 标题 `headlineSmall`、`centerTitle: false`；`review_page` 补 `Scaffold + AppBar('复盘')`（保持 `DefaultTabController` 结构）；不改任何按钮文案与 Key。

- [x] 2.3 组合页首屏主面板与 `_panel`/`SectionHeader` 样式
  _Requirements: 5.1, 5.2, 5.3_
  - 首屏顺序与间距按设计系统 §5.1；`_panel` r8 + 1px `border`；`SectionHeader` 用 `titleMedium` 15/600 + `caption` 副标题；段间距 24。
  - 保留 `portfolioHeadlineText()` 四句式与口径行文案；4 张主数字卡信息项不增不减。

- [x] 2.4 首屏高度断言与空态/加载态
  _Requirements: 5.1, 5.4_
  - widget 测试：1440×900 下首屏到粘性子导航顶部 ≤ 370px；无 overflow 异常（`tester.takeException()`）。
  - 组合页 `empty` 分支改用 `EmptyState`。

## Wave 3：组件一致性与回归（需求 6、7、8）

- [x] 3.1 新增 `empty_state.dart` 与 `stat_pill.dart`
  _Requirements: 6.1_
  - 统一空态组件（图标 32 + `titleMedium` + `bodySmall` + 至多一个主按钮）与 `StatPill`（soft 底 + 语义文字 + 图标，r999，11px）；在组合/决策/复盘的空态与徽标处替换；Key 不变。

- [x] 3.2 `top_toast.dart` 与加载三态
  _Requirements: 6.2, 6.3_
  - Toast `top: 18→56`、圆角 20→8；`showTopToast` 保持唯一入口；三处 loading 视觉同源（颜色/尺寸）。
  - 断言：`app/lib` 内无 `SnackBar(`；`top_toast` 圆角 ≤ 8。

- [x] 3.3 数据页 / 参数页 / 更多页皮肤对齐与焦点触达
  _Requirements: 6.4, 5.3_
  - `data_page`（2076 行）只做主题级对齐，不动结构与流程；`params_page`、`more_page` 卡片/按钮对齐；所有 `IconButton` 保留 Tooltip、可点击目标 ≥32。

- [x] 3.4 回归：`flutter analyze` 0 issue、`flutter test` 全绿（仅 6 条 hex 断言按新值更新）、`packages/*` 零改动、release 构建启动
  _Requirements: 7.1, 7.2, 7.3_
  - `git diff --stat` 确认不含 `packages/`；`app/test` 全量通过；`flutter build windows --release` 成功并用库副本启动确认首屏与 6 页无溢出。

- [x] 3.5 收尾：更新 `v0.10-cash-position` AC 3.1 措辞、文档台账与 CHANGELOG
  _Requirements: 7.4, 8.2_
  - `.kiro/specs/v0.10-cash-position/requirements.md` AC 3.1 改为「信息项一致」（DEC-041）；`AGENTS.md`/`CHANGELOG.md`/`README.md` 描述视觉体系；勾选本 tasks。
