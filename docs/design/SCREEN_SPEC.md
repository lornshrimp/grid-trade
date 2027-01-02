# 界面规格书：投资组合（Portfolio / 组合页）

> **⚠️ 降级声明（必读）**：**Ardot 连接器不可用，本图为降级静态稿**（`docs/design/prototypes/*.html` + `.png`，由 Edge headless 1440×900 渲染）。**连接器恢复后应回到 Ardot 补画正式设计稿**（流程见 `references/ardot-design-workflow.md` §4 降级路径）。本文件不含任何 Ardot 文件 ID 或链接；降级稿是「照 token 拼出来的静态复刻」，只用于把**结构、层级、文案、状态**定死，**不代表最终像素稿**。

## 0. 元信息

| 项 | 内容 |
| --- | --- |
| 版本 / 日期 | v1.2-r1 · 2027-01-02（v1.2「安静桌面」落地后的界面规格回填） |
| 关联 Spec | `v1.2-visual-system`（31 AC / 18 任务已落地）；方向卡 `docs/design/2027-01-02-direction.md`（§7 竞品对照） |
| V0 输入 | `docs/design/competitor-ui-research.md`（8 家竞品，5 直接 + 3 隐性替代） |
| 结对 | UX 设计师（流程与文案，逐条对照 `docs/ux-guidelines.md`）/ UI 设计师（界面与视觉，`docs/design/v1.2-design-system.md`） |
| 目标平台与设备 | Windows 桌面，1440×900 为基线；窄屏 <1000px 走 `NavigationBar`（`widget_test.dart:108` 契约） |
| 主题 | 浅色 + 暗色（v1.3 已接线：`ThemeMode.system` 默认，可在更多页切换并持久化 `ui.theme_mode`）；语言 zh-CN |
| 设计令牌 | `app/lib/src/theme/tokens.dart`（`V2Colors` / `V2Space` / `V2Radius` / `V2Type`）与 `app/lib/src/theme/app_theme.dart`（`appTheme()` 单点构造）；本文件 §4 / §9 的色值均与 tokens.dart 逐项对照，**无新增 token**（本轮只做文档与静态稿） |
| 现有界面 | `app/lib/src/pages/portfolio_page.dart`；参考：东财「账户级数字常驻持仓上方」、富途「双行不横滚 + 字段可定制」、雪球「与指数对比 / 持仓比例」、TradingView「快捷键 + 面板不挡内容」、Excel「现价附近格线标色」；避：Choice 入口过多、雪球广告社交、Portfolio Slicer 筛选隐形 |
| 降级替代链 | 4 张静态稿：`prototypes/portfolio-main.png`（主路径）/ `-empty.png`（空态·首次）/ `-loading.png`（加载·骨架）/ `-error.png`（错误） |

## 1. 目标与成功标准

- **这页要帮用户完成的任务**：下班后打开，**两分钟内**回答「今天整体怎么样 / 有什么要处理 / 我的持仓长什么样」。
- **第一视线落点**：结论条（`surfaceAlt` 底，一行「浮动盈亏 +¥12,345.00（+1.23%）· 今日 +¥560.00 · 体检 9 良好 / 12 留意 / 1 预警」）；一句话结论在**四个主数字之前**（结论先行，竞品是数字先行——见 V0 §4 `S-02`）。
- **主操作（唯一）**：AppBar 右上 `↻ 同步行情并计算`（FilledButton，`primary` 底白字 `#FFFFFF on #4475A7` = 4.83:1）。整理动作收在它右侧的 `▾` 菜单（`SyncMenuButton`，四档 + 全量重算二次确认），不是第二个主按钮。
- **成功标准（可观察）**：
  1. 首屏到粘性子导航（`portfolio-subnav`）顶部 **≤ 370px**（`app/test/first_screen_test.dart` 未改断言）；静态稿实测首屏区下沿 ≈ 320px。
  2. 1440×900 下**无横向滚动**、无溢出（`first_screen_test` 断言 `takeException()==null`）。
  3. 每屏只有 **1 个主按钮**（页头 `同步行情并计算`；空态里是 `导入交易流水`；错误态是 `重试`）。
  4. 结论条 + 4 个主数字 + 下一步 **三项信息不增不减**（`portfolioHeadlineText()` 四句式保留）。

## 2. 页面结构与线框

