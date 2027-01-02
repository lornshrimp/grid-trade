# v1.2 视觉体系全量重设计（visual-system）— 需求（requirements）

> 状态：**已立项，待实施（三件套齐备，任务 0/18）**，2027-01-02。
> 前置：`v1.0-ux-craft`（33/33）、`v1.1-valuation-autolink`（23/23）。
> 定位：自用为最高准则（`.kiro/steering/product.md`）。本 spec 做的是**界面外观与信息层级的全量重设计**——换掉「Material 3 默认长相 + 手写拼凑的间距圆角」，建立一套安静、克制、数字优先的桌面视觉体系；**不改任何计算口径、不改任何数据表、不改任何路由与快捷键、不改任何 `Key(...)` 契约**。
> 视觉依据：`docs/design/2027-01-02-direction.md`（方向卡，方案 A「安静桌面」）、`docs/design/v1.2-design-system.md`（设计系统）、Ardot 视觉稿 <https://ardot.tencent.com/file/764588482904985>（8 个版面）、`docs/ux-guidelines.md`（本 spec 第一交付物，补齐此前被引用 4 次却从未创建的欠账）。
> 脱敏约束：本文件及同目录文档中的金额、代码、名称均为合成示例，不含真实流水、持仓金额、账号、姓名或本机绝对路径。

## 背景与问题

1. **视觉体系是「默认长相」而非设计出来的**：`app/lib/main.dart` 有 3 处 `ThemeData` 重复构造，只有 `ColorScheme.fromSeed(0xFF1F5F8B)` + `useMaterial3` + `visualDensity: compact`；没有 `textTheme`、没有 `cardTheme`、没有 `darkTheme`。
2. **层级不可辨**：卡面 `#FFFFFF` 对页底 `#F7F9FF` 只有 **1.05:1**，卡片边界靠 1px 边框（对白 1.34:1）硬撑；`headline*`/`display*` 全应用 **0 处**，主数字用 16px `titleMedium`，而 `bodySmall` 12px 用了 **211 处**——正文与次要信息同级。
3. **一红两义**：`TradeColors` 的 `up` 与 `StatusColors` 的 `warn` 同为 `#C62828`，`upBg` 与 `warnBg` 同为 `#FDECEA`——同一个红既是「涨」又是「预警」。
4. **手写拼凑**：圆角 10 档 54 处、垂直间距 10 档、硬编码 `fontSize` 30 处、`tabularFigures` 仅 3 处（价格列不对齐）；`Semantics(` 仅 3 处。
5. **首屏头部占 460px**（1280×720 下首屏几乎全是头部与结论条），`portfolio_page.dart` 1723 行、`data_page.dart` 2076 行。
6. **规范缺位**：`docs/ux-guidelines.md` 被 `trade_colors.dart:8`、DEC-008、DEC-012、`v1.0 design §1.2` 引用 4 次，但文件从未创建。

## 需求 1：设计 token 与主题收口

**用户故事**：我想要一个「一看就是设计过」的界面——颜色、字号、间距、圆角都有规矩，而不是每个页面各写各的。

**验收标准**

1.1 新增 `app/lib/src/theme/tokens.dart`：定义 primitive / semantic 两层颜色常量（`bg #F6F7F9`、`surface #FFFFFF`、`surfaceAlt #EDEFF3`、`border #D7E0EA`、`borderStrong #C6D0DB`、`text #16181D`、`textSecondary #5B6570`、`primary #4475A7`、`primaryPressed #2F5883`、`up #B4541F`、`down #2E7D4F`、`warn #9C2B4E`、`watch #8A5A00`、`good #1F6B45`、`flat #5B6570` 及各 `*Soft` 底）、间距 6 档（4/8/12/16/24/32）、圆角 3 档（4/8/999）、字号 6 档（30/20/15/14/12/11）。**不引入 `ThemeExtension`**（遵守 DEC-012，见 DEC-042）。

1.2 新增 `app/lib/src/theme/app_theme.dart` 的 `appTheme({Brightness brightness = Brightness.light})`：返回完整 `ThemeData`（`colorScheme` 由 token 显式构造，不用 `fromSeed`；`textTheme` 6 档 + `fontFamilyFallback: ['Segoe UI', 'Microsoft YaHei UI']`；`cardTheme`/`inputDecorationTheme`/`filledButtonTheme`/`outlinedButtonTheme`/`textButtonTheme`/`tabBarTheme`/`dividerTheme`/`tooltipTheme` 按设计系统 §4 设置；全局 `FontFeature.tabularFigures()`）。

1.3 `app/lib/main.dart` 的 3 处 `ThemeData` 收口为 1 个 `appTheme()` 调用（加载态/错误态与主 `MaterialApp` 共用同一主题）；启动错误页也使用新配色。

