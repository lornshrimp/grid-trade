# v1.3 暗色主题与收尾（dark-and-polish）— 需求（requirements）

> 状态：**待实施（0/12）**，2027-01-02。
> 前置：`v1.2-visual-system`（18/18）、`v1.2-design-closure`（15/15 全勾、V4 复验 1 通过）——**两者均不重开**。
> 定位：承接 V4 评审留下的 `UI-06`（暗色未接线）与 `UI-03` / `UI-07`（P2）、以及未完成的窄屏 / 真实显示器走查；**不新增功能、不改计算口径、不改数据表、不新增第三方依赖、不新增/不改 `Key(...)` 名称**（暗色模式开关新增 1 个 `Key('theme-mode-toggle')` 除外，见 2.2）。
> 脱敏约束：本文件及同目录文档中的金额、代码、名称、路径均为合成示例或仓库相对路径，不含真实流水、持仓金额、账号、姓名或本机绝对路径。

## 背景与问题

1. **暗色是 v1.2 明确留下的范围外项**：`v1.2-visual-system` 的 DEC-040 定「本轮只做浅色」；`app_theme.dart` 已有 `_darkScheme()` 预置表，但 `main.dart` 的 `MaterialApp` 没接 `darkTheme:` 与 `themeMode:` —— 系统设成暗色的用户仍然得到浅色界面（`UI-06`，P1，转 v1.3）。
2. **暗色不是「接一行」就完**：全站有 **24 处直接引用 `V2Colors.*`**（`main.dart` 侧栏 12 处、`import_mapping_page.dart` 8 处、`brief_page.dart` 2 处、`stat_pill.dart` 2 处、`review_page.dart` 1 处）与 **22 处 `StatusColors.*`**（8 个文件）——这些是**常量**，不会随 `ColorScheme` 变；直接接线会让暗色下出现浅底浅字 / 深底深字。
3. **状态色没有暗色变体**：实测现状 `StatusColors.goodFg #1F6B45` on 暗底 `#1A1F27` = **2.56:1**、`warnFg #9C2B4E` = 2.26、`watchFg #8A5A00` = 2.79、`infoFg #1565C0` = 2.88（全部 ≪4.5）；`StatusColors.*Bg` 是浅色软底，放暗色下同样刺眼。
4. **trade 色需要暗色对**：`TradeColors._red #B4541F` on `#1A1F27` = **3.33:1**（不达标）；暗色表给了 `up #F2645A`（5.32）/ `down #43B37C`（6.29），但 `upOnSoft/downOnSoft`（v1.2 热修加的）尚无暗色值。
5. **两个 P2 与走查仍挂着**：`UI-03` 筛选 chip 触控高度约 22–24 贴近 WCAG 2.5.8 的 24 下限；`UI-07` `ErrorPanel` 缺 `Semantics(liveRegion)`；窄屏（<1000）视觉走查与真实显示器 6 页人工点检未做（RDP 会话窗口不同步）。

## 需求 1：暗色 token 与主题

**用户故事**：我把 Windows 设成暗色，应用不该还刺眼地亮着白底；而且暗色下每个字的对比度都要和浅色一样能读。

**验收标准**

1.1 `tokens.dart` 新增 **`V2DarkColors`**（暗色语义表），至少含：`bg #12151B`、`surface #1A1F27`、`surfaceAlt #222935`、`border #2A323D`、`borderStrong #3A4450`、`text #E6EAF0`、`textSecondary #9AA6B4`、`primary #5AA2D6`、`onPrimary #0B1A26`、`up #F2645A`、`down #43B37C`、`upOnSoft #F7B39A`、`downOnSoft #8FE0B4`、`warn #F08A9E`、`watch #E0B44A`、`good #6FD39A`、`info #7FB3F0`、`blue50`（暗色信息浅底，取值需实测 ≥ 对比门槛）；并新增 **`StatusColors.dark*`**（`goodFg/warnFg/watchFg/infoFg` 与对应 `*Bg` 的暗色版本）。

1.2 `app_theme.dart` 的 `appTheme({Brightness brightness})` 在 `Brightness.dark` 下：`colorScheme` 用 `V2DarkColors` 构造（**不许**只把 `_lightScheme()` 换个 `brightness:` 而不换色）；`scaffoldBackgroundColor`、`cardTheme.color`、`dividerTheme.color`、`dataTableTheme` 表头/行色/边框、`inputDecorationTheme` 填充与描边、`filledButtonTheme`/`outlinedButtonTheme`/`textButtonTheme`/`elevatedButtonTheme`、`tooltipTheme`、`focusColor` **全部按 brightness 分支**，不再硬编码浅色 `V2Colors.*`。

1.3 暗色 `ColorScheme` 需补齐 **`errorContainer` / `onErrorContainer`**（浅色态由 `ColorScheme.light` 默认值提供、暗色态由 `_darkScheme()` 构造——当前未给，`brief_page.dart:204 / 311`、`dashboard_page.dart:585`、`ui_error.dart:159`、`about_page.dart:156`、`data_page.dart:1067` 都在用 `cs.errorContainer`）；`secondaryContainer` / `onSecondaryContainer` 同上。