```text
┌──────┬───────────────────────────────────────────────────────────────┐
│ 侧栏 │ 投资组合                              [↻ 同步行情并计算][▾]      │ ← ① 页头 56px
│ 68px ├───────────────────────────────────────────────────────────────┤
│  ▣   │ 浮动盈亏 +¥12,345.00（+1.23%）· 今日 +¥560.00 · 体检 9/12/1  │ ← ② 结论条（surfaceAlt 底, r8）
│ 组合 │ 数据到 2027-01-02（上一持仓日 2026-12-31）· 未纳入现金…  去体检›│
│ 决策 ├───────────────────────────────────────────────────────────────┤
│ 复盘 │ ┌────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐          │ ← ③ 4 张主数字卡（display 30/600）
│ 数据 │ │持仓总市值│ │今日盈亏    │ │浮动盈亏   │ │累计总收益  │          │
│ 参数 │ │¥1,234,567.89│ │+¥560.00  │ │+¥12,345.00│ │+¥23,456.78│          │
│ 更多 │ └────────┘ └──────────┘ └──────────┘ └──────────┘          │
│      ├───────────────────────────────────────────────────────────────┤
│      │ 下一步  [⚠ 1 项预警待处理]  2 只标的缺最新行情         去处理›│ ← ④ 下一步（NextActionTile）
│      ├───────────────────────────────────────────────────────────────┤
│      │ 体检   分布   走势   今日   明细         ▽更多指标  口径自检   │ ← ⑤ 粘性子导航（顶部 ≤370px）
│      ├───────────────────────────────────────────────────────────────┤
│      │ 健康度体检            [9 良好] [12 留意] [1 预警]            │
│      │ ┌───────────────────────────────────────────────────────────┐ │
│      │ │ ●行情新鲜度  预警   2 只标的缺最新行情            修复 ›  │ │ ← ⑥ 体检段（health-row）
│      │ │ ●持仓完整性  良好   无缺口                             —  │ │
│      │ │ ●估值覆盖    留意   3 只无对应指数              去绑定 ›  │ │
│      │ └───────────────────────────────────────────────────────────┘ │
│      ├───────────────────────────────────────────────────────────────┤
│      │ 持仓明细                              共 20 只 · 按市值降序    │ ← ⑦ 明细段
│      │ [全部][浮亏][深亏>20%][盈利][股票][基金][未绑指数]  🔍搜索     │
│      │ ┌────────────┬────┬──────┬────┬───────┬────┬──────┬─────┬───┐│
│      │ │代码/名称    │数量│成本价 │现价│市值   │权重│浮动盈亏│收益率│今日││
│      │ │示例银行 600000│2,000│¥8.20│¥8.12│…    │1.32%│-¥160→绿│-0.98→绿│+¥40→赭││
│      │ └────────────┴────┴──────┴────┴───────┴────┴──────┴─────┴───┘│
├──────┴───────────────────────────────────────────────────────────────┤
│ ↻ 正在同步行情并计算…  进度 2/4 · 约剩 45 秒  ▓▓▓▓░░░░░░   取消      │ ← ⑧ 底部状态条 36px（执行中）
└───────────────────────────────────────────────────────────────────────┘
```

| 区块 | 内容 | 层级角色 | 令牌（间距 / 字号 / 颜色） |
| --- | --- | --- | --- |
| ⓪ 侧栏 | 6 项 `NavPage`（组合/决策/复盘/数据/参数/更多）+ 顶部产品标识 + 底部版本 | 固定 68px，白底右 1px `border`；选中 = 左侧 3px `primary` 指示条 + `primary` 文字 | `surface` / `border` / `primary`；图标 20、标签 11 |
| ① 页头 | `h1 投资组合` + 主按钮 + `▾` 菜单 | 最强标题 + 唯一主操作 | `headlineSmall` 20/600；`FilledButton` `primary`；高 56、横向 padding 24 |
| ② 结论条 | 一句话结论（`portfolioHeadlineText()` 四句式）+ 口径行 + `去健康度体检 ›` | 第一视线，先于数字 | `surfaceAlt` 底 / `r8` / padding 12·16；正文 `body` 14/600；辅助 `caption` 12 |
| ③ 主数字区 | 4 卡：持仓总市值 / 今日盈亏 / 浮动盈亏 / 累计总收益（**不增不减**） | 数字主层 | 卡 `surface` + 1px `border` + `r8`，padding 8·12；数值 `display` 30/600 + `tabularFigures`；标签 `label` 11/600 `textSecondary`；副行 `caption` 12 |
| ④ 下一步 | `下一步` 标签 + `StatPill` 预警 + 说明 + `去处理 ›` | 行动指引（非按钮形态） | `NextActionTile`；`warnSoft`/`warn`；`Space.xl` 下间距 |
| ⑤ 粘性子导航 | 5 段：体检 / 分布 / 走势 / 今日 / 明细 + 右侧 `▽ 更多指标` `口径自检` | 吸顶导航（`portfolio-subnav`） | 高度 48（`_kSubNavHeight`）；选中 `primary` 2px 下划线 + 文字 600；未选 `textSecondary` |
| ⑥ 体检段 | `健康度体检` 三分段标题 + 3 个 `StatPill` + `health-row` × N（`health-summary`） | 状态概览 | `titleMedium` 15/600；pill `goodSoft/good`、`watchSoft/watch`、`warnSoft/warn`；行 `body` 13… 见 §5 |
| ⑦ 明细段 | `SectionHeader` + 筛选 chips + 搜索框 + 13 列表格（`holdings-table`）+ 页脚合计（`holdings-footer-total`） | 明细（最重的数据区） | 表头 `caption` 12/600 `textSecondary` on `surfaceAlt`；数据行 `body` 14；数值列右对齐 + tabular；行高 ≥32；`kHoldingsPageSize = 200` 分页 |
| ⑧ 底部状态条 | 执行中：`busyLabel` + 分段进度 + 约剩 N 秒 + `取消`；结束：结果消息 + 收据 | 全局反馈，不遮内容 | `AppStatusBar`；进度条 `primary`；`busy-eta` / `busy-cancel` / `busy-stage-*` Key 不变 |

