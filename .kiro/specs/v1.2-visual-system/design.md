# v1.2 视觉体系全量重设计（visual-system）— 设计（design）

> 状态：**设计完成，待实施**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–8，共 24 条验收标准）；任务拆分见 `tasks.md`（4 个 Wave，18 项任务）。
> 视觉依据：`docs/design/2027-01-02-direction.md`、`docs/design/v1.2-design-system.md`、`docs/ux-guidelines.md`、Ardot 视觉稿 <https://ardot.tencent.com/file/764588482904985>。
> 硬约束：`app/lib` 内用 `import 'package:material_ui/material_ui.dart';`；禁 `SnackBar(`；不新增第三方依赖；`packages/core_models|core_calc|data` 零改动。

## 1. 总体设计原则

1. **一处主题、六档字号、三档圆角**：全部视觉参数收敛到 `app/lib/src/theme/`，由 `appTheme()` 一处构造；页面不再写 `fontSize` 字面量。
2. **颜色只承载状态**：三组语义（涨跌 / 状态 / 动作）互不借用；`up` 与 `warn` 色相分离。
3. **壳与内容分离**：`main.dart` 只负责壳（侧栏 68px / 窄屏底部栏 / 页头 / 状态条），6 页各自只管内容；不新增路由库、不改 `NavPage` 序号。
4. **只做外观**：不改任何 `Key(...)`、不改任何计算与数据表、不改任何交互流程。
5. **零依赖**：字体用系统自带 `Segoe UI` / `Microsoft YaHei UI`；对比度校验用纯 Dart 相对亮度函数。

## 2. 目录与新增文件

| 文件 | 作用 |
| --- | --- |
| `app/lib/src/theme/tokens.dart` | primitive + semantic 颜色常量、间距/圆角/字号档位、`up`/`warn` 对比度校验纯函数 |
| `app/lib/src/theme/app_theme.dart` | `appTheme({Brightness brightness = Brightness.light})` 返回完整 `ThemeData` |
| `app/lib/src/widgets/empty_state.dart` | 统一空态组件（图标 32 + 标题 + 说明 + 至多一个主按钮） |
| `app/lib/src/widgets/stat_pill.dart` | 语义色徽标（soft 底 + 语义文字 + 图标，r999，11px） |
| `docs/ux-guidelines.md` | 本次补齐的规范（见 requirements 8.1） |

## 3. 主题构造（`appTheme`）

```dart
ThemeData appTheme({Brightness brightness = Brightness.light}) {
  // 浅色 token 显式构造 ColorScheme（不从种子色推导）
  final cs = ColorScheme(
    brightness: brightness,
    primary: V2Colors.primary,        // #4475A7
    onPrimary: V2Colors.onPrimary,    // #FFFFFF
    surface: V2Colors.surface,        // #FFFFFF
    onSurface: V2Colors.text,         // #16181D
    onSurfaceVariant: V2Colors.textSecondary, // #5B6570
    outline: V2Colors.border,         // #D7E0EA
    outlineVariant: V2Colors.borderStrong, // #C6D0DB
    error: V2Colors.warn,             // #9C2B4E
    onError: Colors.white,
    surfaceContainerLowest: V2Colors.surface,
    surfaceContainerLow: V2Colors.bg, // #F6F7F9
    surfaceContainer: V2Colors.surfaceAlt,      // #EDEFF3
    surfaceContainerHigh: V2Colors.surfaceAlt,
    surfaceContainerHighest: V2Colors.surfaceAlt,
    // 其余字段按 ColorScheme.light() 默认值补齐
  );
  final base = ThemeData(colorScheme: cs, useMaterial3: true, visualDensity: VisualDensity.compact);
  return base.copyWith(
    scaffoldBackgroundColor: V2Colors.bg,
    textTheme: _textTheme(base.textTheme),   // 6 档
    cardTheme: CardThemeData(color: V2Colors.surface, elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(V2Radius.card),
        side: BorderSide(color: V2Colors.border))),
    // 按钮 / 输入 / TabBar / Divider / Tooltip 主题...
  );
}
```

> 说明：`surfaceContainer*` 五档全部压到 token 的 3 个面（`surface` / `bg` / `surfaceAlt`），这样散落在 6 个页面里 `cs.surfaceContainerHighest` 的调用无需逐一改就能得到新外观；需要更细的透明度差异时再用 token 的「40% 叠加」写法。

### 3.1 字号 6 档映射

| TextTheme 槽位 | 字号/字重 | 用途 |
| --- | --- | --- |
| `displayLarge` | 30 / 600 | 主数字（总市值等 4 张大数）、复盘区间大数 |
| `headlineSmall` | 20 / 600 | 页标题（h1）、段大标题 |
| `titleMedium` | 15 / 600 | 段标题（h2）、卡片标题 |
| `bodyMedium` | 14 / 400 + tabular | 正文、表格正文 |
| `bodySmall` | 12 / 400 | 口径行、脚注、时间戳 |
| `labelSmall` | 11 / 600 (+ ls 0.2) | 徽标、角落标签 |

字体回退：`fontFamilyFallback: ['Segoe UI', 'Microsoft YaHei UI']`（Windows 自带，零下载）。

### 3.2 圆角与间距

- 圆角：`4`（小控件）/`8`（卡、弹窗、面板）/`999`（胶囊）。`_panel` 由 `12` 改 `8`。
- 间距：`4 8 12 16 24 32`；段间距统一 `24`（现状 18/20 混用）。

## 4. 语义色（解「一红两义」）

