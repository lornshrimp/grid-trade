# 暗色主题（v1.3 dark-and-polish）

- 日期：2027-01-02
- 状态：**已实现**（`v1.3-dark-and-polish` 12/12 全部完成，2027-01-02；交接见 `docs/handoff/2027-01-02-v1.3-dark.md`）
- 对应：`.kiro/specs/v1.3-dark-and-polish/requirements.md` 需求 1–6、`design.md` §2–§6
- 脱敏：本文所有色值、金额均为合成示例或 token 常量，不含真实账户 / 持仓 / 本机路径

## 1. 设计取舍（DEC-048）

| 项 | 决定 | 理由 |
| --- | --- | --- |
| 默认外观 | 跟随系统（`ThemeMode.system`） | 系统切暗色应用即暗色，用户不必改设置；显式选浅 / 深才持久化 |
| 持久化 | `app_meta['ui.theme_mode']` = `system` / `light` / `dark`，坏值回落 `system` | 与既有 `ui.trade_color` 同风格；不新建表 |
| 首帧 | `runApp` 前 `AppController.ui.load()` 读完 `ui.theme_mode`；失败不阻断启动（回落 system） | 避免「先浅色再跳暗色」闪烁（需求 2.3） |
| dark 路径 | `_darkScheme()` 全部取 `V2DarkColors`；`appTheme` 子主题一律 `cs.*` | 暗色下不再混入浅色常量（card / divider / button / table / tooltip / focus） |
| 状态色 | 浅色常量不动（既有断言）；新增 `StatusColors.dark*` + `StatusColors.of(context)` + `context.statusColors` | 页面 22 处调用点改为随 brightness 取，浅色逐字节一致 |
| 涨跌色 | `TradeColors.resolve(scheme, cs)` 按 `cs.brightness` 取组；暗色 soft 底 = `surfaceAlt` | 暗底上 `#B4541F` 只有 3.33:1，必须换暗色对 |
| chip 高度（UI-03） | `app_theme.dart` 的 `chipTheme` 统一 `padding: 对称 8/8`（水平 8、垂直 8） | 实测 compact 下 `FilterChip` 27.4 → 抬高到 ≥28；两套明暗一致；不逐个改 child |
| 错误播报（UI-07） | `ErrorPanel` 两个分支包 `Semantics(liveRegion: true, container: true)`；Key 仍在 Container | 读屏用户出错自动听到 |

## 2. 暗色 token 表（`app/lib/src/theme/tokens.dart` → `V2DarkColors`）

| 语义 | 值 | 说明 |
| --- | --- | --- |
| `bg` | `#12151B` | 页底 |
| `surface` | `#1A1F27` | 卡面 |
| `surfaceAlt` | `#222935` | 结论条 / 表头 / 骨架 / 状态 soft 底 |
| `border` / `borderStrong` | `#2A323D` / `#3A4450` | 仅弱分隔，不承担唯一语义 |
| `text` / `textSecondary` | `#E6EAF0` / `#9AA6B4` | 正文 / 辅助 |
| `primary` / `onPrimary` | `#5AA2D6` / `#0B1A26` | 主按钮 / 焦点环 / 主色文字 |
| `up` / `down` | `#F2645A` / `#43B37C` | 涨跌本体 |
| `upOnSoft` / `downOnSoft` | `#F7B39A` / `#8FE0B4` | 浅底上的语义字 |
| `warn` / `watch` / `good` / `info` | `#F08A9E` / `#E0B44A` / `#6FD39A` / `#7FB3F0` | 状态色 |
| `blue50` | `#1E3A52` | 暗色信息浅底（`StatPill` info / 建底仓动作色 / `primaryContainer`） |
| `errorContainer` / `onErrorContainer` | `#4A2530` / `#FFDAD6` | 错误容器 |
| `secondaryContainer` / `onSecondaryContainer` | `#2A3C4E` / `#D6E4F2` | 次要容器（体检「良好」徽标） |

## 3. 实测对比度（WCAG 2.x，`contrastRatio` 复算；全部 ≥4.5:1）