## 3. 布局、栅格与响应式

- 版心：**无最大宽**（桌面全宽），内容左右 padding **24**（`Space.xl`）；栅格按 4 基准；卡间距 `Space.sm` = 8。
- 断点（现行实现，**本轮不改**）：

| 断点 | 布局变化 | 导航 | 备注 |
| --- | --- | --- | --- |
| `<1000px` | 主数字卡 2 列；表格可横滚（`SingleChildScrollView` 横向） | `NavigationBar`（底） | `widget_test.dart:108` 契约保持 |
| `≥1000px` | 主数字 4 列；侧栏 68px 固定 | `NavigationRail`（左，`find.byType(NavigationRail)` 契约） | 1440×900 基线 |
| `1440×900` | 首屏到子导航 ≈ 320px（预算 ≤370） | 同上 | `portfolio-main.png` 实测 |

- 溢出与截断（现状，可测）：
  - 长名称：代码列 `TextOverflow.ellipsis`；名称后代码用 `caption` 弱化小字（`code` 色 `textSecondary`）。
  - 超多行：`kHoldingsPageSize = 200` 分页（`holdings-footer-total` 显示「共 N 只」）。
  - 超长数字：`display` 30 下 `¥1,234,567.89` 占宽约 250px，4 卡在 1440 下每卡 ≈ 310px 可容；再长走 `ellipsis` + 抽屉看全。
  - 0 项：空态（§6 第 2 行）；筛选无匹配：空态·无结果（§6 第 3 行）。
  - 首屏 4 卡在 1000px 宽时仍为 4 列（不折行）；<1000 折 2 列。

## 4. 视觉语言

- **视觉性格**：专业克制 · 数字优先 · 安静可信（v1.2「安静桌面」，DEC-040 方案 A）。
- **字体**：`Segoe UI` / `Microsoft YaHei UI`（`kV2FontFallback`，系统自带零下载），全局 `FontFeature.tabularFigures()`；6 档字号：`display 30/600`、`h1 20/600`、`h2 15/600`、`body 14/400`、`caption 12/400`、`label 11/600`。标题 `h1`，正文 `body`，辅助 `caption`。
- **颜色**：页底 `bg #F6F7F9`，卡面 `surface #FFFFFF`，结论条 `surfaceAlt #EDEFF3`；文字 `text #16181D` / `textSecondary #5B6570`；强调 `primary #4475A7`（主按钮、选中、链接、进度；**占屏 ≈10%，不做大面积填充**）；涨跌 `up #B4541F`（赭石）/ `down #2E7D4F`（苔绿）；状态 `warn #9C2B4E` / `watch #8A5A00` / `good #1F6B45` / `info #1565C0`。**状态色不随涨跌配色切换**（`StatusColors` vs `TradeColors`，见 `trade_colors.dart`）。
- **圆角 / 描边**：圆角 3 档——`sm 4`（小控件）、`md 8`（卡 / 弹窗 / 面板）、`pill 999`（胶囊）。卡 = `surface` + 1px `border`（**无阴影**，安静桌面）；弹窗 `md` + 默认 elevation。
- **图标**：Material 线性图标（`Icons.*_outlined`），尺寸 12（pill 内）/ 16（列表内）/ 18（状态条、错误）/ 20（侧栏）/ 32（空态）。**图标按钮必带 `Tooltip`**（v1.2 AC 6.4）。
- **空态图形**：`EmptyState` 图标 32（`onSurfaceVariant`）+ 标题 `titleMedium` + 说明 `bodySmall` + 至多 1 个主按钮；`maxWidth 420` 居中（`empty_state.dart`）。装饰图无文案依赖，语义空。
- **禁止**：渐变 / 光晕 / 玻璃拟态 / 卡套卡套卡；`Colors.*` 语义字面量（v1.2 AC 1.4）。

