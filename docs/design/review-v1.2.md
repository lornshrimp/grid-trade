# 设计评审（V4）：v1.2「安静桌面」界面规格与降级静态稿

> 依据：`ui-ux-design-system/references/design-review-checklist.md`（§1 三步法、§2–§9 逐类、§10 输出格式）。
> 评审对象：`docs/design/SCREEN_SPEC.md`（v1.2-r1）与 `docs/design/prototypes/*.png`（**降级静态稿**，Ardot 连接器不可用期间的替代）。
> 同时对照已落地实现 `app/lib/src/{theme,pages,widgets}`（v1.2 18/18 任务）——本评审既评**设计稿**，也把**实现里暴露的隐藏问题**登记为 `UI-xx`，并明确哪些进 v1.2 立即修、哪些排 v1.3。

## 1. 范围（§1 第 1 步）

| 界面 / 组件 / 状态 | 是否评 | 依据 / 证据 |
| --- | --- | --- |
| 组合页主路径（默认·有数据） | 评 | `prototypes/portfolio-main.png`（1440×900）+ `portfolio-main.html` 坐标 / 颜色 |
| 组合页空态（首次使用） | 评 | `portfolio-empty.png` |
| 组合页加载态（骨架屏） | 评 | `portfolio-loading.png` |
| 组合页错误态（ErrorPanel） | 评 | `portfolio-error.png` |
| 组合页空态（筛选无结果） | 评（文档/实现对照） | `SCREEN_SPEC.md` §6 第 3 行；`portfolio_page.dart` 空态分支 |
| 决策页 / 复盘页 / 数据页 / 参数页 / 更多页 | 评（实现级抽查） | 代码：`brief_page.dart:412-426`、`ui_error.dart:154-163`、`stat_pill.dart`、`status_bar.dart`、`trade_colors.dart`、`tokens.dart` |
| 小屏（<1000） | 只评契约 | `widget_test.dart:108`（`NavigationBar`）、`first_screen_test.dart` 1440×900；**未做窄屏视觉走查** |
| 暗色主题 | 只评现状 | `app_theme.dart` 有 `_darkScheme()`，`main.dart` 未接 `darkTheme` → **未评**（列入 v1.3 `UI-07`） |
| 对比度实测 | 评（全表） | 纯 Python WCAG 相对亮度对 `tokens.dart` 常量逐对计算，见 `SCREEN_SPEC.md` §9 |

## 2. 逐类过（§1 第 2 步）

### §2 层级与视觉语法 → 基本通过

- 主按钮唯一：组合页页头仅 1 个 `FilledButton`（`↻ 同步行情并计算`），`▾` 为 `OutlinedButton` 幽灵态；空态 / 错误态各 1 个主按钮。✅
- 三级清晰：`display 30`（主数字）> `h1 20`（页头）> `h2 15`（段标题）> `caption 12`（辅助），差 ≥2px。✅
- 分组边界：卡 = `surface + 1px border` 单一边界，**无**「重边框 + 重底色 + 重分割线」叠用。✅
- 视觉重心：结论条（第一视线）→ 主数字 → 下一步 → 子导航 → 体检 → 明细，与 F 型阅读一致。✅
- 关键数字独立处理：主数字 `display` + tabular + 涨跌色；状态用 `StatPill`。✅

### §3 对比与可读性 → **发现 P1：UI-01**

- 正文 / 标题 / 辅助文字 / 主按钮文字：全部 ≥4.5:1（实测见 `SCREEN_SPEC.md` §9）。✅
- **`up` 赭石 `#B4541F` on `upSoft #FBEEE6` = 4.37:1；`down` 苔绿 `#2E7D4F` on `downSoft #E9F3EC` = 4.44:1，均 < 4.5:1** → 登记 **UI-01（P1）**。命中位置：`brief_page.dart:412-426` 的买卖动作 chip、`brief_page.dart:416-417`。
- 状态色 soft 底全部达标（warn 6.15 / watch 5.29 / good 5.69 / info 5.03）。✅
- 不靠颜色单独：涨跌带 `+/-`、状态「点 + 文字」、动作列文字、选中 chip 加粗。✅
- 禁用态可辨识（`textSecondary` 类）——未发现不可见禁用态。✅
- 图表替代：`line_chart.dart` 有坐标轴/图例，AI 摘要（见 `holdings/allocation`）——✅（既有）。