1.4 对比度：暗色下逐对实测 **全部 ≥4.5:1**（文字/控件）与 **≥3:1**（焦点环、必要边界）：至少含 `text/surface`、`text/bg`、`textSecondary/surface`、`textSecondary/bg`、`primary/surface`、`primary/bg`、`onPrimary/primary`、`up/surface`、`down/surface`、`upOnSoft/surfaceAlt`、`downOnSoft/surfaceAlt`、`good/surface`、`warn/surface`、`watch/surface`、`info/surface`、以及 `errorContainer` 上的前景；实测值写进 `docs/design/DARK_MODE.md`（新增文档，见需求 7.1）。

## 需求 2：随系统切换 + 应用内偏好 + 不闪

**用户故事**：我不想为了切暗色去改系统设置，但也不想每次自己选；Windows 切了暗色，应用下次启动就该是暗色。

**验收标准**

2.1 `main.dart` 的 `MaterialApp`（含启动态与加密错误态两个分支，见 `main.dart:99 / 130 / 178` 附近）接入 `darkTheme: appTheme(brightness: Brightness.dark)` 与 `themeMode:`；`themeMode` 来自 `UiSettings`，默认 **`ThemeMode.system`**（跟随系统）。

2.2 `UiSettings` 新增 `themeMode`（持久化键 `ui.theme_mode`，取值 `system` / `light` / `dark`；**坏值 / 缺失一律回落 `system`**，与既有坏值回落策略一致）；`more_page`（更多页）的「显示设置」新增三档切换控件（Key `theme-mode-toggle`），切换即时生效并给出 toast（沿用 `showTopToast`）。

2.3 首帧不闪：应用启动时在 `runApp` 前/首帧前读回 `ui.theme_mode`（或 `MaterialApp` 的 `themeMode` 先用 `system` 再在 `UiSettings.load()` 后刷新；**不得出现「先浅色再跳暗色」的可见闪烁**，用 widget 测试固定断言启动首帧的 `Theme.of(context).brightness`）。

2.4 切换即时生效：`UiScope` 已向下提供设置，主题变化通过 `MaterialApp` 重建生效；**不得**把 `ThemeMode` 存进 `UiSettings` 以外的地方，也不得新增全局单例。

## 需求 3：暗色下的组件与状态色

**用户故事**：切到暗色后，体检徽标、数据新鲜度条、状态条、主按钮、错误面板不能一块亮一块暗，也不能看不清。

**验收标准**

3.1 **`StatusColors` 常量不能直接在暗色下用**：新增按 `BuildContext` 取状态色的入口（例如 `context.statusColors`，或 `StatusColors.of(context)`）；**`app/lib` 内 22 处 `StatusColors.*` 调用点全部改为按 brightness 取**（涉及 `brief_page.dart`、`dashboard_page.dart`、`portfolio_page.dart`、`widgets/freshness_bar.dart`、`widgets/health_card.dart`、`widgets/recent_jobs_card.dart`、`widgets/status_bar.dart`、`widgets/stat_pill.dart`）；浅色下取值必须与现状**逐字节一致**（`goodFg #1F6B45` 等），否则既有 `trade_colors_test` 的断言会挂。

3.2 **`V2Colors.*` 直接引用收敛**：`main.dart` 侧栏（`V2Colors.primary / surface / border / textSecondary`）、`import_mapping_page.dart`、`brief_page.dart`、`review_page.dart`、`stat_pill.dart` 的 `V2Colors.*` 改为按 brightness 分支或改用主题 `cs.*`（浅色下取值不变）；**`app/lib` 内除 `tokens.dart` / `app_theme.dart` / `trade_colors.dart` 外不得再出现未分支的 `V2Colors.` 硬编码**（守卫测试见 6.2）。

3.3 **`TradeColors` 增加暗色解析**：`TradeColors.resolve(scheme, cs)` 需能按 `cs.brightness` 取暗色组（`up #F2645A`、`down #43B37C`、`upOnSoft #F7B39A`、`downOnSoft #8FE0B4`、soft 底取暗色 surfaceAlt 系），`intl` 方案同样对调；浅色组保持不变。

3.4 `ErrorPanel` 背景（`cs.errorContainer.withValues(alpha: 0.28)`）在暗色下须可读；`StatPill` 的 `StatTone.info`（`V2Colors.blue50` / `V2Colors.info`）、`brief_page` 的 `buildBase` chip 同理。

## 需求 4：UI-03 筛选 chip 触控高度

**用户故事**：我用触屏 / 触控板点筛选 chip 总是点不中，chip 太矮了。

**验收标准**