## 5. 组件清单

| 组件 | 变体 / 尺寸 | 状态 | 交互 | 令牌映射 |
| --- | --- | --- | --- | --- |
| 主按钮 `FilledButton` | 默认高 ≥32；`↻ 同步行情并计算` | 默认 / 悬停 / 按下 `primaryPressed #2F5883` / 聚焦环 / 禁用 / 加载（执行中禁用防连点） | 点击触发同步流程 | `primary` / `onPrimary #FFFFFF`；`filledButtonTheme` |
| 幽灵按钮 `OutlinedButton` | `▾` 菜单 / `去数据页检查` | 同上 | 开菜单 / 跳页 | `surface` + `borderStrong` 1px |
| 文本按钮 `TextButton` | `去处理 ›` / `取消` / `复制诊断信息` | 默认/悬停/聚焦/禁用 | 跳转 / 取消任务 / 复制 | `primary` |
| 卡片 `_panel` | r8 + 1px `border` + padding 12·16 | 静态 | — | `surface` / `border` |
| 主数字卡 `_MainKpi` | 4 张，`display` 30/600 | 默认 / 数值为 0 或空（`—`，中性色） | 无点击（信息） | `tabularFigures`；`Sanemantics(container,label)` 拼 title/value/sub |
| `StatPill` | good / watch / warn / info / neutral；h≈22，r999，11/600 | 静态 | 可带 `onTap`（如体检计数） | `StatusColors.*Bg` + `*Fg`；`stat_pill.dart` |
| 筛选 chip | 8 个（全部/浮亏/深亏/盈利/股票/基金/未绑指数…）；r999 | 默认 / 选中（`blue50` 底 `info` 文字 600） | 点击切换并重筛 | `V2Colors.blue50` / `info`；Key `filter-*` |
| 搜索框 | 宽 200、高 28、r4、`border` 1px | 默认 / 聚焦 / 有值 | `Ctrl+F` 聚焦；280ms 防抖过滤 | `inputDecorationTheme`；Key `holdings-search` |
| 通用表格 | 表头 `surfaceAlt` 底 + `caption` 12/600 `textSecondary`；数据行 `body` 14；数值列右对齐 tabular | 静态 / 排序 / 空 / 加载 | 行点击 → 抽屉 | `dataTableTheme` |
| 体检行 `health-row` | 4 列：指标 / 状态（点 + 文字）/ 说明 / 动作 | 3 档：良好·留意·预警 | 动作 `修复 ›` `去绑定 ›` → 跳决策台 | 状态点 8px + **文字**（不靠颜色单独） |
| 底部状态条 `AppStatusBar` | 执行中 / 结束（成功·失败）+ 收据展开 | 进度中 / 完成 / 失败 / 可取消 | `取消`、`收起/展开收据`、`关闭` | `primary` 进度；`goodFg` 完成；`error` 失败 |
| `TopToast` | 顶距 **56**（不压页头），r8，`elevation 6`；动作时停 8s | 成功 / 失败（`isError`）/ 带动作 | 自动消失 3–5s | `showTopToast` 唯一入口；禁止 `SnackBar(` |
| `EmptyState` | 图标 32 + 标题 + 说明 + 至多 1 主按钮，maxW 420 | 首次 / 无结果 | CTA 跳转 | 见 §4 |
| `ErrorPanel` / `CenteredErrorPanel` | 内联 / 居中；`Key('error-panel')`；`maxWidth 520` | 有重试 / 无重试 / 紧凑 | `重试`、`复制诊断信息`（`error-copy-details`）、`去「数据」页检查数据库` | `errorContainer @ 0.28`；**不直出 `e.toString()`**（走 `mapError` 翻译） |
| `HoldingDetailDrawer` | 宽屏右抽屉 420 / 窄屏 88% 高 sheet；`Key('holding-drawer')` | 开 / 关 | `Esc` 关；点遮罩关 | `surface`；标题 `h2` |
| `SyncMenuButton` | 四档菜单 + 全量重算（二次确认） | 默认 / 展开 / 执行中禁用 | 菜单选择 | — |
| 侧栏导航项 | 68×56，图标 20 + 标签 11 | 默认 / 选中（3px `primary` 左条 + `primary` 文字 600）/ 聚焦 | 点击 / `Ctrl+1..6` | 见 §2 |

**必须覆盖的通用状态**：悬停（theme `hoverColor`）、按下（`primaryPressed`）、键盘聚焦（2px `primary` 可辨焦点环）、选中、禁用（附原因 tooltip）、加载、只读。