### §4 布局与节奏 → 基本通过（P2 两条）

- 间距刻度只用 4/8/12/16/24/32（`V2Space`）✅。
- 对齐：静态稿数值列右对齐，左边距 24 一致；**但 `health-row` 用了 `grid-template-columns: 96px 1fr 1.4fr 72px` 与 `font-size:13px`**（`portfolio-main.html:92-93`）——**13px 不是 6 档字号之一、网格 96/72 也不是 4 基准离散值**（静态稿允许，但需登记为「实现须用 `V2Type`/`V2Space`，不得照抄 13 与 96/72」）→ **UI-05（P2）**。
- 首屏到子导航：静态稿实测 ≈ 320px（`first_screen_test` 1440×900 断言 ≤370 已通过）。✅
- 空 / 加载 / 错误态版面同构：骨架屏 6 段与真实 6 段同序（结论条 52 / 4 卡 92 / 下一步 40 / 子导航 36 / 标题+块 76 / 标题+表 160）。✅
- 窄屏：契约在（`NavigationBar`），但**未做窄屏视觉走查** → 列入 v1.3（与 `UI-07` 同批）。

### §5 组件与状态覆盖 → **发现 P1：UI-02（错误面板圆角）**

- 每数据区块有空 / 加载 / 错误 / 成功：组合页有（空态、骨架、`ErrorPanel`、toast）；✅。
- **`ErrorPanel` 容器 `BorderRadius.circular(10)`（`ui_error.dart:160`）+ padding 14，不在 3 档圆角（4/8/999）内，padding 14 也不是 4 基准离散值** → **UI-02（P1，一致性）**。同类残留：`brief_page.dart:423`、`dashboard_page.dart:609,1218`、`portfolio_page.dart:1677`、`review_page.dart:142`、`freshness_bar.dart:96`、`index_link_batch_dialog.dart:650` 共 **8 处 `circular(10)`** → 合并为 **UI-02**。
- 破坏性操作有二次确认：全量重算 / 恢复覆盖 / 删除均走确认弹窗；无撤销（自用场景，已记 DEC）。✅
- 模态 / 抽屉：有标题、可关、遮罩可关（`HoldingDetailDrawer`）。✅
- 按钮文案动宾：`同步行情并计算` / `导入交易流水` / `重试` / `清除筛选`。✅
- 重复提交：执行中主按钮禁用（`AppController.busy`）。✅
- 触达尺寸：图标按钮 ≥32、按钮高 ≥32；**筛选 chip 高约 22–24 贴近 24 阈值** → **UI-03（P2）**。
- 错误信息不直出异常（`mapError` 翻译，`ui_error.dart:87+`）。✅

### §6 动效 → **发现 P1：UI-04（减少动效未接线）**

- 静态稿已写 `@media (prefers-reduced-motion: reduce)` 关 shimmer / spin（`portfolio-loading.html:54`）。✅（仅静态稿）
- **实现侧未找到 `MediaQuery.disableAnimations` / `prefers-reduced-motion` 对应接线**（`app/lib` 未命中）→ **UI-04（P1）**。
- 加载动画有明确结束与错误分支：骨架 → `ErrorPanel`，转圈不无限。✅
- 无高频闪烁（shimmer 1.4s）。✅

### §7 一致性与设计系统 → 通过（除 UI-02、UI-05）

- token 复用：`fontSize:` 仅在 `app_theme.dart` 与 `main.dart:445,451` 用 `V2Type.*`；`CircularProgressIndicator`/`LinearProgressIndicator` 仅在 `widgets/loading/track_loading.dart`。✅
- 导航一致：6 项、`Ctrl+1..6`、`F5`、`Ctrl+F`、`Esc` 不变（`navigation_test`）。✅
- 暗色：**未接线**（`main.dart` 未设 `darkTheme`）→ **UI-07（P1，排 v1.3）**，本轮按「只做浅色」的既定范围不阻断。
- 品牌资产：logo 「网」28×28 白字 `primary`，比例一致。✅