4.1 组合页筛选 chips（`ChoiceChip` / `FilterChip`，`portfolio_page.dart:1301 / 1310 / 1353 / 1367`、以及其他页的 `ActionChip`）的**可点击区域高度 ≥ 28px**（WCAG 2.5.8 下限 24，取 28 余量）；优先用 `chipTheme`（`app_theme.dart` 新增 `chipTheme: ChipThemeData(...)`）统一抬高，**不逐个改 child**；若某处无法用主题统一，才在局部补齐并写注释。

4.2 浅色与暗色下 chip 视觉一致：不因抬高而破坏 `Wrap` 行距（`runSpacing` / `spacing` 保持 8）；既有 `navigation_test` / `portfolio_page_test` 中关于 chip 的断言不因改高度而破。

4.3 回归：`app/test` 新增或复用断言「chip 高度 ≥28」（可取 `tester.getSize(find.byKey(Key('filter-unlinked'))).height`）。

## 需求 5：UI-07 `ErrorPanel` 无障碍播报

**用户故事**：读屏用户出错时应该自动听到「出错了」，而不是要自己摸索着去找。

**验收标准**

5.1 `ErrorPanel` 外层包 `Semantics(liveRegion: true, container: true)`（`ui_error.dart`，非 compact 分支与 compact 分支都要）；不改变任何文案、Key、布局。

5.2 新增 widget 测试：用 `tester.getSemantics(find.byKey(Key('error-panel')))` 断言 `liveRegion` 为 true（或 `SemanticsFlag.isLiveRegion`）；既有 `ui_error_test.dart` 全绿。

## 需求 6：守卫测试与回归

**用户故事**：暗色不能今天能看、明天被谁加一行硬编码颜色又坏了。

**验收标准**

6.1 新增 `app/test/dark_theme_test.dart`：断言 `appTheme(brightness: Brightness.dark)` 的 `colorScheme.brightness == Brightness.dark`、`surface` 为暗色值、`text/surface` 对比度 ≥4.5（复用 `tokens.dart` 的 `contrastRatio`）；断言暗色对（`V2DarkColors`）的至少 10 对 ≥4.5。

6.2 **源码守卫**（`app/test/dark_theme_test.dart` 内，同「src 扫目录」风格的守卫）：
  a) `app/lib`（除 `theme/tokens.dart`、`theme/app_theme.dart`、`trade_colors.dart`）内不得出现 `V2Colors.` 字面量；
  b) `StatusColors.` 只允许出现在 `trade_colors.dart` 与 `theme/` 下（即按 3.1 的暗色感知入口之后，页面 / 组件里不再直接写 `StatusColors.xxx`）；
  c) 例外清单写在测试里并注释理由（如 `main.dart` 的 `CustomPaint` `Paint` 需直接取色时，改为取 `Theme.of(context).colorScheme.primary`）。

6.3 全量：`flutter analyze` 0 issue；`flutter test` 全绿（既有 158 + 新增）；`packages/*` **零改动**；`flutter build windows --release` 成功（允许在本机跑一次）。

## 需求 7：文档、台账与不改契约

**用户故事**：这轮的暗色决定与实测值要能被下一轮接着用。

**验收标准**

7.1 新增 `docs/design/DARK_MODE.md`（暗色 token 表 + 实测对比度表 + 切换规则「跟随系统为默认」+ 暗色下各组件处理说明）+ `docs/handoff/2027-01-02-v1.3-dark.md`（交接：全景态势 / 四道闸门 / 遗留）。

7.2 `docs/decision-log.md` 追加 **DEC-048**（暗色接线范围与默认 `ThemeMode.system` 的取舍、`StatusColors` 的暗色变体策略）并同步索引；`docs/handoff/DECISIONS.md` 的 `D-07` 转「用户拍板·已执行」；`README.md` / `CHANGELOG.md` / `AGENTS.md` / `.kiro/steering/structure.md` 同步。

7.3 不改契约：**不改**计算口径、不改 Drift 表、不改 `packages/`、不改任何既有 `Key(...)` 名称（唯一新增 `Key('theme-mode-toggle')`）、不新增第三方依赖、不重开 `v1.2-visual-system` 与 `v1.2-design-closure`（两者任务保持已勾选）、不改 `theme.dart` 之外的主题入口。

## 验收口径（设计侧）

1. `V2DarkColors` + `StatusColors` 暗色变体落盘且逐对对比度 ≥4.5（实测表在 `DARK_MODE.md`）；
2. `MaterialApp` 接 `darkTheme` + `themeMode`（默认 `system`），`UiSettings` 持久化 `ui.theme_mode` 且坏值回落；
3. 浅色下既有 158 测全绿且视觉无回归；暗色下 `dark_theme_test` 全绿；
4. `UI-03` chip 高度 ≥28、`UI-07` `liveRegion` 有测试覆盖；
5. `check_spec.py` 全部 spec 0 error；`v1.3-dark-and-polish` 12 项任务可逐条勾选；
6. 文档与台账齐备（`DARK_MODE.md` / 交接报告 / DEC-048 / D-07）。