1.4 现有硬编码色（`Colors.grey` 4 处、`Colors.orange/blue` 7 处）按 token 替换或显式列入白名单说明；`app/lib` 内不允许新增 `Colors.*` 字面量用于语义表达（`Colors.transparent` 例外）。

## 需求 2：语义色重排（解「一红两义」）

**用户故事**：我想一眼分清「涨了」和「出问题了」——它们现在都是同一个红色，我老要看文字才知道。

**验收标准**

2.1 `TradeColors`：`up = #B4541F`（赭石）、`down = #2E7D4F`（苔绿）、`upBg = #FBEEE6`、`downBg = #E9F3EC`；`intl` 方案仍只做对调；`forValue(0/null)` 仍用 `flat`。

2.2 `StatusColors`：`goodFg = #1F6B45` / `goodBg = #E8F3EC`、`watchFg = #8A5A00` / `watchBg = #FBF1DE`、`warnFg = #9C2B4E` / `warnBg = #F7E8E6`、`infoFg = #1565C0`；**`up` 与 `warn` 色相不同**（ΔH ≥ 20°），并写成可执行断言。

2.3 `app/test/trade_colors_test.dart:51-56` 的 6 条 hex 断言按新值更新（这是**预期变更**，在提交说明与 DEC-040 中写明，不得当作「改测试凑绿」）；新增 1 条用例校验 `up` 与 `warn` 不同色、且状态四色对比度 ≥ 4.5:1（用纯 Dart 相对亮度函数计算，不引依赖）。

2.4 对比度自检：`tools/` 下不新增依赖；用 `app/test/` 内的纯 Dart 函数对 `text/surface`、`text/bg`、`textSecondary/surface`、`primary/surface`、`up/surface`、`down/surface`、`warn/surface`、`good/surface`、`watch/surface` 逐对断言 ≥ 4.5:1。

## 需求 3：字体层级与数字排版

**用户故事**：我想第一眼看到「总市值是多少、涨了多少」——现在它们和旁边的标注一样大。

**验收标准**

3.1 `textTheme` 6 档落地：`displayLarge`→30/600、`headlineSmall`→20/600、`titleMedium`→15/600、`bodyMedium`→14/400、`bodySmall`→12/400、`labelSmall`→11/600；不新增其余字号档位。

3.2 `app/lib` 内硬编码 `fontSize`（现状 30 处）全部移除，改用 `Theme.of(context).textTheme` 对应档位；新增检查（测试或脚本）保证 `app/lib` 不再出现字面量 `fontSize:`（`theme/` 目录内除外）。

3.3 数值显示统一 `FontFeature.tabularFigures()`：主题层 `bodyMedium` 已带，金额/收益率/价格列额外在 `format.dart` 的数值组件上显式带上；持仓表、决策表、复盘表的数值列右对齐。

3.4 `portfolio_headline.dart` 的 4 张主数字卡标题（`titleMedium` 16 → `display` 30/600）与副行（`caption` 12），主数字与标签层级显著分开；主数字保留 `Semantics(container: true, label: ...)`（v1.0 既有）。

## 需求 4：外壳与导航（6 项保持，形态重做）

**用户故事**：我想要一个安静的侧边栏，而不是一条占满左侧的 Material 导航栏加一根滚动条。

**验收标准**

4.1 一级导航仍为 **6 项**，顺序与 `NavPage` 常量不变（`NavPage.count == 6` 保持）；`Ctrl+1..6`、`F5`、`Ctrl+F`、`Esc` 行为不变。

4.2 宽屏（≥1000px）侧栏：宽 68px、白底、右侧 1px `border`；图标 20px、标签 11px；选中态为左侧 3px `primary` 指示条 + `primary` 文字（或 8% 底）；顶部产品标识、底部版本与数据状态（保留现有信息，改为 theme token 配色）。仍是 `NavigationRail` 实现（`navigation_test` 的 `find.byType(NavigationRail)` 契约保持）。

4.3 窄屏（<1000px）仍为 `NavigationBar`（`widget_test.dart:108` 契约保持），仅调配色与字号。

4.4 6 个一级页统一页头：`AppBar` 标题用 `headlineSmall`（20/600）、`centerTitle: false`、右侧主操作保留原按钮（`SyncMenuButton` 等）；`review_page.dart` 补页标题区（现状是唯一没有 `Scaffold`/`AppBar` 的一级页，直接嵌在壳里）；不改变任何页面的 `Key` 与按钮文案。

## 需求 5：首屏主面板（460px → 约 320px）

**用户故事**：我每天盘后打开软件两分钟，想在一屏内看完「今天怎么样 / 有什么要处理 / 持仓什么样」。

**验收标准**