### §8 WCAG 2.2 AA 专项 → 通过（除 UI-01）

- 1.1.1 非文本内容：图标均配文字或 Tooltip；空态图标装饰性（标题即文本）。✅
- 1.3.1 表格有表头（`DataColumn`）。✅
- 1.4.1 颜色非唯一载体。✅
- 1.4.3 / 1.4.11：见 §3。**UI-01**。
- 2.1.1 / 2.1.2 键盘：`Shortcuts`/`Actions` 覆盖，`Esc` 关弹层，无键盘陷阱。✅
- 2.4.3 / 2.4.7 焦点可见：2px `primary` 焦点环；`trade_focus_test.dart` 覆盖。✅
- 2.5.8 目标尺寸：`UI-03`（P2）。
- 2.4.11 焦点不被遮挡：`TopToast` 改 `top: 56` 不再压 AppBar（`top_toast.dart`）。✅
- 4.1.2 名称角色值：主数字 `Semantics(container:true,label:…)`。✅

### §9 反模式速查 → 命中 2 条（UI-02、UI-05），其余未命中

- 无渐变 / 玻璃拟态 / 三层卡嵌套；无占位按钮；无纯装饰动画（除 shimmer 加载，已可降级）；无「即将推出」。✅
- **命中**：`UI-02`（圆角 10 残余 = 偏离 3 档圆角体系）；`UI-05`（静态稿中 13px / 96px 网格值，仅静态稿，须在实现中禁止照抄）。

## 3. 问题单（§10.1，按发现顺序 `UI-xx`，含复验列）

