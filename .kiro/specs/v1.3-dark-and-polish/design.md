# v1.3 暗色主题与收尾（dark-and-polish）— 设计（design）

> 状态：**设计完成，待实施（0/12）**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–7）；任务拆分见 `tasks.md`（4 个 Wave，12 项任务）。
> 依据：`docs/design/v1.2-design-system.md` §2.3（暗色预置表）、`docs/design/review-v1.2.md`（UI-06 / UI-03 / UI-07）、`app/lib/src/theme/{tokens,app_theme}.dart`（现状）、`app/lib/src/trade_colors.dart`、`app/lib/src/ui_settings.dart`、`app/lib/main.dart`。
> 硬约束：`app/lib` 内 UI 用 `import 'package:material_ui/material_ui.dart';`；禁 `SnackBar(`；进度指示只走 `widgets/loading/track_loading.dart`；**不新增第三方依赖**；**不改 `packages/`**；**不改任何既有 `Key(...)` 名称**（唯一新增 `Key('theme-mode-toggle')`）；不再执行 `flutter clean`；中文路径下 Flutter 命令先 `subst X:` 或 `pwsh -File tools/build_windows.ps1`。

## 1. 总体思路

v1.2 只做了浅色（DEC-040），暗色表 `_darkScheme()` 是**预置但未接线**。v1.3 做三件事：**接暗色**（token → 主题 → 跟随系统 + 应用内偏好）、**收敛硬编码颜色**（24 处 `V2Colors.*` + 22 处 `StatusColors.*` 改成随 brightness 变）、**收尾两个 P2**（chip 高度 / `ErrorPanel` liveRegion）+ 走查记录。

```
tokens.dart
  ├─ V2DarkColors（新增暗色语义表）
  └─ StatusColors（新增 dark* 变体 + of(context) 入口）
        │
app_theme.dart  appTheme({brightness})  ── lightScheme / darkScheme 完整分支
        │
main.dart  MaterialApp(theme, darkTheme, themeMode: ui.themeMode)
        │
UiSettings(themeMode; ui.theme_mode: system|light|dark; 坏值回落 system)
        │
页面/组件：V2Colors.* → 随 brightness；StatusColors.* → context.statusColors
        │
chipTheme（≥28） · ErrorPanel Semantics(liveRegion)
```

## 2. 暗色 token 设计

### 2.1 `V2DarkColors`（新，`tokens.dart`）

与 `V2Colors` 同名语义键一一对应，**只放暗色值**（现有 `V2Colors` 不动，浅色逐字节不变）：

| 语义 | 暗色值 | 说明 |
| --- | --- | --- |
| `bg` | `#12151B` | 页底（= surfaceContainerLow） |
| `surface` | `#1A1F27` | 卡面 |
| `surfaceAlt` | `#222935` | 结论条 / 表头 / 骨架（= surfaceContainerHighest） |
| `border` / `borderStrong` | `#2A323D` / `#3A4450` | 1px 边框（暗色下边框仅作弱分隔，**不承担唯一语义**） |
| `text` / `textSecondary` | `#E6EAF0` / `#9AA6B4` | 前景 |
| `primary` / `onPrimary` | `#5AA2D6` / `#0B1A26` | 主按钮文字 `#0B1A26` on `#5AA2D6` = 6.36 |
| `up` / `down` | `#F2645A` / `#43B37C` | 涨跌本体（`#F2645A` on surface = 5.32、`#43B37C` = 6.29） |
| `upOnSoft` / `downOnSoft` | `#F7B39A` / `#8FE0B4` | 浅底上的前景（on surfaceAlt = 8.26 / 9.39） |
| `warn` / `watch` / `good` / `info` | `#F08A9E` / `#E0B44A` / `#6FD39A` / `#7FB3F0` | 状态色（on surface = 6.96 / 8.51 / 9.03 / 7.57） |
| `blue50` | `#1E3A52`（候选，**实施时按对比度复算**） | 暗色信息浅底，on surface 与 `info` 上均需 ≥4.5 |

> 状态色的 **soft 底**：暗色下不沿用浅色 `#E8F3EC` 等（刺眼），统一用一个中间层（`surfaceAlt #222935` 或 `#26303D` 一档），由 `good/surfaceAlt` 等关系保证 ≥4.5（实测：`#6FD39A` on `#222935` = 7.07 已过）。