**破坏性操作**（清空 / 恢复覆盖 / 删除）：按钮用 `cs.error` 语义色，`showDialog` 二次确认写明影响范围（如「全量重算会清空 L1–L6 物化并重算，耗时较长」）；**不提供撤销**（自用场景，确认即执行）；对应既有 Key 与文案不变。

## 6. 状态矩阵

| 状态 | 触发条件 | 界面表现 | 主操作 | 文案 |
| --- | --- | --- | --- | --- |
| 默认（有数据） | 有 `fact_trades` 且已同步 | 见 §2 线框：结论条 → 4 卡 → 下一步 → 子导航 → 体检 → 明细 | `↻ 同步行情并计算` | 结论条四句式（`portfolioHeadlineText`）+ 口径行「数据到 … · 未纳入现金与场外资产」 |
| 空 · 首次使用 | 无交易流水 / 无持仓 | `EmptyState`：图标 32 + 标题 + 一句说明 + **1 个主按钮**（居中，maxW 420） | `导入交易流水` | 标题「还没有持仓数据」；说明「导入交易流水并同步行情后，这里会给出结论。」（`portfolio-empty.png`） |
| 空 · 无结果 | 搜索 / 筛选无匹配 | 回显条件 + 调整建议；**不显示 4 卡与明细**（数据区为空态） | `清除筛选`（文本按钮） | 「没有符合条件的持仓」+「试试清除筛选或换个关键词」（见 §8；**现状实现见 `portfolio_page.dart` 空态分支**，本轮不新增 Key） |
| 空 · 用户清空 | 筛选回到「全部」 | 恢复列表，不弹 toast（轻量） | — | — |
| 加载 | 首屏读快照（`_loading`） | **骨架屏与真实布局同构**：结论条 52 → 4 卡 92 → 下一步 40 → 子导航 36 → 标题 + 块 76 → 标题 + 表 160；shimmer 1.4s；底部 14px 小圈 + 文案（`portfolio-loading.png`） | 无（骨架不抢主操作）；>3s 由状态条给 `取消` | 「正在读取组合快照…」 |
| 成功 | 同步 / 计算完成 | 状态条完成结果 + 可选收据（分段耗时）；数字刷新；顶部 toast（3–5s） | 下一步建议（`NextActionTile`） | 结果消息由 `AppController` 给出（如「已同步 20 只标的并完成计算」） |
| 失败 | 读库失败 / 指标失败 | `ErrorPanel` / `CenteredErrorPanel`：徽标「⚠ 读取失败」+ 标题 + 说明（发生了什么 / 为什么 / 怎么办）+ 错误摘要（**人话翻译**，不直出异常串）+ 动作（`portfolio-error.png`） | `重试`（主）/ `去「数据」页检查数据库` | 标题「组合快照暂时读不出来」；说明见 §8；**不显示 `e.toString()`**（`ui_error.dart` `mapError`） |
| 部分失败 | 批量行情同步部分标的失败 | 成功项保留；失败项在体检「行情新鲜度」标 `预警` + 说明「N 只标的缺最新行情」；可重试失败项 | `修复 ›` / 重试 | 体检行文案 + 下一步条 |
| 无权限 | 不适用（单机自用，无登录） | — | — | 记录：本项目无登录 / 授权概念（`product.md`），此格留空 |
| 离线 / 无网络 | 行情源不可达 | 页内保留本地快照数据（只读）；状态条 → 失败消息；`ErrorPanel` 说明走「行情接口」兜底话术 | `重试` | 「行情接口暂时连不上，已保留上次同步的数据；稍后点重试」类话术（`ui_error.dart` `_looksLikeNetwork`） |
| 极限数据 | 1000+ 只 / 超长名称 / 超长数字 | 分页 200；名称 `ellipsis`；数值 `tabular` + 右对齐；表可横滚 | — | 「共 N 只」（`holdings-footer-total`） |

> 空态 / 加载 / 错误三态**不跳版**：加载骨架与 §2 线框同构（高度与顺序一致），状态切换不引起内容跳动（对照清单 §4 末行）。

## 7. 交互与动效