| 编号 | 位置 | 问题 | 依据 | 证据 | 影响 | 级别 | 改法 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| UI-01 | 决策台 · 买卖动作 chip（`brief_page.dart:412-426`） | 涨/跌文字压在 soft 底上对比度不足 | WCAG 1.4.3；`SCREEN_SPEC` §9 | `#B4541F on #FBEEE6 = 4.37:1`；`#2E7D4F on #E9F3EC = 4.44:1`（均 <4.5） | 弱视 / 低亮度屏上买卖文字偏淡 | **P1** | 两选一：① chip 前景改深一档 `#A34A18`（on upSoft 5.20:1）与 `#276B44`（on downSoft 5.65:1），soft 底不动；② 或 chip 改白底 + 原色文字（`up on #FFFFFF = 4.97` / `down on #FFFFFF = 5.05`，已达 4.5）。**建议 ①**（改动最小、保留 soft 语言；需 `trade_colors_test` 同步加断言） | **已解决**（Wave 4.1，2027-01-02） |
| UI-02 | `ErrorPanel`（`ui_error.dart:160`）等 8 处 | 圆角 `10`、内边距 `14` 不在 token 体系（圆角 3 档 / 间距 6 档） | §5 组件状态；§7 token 复用 | `BorderRadius.circular(10)` 命中 8 处：`ui_error.dart:160`、`brief_page.dart:423`、`dashboard_page.dart:609,1218`、`portfolio_page.dart:1677`、`review_page.dart:142`、`freshness_bar.dart:96`、`index_link_batch_dialog.dart:650` | 同一语义（小胶囊 / 面板）出现 10 与 4/8/999 混用，视觉不一致 | **P1** | 改为 `V2Radius.md`（8）或 `V2Radius.pill`（999）；`ErrorPanel` padding 14 → `V2Space.md`（12）。**不改变任何 Key / 文案** | **已解决**（Wave 4.2，2027-01-02） |
| UI-03 | 筛选 chips（`portfolio_page` 筛选区） | chip 高度约 22–24，贴近 WCAG 2.5.8 的 24 下限 | WCAG 2.5.8 | `portfolio-main.html` chip `padding:2px 10px` + 12px 行高 | 指针目标偏小，小屏更明显 | **P2** | chip 上下 padding 加到 ≥3px（总高 ≥28）；或保持视觉、扩大热区（`InkWell` + `minHeight: 28`）。**v1.3 已实施：`chipTheme.padding` 垂直 `V2Space.sm`(8) → 实测高 ≥28（`dark_theme_test` 探针断言）** | **已解决**（v1.3 任务 3.1，2027-01-02） |
| UI-04 | 全局动效（`app/lib`） | 未接线「减少动效」（`MediaQuery.disableAnimations`） | §6 动效；`SCREEN_SPEC` §7 | `app/lib` 无 `disableAnimations` / `prefers-reduced-motion` 命中；静态稿已写 `@media (prefers-reduced-motion: reduce)` | 系统开启减少动态的用户仍看到 shimmer / 旋转 | **P1** | 在骨架 shimmer 与 `track_loading` 的旋转处读 `MediaQuery.of(context).disableAnimations`，为 true 时改为静态骨架/静态指示 | **已解决**（Wave 4.3，2027-01-02） |
| UI-05 | 静态稿 `portfolio-main.html:92-93` | `health-row` 用 `13px` 字号与 `96px / 1.4fr / 72px` 网格 | §4 节奏；字号 6 档 | 13px ∉ {30,20,15,14,12,11}；96/72 ∉ 4·8 基准 | **仅影响静态稿→实现的翻译**：若照抄会破坏 6 档字号 | **P2** | 视为**静态稿示意值**，实现须用 `V2Type.body`(14) / `V2Type.caption`(12) 与 `V2Space`；在 `SCREEN_SPEC` §4 已注明「静态稿为示意，实现按 token」 | 记录（不修静态稿） |
| UI-06 | 暗色主题（`main.dart`） | `_darkScheme()` 已存在但 `MaterialApp.darkTheme` 未接 | §7 暗色模式（P1 判据） | `main.dart` 无 `darkTheme:`；v1.2 范围明写「本轮只做浅色」 | 暗色用户得到系统浅色 | **P1（排 v1.3）** | 接线 `themeMode`（跟随系统）+ `darkTheme: appTheme(brightness: Brightness.dark)`；逐页验对比度。**v1.3 已实施：`V2DarkColors` + `appTheme({brightness})` + `ThemeMode.system` + `ui.theme_mode` + 三处 `MaterialApp` 接线；23 对对比度 ≥4.5；真实显示器 6 页人工点检仍遗留** | **已解决（代码与单测）**（v1.3 任务 1.1–3.3，2027-01-02）；真实显示器点检遗留 |
| UI-07 | `ErrorPanel`（`ui_error.dart:154`） | 缺 `Semantics(liveRegion)`，读屏不主动播报错误 | WCAG 4.1.3；§8 | 源码无 `liveRegion` | 读屏用户需手动导航才知出错 | **P2** | 外层包 `Semantics(liveRegion: true, container: true)`。**v1.3 已实施：`ErrorPanel` 普通 / compact 两分支均包，`ui_error_test` 断言** | **已解决**（v1.3 任务 3.2，2027-01-02） |

> 字段口径与模板 §10.1 一致：编号 / 位置 / 问题 / 依据 / 证据 / 影响 / 级别 / 改法 / 状态（复验结论见 §4）。

## 4. 复验结论（§10.2）

| 轮次 | 日期 | 范围 | P0 未过 | P1 未过 | P2 记录 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| 初查 | 2027-01-02 | 4 屏静态稿 + 实现级抽查（6 页 + 令牌） | 0 | 4（UI-01/02/04/06） | 3（UI-03/05/07） | **不通过** |
| 复验 1 | 2027-01-02 | Wave 4.1–4.3 热修后（UI-01 / UI-02 / UI-04 逐条复验；`flutter analyze` 0 · `flutter test` 158 全绿） | 0 | 0（UI-06 明示排 v1.3，范围外） | 3（UI-03/05/07） | **通过**（P2 排期；UI-06/07 转 v1.3） |

**复验 1 逐条证据**（Wave 4.1–4.3，2027-01-02；决策状态见 `docs/handoff/DECISIONS.md` `D-06`）：