### 2.2 `StatusColors` 的暗色变体（`trade_colors.dart` 或 `tokens.dart`，**二者其一，实施时选定并写死**）

- 新增 `StatusColors.darkGoodFg / darkGoodBg / darkWarnFg / darkWarnBg / darkWatchFg / darkWatchBg / darkInfoFg / darkInfoBg`。
- 新增取值入口 `StatusColors.of(BuildContext) → _StatusPalette`（`_StatusPalette` 有 `goodBg/goodFg/warnBg/warnFg/watchBg/watchFg/infoBg/infoFg` 八个字段），按 `Theme.of(context).brightness` 选浅色（= 现常量）或暗色。
- **浅色必须与现状逐字节一致**（`trade_colors_test` 断言 `StatusColors.goodFg == 0xFF1F6B45` 等 6 个常量——**这些常量保留不动**，`of()` 浅色分支只是引用它们）。

### 2.3 `TradeColors` 按 brightness 解析

- `TradeColors.resolve(scheme, cs)` 里按 `cs.brightness` 选组：浅色用 `_red/_green/_redBg/_greenBg/_redOnSoft/_greenOnSoft`；暗色用 `V2DarkColors.up/down/...`（`upBg/downBg` 取暗色 soft 底 `#222935` 一档）。
- 现有 5 个字段不变 + 新增 `upOnSoft/downOnSoft`（v1.2 已有）；`intl` 方案照旧对调。
- `trade_colors_test` 现有断言（`cn.up == 0xFFB4541F` 等）在浅色下仍成立。

## 3. 主题分支（`app_theme.dart`）

- 现在 `appTheme()` 里 `cardTheme.color = V2Colors.surface`、`dividerTheme.color = V2Colors.border`、`filledButtonTheme.backgroundColor = V2Colors.primary`、`dataTableTheme.headingRowColor = V2Colors.surfaceAlt` 等都是**硬编码浅色常量**；暗色下必须换成 `cs.surface` / `cs.outline` / `cs.primary` / `cs.surfaceContainerHighest` 等 **来自 `cs` 的取值**。
- 统一写法：`appTheme({Brightness brightness})` 里取 `final cs = brightness == dark ? _darkScheme() : _lightScheme();`，主题子项一律引用 `cs.*` 而不是 `V2Colors.*`（`V2Colors.*` 只保留在 light 的 `_lightScheme()` 里）。
- `_darkScheme()` 补齐 `errorContainer` / `onErrorContainer` / `secondaryContainer` / `onSecondaryContainer`（浅色对应值也一并显式给出，避免 `ColorScheme.light` 的默认值与 `V2Colors` 不一致）。
- `chipTheme`：`ChipThemeData(minHeight / padding ...)` 让 `ChoiceChip` / `FilterChip` / `ActionChip` 的可点高度 ≥28（`app_theme.dart` 一处，两套 brightness 都生效）。

## 4. 跟随系统 + 应用内偏好（`UiSettings` / `main.dart`）

- `UiSettings` 新增：
  - `static const kThemeModeKey = 'ui.theme_mode';`
  - `ThemeMode _themeMode = ThemeMode.system;` + getter；`parseThemeMode(String?)`（`'light'` / `'dark'` → 对应，其他 → `system`，与 `parseTradeColorScheme` 同风格）；
  - `Future<void> setThemeMode(ThemeMode)`：值没变不写；写入 `app_meta['ui.theme_mode']`；
  - `load()` 里读回并纳入 `changed` 判断。
- `main.dart`：三处 `MaterialApp`（加密错误态 / 启动加载态 / 主 `GridTradeApp`）都加 `darkTheme: appTheme(brightness: Brightness.dark)`、`themeMode: widget.controller.ui.themeMode`；前两处没有 `controller` 时用 `ThemeMode.system`。
- **首帧不闪**：`AppController.ui.load()` 必须在 `runApp` 之前完成，或在 `GridTradeApp` 的 `initState` 里 await 后再 `setState`；若无法保证，首帧先用 `system`（系统此刻就是暗色则不会闪），加载到偏好后再切。实施时在 `widget_test` 里断言「首帧 brightness 与 `ThemeMode.system` 解析结果一致」。
- 更多页「显示设置」：三档 `SegmentedButton<ThemeMode>` 或三个 `ChoiceChip`（Key `theme-mode-toggle`）+ 点选 toast「外观已切换为跟随系统 / 浅色 / 深色」。**不放**在参数页。