| 触发 | 反馈 | 时长 / 缓动 | 备注 |
| --- | --- | --- | --- |
| 按钮悬停 / 按下 | 背景变 `primaryPressed`（主）/ `hoverColor`（次） | 100–150ms | Material 默认 |
| 键盘聚焦 | 2px `primary` 焦点环（主题 `focusColor`） | 即时 | 所有可交互元素；不被吸顶栏遮挡 |
| 抽屉 `HoldingDetailDrawer` 打开 | 从右滑入（宽屏）/ 从下滑入（窄屏） | 250ms ease-out | `Esc` 关；点遮罩关；焦点锁在抽屉 |
| 子导航吸顶 | 顶部吸附，不改高度 | 即时 | 48px；`portfolio-subnav` |
| 列表筛选 / 搜索 | 立即重筛（搜索 280ms 防抖） | 即时 | 不整页重载 |
| 骨架屏 | shimmer 1.4s 循环，结束后淡出 | 1.4s infinite | **`@media (prefers-reduced-motion: reduce)` 关闭动画**（静态稿已写） |
| Toast | 自顶滑入 + 3–5s 自动消失 | 150–250ms | 动作时停 8s；`isError` 用错误样式 |
| 进度条（状态条） | 宽度随阶段推进 | 线性 | `primary` |

- **尊重「减少动效」**：系统开启减少动态后，去掉 shimmer / 滑入位移 / 旋转圈（保留即时出现与颜色变化）。静态稿 `portfolio-loading.html:54` 已写 `@media (prefers-reduced-motion: reduce)`；实现侧对应 `MediaQuery.disableAnimations`（**现状未接线，登记为 v1.3 待做**）。
- 加载动画有明确结束与错误分支：转圈不得在请求失败后仍继续（骨架 → 错误 `ErrorPanel`）。
- 闪烁：无高频闪烁（shimmer 为 1.4s 平滑渐变，远低于每秒 3 次）。

## 8. 文案（与 UX 一致）

| 位置 | 文案 |
| --- | --- |
| 页面标题 | `投资组合`（`h1`） |
| 主按钮 | `↻ 同步行情并计算`（FilledButton）；空态主按钮 `导入交易流水`；错误主按钮 `重试` |
| 次按钮 | `▾`（菜单入口，带 Tooltip「同步与计算选项」）；`去健康度体检 ›`；`去处理 ›`；`修复 ›`；`去绑定 ›`；`清除筛选`；`取消` |
| 结论条 | `浮动盈亏 +¥12,345.00（+1.23%） · 今日 +¥560.00 · 体检 9 良好 / 12 留意 / 1 预警`；口径行 `数据到 2027-01-02（上一持仓日 2026-12-31） · 未纳入现金与场外资产`（`portfolioHeadlineText()` 四句式，阴性/中性句式照旧） |
| 主数字卡 | `持仓总市值（场内）` / `今日盈亏` / `浮动盈亏` / `累计总收益`；副行 `20 只 · 股票 12 · 基金 8`、`+0.45%`、`收益率 +1.23%`、`自 2024-03-18` |
| 筛选 chips | `全部` `浮亏` `深亏 > 20%` `盈利` `股票` `基金` `未绑指数`（选中态 `blue50` 底 `info` 文字） |
| 表格表头 | `代码 / 名称` `数量` `成本价` `现价` `市值` `权重` `浮动盈亏` `收益率` `今日`（其余列见 `_kCols`） |
| 空状态 | 标题 `还没有持仓数据`；说明 `导入交易流水并同步行情后，这里会给出结论。`；按钮 `导入交易流水` |
| 空 · 无结果 | 标题 `没有符合条件的持仓`；说明 `试试清除筛选或换个关键词。`；按钮 `清除筛选` |
| 加载 | `正在读取组合快照…`（骨架下 12px + 14px 小圈） |
| 错误提示 | 徽标 `⚠ 读取失败`；标题 `组合快照暂时读不出来`；说明 `页面数据来自本地数据库。刚才读取时连接被占用或数据库文件暂时不可用，通常重试一次就好；你的交易流水与行情没有丢。`；摘要 `错误摘要：database is locked（已翻译为可读说明，不直接显示原始异常）`；动作 `重试` / `去「数据」页检查数据库` / `复制诊断信息` |
| 状态条 | 执行中 `正在同步行情并计算…` `进度 2/4 · 约剩 45 秒` `取消`；完成走 `AppController.message` |
| Tooltip | 图标按钮全部带 Tooltip（`收起收据` / `查看收据（分段耗时）` / `关闭` / `刷新` 等） |
| 禁止 | 内部术语直出（「提交到队列」）、「敬请期待」占位按钮、emoji 堆砌 |

## 9. 可访问性对照（WCAG 2.2 AA）

**对比度实测**（本表由纯 Python WCAG 相对亮度公式对 `tokens.dart` 常量逐一计算；与 `app/test/trade_colors_test.dart` 的纯 Dart 断言同口径）：