| Token | 值 | 对比度（对 `surface`） | 用途 |
| --- | --- | --- | --- |
| `up` | `#B4541F` 赭石 | 4.97:1 | 涨、正收益、买入 |
| `down` | `#2E7D4F` 苔绿 | 5.05:1 | 跌、负收益、卖出 |
| `warn` | `#9C2B4E` 绛紫 | 7.32:1 | 预警、需要处理 |
| `watch` | `#8A5A00` 土黄 | 5.93:1 | 留意 |
| `good` | `#1F6B45` 松绿 | 6.47:1 | 良好 |
| `flat` | `#5B6570` | 5.93:1 | 0 / 缺失 |

`upBg #FBEEE6`、`downBg #E9F3EC`、`warnBg #F7E8E6`、`watchBg #FBF1DE`、`goodBg #E8F3EC`。`up` 与 `warn` 色相不同（ΔH ≥ 20°），这是本 spec 的核心语义修正。

`TradeColors` 改为读 token：`cn` → `up=#B4541F / down=#2E7D4F`；`intl` 只做对调。`StatusColors` 常量改为新值。

## 5. 外壳（`main.dart`）

- 宽屏（≥1000）：`Row[ NavigationRail(width 68, 白底, 右侧 border1), VerticalDivider(1), Column[AppBar? 各页自带, AppStatusBar] ]`。
  - `NavigationRail` 的 `selectedIconTheme/iconTheme` 20；`selectedLabelTextStyle` 11/`primary`；`unselectedLabelTextStyle` 11/`textSecondary`。
  - 选中指示条：在每项外面包一层 `Stack` 放左侧 3px `primary` 条（宽 3、高 32）——不改变 `NavigationRail` 类型。
  - `labelType` 保持现有条件（高度 ≥720 全显示），不改变。
- 窄屏（<1000）：`NavigationBar` 保留，`labelBehavior` 不变，仅配色走主题。
- 6 个一级页的页头：`AppBar(title: Text(..., style: tt.headlineSmall))`，`centerTitle: false`；`review_page` 补 `Scaffold + AppBar('复盘')`（其内容用 `Expanded` 包裹在 `Column` 里，保持现有 `DefaultTabController` 结构）。
- 不新增一级导航项，不改 `NavPage` 常量。

## 6. 六页改动清单

| 页 | 改动 | 不动的 |
| --- | --- | --- |
| 组合 `portfolio_page` | 首屏顺序与间距按设计系统 §5.1；`_panel` r8+`border`；`SectionHeader` 用 `titleMedium`；`_KpiCard` 主数字 `displayLarge`；空态换 `EmptyState` | 全部 `Key`（`portfolio-headline`/`headline-kpi-*`/`kpi-more-toggle`/`pnl-audit-entry`/`pnl-audit-*` 等）、5 段结构、粘性子导航 |
| 决策 `decision_page` | 页头与 Tab 样式对齐；卡片 r8；数值列右对齐 + tabular | Tab 语义、跨页请求机制、所有 `Key` |
| 复盘 `review_page` | **补页头**（Scaffold + AppBar『复盘』）；TabBar 下划线 2px `primary`；区间大数 `displayLarge` | 5 个 Tab 名、筛选器、导出逻辑 |
| 数据 `data_page` | 只对齐皮肤：卡片/按钮/输入框主题、`caption` 口径行 | 2076 行里一切结构、Key、流程 |
| 参数 `params_page` | 卡片与按钮主题 | 全部逻辑与 Key |
| 更多 `more_page` | 卡片节点用 `Card` 样式、标题 `titleMedium` | 4 工具卡 + 3 设置卡与 Key |

## 7. 首屏高度预算（1440×900）

| 区 | 高 |
| --- | --- |
| 页头（AppBar） | 56 |
| 结论条 | 44 |
| 主数字区 | 92 |
| 下一步 | 36 |
| 工具行 | 32 |
| 间隔 | ~20 |
| **合计到粘性子导航** | **≈ 280–320** |

现状约 460px → 目标 ≤ 370px（需求 5.1 的断言上限）。

## 8. 冲突与决策（见 `docs/decision-log.md`）

- **DEC-040**：方向 A 选定（`#4475A7` / `#B4541F` / `#9C2B4E`）；暗色本轮不启用。
- **DEC-041**：`v0.10-cash-position` AC 3.1 的「与现状逐项一致」改为「信息项一致」。
- **DEC-042**：继续不用 `ThemeExtension`（与 DEC-012 一致）。

## 9. 验证计划

- 单元：`tokens` 的对比度纯函数（9 对 ≥4.5:1）、`up` vs `warn` 色相 Δ ≥ 20°。
- widget：`appTheme()` 的 `textTheme` 6 档值、`cardTheme` 圆角 8、`scaffoldBackgroundColor` 为 `#F6F7F9`；组合页首屏到子导航 ≤ 370px；`review_page` 有 `AppBar` 且标题为「复盘」；`NavigationRail` 与 `NavigationBar` 仍然存在（既有契约）。
- 既有：`app/test` 全量（163 处 `Key` 断言不失败；仅 `trade_colors_test.dart:51-56` 6 条 hex 按新值更新）。
- 静态：`flutter analyze` 0 issue；`app/lib` 内无 `fontSize:` 字面量（`theme/` 除外）；`git diff --stat` 不含 `packages/*`。
- 运行：release 构建启动一次，确认首屏与 6 页无溢出（`CaptureLayout` 不可用时用 `tester.takeException()` 断言无 overflow）。