| 编号 | 复验方式 | 结果 | 状态 |
| --- | --- | --- | --- |
| UI-01 | `contrastRatio(upOnSoft #A34A18, upSoft #FBEEE6) = 5.20`；`contrastRatio(downOnSoft #276B44, downSoft #E9F3EC) = 5.65`；`intl` 对调后同值；`trade_colors_test.dart` 新增「≥4.5」与「原组合 <4.5 锁定成因」两测通过 | 达标（原 4.37 / 4.44） | **已解决** |
| UI-02 | `grep -rn "circular(10)" app/lib` → 0 命中；8 处改 `V2Radius.md`（6 面板） / `V2Radius.pill`（2 胶囊）；`ErrorPanel` padding `V2Space.md`（12） | 达标 | **已解决** |
| UI-04 | `MediaQuery.maybeDisableAnimationsOf(context)` 接入 `TrackSpinner`（静态圆环）/ `TrackProgress`（不确定项 0.2 静态条）；`track_loading_test.dart` 4 测通过（含 `MediaQueryData(disableAnimations: true)`） | 达标 | **已解决** |
| UI-06 | 仍 `main.dart` 无 `darkTheme:`（v1.2 范围外） | — | 转 v1.3（复验 1 **未复验**；v1.3 已于 2027-01-02 实施，见 §3 状态列） |

**通过口径**（模板 §10.2）：**P0 = 0 且 P1 = 0** 才可进入上线 / 交付；P2 可记录并排期，不阻断。

**当前结论**：**复验 1 通过** — 初查的 4 条 P1 中，UI-01 / UI-02 / UI-04 已在 Wave 4 修复并逐条复验（见上表）；UI-06（暗色）按 v1.2「只做浅色」范围明示转 v1.3，在 `SCREEN_SPEC` §10 保持 `[ ]` 未勾。P2 三条（UI-03 / UI-05 / UI-07）记录并排 v1.3，不阻断。**设计闭环在本轮范围内收口**；`v1.2-design-closure` 的 Wave 4 任务由项目经理按 QA 结论勾选（`tasks.md` 4.1–4.4）。

> **降级仍是事实**：复验对象是**降级静态稿**与实现；Ardot 正式稿缺位（`D-08`）不因本次复验而消失 — 连接器恢复后仍需回 Ardot 补画 6 屏并**重跑 V4**（保留本表为「降级稿版复验 1」记录）。

## 5. 本轮范围外（转 v1.3）

- UI-06 暗色主题接线 + 逐页暗色对比度复验（含 `_darkScheme()` 的 `errorContainer` 等只读值核对）。
- 窄屏（<1000）与 360/414 小屏视觉走查。
- 真实显示器 1440×900 人工点检 6 页（RDP 会话下窗口不同步，`first_screen_test` 仅能证明 widget 树约束）。
- `ui-ux-pro-max` 本地引擎复跑（本轮设计已定，不再选型）。

## 6. 与本评审相关的 DEC / 交接

- `DEC-040/041/042`（上一轮，已落地）：方案 A / AC 3.1 措辞 / 不引 `ThemeExtension`。
- `DEC-043`：V0 竞品研究落盘 + Ardot 不可用走降级静态稿路径。
- `DEC-044`：界面规格落盘 `docs/design/SCREEN_SPEC.md`（模板 §11 交接项）。
- `DEC-045`：新建 `v1.2-design-closure` spec 承接 V0→V4 闭环（不重开已 18/18 的 `v1.2-visual-system`）。
- `DEC-048` / `D-07`：V4 遗留的 `UI-06` / `UI-03` / `UI-07` 由 `v1.3-dark-and-polish` 承接并已实施（2027-01-02，12/12；`docs/handoff/2027-01-02-v1.3-dark.md`、`docs/design/DARK_MODE.md`）。
- 交接报告：`docs/handoff/2027-01-02-design-closure.md`。

---

**降级提醒**：本评审的 4 张对照图均为 **Edge headless 1440×900 渲染的降级静态稿**（`docs/design/prototypes/*.png`），**Ardot 连接器不可用，那不是 Ardot 正式稿**；连接器恢复后应回到 Ardot 补画正式稿并**重新执行 V4 自查**（本表保留为「降级稿版」初查记录）。