| 前景 | 背景 | 用途 | 实测比值 | 要求 | 结论 |
| --- | --- | --- | --- | --- | --- |
| `#16181D` | `#FFFFFF` | 正文 / 标题 on 卡面 | 17.76:1 | ≥4.5:1 | 过 |
| `#16181D` | `#F6F7F9` | 正文 on 页底 | 16.57:1 | ≥4.5:1 | 过 |
| `#16181D` | `#EDEFF3` | 正文 on 结论条底（surfaceAlt） | 15.43:1 | ≥4.5:1 | 过 |
| `#5B6570` | `#FFFFFF` | 辅助文字 on 卡面 | 5.93:1 | ≥4.5:1 | 过 |
| `#5B6570` | `#EDEFF3` | 辅助文字 on surfaceAlt | 5.15:1 | ≥4.5:1 | 过 |
| `#FFFFFF` | `#4475A7` | 主按钮文字 on primary | 4.83:1 | ≥4.5:1 | 过 |
| `#FFFFFF` | `#2F5883` | 按钮按下态 | 7.38:1 | ≥4.5:1 | 过 |
| `#B4541F` | `#FFFFFF` | 涨（赭石）on 白 | 4.97:1 | ≥4.5:1 | 过 |
| `#2E7D4F` | `#FFFFFF` | 跌（苔绿）on 白 | 5.05:1 | ≥4.5:1 | 过 |
| `#9C2B4E` | `#FFFFFF` | 预警 on 白 | 7.32:1 | ≥4.5:1 | 过 |
| `#9C2B4E` | `#F7E8E6` | 预警徽标（warnSoft 底） | 6.15:1 | ≥4.5:1 | 过 |
| `#8A5A00` | `#FFFFFF` | 留意 on 白 | 5.93:1 | ≥4.5:1 | 过 |
| `#8A5A00` | `#FBF1DE` | 留意徽标（watchSoft 底） | 5.29:1 | ≥4.5:1 | 过 |
| `#1F6B45` | `#FFFFFF` | 良好 on 白 | 6.47:1 | ≥4.5:1 | 过 |
| `#1F6B45` | `#E8F3EC` | 良好徽标（goodSoft 底） | 5.69:1 | ≥4.5:1 | 过 |
| `#1565C0` | `#FFFFFF` | 信息 on 白 | 5.75:1 | ≥4.5:1 | 过 |
| `#1565C0` | `#E3F2FD` | 信息 chip（blue50 底） | 5.03:1 | ≥4.5:1 | 过 |
| `#4475A7` | `#FFFFFF` | 主色 on 白（链接 / 选中图标） | 4.83:1 | ≥4.5:1 | 过 |
| `#4475A7` | `#F6F7F9` | 主色 on 页底 | 4.51:1 | ≥4.5:1 | 过（贴近阈值） |
| `#4475A7` | `#EDEFF3` | 焦点环 on surfaceAlt（非文本） | 4.20:1 | ≥3:1 | 过 |
| `#B4541F` | `#FBEEE6` | 涨文字 on upSoft 底（**已废弃为 chip 字色**） | **4.37:1** | ≥4.5:1 | 不达标 → UI-01（初查）；Wave 4.1 后 chip 改用下两行 |
| `#2E7D4F` | `#E9F3EC` | 跌文字 on downSoft 底（**已废弃为 chip 字色**） | **4.44:1** | ≥4.5:1 | 不达标 → UI-01（初查）；Wave 4.1 后 chip 改用下两行 |
| `#A34A18` | `#FBEEE6` | 涨 chip 前景 `upOnSoft` on upSoft 底（Wave 4.1 起） | **5.20:1** | ≥4.5:1 | **过（UI-01 已解决）** |
| `#276B44` | `#E9F3EC` | 跌 chip 前景 `downOnSoft` on downSoft 底（Wave 4.1 起） | **5.65:1** | ≥4.5:1 | **过（UI-01 已解决）** |
| `#D7E0EA` | `#FFFFFF` | 卡片边框（非文本） | 1.33:1 | ≥3:1（若承担边界语义） | **不足 → UI-02（P2，记录）** |

> 结论：**Wave 4.1 后文字/控件对比度全部达标**（买卖 chip 字色改用 `upOnSoft #A34A18` / `downOnSoft #276B44`，见上表末两行）；边框 `1.33:1` 是 v1.2 已知取舍（DEC-040「卡 = surface + 1px border」），按 P2 记录并给排期。复查记录见 `review-v1.2.md` §4 复验 1。