## 5. UI-03 / UI-07 收尾

### 5.1 UI-03 chip 高度

- 根因：`ChoiceChip` / `FilterChip` 在 `visualDensity: compact`（`app_theme.dart:160`）下默认高度≈22–24。
- 改法：`app_theme.dart` 的 `ThemeData.copyWith` 加 `chipTheme: ChipThemeData(...)`，用 `padding` + `visualDensity` 或 `materialTapTargetSize` 把**可点高度抬到 ≥28**；`chipTheme` 的 label 样式沿用 `V2Type.caption`（12/600），不另起字号。
- 验证：`dark_theme_test` 或 `portfolio_page_test` 断言 `tester.getSize(find.byKey(const Key('filter-unlinked'))).height >= 28`。

### 5.2 UI-07 `ErrorPanel` liveRegion

- `ui_error.dart` 的 `ErrorPanel.build` 外层包 `Semantics(liveRegion: true, container: true, child: ...)`，**compact 分支与普通分支都要**。
- 注意：`Semantics(container: true)` 会建立语义节点；确保 `Key('error-panel')` 仍在 Container 上（测试按 Key 取）。

## 6. 冲突处理

| # | 冲突 | 处理 |
| --- | --- | --- |
| 1 | `v1.2-visual-system` 18/18 已全勾 | **不重开**：不追加 AC、不改其 31 条；v1.3 只改「在它之上」的 brightness 分支与状态色入口 |
| 2 | `v1.2-design-closure` 15/15 已全勾 | **不重开**；v1.3 的 `UI-06/03/07` 是它 §3 问题单里「转 v1.3」的条目，状态在 v1.3 复验 |
| 3 | `StatusColors.goodFg` 等 6 个常量被 `trade_colors_test` 断言 | **常量不动**；新增 `StatusColors.of(context)` 入口，浅色分支引用同一常量 |
| 4 | `V2Colors.*` 在 `review_page.dart` 用于 `ChartSeries('MA84', …, V2Colors.chartSeries4)` | 图表分类色不随主题语义变（它是「第 4 序列」），但暗底上 `#6A1B9A` 对比不足 → 取 `cs` 或保留浅色值并记例外（写入守卫白名单或改暗色可用值） |
| 5 | 暗色下 `V2Colors.up` 等直接引用 | 随需求 3.2 一并收敛，浅色逐字节不变 |
| 6 | 改 `main.dart` 的 `MaterialApp` 会影响全部 widget 测试 | 既有测试大多不依赖 brightness；`theme` 断言类测试（`trade_focus_test` 等）需回归 |

## 7. 决策（`docs/decision-log.md`）

- **DEC-048**（本 spec 立约时）：暗色范围为「接线 + 状态色暗色变体 + 偏好持久化 + 对比度实测」；默认 `ThemeMode.system`；不在本 spec 做主题切换动画、不做高对比度模式；`v1.3` 不重开 v1.2 两个 spec。
- 实施时若有偏差（如 `chipTheme` 方案选型、`StatusColors.of` 的放置），补记 DEC-049 或并回 DEC-048 的「实施补记」段。

## 8. 验证计划

- 静态：`flutter analyze` 0 issue。
- 测试：`flutter test` 全量（158 + 新增 `dark_theme_test` / 可能的 `theme_mode_test`）；既有 `trade_colors_test`、`ui_error_test`、`navigation_test`、`text_scale_test`、`first_screen_test` 必须全绿。
- 守卫：`dark_theme_test` 内扫 `app/lib`：`V2Colors.` 不得出现在 `theme/` 与 `trade_colors.dart` 之外；`StatusColors.` 不得出现在 `trade_colors.dart` 与 `theme/` 之外（白名单注释）。
- 构建：`flutter build windows --release` 成功（可选用 `pwsh -File tools/build_windows.ps1`）。
- 走查：真实显示器 6 页浅色 + 暗色人工点检、窄屏（<1000）视觉走查（RDP 会话受限时在交接报告写明「未做/部分」并登记）。
- 文档：`docs/design/DARK_MODE.md`（token 表 + 实测对比度表 + 切换规则）、`docs/handoff/2027-01-02-v1.3-dark.md`、`DEC-048`、`DECISIONS.md` D-07 → 已执行。