5.1 组合页首屏顺序：页头 → 结论条（`Conclusion`，`surfaceAlt` 底）→ 主数字区（3 列，`display` 30/600，白底 r8）→ 下一步（`NextActionTile`）→ 工具行（更多指标 / 口径自检，右对齐）→ 粘性子导航。**首屏到粘性子导航顶部的累计高度 ≤ 370px**（1440×900 下用 widget 测试测 `_keys` 偏移或布局约束断言）。

5.2 结论条保留 `portfolioHeadlineText()` 的四句式与口径行文案不变（文案与语义不动，只改视觉）；主数字区保留现有 4 张主数字卡的信息项（总市值 / 今日盈亏 / 浮动盈亏 / 累计总收益），不增不减。

5.3 卡片容器 `_panel` 改为 r8 + 1px `border` + 内边距 12/16；`SectionHeader` 用 `titleMedium` 15/600 + `caption` 副标题；段间距统一 24。

5.4 空态与加载态使用统一组件（见需求 6）；组合页 `empty` 分支不退化。

## 需求 6：组件一致性与状态

**用户故事**：我不想这儿一个圆角、那儿一个圆角，也不想 Empty 有三种写法。

**验收标准**

6.1 新增 `app/lib/src/widgets/empty_state.dart`（图标 32 + `titleMedium` + `bodySmall` + 至多一个主按钮）与 `app/lib/src/widgets/stat_pill.dart`（语义色 soft 底 + 语义色文字 + 图标，r999，11px）；在组合页、决策页、复盘页的空态/徽标处使用；`Key` 名不变。

6.2 `top_toast.dart`：`top` 由 18 改 56（不压 AppBar）、圆角 8（不再 20 胶囊）、其余行为（动作时停 8s、`isError`）不变；`showTopToast` 仍是唯一入口（禁止 `SnackBar(` 的约定不变）。

6.3 加载三态统一：整页骨架/居中圈、卡片内小圈、状态条进度三者视觉同源（颜色 `primary`，尺寸 16/24/28）；不新增第三种 loading 写法。

6.4 所有可点击图标按钮保留 `Tooltip`；可点击目标高 ≥ 32；焦点态可见（默认 `focusColor` + 2px `primary` 描边）。

## 需求 7：只做外观，不碰口径与契约

**用户故事**：改完界面，我不想发现某个数字变了或某个功能点不到了。

**验收标准**

7.1 `packages/core_models`、`packages/core_calc`、`packages/data` **零改动**（`git diff --stat` 不含这三个目录）。

7.2 所有既有 `Key(...)` 名称不变（`app/test` 中 163 处断言全部通过）；`NavPage` 常量值不变；`Ctrl+1..6`/`F5`/`Ctrl+F`/`Esc` 行为不变；`navigation_test`、`widget_test` 全绿。

7.3 `app` 全量 `flutter analyze` 0 issue、`flutter test` 全绿（除需求 2.3 明列的 6 条 hex 断言按新值更新外，不修改任何既有断言）；`core_calc` 与 `data` 的测试因无改动无需重跑但需在提交说明中确认未触碰。

7.4 `v0.10-cash-position` AC 3.1 的措辞按 DEC-041 改为「信息项一致」（该 spec 的 `requirements.md` 同步改，属于本次交付的一部分）。

## 需求 8：文档与规范补齐

**用户故事**：我想有一份能长期照着做的界面规范，而不是每次改界面都靠记忆。

**验收标准**

8.1 创建 `docs/ux-guidelines.md`（此前被引用 4 次却不存在）：颜色语义三组、数字格式、反馈/空态/危险操作、可用性基线（对比度/字号/间距/圆角/键盘/焦点/触达/动效/时延/一屏一个 CTA）、组件一致性、与其它文档的关系。

8.2 设计系统与方向卡落盘 `docs/design/`；`v1.2-design-system.md` 记为「已实施」并回填 `AGENTS.md`、`CHANGELOG.md`、`.kiro/steering/structure.md`（目录地图新增 `app/lib/src/theme/`）。

8.3 `docs/decision-log.md` 新增 DEC-040（方向 A 选定）、DEC-041（v0.10 AC 3.1 措辞）、DEC-042（不用 `ThemeExtension`）；索引表同步。

## 验收口径（设计侧，与 `docs/design/v1.2-design-system.md` §7 一致）

1. 任意界面无低于 4.5:1 的前景/背景组合（测试内纯 Dart 函数可复算）；
2. 首屏到粘性子导航 ≤ 370px；
3. 6 页共用一套页头（h1 20/600 + 主操作右上）；
4. 无「一红两义」：`up` 与 `warn` 色相不同（ΔH ≥ 20°）；
5. 字号只出现 6 档、圆角只出现 3 档、间距只出现 6 档；
6. 空态、加载、错误三态在任何一级页都有对应呈现；
7. 所有 `Key`、快捷键、`NavPage` 序号保持不变，`flutter test` 全绿。