| 前景 / 背景 | 对比度 |
| --- | --- |
| text / surface | 13.70 |
| text / bg | 15.14 |
| text / surfaceAlt | 12.11 |
| textSecondary / surface | 6.69 |
| textSecondary / surfaceAlt | 5.91 |
| primary / surface | 5.97 |
| onPrimary / primary | 6.36 |
| up / surface | 5.32 |
| down / surface | 6.29 |
| upOnSoft / surfaceAlt | 8.26 |
| downOnSoft / surfaceAlt | 9.39 |
| good / surface（及 surfaceAlt 7.98） | 9.03 |
| warn / surface（6.15） | 6.96 |
| watch / surface（7.52） | 8.51 |
| info / surface（6.69） | 7.57 |
| info / blue50 | 5.39 |
| text / blue50 | 9.76 |
| onErrorContainer / errorContainer | 10.17 |
| onSecondaryContainer / secondaryContainer | 同族深底浅字，>7 |

说明：`border` / `borderStrong` 在暗色下只做弱分隔（不单独承载信息，靠文字 / 图标表达），故不要求 3:1；需要 3:1 的焦点环用 `primary`（6.59 on bg）。

## 4. 切换规则

1. 默认 `ThemeMode.system`：系统明暗变化即时跟随（`MaterialApp.themeMode`）。
2. 更多页 →「设置 → 外观」三档（`Key('theme-mode-toggle')`）：跟随系统 / 浅色 / 深色；点选立即生效并 toast「外观已切换为…」。
3. 持久化：`UiSettings.setThemeMode` 写 `app_meta['ui.theme_mode']`；值没变不写；读取坏值回落 `system`。
4. 启动：`DatabaseBootstrapApp._open()` 在返回 `AppController` 前 `await controller.ui.load()`，首帧即用户偏好；读失败不阻断。

## 5. 组件处理

| 组件 | 处理 |
| --- | --- |
| `Card` / `Divider` / `InputDecoration` / 按钮 / `Tooltip` / `TabBar` / `DataTable` | 主题层一律 `cs.*`（暗色 = `V2DarkColors`） |
| 侧栏（`main.dart`） | 12 处 `V2Colors.*` → `cs.surface / outline / primary / onSurfaceVariant`；`_RailBarPainter` 颜色由 `cs.primary` 传入 |
| 状态色 8 个文件 22 处 | `context.statusColors.xxx`（`StatusColors.of(context)`：浅色 = 既有常量，暗色 = `dark*`） |
| `StatPill` info / 建底仓 | `statusColors.infoBg / infoFg`（暗色 = `blue50` / `info`） |
| `review_page` MA84 图表分类色 | 浅色保留 `V2Colors.chartSeries4`（设计 §6 #4 例外，写入守卫白名单）；暗色取更亮中性紫 `#C792EA`（`#6A1B9A` 在暗底对比不足） |
| `ErrorPanel` | `cs.errorContainer` 背景 + `Semantics(liveRegion: true, container: true)` |
| Chips（筛选 / 动作） | `chipTheme` 统一抬高可点高度 ≥28（两套明暗一致）；`Wrap` 的 spacing / runSpacing 不动 |

## 6. 守卫（`app/test/dark_theme_test.dart`）

- `V2Colors.` 仅允许 `lib/src/theme/`、`trade_colors.dart` 与白名单 `review_page.dart`；
- `StatusColors.` 仅允许 `trade_colors.dart` 与 `lib/src/theme/`（页面一律 `context.statusColors`）；
- 暗色对比度 ≥4.5 逐对断言；`appTheme(dark)` 的 `cs` 取值断言；`UiSettings.themeMode` 持久化 / 坏值回落；跟随系统首帧暗色与切换后即时变亮。

## 7. 未能自动验证 / 遗留

- **真实显示器 6 页浅色 + 暗色人工点检、窄屏（<1000）视觉走查**：定时任务运行在无桌面的会话，无法实机看屏幕；`flutter build windows --release` 已成功，界面待用户在桌面机点检（记入 `docs/handoff/2027-01-02-v1.3-dark.md`）。
- Ardot 正式稿仍缺位（`D-08` 降级路径），暗色稿待连接器恢复后补画。