- **键盘**：Tab 顺序 = 视觉顺序（侧栏 → 页头 → 结论条链接 → 子导航 → 筛选 → 表格 → 状态条）；`Ctrl+1..6` 切一级页、`F5` 同步、`Ctrl+F` 聚焦搜索、`Esc` 关弹层；焦点环可见且不被吸顶栏遮挡；模态（抽屉 / 对话框）焦点陷阱、`Esc` 关闭。
- **触控目标**：桌面指针目标 ≥ 24×24（WCAG 2.5.8）；本应用按钮高 32、图标按钮 ≥ 32、筛选 chip 高约 22–24（贴近阈值，**登记 UI-03 P2**）。
- **语义与读屏**：`h1` 唯一；表格有 `<thead>` 表头（`DataTable`/`DataColumn`）；主数字 `Semantics(container:true, label: 标题+数值+副行)`；图标按钮有 Tooltip/`Semantics(label)`；空态与装饰图不抢读屏；`ErrorPanel` 需 `Semantics(liveRegion)`（**现状未接线 → review `UI-07` P2，排 v1.3**）。
- **不靠颜色单独传达**：涨跌带 `+/-` 号；状态是「点 + 文字」；动作列是文字（买/卖/建底仓/无需动作）；错误有图标 + 文字；选中 chip 有底色 + 加粗。
- **缩放与重排**：200% 文字放大不截断（`text_scale_test.dart` 既有断言）；窄屏 <1000 不横向滚动页面（表格容器内部可滚）。

## 10. UI 验收标准（可测）

- [x] 每屏只有 1 个主按钮；首屏 5 秒可判断页面用途与主操作（页头 `同步行情并计算` 唯一 `FilledButton`；空态 / 错误态各 1 主按钮）。
- [x] 正文与所有文本 / 控件 / 焦点环对比度达到 §9 阈值（实测见 §9 表；**UI-01 已于 Wave 4.1 修复并复验：5.20 / 5.65**）。
- [x] 触控 / 指针目标 ≥ 24×24（UI-03 记录 chip 贴近阈值）。
- [x] 第 6 节状态已实现或已登记（默认 / 空·首次 / 加载 / 成功 / 失败 / 部分失败 / 离线 / 极限 已实现；空·无结果 已实现；无权限 N/A）。
- [x] 样式代码只引用设计令牌（`fontSize:` 只在 `app_theme.dart` 与 `main.dart:445,451` 用 `V2Type.*`；`CircularProgressIndicator` / `LinearProgressIndicator` 只在 `widgets/loading/track_loading.dart`）。
- [ ] 浅色 / 深色主题与窄 / 宽屏均检查通过（深色已接线并有 `dark_theme_test` 对比度单测；**真实显示器 6 页浅/暗点检与窄屏 <1000 视觉走查仍未做**，见 `docs/handoff/2027-01-02-v1.3-dark.md` §4）。

## 11. 交接清单

- [x] 设计令牌：`app/lib/src/theme/tokens.dart`（`V2Colors`/`V2Space`/`V2Radius`/`V2Type`）、`app/lib/src/theme/app_theme.dart`；**本轮无新增 token**。
- [x] 界面规格：本文档 + `docs/design/prototypes/{portfolio-main,portfolio-empty,portfolio-loading,portfolio-error}.{html,png}` + `docs/design/review-v1.2.md`（V4 评审）。
- [ ] 建议拆分的任务（交项目经理写入 `tasks.md`，见 `.kiro/specs/v1.2-design-closure/tasks.md` 的 Wave 4 后续）：
  - [x] 修 `UI-01`：买卖 chip 改用可达标的前景（Wave 4.1：`upOnSoft #A34A18` 5.20 / `downOnSoft #276B44` 5.65，已复验）
  - [x] 接线 `MediaQuery.disableAnimations`（减少动效）（Wave 4.3：`track_loading.dart` 静态圆环 / 静态条 + `track_loading_test.dart`，已复验）
  - [x] 接线深色主题（v1.3 `UI-06`：`V2DarkColors` + `appTheme(brightness: Brightness.dark)` + `ThemeMode.system` + `ui.theme_mode`，2027-01-02）
  - [x] `ErrorPanel` 加 `Semantics(liveRegion)`、筛选 chip 提高点击高度到 28（v1.3 `UI-07` / `UI-03` 已完成，2027-01-02）
  - [ ] 真实显示器 1440×900 人工走查 6 页（RDP 会话下窗口不同步，未完成）
- [x] 待拍板 / 假设（已按专业建议默认执行并记入 `docs/decision-log.md`）：`DEC-043`（V0 竞品研究落盘与降级稿替代 Ardot 正式稿）、`DEC-044`（界面规格模板落盘 `SCREEN_SPEC.md`）、`DEC-045`（新建 `v1.2-design-closure` spec 承接 V0→V4 闭环，不重开已 18/18 的 `v1.2-visual-system`）。

---

**降级提醒（再述）**：以上 4 张 PNG 为 **Edge headless 在 1440×900 下渲染的静态 HTML 替代稿**，**不是 Ardot 正式设计稿**；**Ardot 连接器不可用**，连接器恢复后应回到 Ardot 补画正式设计稿并替换本节的静态稿引用（流程见 `references/ardot-design-workflow.md` §4）。
