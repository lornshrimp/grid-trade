# 决策记录与待拍板事项

> 规则：设计与开发中需要用户拍板的事项，助手给出专业建议并默认按建议执行；用户未提出不同意见即生效（模板见 kiro-project-manager `references/decision-log-template.md`）。
> 每项留档，方便日后评估与调整；用户提出不同意见时更新本记录并同步修改文档与代码。

## 索引

| 编号 | 日期 | 阶段 | 事项 | 当前决定 | 状态 |
| --- | --- | --- | --- | --- | --- |
| DEC-001 | 2026-12-30 | 设计 | 自动开发定时任务连续空跑后，是否补写 `v0.9.1` spec 三件套 | 按建议补写（只写三件套，不改业务代码） | 默认采用（待评估） |
| DEC-002 | 2026-12-30 | 设计 | `v0.9.1` 的范围：健康度深化包含哪几块 | 只做「累计总收益口径自检 / 指数关联批量补齐 / 估值分位健康项」三块 | 默认采用（待评估） |
| DEC-003 | 2026-12-30 | 设计 | 累计已实现收益两条路径不一致时以哪条为准 | 显示口径仍为现金流恒等式 A；账本路径 B 只作自检对照；差额 ≤ ¥1 判一致 | 默认采用（待评估） |
| DEC-004 | 2026-12-31 | 设计 | 手动「同步并计算」是否同时刷新交易流水 | 是：手动按钮一律先刷流水再算，开关只管打开软件那一次 | 默认采用（待评估） |
| DEC-005 | 2026-12-31 | 设计 | 「其余 X 只」用就地展开还是弹窗 | 就地展开（可收起，保持与 Top N 的对照关系） | 默认采用（待评估） |
| DEC-006 | 2026-12-31 | 口径 | 成本与收益取「成交单价 × 数量」还是交割单「发生金额」 | 一律取发生金额；补正：`amount=0` 的份额拆分行不补金额 | 部分修正（见该节「补正」） |
| DEC-007 | 2026-12-31 | 设计 | 交易流水同步时机：定时轮询还是「启动一次 + 手动」 | 启动后检查一次 + 手动刷新；不做 15 秒轮询；盘中价将来另开实时档 | 默认采用（待评估） |
| DEC-008 | 2027-01-01 | 体验 | 涨跌配色默认值与语义色是否拆分 | 默认红涨绿跌、可切绿涨红跌；涨跌色 / 状态色 / 动作色三套分离 | 默认采用（待评估） |
| DEC-009 | 2027-01-01 | 体验 | 刷新类入口是否收敛为单一「同步 + 分级」 | 收敛为 `SyncMenuButton`（主按钮同步行情并计算 + 四项分级），每项标影响与耗时 | 默认采用（待评估） |
| DEC-010 | 2027-01-01 | 体验 | 一级导航 9 项是否收敛 | 收敛为 6 项（组合 / 决策 / 复盘 / 数据 / 参数 / 更多）；简报并入决策页 Tab1，建议版本 / 回测 / 帮助 / 关于进「更多」 | 默认采用（待评估） |
| DEC-011 | 2027-01-01 | 规划 | 体验收口 spec 用哪个编号，与 `v0.9.2-分类与目标` 的先后 | 体验收口占用 `v1.0-ux-craft` 先做；`v0.9.2`（赛道标签与目标占比）保持待拍板、排在其后 | 默认采用（待评估） |
| DEC-012 | 2027-01-01 | 技术 | 环形图与字号的技术路线 | 环形图用 `CustomPainter` 自绘（不引第三方图表库）；字号用 `MediaQuery.textScaler` 三档（不改主题体系） | 默认采用（待评估） |
| DEC-030 | 2027-01-02 | 设计 | `v0.9.2` 分类与目标的存储、约束与健康项 | 存 `app_meta['portfolio.taxonomy']` JSON v1（不占 schemaVersion）；单一主赛道；目标是占场内持仓总市值百分比且非空合计 ≤100%；默认容差 5.0pp（1×/2× 三档）；无目标时不追加健康项、不打综合分；初始候选仅来自本地已绑定指数名 | 默认采用（待评估） |
| DEC-031 | 2027-01-02 | 设计 | `v0.10` 现金与仓位口径 | 手工余额快照存 `app_meta['portfolio.cash']` JSON（不做流水账、不读家庭资产 xlsx、不接银行）；现金只派生含现金总资产 / 仓位比例 / 现金比例，不进入 TWR、收益、浮盈、归因、健康、决策、回测；无现金时页面与测试保持现状；入口常驻组合页口径条，不新增导航 | 默认采用（待评估） |
| DEC-032 | 2027-01-02 | 设计 | `v0.10` 收益归因与月度报告口径 | 贡献法守恒归因 `contribution=ΔMV+Σamount`、`periodPnl=期末−期初+资金净流入`；三类拆分 `realized / dividendNet / residual`，残差明确叫「浮动与费用差额（残差）」；区间基准日 = 严格早于 start 的最近持仓日、窗口 `(baseline,endDate]`；区间收益率复用 TWR（不可算返回 null + 原因）；月报 = 同区间归因 + 交易明细 + 固定 Markdown + 5 sheet xlsx；不做基准 / Brinson / 定时推送 / 买卖建议；入口在更多页，不依赖分类标签，按 type / indexName 归因 | 默认采用（待评估） |
| DEC-033 | 2027-01-02 | 设计 | `v0.10` 决策执行复盘口径 | 不设单一纪律分，只给达标率 / 有执行率 / 数量执行率与计数；动作拆分 buy 优先于 buildBase、买卖两侧独立；默认 scope `adjustFlag||buildBaseFlag`、默认窗口下一交易日（可 1–3）；数量执行状态阈值 0.8–1.2 含端点；actual=0 且反向判 opposite；每笔成交至多被一个动作消费；pending 不计分母；计划外 = 区间内未消费且交易日前 N 个交易日内无同代码动作覆盖的买卖/配股成交 | 默认采用（待评估） |
| DEC-034 | 2027-01-02 | 设计 | `v0.10` 历史行情回补范围与自动走势起点 | 候选 = `fact_position_daily` 有历史持仓且覆盖缺失判定命中（覆盖 0 天，或缺失 ≥5 天且缺失比 ≥20%）的代码，排除忽略清单；按代码全窗口（2019-05-01→最新完整日）覆盖写 qfq，复用现有源兜底 / qfq 管线，串行可取消失败隔离幂等；不新增表 / 键，不自动运行计算，仅对当前追踪且有行情/复权变化的代码提示需重算；`PortfolioRules.historyStart` 默认改为空串自动解析（最后缺失比 >5% 坏日之后最早有效持仓日；无回补仍解析 2022-01-04；显式配置仍为硬下限）；入口在数据管理高级/维护区 | 默认采用（待评估） |
| DEC-035 | 2027-01-02 | 规划 | 路线图剩余 spec 三件套的拆分与批次 | 按 `docs/12` 路线图，把 `v0.10 深化` 拆为 4 个独立 spec（现金与仓位 / 收益归因与月度报告 / 决策执行复盘 / 历史行情回补），连同既有 `v1.1-valuation-autolink` 与 `v0.9.2-classification-targets` 共 6 个 spec 写入三件套并分批提交；`docs/11` 中 Defer/Kill/Validate first 的畅想项不在本轮路线内，不写三件套；本轮只写文档不改业务代码 | 默认采用（待评估） |
| DEC-036 | 2027-01-02 | 口径 | 低估比例新口径 `V_auto`（PE/PB/股息率分位 + 缺失归一）与 `compat/legacy` 保留 | `resolveValuationLowRate`：`compat` 或 `legacy` 恒走旧公式 `lowRate ?? computeUndervalueRatio`；`v2 + auto_v2` 有有效分位时优先 `computeAutoLowRate`（非金融 0.45/0.35/0.20、PB 主导 0.15/0.65/0.20，缺项分子分母同剔归一，全无效返回 null 再回退旧值）；`ThresholdEngine` 签名与 U/止盈/止损/减仓/建底仓公式零改动 | 默认采用（待评估） |
| DEC-037 | 2027-01-02 | 口径 | 股息率分位缺长历史时写 null，不用当日股息率绝对值冒充 | `fact_valuations.div_pct` 首版恒写 null（蛋卷列表无长历史序列），`computeAutoLowRate` 按缺失归一，绝不以绝对值当分位混入同量纲分位 | 默认采用（待评估） |
| DEC-038 | 2027-01-02 | 设计 | 指数自动关联按证据分级落库、相关性不自动写、CKBL 不自动改 | 基金 F10 跟踪标的与行业精确映射可 `high` 自动落库；复合基准拆权重（≥60%）只到 `medium` 待人工确认；相关性 `r≥0.75` 且领先第二名 ≥0.05 才 `medium`，其余只 `low`；自动模式不碰 `ref_ratio`（CKBL），手工保存写 `manual` 并加 `index_link_locked=true` 永久锁，可「解除锁定并恢复自动关联」 | 默认采用（待评估） |
| DEC-039 | 2027-01-02 | 技术 | `BK` 行业板块指数只走东财行情源；本功能占用 `v1.1-valuation-autolink` 编号 | `FallbackMarketDataProvider.fetchIndexBars` 遇 `BK` 固定走 `EastMoneyProvider`（`secId` 为 `90.BKxxxx`）、不轮换腾讯源；`v1.1-valuation-autolink` 不占用已预留的 `v0.9.2`（分类与目标）编号 | 默认采用（待评估） |
| DEC-040 | 2027-01-02 | 设计 | 界面全量重设计采用 A「安静桌面」：主色 `#4475A7`、涨 `#B4541F`、预警 `#9C2B4E` | 推翻「保留种子色 `#1F5F8B` 只收敛 token」的小修方案；页底 `#F6F7F9`/卡面 `#FFFFFF`、字号 6 档（30/20/15/14/12/11）、圆角 3 档、间距 4 基线 6 档；首屏 460→约 320px；涨/正收益用赭石 `#B4541F`、预警用绛紫 `#9C2B4E` 解一红两义；暗色本轮不启用；视觉稿 Ardot `https://ardot.tencent.com/file/764588482904985` | 默认采用（待确认 Q1–Q3 后定稿） |
| DEC-041 | 2027-01-02 | 设计 | `v0.10-cash-position` AC 3.1「组合页首屏与现状逐项一致」改为「信息项一致」 | 未配置现金时结论句、口径条、4 张主数字卡、更多指标展开区、资产分布、走势、健康度、持仓明细都在，**版式与配色按 v1.2 设计系统**；现金入口仍按 AC 放口径条旁 | 默认采用（待评估） |
| DEC-042 | 2027-01-02 | 技术 | 视觉体系仍不用 `ThemeExtension`，token 常量 + `appTheme(Brightness)` + `UiScope` | 与 DEC-012 一致：不用 `ThemeExtension` 避免 `IndexedStack` 重建；token 放 `app/lib/src/theme/tokens.dart`，主题在 `appTheme()` 一处构造，`UiScope + AnimatedBuilder` 不变 | 默认采用（待评估） |
| DEC-043 | 2027-01-02 | 设计 | V0 竞品研究落盘 + Ardot 不可用时走降级静态稿路径 | V0 写 `docs/design/competitor-ui-research.md`（8 家，无编造）；**Ardot 连接器不可用 → 走强制降级**：4 组 HTML+PNG 静态稿 + `SCREEN_SPEC.md`，显著标注「降级静态稿」，连接器恢复后回 Ardot 补画并重跑 V4 | 默认采用（待评估） |
| DEC-044 | 2027-01-02 | 设计 | 界面规格书落盘位置与形态 | 新增 `docs/design/SCREEN_SPEC.md`（模板 11 节 + 状态矩阵 11 行 + 实测对比度表 + 交接清单），作为组合页唯一逐屏规格；`v1.2-design-system.md` 保留为设计系统，不合并 | 默认采用（待评估） |
| DEC-045 | 2027-01-02 | 规划 | 承接 V0→V4 闭环与热修：新建 spec 还是重开 `v1.2-visual-system` | 新建 `.kiro/specs/v1.2-design-closure/` 三件套（7 项任务：4 文档完成 + Wave 4 三条热修未做）；`v1.2-visual-system` 保持 31 AC / 18 任务不动 | 默认采用（待评估） |
| DEC-046 | 2027-01-02 | 设计 | V4 评审出的 3 条 P1 是否本轮一并改代码 | 本轮只交文档与 spec（用户请求为「竞品分析 + 更新界面设计方案 + spec 三件套」）；UI-01/02/04 登记为 `v1.2-design-closure` Wave 4 待做，UI-06（暗色）转 v1.3 | 默认采用（待评估） |
| DEC-047 | 2027-01-02 | 设计 / 实现 | Wave 4 热修是否按 V4 评审的改法执行（UI-01/02/04） | 执行：按方案 A 加 `upOnSoft/downOnSoft`、`circular(10)` 全归 token、`disableAnimations` 接线；复验 1 通过 | 用户拍板·已执行 |
| DEC-048 | 2027-01-02 | 设计 / 规划 | v1.3 立 spec：暗色接线 + `UI-03/07` + 窄屏走查如何承接 | 另立 `v1.3-dark-and-polish`（4 Wave / 12 任务），不重开 v1.2 两个 spec；默认 `ThemeMode.system`；暗色 token/状态色按实测 ≥4.5 | 用户拍板·已执行（12/12，2027-01-02 定时开发） |

## DEC-001 自动开发定时任务补写 `v0.9.1` spec 三件套

- 日期：2026-12-30
- 阶段：设计
- 来源：定时任务「盘后网格 · kiro-dev 每小时自动开发」2026-12-30 19:04 轮；`docs/12` 第 7 节；`.kiro/specs/v0.9.1-health-deepening/`
- 需要决定什么：11 个 spec 中已无可自动推进的未完成任务，路线图下一步 `v0.9.1` 只有设想没有三件套——是补写三件套，还是让定时任务继续空跑/暂停。
- 为什么需要拍板：属于「是否开新线」的范围与优先级决定；此前两轮汇报已把「补写 v0.9.1 三件套 / 暂停任务」二选一摆出，用户未提不同意见。
- 备选方案：
  - A. 按 `docs/12` 的 v0.9.1 设想补写三件套并让定时任务按任务表推进：定时任务重新有活干；代价是多一个 spec 文档要维护。
  - B. 不写、等用户自己定了再做：无新增文档；代价是每小时任务持续空跑、路线图停在 v0.9。
- 我的建议（默认执行）：A。`docs/12` 第 6/7 节已把 v0.9.1 内容与缺口写清，补三件套是纯规划整理；本轮只写三件套与文档，不改任何业务代码。
- 当前决定：默认按建议执行——已新增 `.kiro/specs/v0.9.1-health-deepening/{requirements,design,tasks}.md`（10 个任务，3 个 Wave），并在 `README.md` / `CHANGELOG.md` / `docs/README.md` / `AGENTS.md` 登记。
- 状态：默认采用（待评估）
- 影响范围与修改点：`.kiro/specs/v0.9.1-health-deepening/` 三个文件；要撤销时删除该目录并回退 `README.md`、`CHANGELOG.md`、`docs/README.md`、`AGENTS.md` 的对应行即可，不影响任何代码。

## DEC-002 `v0.9.1` 范围：只做三块

- 日期：2026-12-30
- 阶段：设计
- 来源：`.kiro/specs/v0.9.1-health-deepening/requirements.md` 背景表；`docs/12` 第 6 节、第 7 节、第 8 节待拍板第 3 项
- 需要决定什么：`docs/12` 把 v0.9.1 写作「健康度 8 项体检 + 建议动作；今日关注；行动信号汇总；累计总收益对拍；指数关联批量入口」，其中前四项已随 v0.9 交付；同时自定义赛道/主题标签标注「v0.9.1 再定」。
- 为什么需要拍板：范围与优先级取舍；是否把赛道标签一起塞进 v0.9.1。
- 备选方案：
  - A. v0.9.1 只做 v0.9 没交付的三块（口径自检、指数关联批量补齐、绑定后的估值分位健康项）+ 文档：范围小、每块都能独立验证，与 `AGENTS.md` 写的「健康度深化（累计总收益对拍、指数关联批量入口）」一致。
  - B. 加自定义赛道/主题标签：要新增字段或表（改 schemaVersion）、还要设计标签管理与目标占比，属于新能力，应单独 spec（`docs/12` §7 已列 v0.9.2）。
- 我的建议（默认执行）：A。赛道标签留到 `v0.9.2`，需要用户确认后再立项；且 `docs/12` 第 8 节默认值写的就是「v0.9 不做，v0.9.1 再定」，此处按「暂不做」默认。
- 当前决定：默认按建议执行——requirements.md 明确列出「不做」清单并指向 v0.9.2 / v0.10。
- 状态：默认采用（待评估）
- 影响范围与修改点：`.kiro/specs/v0.9.1-health-deepening/requirements.md` 背景「明确不做」段与需求 1–4；若要把赛道标签加入 v0.9.1，需新开 `v0.9.2-classification-targets` spec 而非改本 spec。

## DEC-003 累计已实现收益的两条路径以哪条为准

- 日期：2026-12-30
- 阶段：设计
- 来源：`.kiro/specs/v0.9.1-health-deepening/design.md` §1；`docs/12` 第 6 节「核对备注」
- 需要决定什么：组合页「已实现 + 分红」现在用现金流恒等式 `投入成本 + Σamount`（路径 A）推算；账本里 `fact_position_daily.sell_profit` 是另一条独立路径（B = Σ 非零 `sell_profit` + 股息/红利税净额）。两者可能不完全相等，自检结果如何呈现、以谁为准。
- 为什么需要拍板：口径与体验选择；恒等式天然自洽但「推算感」强，账本路径看似「原账」但 `sell_profit` 只在售出/清仓事件日有值、且历史迁移前的周期未必完整。
- 备选方案：
  - A. 显示口径保持恒等式 A；B 只作「口径自检」对照并列展示，差额 > ¥1 时列事实原因（含股息、无清仓记录、记录起始日晚于最早流水等），不自动改数。
  - B. 看到差额就把显示值换成 B：可能让「累计总收益 / 已实现」两个 KPI 不再满足 `已实现 = 累计总收益 − 浮动盈亏`，反而难核对。
- 我的建议（默认执行）：A。先透明呈现差异，等本地库对拍数字出来（任务 1.3）再决定是否在后续版本调整口径；这是 `docs/decision-log.md` 留档给用户评估的事项。
- 当前决定：默认按建议执行，阈值取「|差额| ≤ ¥1 判一致」。
- 状态：默认采用（待评估）
- 影响范围与修改点：任务 1.1–1.4、`docs/12` 第 6 节对拍备注；要改成 B 时改 `portfolio_queries.dart` 的 `realizedPlusDividend` 取值来源并同步 `docs/12` 附录口径速查。

## DEC-004 手动「同步并计算」是否同时刷新交易流水

- 日期：2026-12-31
- 阶段：设计
- 来源：用户反馈「组合页『同步并计算』按钮点了不刷新交易流水」；`docs/07` 第 19.3 节
- 需要决定什么：一键按钮 `AppController.syncAndCalc` 是否先同步交易流水（家庭资产数据.xlsx / 交割单），以及「自动同步交易流水」开关关闭时手动按钮还要不要刷。
- 为什么需要拍板：属于交互口径取舍；用户原话是「同步行情并计算不刷流水很奇怪」。
- 备选方案：
  - A. 手动按钮一律先刷交易流水（按来源指纹，未变直接跳过），与「自动同步交易流水」开关无关（开关只控制后台 15 秒轮询）；有新增才入库并随后的行情+计算一并生效。
  - B. 手动按钮也看开关：关掉自动同步时手动按钮也不刷流水——用户会再次疑惑「为什么点了不刷新」。
- 我的建议（默认执行）：A。手动按钮的语义是「把现在该有的都刷新一遍」，开关只用来控制后台轮询是否打扰；指纹未变零成本跳过。
- 当前决定：默认按建议执行（`AppController.syncAndCalc` 先 `TradeAutoSyncService.sync(force:false)`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/app_controller.dart` `syncAndCalc`、`app/lib/src/pages/data_page.dart` 说明文案、`app/lib/src/pages/portfolio_page.dart` 按钮 Tooltip；要改回 B 只需在 `syncAndCalc` 里加 `if (!s.enabled) ...` 跳过。

## DEC-005 「其余 X 只」用就地展开还是弹窗

- 日期：2026-12-31
- 阶段：设计
- 来源：用户反馈「『其余 X 只』看不到明细」；`docs/07` 第 19.3 节
- 需要决定什么：资产分布里「其余 X 只」的明细呈现方式。
- 为什么需要拍板：体验选择，两种都可用。
- 备选方案：
  - A. 就地展开：点「▸ 其余 X 只」在下方逐行列出「代码 名称 · 市值 · 占比」，再点收起；不遮挡其他区块，可与上面的 Top 15 直接对照。
  - B. 弹窗列表：字更大但多一层遮罩，且与分布条上下文割裂。
- 我的建议（默认执行）：A。资产分布是阅读型区块，就地展开保持对照关系。
- 当前决定：默认按建议执行（`Key('allocation-rest-toggle')`，数据来自 `PortfolioAllocation.restSlices`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/pages/portfolio_page.dart` `_allocationSection`、`app/test/portfolio_page_test.dart` 新增 1 条测试。

## DEC-006 成本与收益的金额口径：一律取交割单「发生金额」，禁用「成交单价 × 数量」

- 日期：2026-12-31
- 阶段：设计 / 开发
- 来源：用户反馈「成本和收益不能用成交单价 × 数量算，要用交割单的『发生金额』（最终结算金额）反算，买价应高于成交价、卖出净额应低于成交价」
- 需要决定什么：买入成本、卖出净额、持仓成本价、今日均价的金额来源；以及源表金额列缺失时怎么办。
- 为什么需要拍板：这是会计口径，直接影响浮盈、收益率与健康度判断；且「成交金额」（= 数量 × 成交价，不含费）与「发生金额」（含手续费 / 印花税 / 过户费）在源表里常常并存。
- 备选方案：
  - A. 全部以「发生金额」为准：买入成本 = |发生金额|（含费）、卖出净额 = 发生金额（已扣费）、成本价 = 投入成本 ÷ 数量；金额列缺失时才按「数量 × 价格 ± 三费」补齐并给出提示；多列并存时「发生金额 / 结算金额 / 清算金额」优先级高于「成交金额」。
  - B. 用「成交金额」+ 单独三费相加：多数表三费列不全（本地库流水里费用列大量为空），会系统性少算成本。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行，落到三处：① `ExcelImporters.amountAliases` 把「发生金额 / 清算金额 / 结算金额」排到「成交金额」之前（`suggestMapping` 取第一个命中列）；② Excel 行金额为空而数量非零 → 按「数量 × 价格 ± 三费」补齐并写入一致性提示；③ 交割单解析不再用「数量×价格」兜底（`amount: rawAmt` 交给 `manualTradeAmount` 加三费）；④ 账本 `_toFlow` 对历史 `amount=0` 的买卖行同样补齐，并把 `kLedgerEngineVersion` 提到 `v2-t0-2` 触发旧库全量重建。
- 状态：**部分修正（2026-12-31 晚，见下方「补正」）** —— ② 与 ④ 已撤回，① 改为按数据行判定金额列。
- 影响范围与修改点：`packages/data/lib/src/importers/excel_importers.dart`、`broker_statement.dart`、`packages/data/lib/src/calc/calc_pipeline.dart`（`_toFlow` / `kLedgerEngineVersion`）、`core_calc` 账本无需改（v2 一直用 amount）；测试 `trade_mapping_test`（新增 2 条）、`calc_pipeline_test`（新增 1 条）。

**补正（2026-12-31 晚）**

- 触发：用户追问「`510999` / `512998` 这 2 行 `amount=0` 的买入是不是除权导致的」。
- 查证：是。两只 ETF 于 2021-06-25 做 **1:4 份额拆分**（汇添富 / 易方达公告；`fact_quote_adj` 的 `adj_factor` 由 0.25 → 1.0；拆分前持仓 300 / 100 份 → 新增 900 / 300 份，与这 2 行的数量分毫不差）。
- 修正后的决定：
  1. **`amount = 0` 且有数量的行不补金额**：它是拆分 / 送转的新增份额，账本 `isShareCorporate` 本来就按「只增数量、成本不变」处理；补成本属误修（会把 510999 从 0.5234 抬到约 0.7100、512998 从 0.2618 抬到约 0.3200）。→ 撤回 ② ④，`kLedgerEngineVersion` 提到 `v2-t0-3` 触发旧库重建回正确值。
  2. **金额列不再按列名第一顺位硬取**：同一张表里「成交金额」与「发生金额」可能同额反号（本表示例数据即是），所以 `suggestMapping(..., dataRows:)` 按数据行投票，取第一个「与方向符号一致（买负卖正）」的候选列；全部候选都反向时取第一顺位并置 `AmountConvention.tradeView`。
  3. **买卖行金额符号以方向为准**：源表有 3 行买入记成正数（990045 ×2、990547 ×1），不归一会让账本静默跳过；导入边界与全量重算各归一一次（只碰 `qty ≠ 0` 的买卖行）。
  4. ① 的「发生金额优先」保留为**列优先级**（券商表里它才是含费结算额），但能否选中由第 2 条的数据投票决定；③ 不变。
- 影响：`excel_importers.dart`、`calc_pipeline.dart`、`app/lib/src/pages/import_mapping_page.dart`、测试 3 文件；证据与验证见 `docs/07` §20.4–20.5。

## DEC-007 交易流水同步时机：打开软件时一次 + 手动刷新，不做定时轮询

- 日期：2026-12-31
- 阶段：设计 / 开发
- 来源：用户反馈「交易流水没必要每 15 秒刷新，交割单一天才更新一次」
- 需要决定什么：`TradeAutoSyncService` 的触发时机；以及将来「盘中实时价」要不要走同一套刷新。
- 为什么需要拍板：定时轮询会让用户误以为「不点也在自动跑」，也会在 Excel 被占用时反复刷错误提示；而盘中价与日线决策数据是两种不同需求。
- 备选方案：
  - A. 去掉周期轮询：打开软件 3 秒后检查一次（`enabled` 开关控制），其余全靠手动「立即检查并同步 / 组合页同步并计算」；`enabled` 语义改为「启动时自动检查一次」。
  - B. 保留 15 秒轮询：一天只变一次的场景下纯属浪费，且与「手动刷新」并存会让状态难以解释。
- 我的建议（默认执行）：A。同时给未来留档：若要看盘中数据，盘中价单独做实时档（如 15 秒刷新），但**决策计算用的一切行情必须是完整交易日的开高低收（OHLC）**，两者物理隔离、不进同一张行情表。
- 当前决定：默认按建议执行（删除 `kAutoSyncPollInterval` 与 `_autoSyncTimer`；`_restartAutoSyncTimers` 只排一次启动检查；文件占用提示改为「关掉占用程序后再点一次」）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/app_controller.dart`（`_autoSyncTick` / `_restartAutoSyncTimers` / `dispose`）、`app/lib/src/pages/data_page.dart` 同步卡片文案与开关语义、`packages/data/lib/src/importers/trade_auto_sync.dart` 头注释与占用提示、`app/test/trade_autosync_test.dart` 文案断言。

## DEC-008 涨跌配色：默认红涨绿跌，且与状态色、动作色分离

- 日期：2027-01-01
- 阶段：设计
- 来源：第三轮体验评审 UX3-01（涨跌配色反 A 股习惯：涨=`0xFF1B5E20` 绿、跌=`cs.error` 红）；`docs/ux-review-v1.0.md`
- 需要决定什么：涨跌色默认方向、是否提供第二套方案、以及涨跌色与「体检/错误/危险动作」颜色是否共用。
- 为什么需要拍板：这既影响读表第一印象，也决定后面所有页面着色的单一来源；配色方向没有绝对对错，但 A 股语境下红涨绿跌是默认预期。
- 备选方案：
  - A. 默认红涨绿跌（`TradeColorScheme.cn`），设置里可切绿涨红跌（`intl`）；涨跌色集中到 `TradeColors`，状态色（体检良好/留意/预警）与动作色（错误、危险按钮）保持独立常量，不再复用 `cs.error` 表达涨跌。
  - B. 只做红涨绿跌一套，不提供切换：代码最省，但换到海外习惯时无解，且不能覆盖本机已看惯绿涨的旧截图。
- 我的建议（默认执行）：A。颜色不再单独承载信息，涨跌数值一律带 `+/-` 号，状态一律带图标与文字，避免只靠颜色区分。
- 当前决定：默认按建议执行（`app/lib/src/trade_colors.dart` + `app_meta['ui.trade_color']`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/trade_colors.dart`（新）、`ui_settings.dart`（新）、`portfolio_page.dart`、`portfolio_snapshot_bar.dart`、`brief_page.dart`、`review_page.dart`、`line_chart.dart` 调用方、`docs/ux-guidelines.md` 语义色表。

## DEC-009 刷新类入口收敛为单一「同步 + 分级菜单」

- 日期：2027-01-01
- 阶段：设计
- 来源：UX3-02 / UX3-03（四套刷新语义并存：刷新本页 / 同步并计算 / 同步 / 立即检查并同步；三处新鲜度说法不一致）
- 需要决定什么：是否把散落的刷新入口合并，以及每个入口要不要标「影响 / 耗时 / 是否重算」。
- 为什么需要拍板：按钮多不是问题，问题是同一个词指向不同动作，用户每次都要猜「我点这个会不会重算」。
- 备选方案：
  - A. 单一 `SyncMenuButton`：主按钮 = 同步行情并计算；菜单四项 = 只刷新本页 / 只检查交易流水 / 同步行情并计算 / 全量重算（二次确认），每项带一句影响与耗时档位（耗时用历史实测，无历史时说「数十秒」）；旧入口全部删除。
  - B. 保留原有 4 个按钮，只改文案：改动小，但「刷新本页」与「同步并计算」仍然并列，认知负担不减。
- 我的建议（默认执行）：A。删除组合页 AppBar「刷新本页」、说明条内「同步」、决策台「更多」的两项、数据管理「立即检查并同步」。
- 当前决定：默认按建议执行（`sync_menu_button.dart` + `AppController.syncTradesOnly()`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/widgets/sync_menu_button.dart`（新）、`portfolio_page.dart`、`dashboard_page.dart`、`data_page.dart`、`app_controller.dart`、`app/test/*` 相关按钮断言。

## DEC-010 一级导航 9 → 6，简报并入决策页

- 日期：2027-01-01
- 阶段：规划 / 设计
- 来源：UX3-04（导航 9 项里有 2 项是同一件事的两个视图：决策台与简报）
- 需要决定什么：一级导航最终项数与归并方式；建议版本 / 回测 / 帮助 / 关于去哪里。
- 为什么需要拍板：改导航会动到大量跳转与测试，属于一次性成本较高的取舍。
- 备选方案：
  - A. 6 项（组合 / 决策 / 复盘 / 数据 / 参数 / 更多）：决策 = 今天做什么（Tab1，原简报）+ 明细（Tab2，原决策台）；建议版本 / 回测 / 帮助 / 关于进「更多」页（宽屏侧栏仍给 4 个次级入口）。
  - B. 保持 9 项只调顺序：零风险，但「决策台 vs 简报」仍然要靠用户自己理解区别。
- 我的建议（默认执行）：A。自用场景下每天打开就是「组合 → 今天做什么」，二者本来就该在同一页。
- 当前决定：默认按建议执行（`nav.dart` 新常量 + 旧名别名过渡，W5 收尾后删别名）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/nav.dart`、`main.dart`、新增 `decision_page.dart` / `more_page.dart`、`docs/07`、`README.md`、`app/test/navigation_test.dart`。

## DEC-011 体验收口 spec 用 `v1.0-ux-craft`，排在 `v0.9.2` 之前

- 日期：2027-01-01
- 阶段：规划
- 来源：用户要求「产品功能基本定型，做一次体验优化调查与设计，单独建一个 spec」
- 需要决定什么：这次体验收口用哪个编号，与仍待拍板的 `v0.9.2-分类与目标`（赛道标签 / 目标占比，DEC-002 记「默认 v0.9.1 不做」）的先后关系。
- 为什么需要拍板：编号是文档与提交信息的一部分，一旦落地再改要动三件套、CHANGELOG 与提交历史。
- 备选方案：
  - A. 体验收口用 `v1.0-ux-craft`（里程碑含义：功能定型后的体验收口），`v0.9.2` 保持待拍板并排在其后，编号保留给功能项。
  - B. 复用 `v0.5-onboarding-ux` 续写 / 或占用 `v0.9.2`：会让「数量型功能项」与「质量型收口」混在一个编号里。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（`.kiro/specs/v1.0-ux-craft/`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`.kiro/specs/v1.0-ux-craft/{requirements,design,tasks}.md`、`docs/README.md`、`README.md`、`CHANGELOG.md`。

## DEC-012 环形图自绘、字号用 textScaler

- 日期：2027-01-01
- 阶段：技术
- 来源：UX3-06（资产分布只有进度条、看不到整体占比）、UX3-16（字号不可调）
- 需要决定什么：资产分布图形怎么做（引第三方图表库还是 `CustomPainter`）；字号设置怎么落地（改主题体系还是 `textScaler`）。
- 为什么需要拍板：前者影响依赖与打包体积，后者影响全局布局回归面。
- 备选方案：
  - A. 环形图 `CustomPainter` 自绘（扇区 ≤ 8 + 「其余」，四维切换，与行联动），字号用 `MediaQuery.textScaler` 三档（1.0 / 1.12 / 1.26）；两处都不新增依赖、不动主题。
  - B. 引 `fl_chart` / `syncfusion` 一类库并做全局字号主题扩展：功能更全，但为一个环形图引入依赖，且主题重建会牵动 `IndexedStack` 里全部页面。
- 我的建议（默认执行）：A。自用场景只需要「一眼看清占比 + 点一下看到明细」，不需要图表库的交互全家桶。
- 当前决定：默认按建议执行（`app/lib/src/widgets/allocation_donut.dart`、`UiSettings.textScale`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`pubspec.yaml`（保持不变，不加依赖）、`allocation_donut.dart`（新）、`main.dart`（`MaterialApp.builder`）、`docs/ux-guidelines.md`。

## DEC-013 计算段取消用「整次运行单事务回滚」代替「事务提交后标 stale」

- 日期：2027-01-01
- 阶段：技术（实施 2.4–2.5 时拍板）
- 来源：`v1.0-ux-craft` 任务 2.5 的取消语义（design §2.2 原写「calc 段取消回滚事务；若取消发生在事务已提交之后则把 `calc_states` 标 `stale`」）
- 需要决定什么：`CalcPipeline` 现在的物化写入分散在多处 `db.batch` 且水位在末尾才写，要保证「取消后账本 / 决策 / 水位与取消前一致」，是只做 `stale` 标记 + 下次增量修复，还是让整次运行原子化。
- 为什么需要拍板：改动落点涉及 `CalcPipeline.run` 的事务边界与本地库全量重算（约 90 秒、数十万行）的事务体积，属核心口径路径。
- 备选方案：
  - A. 提供 `isCancelled` 时把整次 `_runBody` 包进 `db.transaction`：取消在 `_progress` 处抛 `JobCancelled` → 事务整体回滚，L2–L6 / `calc_states` / `calc.ledger_engine_version` 逐行不变，**不存在「已提交后再标 stale」的窗口**；不传 `isCancelled` 的调用方（参数重算、单测直调）行为完全不变。
  - B. 保持分散提交，取消后把 L2–L6 标 `stale`、提示「数据仍是上一次结果」、靠下次增量修复：实现小，但取消瞬间库里已是新旧混合态，用户看到的就是「半截数据」，与单测要求「取消后与取消前一致」相冲突。
- 我的建议（默认执行）：A。用户点「取消」的预期就是「当没算过」，回滚比标脏更符合直觉，且省掉一整套 stale 状态流转。
- 当前决定：默认按建议执行（`CalcPipeline(isCancelled:)` 单事务；`JobCancelled(message)` 在 `data.dart` 导出）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/calc/calc_pipeline.dart`、`packages/data/lib/src/job_cancel.dart`（新）、`app/lib/src/background_jobs.dart`（控制端口 + 段/标的边界）、`app/lib/src/app_controller.dart`（`cancelBusy`）、`docs/07` §22.5。


## DEC-014 组合页单列整页构建、环形图只滚不动筛选、持仓表上限 200

- 日期：2027-01-01
- 阶段：技术（实施 3.1–3.7 时拍板）
- 来源：`v1.0-ux-craft` 任务 3.1 / 3.4 / 3.7
- 需要决定什么：三个实现取舍——① 粘性子导航「点击滚动到某段」如何在 `CustomScrollView` 里稳定拿到目标段偏移；② 环形图里「按指数 / 按账户」切片与明细表联动的深度；③ 持仓表默认展示行数。
- 为什么需要拍板：都直接决定组合页的滚动体验与实现复杂度，且不影响任何计算口径。
- 备选方案：
  - ① A. 正文五段放进单个 `SliverToBoxAdapter(Column)`（整列一次构建）→ 所有 `GlobalKey` 都有 `RenderBox`，`_jumpTo` 可 `Scrollable.ensureVisible` 后按子导航高度（48 + 8）回退，简单可靠；B. 每段独立 `SliverToBoxAdapter`（懒构建）→ 远段无 `RenderBox`，需要估算偏移或分段补齐，复杂且滚动中段高亮漂移。
  - ② A. 盈亏片 / 类型片 / 未绑定指数片 → 写入组合筛选并滚到明细段；指数片 / 账户片 → 只滚到明细段（明细表本就不按指数或账户筛选，硬加筛选要动查询或加第二套过滤状态）；其余片 → 展开「其余 X 只」；B. 给明细表加「按指数 / 按账户」过滤维度 → 超出现有需求 6.5 的四个维度。
  - ③ A. 默认 200 行 + 「显示全部 N 只」；B. 维持旧的 30 行折叠（用户 60+ 只持仓时翻页太多）。
- 我的建议（默认执行）：① A、② A、③ A。
- 当前决定：默认按建议执行（`portfolio_page.dart` 单 `SliverToBoxAdapter(Column)`、`_onDonutSelect`、`kHoldingsPageSize = 200`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/pages/portfolio_page.dart`、`app/lib/src/widgets/allocation_donut.dart`（新）、`app/lib/src/widgets/portfolio_headline.dart`（新）、`app/lib/src/widgets/section_header.dart`（新）、`docs/07` §23。


## DEC-015 手工行编辑复用同一弹窗（跳过自身查重）、「撤销」用顶部提示动作按钮、抽屉数据一步到位

- 日期：2027-01-01
- 阶段：技术（实施 Wave 4：4.1–4.5 时拍板）
- 来源：`v1.0-ux-craft` 任务 4.1 / 4.3 / 4.4 / 4.5
- 需要决定什么：① 手工行「编辑」怎么实现；② 「记一笔」后的「撤销」用什么承载；③ 组合页详情抽屉的数据从哪来、组合页到数据管理的过滤怎么传。
- 为什么需要拍板：都影响界面交互与接口形状，但不涉及计算口径与表结构。
- 备选方案：
  - ① A. 复用 `ManualTradeDialog` 加 `initial:` 编辑态，保存走 `AppController.updateManualTrade`（失效 L2–L6 后增量重算），编辑态语义查重排除被编辑行自身；B. 另做一套只改金额 / 备注的简化弹窗 → 两套表单、两种校验，易漂移。
  - ② A. 扩展现有 `showTopToast`（可选 `actionLabel/onAction`，带动作停留 8 秒，Key `toast-action`），不引入 SnackBar（Wave 1 已立「app/lib 无 SnackBar(」规则）；B. 撤销队列（多条可依次撤销）→ 自用场景一次只记一笔，过度设计。
  - ③ A. 抽屉数据由 `PortfolioQueries.holdingDetail(code)` 一次查出（持仓行 + 最近 10 笔流水 + 近 60 日成本线 + 今日网格区间：参考买入价 = 收盘 ×（1+每跌）、参考卖出价 = 收盘 ×（1+每涨）、建底仓基准价取决策载荷 `basePositionPrice`）；组合页 → 数据管理用控制器上的一次性 `TradeListFocus`（日期 / 来源 / 代码，不新增页号，`recent` 增可选 `date/code`）；B. 抽屉自己多次查 + 组合页直接传裸参数给 DataPage 构造器（页面切换时构造器无法带参）。
- 我的建议（默认执行）：① A、② A、③ A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/portfolio/portfolio_queries.dart`（`HoldingDetail` / `HoldingCostPoint` / `HoldingGridRange` / `holdingDetail`）、`packages/data/lib/src/ledger/trade_ledger.dart`（`recent(code:, date:)`）、`packages/data/lib/src/import_service.dart`（`updateManualTrade`、`ImportSummary.tradeId`）、`app/lib/src/widgets/holding_detail_drawer.dart`（新）、`app/lib/src/widgets/top_toast.dart`、`app/lib/src/widgets/manual_trade_dialog.dart`、`app/lib/src/app_controller.dart`（`updateManualTrade`、`TradeListFocus`）、`app/lib/src/pages/{portfolio_page,data_page}.dart`、`docs/07` §24。
## DEC-016 导航 9→6 直接删旧页号常量、决策页两 Tab 内嵌原页面、跨页切 Tab 用一次性 ValueNotifier

- 日期：2027-01-01
- 阶段：技术（实施 Wave 5：5.1–5.3 时拍板）
- 来源：`v1.0-ux-craft` 任务 5.1 / 5.2 / 5.3（需求 4.1–4.5）
- 需要决定什么：① 旧页号常量是「留别名过渡」还是「直接删」；② 「决策页」怎么承载原简报页与决策台（复制逻辑 / 内嵌原页面）；③ 跨页要求「打开某个 Tab」用什么机制；④ `Ctrl+F` 的搜索框聚焦怎么在六个页面之间解耦。
- 为什么需要拍板：都影响页面结构与后续每个页面的跳转写法，改晚成本高于一次做对。
- 备选方案：
  - ① A. 直接删除 `dashboard / brief / suggestions / backtest / help` 五个旧常量，让 `flutter analyze` 把漏改点全指出来，一个提交内改完；B. 保留成新常量的别名「过渡两个版本」→ 两套页号长期并存，`NavPage.help` 之类会悄悄把用户送到「更多」页而不是帮助页，比编译错更难查。
  - ② A. 两个子页加 `embedded: true`（只去掉各自的 `Scaffold` / `AppBar` 与重复的顶部快照条，逻辑零改动），`DecisionPage` 负责 AppBar + TabBar + 共享快照条；B. 把简报与决策台的正文抽成公共组件、两页合成一个 StatefulWidget → 触碰 1400 行既有逻辑，回归面大且收益只是「看起来更整齐」。
  - ③ A. `kDecisionTabRequest`（`ValueNotifier<int?>`，与既有 `kHelpFocus` 同一套做法，取一次即清空）；B. 引入路由库 / 给 `onOpenPage` 换带参签名（要改所有调用点）。
  - ④ A. `SearchFocusRegistry`（页面 initState 登记、dispose 注销自己的 `FocusNode`，外壳按当前页号问一句）；B. 把六个页面的 `FocusNode` 提到外壳（页面与外壳强耦合，反而不易维护）。
- 我的建议（默认执行）：① A、② A、③ A、④ A。
- 当前决定：默认按建议执行（`app/lib/src/nav.dart`、`app/lib/src/pages/{decision_page,more_page}.dart`（新）、`app/lib/src/shortcuts.dart`（新）、`app/lib/main.dart`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/main.dart`、`app/lib/src/nav.dart`、`app/lib/src/shortcuts.dart`（新）、`app/lib/src/pages/{decision_page,more_page}.dart`（新）、`app/lib/src/pages/{brief_page,dashboard_page,portfolio_page,data_page,about_page}.dart`、`app/test/{widget_test,navigation_test}.dart`、`docs/07` §25。

## DEC-017 错误口径只给四类固定话术 + 兜底、同步卡片默认折叠、窄窗以「不溢出」为硬线

- 日期：2027-01-01
- 阶段：技术（实施 Wave 5：5.6–5.8 时拍板）
- 来源：`v1.0-ux-craft` 任务 5.6 / 5.7 / 5.8（需求 8.1 / 8.3 / 8.4 / 9.4）
- 需要决定什么：① 错误话术要不要穷举所有异常；② 数据管理同步卡片怎么瘦身；③ 窄窗（400 宽）溢出怎么修。
- 为什么需要拍板：错误话术的边界决定维护成本；折叠策略决定「设置还能不能找到」；窄窗修法决定是改组件还是改版式。
- 备选方案：
  - ① A. 只对四类高频错误（文件占用 / 格式 / 本地密钥 / 行情接口）给固定话术，其余统一兜底「操作没有完成 + 复制诊断信息」；B. 按异常类型穷举 → 话术库过大、很快过期，且大多数异常自用场景一年遇不到一次。
  - ② A. 默认只留「一行状态 + 一行折叠入口」，路径设置与 500 字口径说明各进一个折叠（`sync-setup-toggle` / `sync-help-toggle`），说明旁给「帮助页 ›」；B. 只折说明、路径常显 → 首屏仍被两个 560px 输入框顶掉。
  - ③ A. 逐处修到底（表头 `Expanded`、明细行 <520 宽拆两行），并把「三档字号 × 400×800 无溢出」写成用例守住；B. 窄窗直接强制横向滚动 → 与「无页面级横向溢出」的验收标准冲突。
- 我的建议（默认执行）：① A、② A、③ A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/ui_error.dart`（新）、`app/lib/src/widgets/recent_jobs_card.dart`、`app/lib/src/pages/{data_page,params_page,suggestions_page,review_page,portfolio_page,dashboard_page,brief_page}.dart`、`app/lib/src/pages/more_page.dart`、`app/test/{ui_error_test,text_scale_test,trade_autosync_test}.dart`、`docs/07` §25。
## DEC-018 手工流水改动走「受影响账户 × 日期」局部重算，不再清空 L2–L6

- 日期：2027-01-01
- 阶段：技术（v1.0.1 体验修复：手工记账 2.5 分钟等待）
- 来源：`docs/07` §26.5 第 1 条（v1.0 复测发现）
- 需要决定什么：手工记一笔 / 编辑一笔 / 删一笔之后，重算范围是「整库 L2–L6 全量」还是「只重算这笔流水影响到的账户与日期」。
- 为什么需要拍板：2 分 37 秒的等待发生在「记一笔」这个最高频动作上，直接影响还愿不愿意用；但账本 L2/L3 是移动加权成本与清仓结转，改范围要保证与全量结果逐行一致。
- 备选方案：
  - A. `CalcScope{accountIds, fromDate, fullDownstream}`：只删受影响账户 `date >= fromDate` 的持仓/账户日级行与全代码的阈值/决策行，L2/L3 仍在内存按账户全量滚（保证 L5/L6 的 histories 完整）但只写范围内账户；范围内账户用该日期之前的最后一根水位接上，「新标的进入追踪 / 标的退出追踪」置 `fullDownstream`。
  - B. 只删受影响「标的」的物化行（不动其它代码的阈值/决策）：受影响的阈值/决策是「全代码同日」的横截面计算，自动降级到全量。
  - C. 保持全量重建，只把文案改成「约 3 分钟」：等于承认记账要等三分钟。
- 我的建议（默认执行）：A（并在 `full` / 账本口径升级 / 行情基准替换时自动退回全量，避免局部与全量分叉）。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/calc/calc_pipeline.dart`（`CalcScope`、作用范围删写、L4/L5/L6 水位）、`packages/data/lib/src/import_service.dart`（`accountsOfTrade` / `scopeForChange` / `scopeOfTrade`）、`app/lib/src/background_jobs.dart`（`runCalcJob(scope:)` 与 worker 传参）、`app/lib/src/app_controller.dart`（三条手工流水路径）、`packages/data/test/calc_scope_test.dart`（新）、`docs/07` §26.6。

## DEC-019 「忽略的证券代码」就是「不取行情」清单，不另建第二份排除清单

- 日期：2027-01-01
- 阶段：产品（v1.0.1 体验修复：940018 场外货币基金报「前复权行情为空」）
- 来源：用户口述口径（取行情 = 有交易流水的证券 + 手动添加 + 相关指数）
- 需要决定什么：① 要不要为「拿不到行情的标的」单独做一份「不取行情」清单与输入框；② 已经进过账本的代码怎么止血；③ 用户在追踪页手动添加的代码与忽略清单冲突时谁优先。
- 为什么需要拍板：用户明确记得「导入流水时就有个排除输入框」，再开一份清单会造成两套排除语义、两处要维护；但只靠导入阶段排除又救不了已经入库的代码。
- 备选方案：
  - A. 只保留导入设置里那一份「忽略的证券代码」，把它同时当作「不取行情」清单：追踪范围 =（持仓 ∪ 手动添加）−（忽略清单 − 手动添加）。导入阶段被忽略的代码本来就不进账本；已进账本的按这份清单从追踪范围减掉，于是不拉行情、不算指标决策（持仓与账本照旧）；手动添加优先，即在追踪页手动加的代码即使列在忽略清单里也照常取行情。
  - B. 另建一份 `quote_excluded_codes` 与独立输入框（本轮初版做法，已撤回）：两份清单、两处 UI，用户要记住「哪个框起什么作用」。
  - C. 只靠导入阶段排除，不管已入库的代码：940018 这类要先手工清账本行，等于让用户去改事实记录。
- 我的建议（默认执行）：A。
- 当前决定：用户已明确按 A 执行（「你不需要再做一个专门的排除取行情逻辑；手动添加了就照样取」）。
- 状态：用户已确认
- 影响范围与修改点：`packages/data/lib/src/calc/ignored_codes.dart`（新，读 `trade_autosync.settings`）、`tracking_service.dart`（`notQuotedCodes` / `trackedCodes` / `list` / `applyIgnoredChange`）、`portfolio_queries.dart`（缺行情只数）、`app/lib/src/background_jobs.dart`（同步跳过提示）、`app/lib/src/app_controller.dart`（保存设置时清账并视情况补算）、`app/lib/src/pages/data_page.dart`（沿用原输入框，改文案与说明；不加新输入框）、`packages/data/test/calc_scope_test.dart`、`docs/07` §26.6。
- 补充（2027-01-01，`docs/07` §26.7 第 8 条）：决策台的「追踪列表」也必须按同一口径 —— `DashboardPage._load` 改用 `tracking.list().where((t) => !t.isExcluded)`，被忽略的持仓不再出现在「追踪中但当前交易日暂无决策的标的」、日期覆盖数（`决策 N/N`）与追踪只数里；它仍留在组合页作为真实持仓展示。

## DEC-020 `Ctrl+数字` / `Ctrl+F` 走原始 KeyEvent，`CallbackShortcuts` 只留 F5 / Esc 并保留兜底绑定

- 日期：2027-01-01
- 阶段：技术（v1.0.1 体验修复：真实 Release 包内快捷键不生效）
- 来源：`docs/07` §26.5 第 2 条
- 需要决定什么：`Ctrl+数字` 在真实窗口不触发时，是「按键根本没到 Flutter」还是「修饰键键位不匹配」，据此决定修绑定还是修交互。
- 为什么需要拍板：无修饰键的 `F5` / `Esc` / `Tab` 生效、带 `Ctrl` 的都不生效，说明事件到了但 Ctrl 的 `logicalKey` 与本机修饰键的实际键位可能不同（`controlLeft` vs 通用 `control`、小键盘 `numpad*`）。
- 备选方案：
  - A. 带修饰键的组合改走 `Focus(onKeyEvent:)` 的原始 `KeyEvent`，按住判定兼容 `controlLeft` / `controlRight` / 通用 `control`，数字键同时接受 `digit1..6` 与 `numpad1..6`；`CallbackShortcuts` 里只保留 `F5` / `Esc`，并额外挂一份 `SingleActivator(control: true)` 兜底（raw handler 先命中时 Shortcuts 不会再触发，两条路径互不冲突）。
  - B. 换成菜单 / 按钮承载切页，去掉快捷键：自用场景键盘切页是刚需，不能因为一次不确定就砍掉。
  - C. 只在测试里改键位断言（用 `controlLeft`）：测试通过不等于真实窗口可用。
- 我的建议（默认执行）：A；并在真机上请用户按一次确认（本机自动化环境的键盘注入对 Flutter 窗口不可达，鼠标可达，这条只能靠 widget 测试 + 真人复核）。
- 当前决定：默认按建议执行。
- 状态：默认采用（待真人复核）
- 影响范围与修改点：`app/lib/main.dart`（`_onKeyEvent` / `_ctrlDown` / `_ctrlDigitPages` / `_ctrlDigitKeys` / `_ctrlNumpadKeys` / `CallbackShortcuts` 兜底）、`app/test/navigation_test.dart`、`docs/07` §26.6。

## DEC-021 数据体检两处误报的判定口径：失败看「是否已恢复」、日历看「收盘后是否校验过」

- 日期：2027-01-01
- 阶段：产品 / 技术（v1.0.2 人工试用反馈 ①）
- 来源：用户口述（「只要最新一次同步成功了就不应该显示感叹号要求处理」「今天本来就不是开市的日子，显示需补齐交易日历不对」）
- 需要决定什么：① 「近 7 天有同步失败」何时才算待处理；② 「交易日历不完整」按什么基准判。
- 为什么需要拍板：原逻辑只看「近 7 天窗口里有没有 `ok=0`」「`日历最新 < 今天`」，会把已经恢复的失败和正常休市日当成待处理，页面长期挂着一个治不了的黄灯。
- 备选方案：
  - A（采用）：失败按 `(kind, target)` 分组：同组之后出现 `ok=1` → 已恢复，不报；属于行情类（`quote` / `qfq_refresh`）且目标代码已不在当前同步范围（追踪标的 ∪ 绑定指数，即被列入「忽略的证券代码」且未手动添加）→ 不再取行情，不报；其余未恢复的仍报 warn。日历：新增 `lastSettledBoundary(now)` = 最近一个已收盘工作日的 15:30（已过 15:30 取当天，否则前一天；周六日回退周五），比较 `sync_logs` 里 `kind='calendar' AND ok=1` 的最大 `started_at` 是否晚于该边界 —— 晚于即「已校验」（休市日同步回来日历自然不变，也算校验过）；不晚于才报 warn，文案改成「X 收盘后还没校验过交易日历」。行情/决策日期落在日历缺失的日期上仍报 warn。
  - B. 只把「最新一次同步成功」当整体判据：太粗 —— calendar 成功会把 quote 失败一并掩盖。
  - C. 交易日历改判「日历最新 ≥ 最近一个工作日」：节假日（如元旦）仍会误报，且会用工作日而不是真实开市日去要求日历。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/health/health_queries.dart`（`lastSettledBoundary`、`_quoteSyncScope`、`_syncFailures`、`_calendarIncomplete`）、`packages/data/test/health_queries_test.dart`（+9 例，并给「全部健康」补一条 calendar 成功日志）。

## DEC-022 建底仓三档（低 / 中 / 高）以独立表格展示在「决策 → 明细」主表下方

- 日期：2027-01-01
- 阶段：产品 / 体验（v1.0.2 人工试用反馈 ②）
- 来源：用户对照原 Power BI 公式提出「建底仓分了三档，低 / 中 / 高 各自的价格与数量，目前没有」
- 需要决定什么：三档数据放哪、哪些标的进表、原主表与详情弹窗怎么改、导出是否同步。
- 为什么需要拍板：数据在 `core_calc/decision.dart` 与 `fact_decision_daily.payload_json` 里已经算好，只是没展示；展示位置有「拆主表列」「独立表」「只进详情弹窗」三种做法，且用户要的是「一个表格」。
- 备选方案：
  - A（采用）：决策 → 明细主表下方新增独立卡片「建底仓三档（低 / 中 / 高）」（`Key('base-position-table')`），固定列：代码 / 名称 / 低档·下浮价 / 低档·量 / 中档·基准价 / 中档·量 / 高档·上浮价 / 高档·量 / 建底仓金额合计；只列「建底仓 = 是」的标的（与 PBIX「建底仓计算过程」口径一致），搜索框与「只看需调整 / 建底仓」筛选共享；行可点开详情弹窗，弹窗「数字明细」里三档逐行「价 × 量 ≈ 金额」+ 合计；导出 xlsx 表头补齐三档价量与合计。
  - B. 把三档塞进主表列：主表已有 9 列，再加 7 列在 1280 宽屏也摆不下。
  - C. 只在详情弹窗展示：用户明确要「一个表格」对照看。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/pages/dashboard_page.dart`（`_buildBasePositionTable` / `_basePositionRow` / `_showDetail` 的 `tier()` / `_exportDecisions` 表头与 `_decisionExportRow`）、新建 `app/test/decision_detail_page_test.dart`（3 例）。

## DEC-023 启动自动同步扩为「流水 → 日历 → 行情 → 计算」整条管线，同一已收盘工作日最多自动试一次

- 日期：2027-01-01
- 阶段：产品 / 技术（v1.0.2 人工试用反馈 ④）
- 来源：用户反馈「启动时自动同步了交易流水，但不同步交易日历和行情，还要手动点更新行情」
- 需要决定什么：启动自动检查在「流水指纹未变」时要不要继续跑行情与计算；跑的话一天跑几次、失败了怎么办。
- 为什么需要拍板：启动即跑全管线会拖慢启动并触发网络请求，但只刷流水会让「已是最新」的假象留在首屏。
- 备选方案：
  - A（采用）：启动后 3 秒 `_autoSyncTick` → `runStartupAutoSync()`：流水指纹变了 → 直接 `syncAndCalc()`（先刷流水，再日历 → 行情 → 计算，和手动「同步行情并计算」同一管线）；指纹没变但 `HealthQueries.check()` 的 `quote_missing / calendar_incomplete / calc_stale` 任一非 ok → 也跑一次 `syncAndCalc()`；每次尝试前写 `app_meta['auto_sync.market_attempt_at']`，同一已收盘工作日（`lastSettledBoundary(now)`）最多自动尝试一次（失败留给用户手动重试，不反复拖慢启动）；无追踪标的 / 有任务在跑 / 开关关闭时不跑。
  - B. 启动不自动跑，改为首屏常驻提示条引导手动同步：用户明确不想多点一次。
  - C. 每次启动都无条件全量同步：网络慢或离线时每次启动都要等一轮超时。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/app_controller.dart`（`_kAutoMarketAttemptMeta`、`runStartupAutoSync`、`_marketDataBehind`、`_autoSyncTick`）、`app/test/trade_autosync_test.dart`（新增 1 例）。

## DEC-024 回测页包进 `Scaffold`：标题栏给返回箭头 + 「返回主界面」按钮，配色随主题

- 日期：2027-01-01
- 阶段：体验（v1.0.2 人工试用反馈 ⑤）
- 来源：用户反馈「点回测进去后没有返回按钮，配色也和主界面不一致」
- 需要决定什么：返回入口做成什么形态；配色不一致的原因是页面没吃到主题还是颜色被写死。
- 为什么需要拍板：回测页是从「更多」push 进来的二级路由，之前直接返回内容，既没有 `Scaffold`/`AppBar` 也拿不到主题 surface 底色；另外两处硬编码灰色。
- 备选方案：
  - A（采用）：`build()` 外层包 `Scaffold(appBar: AppBar(title: '回测', actions: [返回主界面按钮 (Key('backtest-back'))]))`：左上角系统返回箭头（`canPop` 时出现）+ 右上角写明「返回主界面」的按钮，两个入口都调 `maybePop()`；`_kpi()` 与空态图标改读 `ColorScheme` / `TextTheme`（`onSurfaceVariant` / `titleMedium`）。
  - B. 只加系统返回箭头不加文字按钮：窄屏/平板不容易发现，用户已经找不到过一次。
  - C. 把回测改成一级导航页：与 v1.0「导航 9→6」的决策冲突。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/pages/backtest_page.dart`、`app/test/backtest_page_test.dart`（`home` 改法、首例加窗口尺寸、新增 1 例返回入口）。
## DEC-025 「生成建议版本 + 采纳」从「建议版本」挪到「决策 → 明细」的「采纳当前网格」；「建议版本」改名「历史网格」只看历史

- 日期：2027-01-01
- 阶段：产品 / 体验（v1.0.3 人工试用反馈）
- 来源：用户「生成建议版本和采纳按钮我觉得是不是放在『决策』选项卡里更合适，『建议版本』功能作为历史网格查看的地方？」「既然我已经在『决策』里查看了你给我的调整网格建议，我为什么不直接在调整完之后标记为已采纳的版本呢？」「或者你直接把『建议版本』这个名字修改为『历史网格』？」
- 需要决定什么：采纳动作放哪、生效日怎么定、同日重复采纳怎么办、旧页叫什么、旧的两步草稿流程去留、旧草稿是否还能采纳。
- 为什么需要拍板：两步流程（先去建议页生成草稿、再采纳）与用户的真实动作顺序（在决策页看建议 → 按建议调整 → 标记已采纳）相反；建议页留着「采纳」按钮会出现两个入口；旧草稿若不说明清楚，用户会误以为它会成为对比基准。
- 备选方案：
  - A（采用）：决策 → 明细工具条最前加主按钮「采纳当前网格」（`Key('decision-adopt-grid')`）→ 确认弹窗（生效日 = 当前所选交易日 + 可选备注；所选日非最新时红字建议先切回）→ `AppController.adoptCurrentGrid` → `SuggestionService.adoptDecision`：写入 `status='adopted'`、`source='app'` 的版本；同一天重复采纳原地更新（复用版本号、换掉明细与备注）；同日旧草稿一并删除；差异标记相对更早的上一个已采纳/迁移版本。「建议版本」页改名「历史网格」（`GridHistoryPage`，删除 `suggestions_page.dart`），只保留版本列表 / 明细 / 差异筛选 / 导出与空态引导；默认选最新版本；旧草稿标「草稿（未采纳）」并注明不参与对比；「更多」页入口改名（`Key('more-grid-history')`）。数据层保留 `generate / adopt`（旧流程与既有测试用），AppController 删除 `generateSuggestion / adoptSuggestion`。
  - B. 保留两个入口（建议页也能采纳）：同一动作两处入口，用户已明确说那样体验不好。
  - C. 采纳固定用「最新交易日」不以所选日为准：用户在决策页切到某个交易日看的，采纳的就该是那一天；改成红字提示而非强行拦截，避免误采纳旧日网格。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/calc/suggestion_service.dart`（`adoptDecision` / `AdoptDecisionReport` / `adoptedAsOf` / `_refreshAdjustFlags`）、`app/lib/src/app_controller.dart`（`adoptCurrentGrid`、saveParams 文案）、`app/lib/src/pages/dashboard_page.dart`（采纳按钮 + 弹窗 + 提示文案）、新增 `app/lib/src/pages/grid_history_page.dart`、删除 `app/lib/src/pages/suggestions_page.dart`、`app/lib/src/pages/more_page.dart`、文案同步（data / help / params / health_card / nav）。

## DEC-026 「需调整（adjust_flag）」= 与最近一个已采纳 / 迁移历史网格对比得出，采纳后立刻刷新且与下次重算同口径

- 日期：2027-01-01
- 阶段：产品 / 技术（v1.0.3 人工试用反馈）
- 来源：用户「『决策』里的每一个证券的『需调整』标签应当是和最近一个被采纳的版本进行对比，发生了变化就是『需调整』，没有发生变化就不出现『需调整』，这样我能方便的看到我需要调整哪些证券的网格」
- 需要决定什么：基准是「最近一个已采纳版本」还是「任意上一版」；采纳之后当日已经物化的 `adjust_flag` 要不要立刻改（原来只有下次重算才变）；对比基准按哪个日期取；比较口径。
- 为什么需要拍板：用户采纳后当场就要看到「哪些还要调」；若等到下次重算才清，采纳了仍满屏「需调整」会让人以为采纳没生效；且重算与即时刷新若用两套逻辑，会出现「界面显示 0 条、重算后又变 1」的漂移。
- 备选方案：
  - A（采用）：基准 = `suggestion_versions` 中 `status in (adopted, migrated)` 且 `effectiveDate <= 所选日` 的**最近一条**（与 `CalcPipeline` 原来给 `DecisionEngine.adjustFlag` 的 `lastGrid` 同一份数据，抽到 `grid_history.dart` 的 `loadGridHistory / gridAsOf` 共享）。`adoptDecision` 在事务提交后用同一份历史网格 + `DecisionEngine.adjustFlag` 重算 `date >= 生效日` 的 `fact_decision_daily.adjust_flag`（并同步改写 `payload_json.adjustFlag`）；比较口径不变（数量取整、比例 2 位，且两个量非 0 时才比每涨/每跌）。首期（还没有任何已采纳版本）保持原行为：有买卖量即标「需调整」，并在决策页提示「还没有历史网格，点『采纳当前网格』后只标与它不同的」；决策页详情弹窗新增「对比基准」一行写明与 vN 一致 / 差在哪（每涨 a→b、买入量 x→y）。
  - B. 不即时刷新，只靠下次重算：采纳后仍满屏「需调整」，体验割裂。
  - C. 基准改为「任意上一版（含草稿）」：草稿会污染基准，与「已采纳」的语义冲突（旧 `generate` 的差异对比仍按旧规则，不动）。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：新增 `packages/data/lib/src/calc/grid_history.dart`；`packages/data/lib/src/calc/suggestion_service.dart`（`adoptedAsOf`、`_refreshAdjustFlags`）；`packages/data/lib/src/calc/calc_pipeline.dart`（改调共享 `loadGridHistory / gridAsOf`，逻辑等价）；`packages/data/lib/data.dart`（导出）；`app/lib/src/pages/dashboard_page.dart`（`_DashData.baseline / baselineItems`、提示文案、详情弹窗「对比基准」与 `_gridDiffText`）；测试 `packages/data/test/adopt_decision_test.dart`、`app/test/decision_detail_page_test.dart`。

## DEC-027 复盘看板的「账户」= 投资人 × 券商（去标的代码）；账户筛选按 持有人 + 渠道 跨该账户全部标的；标的 / 账户下拉都有「全部」项

- 日期：2027-01-01
- 阶段：产品 / 体验（v1.0.4 人工试用反馈）
- 来源：用户「目前的账户我觉得是不对的，以复盘为例，账户是 投资人*券商*标的代码，我觉得没必要，主要是要去掉标的代码，否则就不叫账户了，难道不是一个操作人在一个券商处开的就是一个账户吗？」「下拉框还应该有选择『全部账户』的能力吧，否则我选择了一个账户来看就不能返回全部账户了」「标的 下拉框也是一样的，要能返回全部标的的能力啊」
- 需要决定什么：账户在界面上的定义与筛选口径；账本 `dim_accounts` 按 (holder, channel, code) 分主体存是否要改表；选了单账户后如何回到全部；切换标的时已选账户是否重置；「计算过程」Tab 是否按账户过滤。
- 为什么需要拍板：`dim_accounts` 是账本 L2/L3 的记账主体（一只标的在每个 (持有人, 渠道) 下各有一行），改表会牵动账本、重算与历史库迁移；界面上把「同一投资人在同一券商处」当成一个账户才符合直觉，且组合页「按账户」分布本来就是按 (holder, channel) 分组，两页需要一致。
- 备选方案：
  - A（采用）：不改表；复盘层把账户定义为 投资人 × 券商 —— `accountsOf` 改 `DISTINCT holder, channel`、标签去掉代码，账户值改为 JSON 账户 key（`reviewAccountKey / parseReviewAccountKey`，空/坏值 = 全部）；筛选走 `account_id IN (SELECT id FROM dim_accounts WHERE holder = ? AND channel = ?)`，覆盖持仓收益 / 售出与增量 / 投资效率（新增 account 参数）/ 两条趋势序列；计算过程宽表无账户维度，删掉 `accountId` 入参；两个下拉显式加「全部标的 / 全部账户」首项；账户列表不随标的联动（切换标的保留已选账户）。
  - B. 改 `dim_accounts` 去掉 code 列、账本改为按 (holder, channel) 记账：牵动 L2/L3、重算、旧库迁移，且账本需要按品种分别滚成本与持仓，改表得不偿失。
  - C. 不改数据层，只在界面上把三列拼出的标签裁掉代码显示：筛选仍按单行 `account_id`，选一个账户只看得到一只标的，与「一个账户下所有标的」语义不符。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/review/review_queries.dart`（`ReviewAccount` / `reviewAccountLabel` / `reviewAccountKey` / `parseReviewAccountKey` / `_addAccountFilter`、`accountsOf([code])`、`positionReview / sellIncrementReview / efficiencyReview / processRows / positionSeries / sellSeries` 参数与过滤）；`app/lib/src/pages/review_page.dart`（`_account` + `_kAll`、两个下拉显式「全部」项与 `Key('review-code-filter')` / `Key('review-account-filter')`、`_reload` 账户回落、导出范围标签）；测试 `packages/data/test/review_queries_test.dart`、`app/test/review_page_test.dart`；文档 `docs/07` §26.9、`docs/ux-review-v1.0.md` §14、`CHANGELOG.md`、`AGENTS.md`。

## DEC-028 复盘看板遵守「忽略的证券代码」：被忽略且未手动添加的代码从复盘全部视图隐藏（账本 / 组合页持仓不变）

- 日期：2027-01-01
- 阶段：产品 / 体验（v1.0.5 人工试用反馈）
- 来源：用户「为什么账户里会有一个『示例券商』，然后选择了之后显示的是 940018 这个证券？我不是在设置里明确将 940018 排除了吗？」
- 需要决定什么：复盘看板是否遵守忽略清单；被忽略的代码在复盘的「账户」下拉里怎么处理（独立账户整条消失还是账户保留）；共用账户里被忽略标的的账本行是否也隐藏；账本 / 组合页是否跟着删或隐藏；保存忽略清单后已打开的页面如何生效。
- 为什么需要拍板：940018 是已进账本的真实持仓（6 笔流水、约 3,315 份），忽略只作用于「取行情 / 算指标决策」一侧（`IgnoredCodesService` 头注释的语义边界）；复盘是网格复盘，被忽略的标的不取行情、没有指标与决策，留在复盘里只会出现无意义的空列（贵不贵 / 效率 / 计算过程全空），且用户明确认为「排除了就不该出现」。
- 备选方案：
  - A（采用）：数据层新增 `ReviewQueries.hiddenCodes()` = 忽略清单 − 手动添加，所有复盘查询（标的与账户下拉、持仓收益、售出与增量、投资效率、持仓与售出趋势、计算过程、价格与估值）统一追加 `code NOT IN (隐藏集合)`；只有被忽略代码的账户从下拉消失；共用账户保留但只隐藏被忽略标的的行；账本 L2/L3、组合页持仓与市值、历史数据都不动；`saveAutoSyncSettings` 在忽略清单变化时 `revision++` 让已打开页面立刻重取。
  - B. 只在复盘账户/标的下拉隐藏、表格数据不动：选「全部」时仍出现 940018 的行，用户仍会看到它。
  - C. 从 `dim_accounts` / 流水里删除被忽略代码：破坏真实持仓与账本恒等式，组合页市值与成本也会变，超出「排除取行情」的边界。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/review/review_queries.dart`（`hiddenCodes` / `_addHiddenFilter`、`reviewInstruments` / `accountsOf` / `positionReview` / `sellIncrementReview` / `efficiencyReview` / `positionSeries` / `sellSeries` / `processRows` / `marketReview`）；`app/lib/src/app_controller.dart`（`saveAutoSyncSettings` 忽略清单变化时 `revision++`）；测试 `packages/data/test/review_queries_test.dart`、`app/test/review_page_test.dart`；文档 `docs/07` §26.10、`docs/ux-review-v1.0.md` §15、`CHANGELOG.md`、`AGENTS.md`。
## DEC-029 「忽略的证券代码」= 导入交易流水时整行忽略、库里不留它的流水（不再只是「不取行情」）

- 日期：2027-01-01
- 阶段：产品 / 口径（v1.0.6 人工试用反馈，修订 DEC-019 / DEC-028）
- 来源：用户否决 DEC-028 的「被忽略代码仍是真实持仓、照常计入组合市值与成本」：「既然已经设置了刷新交易流水时将其忽略，那就是不应当计入，你应当按照导入时就不将其导入来处理，换句话说，数据库里就不应该有它，否则不叫做导入交易流水时忽略。」
- 需要决定什么：忽略清单作用在「导入入库」还是只作用在「取行情 / 算指标决策」；库里已有的忽略代码（历史上已入库）怎么处置；手工记账、手动添加追踪与它的边界；清理在什么时候触发。
- 为什么需要拍板：v1.0.5 及之前忽略清单只作用于取行情一侧（`notQuotedCodes` / 复盘层隐藏），940018 这类代码仍留在 `fact_trades`、`dim_accounts`、账本与组合市值里；根因是 Excel 自动同步分支没有按 `excludedCodes` 过滤（只有交割单解析器传了），所以「刷新交易流水时忽略」对 Excel 来源实际没生效。
- 备选方案：
  - A（采用）：忽略 = 导入交易流水时整行忽略、库里不留它的流水。① 所有交易流水入口（Excel 自动同步、交割单、列映射导入、历史迁移，统一走 `ImportService.importTrades`）在入库前按忽略清单过滤：命中行不写 `fact_trades`、不建 `dim_accounts`，计入 `ImportSummary.excludedByIgnore` 与导入摘要；② 新增 `IgnoredCodesService.purge`：删该代码的交易流水、账户维度、这些账户的持仓/账户日级账本、指标/阈值/决策、行情与复权因子/公司行为、待重算队列（保留 `dim_instruments` 品种目录、`tracked_instruments` 手动添加、历史建议版本）；③ 触发时机：保存设置新增忽略时（`TrackingService.applyIgnoredChange` 内调 `purge`）＋ 每次打开软件 / 换库时启动维护清一次残留；④ 手工记账 / 修改手工记录也不允许写进忽略清单的代码（提示先移出忽略清单）；⑤ 手动添加优先只保留在「追踪与取行情」：手动添加的代码照常取行情，但它的交易流水仍不导入；⑥ 清理后组合页 / 快照 / 复盘 / 决策 / 健康检查自然不再有它（`revision++` + `notifyListeners` 让 `IndexedStack` 里已打开的页面重取）。不改表结构（`schemaVersion` 仍 3），不重算其余账户（账本按账户独立，其余行有效）。
  - B（保留 v1.0.5）：只在复盘 / 决策 / 取行情侧隐藏，账本与组合页照旧计入：与用户「导入时就忽略 = 库里不应该有它」的口径相反，否决。
  - C（把被忽略代码从 Excel 源表删掉才准用）：把软件该做的过滤推给用户，不可接受。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（v1.0.6 已实现）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/calc/ignored_codes.dart`（`IgnoredPurgeResult`、`IgnoredCodesService.purge`）；`packages/data/lib/src/import_service.dart`（`importTrades(excludedCodes:)` 过滤 + `ImportSummary.excludedByIgnore`；`addManualTrade` / `updateManualTrade` 拒绝忽略代码）；`packages/data/lib/src/importers/trade_auto_sync.dart`（Excel / 交割单都传 `excludedCodes`、`excludedRows` 计入 Excel 命中行）；`packages/data/lib/src/calc/tracking_service.dart`（`applyIgnoredChange` 改调 `purge`，返回 `({needRecalc, purged})`）；`app/lib/src/app_controller.dart`（`lastIgnoredPurge` / `_purgeIgnoredOnStartup` / `startupMaintenance`、`saveAutoSyncSettings`、导入消息）；`app/lib/src/pages/data_page.dart`（输入框标签与说明、保存后 toast）；测试 `packages/data/test/ignored_codes_test.dart`（新）、`calc_scope_test.dart`、`trade_auto_sync_test.dart`、`app/test/trade_autosync_test.dart`；文档 `docs/07` §26.11、`docs/ux-review-v1.0.md` §16、`CHANGELOG.md`、`AGENTS.md`。
## DEC-030 `v0.9.2` 分类与目标：存 `app_meta` JSON、单一主赛道、目标合计 ≤100%、无目标不加健康项

- 日期：2027-01-02
- 阶段：设计（路线图 spec 立项）
- 来源：`docs/12` 第 4.2 / 7 节「v0.9.2 分类与目标」；`.kiro/specs/v0.9.2-classification-targets/`
- 需要决定什么：自定义赛道标签与目标占比存哪（改表 / 升 schemaVersion 还是 `app_meta` JSON）；一只是否允许多个主赛道；目标占比按什么基数、合计是否必须等于 100%；偏离容差默认值与健康项是否常驻。
- 为什么需要拍板：v1.1 已计划把 `schemaVersion` 3→4，多个 spec 并发占表结构会冲突；目标占比不封顶会出现「合计 120%」这类无意义配置；没有目标时若健康度固定多一行会改变 v0.9.1 基线。
- 备选方案：
  - A（采用）：`app_meta['portfolio.taxonomy']` JSON v1（tags / assignments / tolerancePp），不改 schema；每只标的最多一个主赛道；目标占比是占场内持仓总市值的百分比、非空目标合计 ≤100%；默认容差 `5.0pp`，按 1×/2× 容差三档判偏离；无任何目标时不追加健康项、不给综合分；初始候选只来自本地已绑定指数名（纯本地匹配，不发网络请求）。
  - B. 新建 `dim_tags` / `fact_tag_targets` 表并升 schemaVersion：结构更正规，但与 v1.1 迁移顺序强耦合，且自用场景只有几十行配置，收益不足以抵消迁移成本。
  - C. 存 JSON 但强制目标合计 = 100%：未配置的现金/其他仓位无法表达，组合调整到一半时无法保存。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（写入 `.kiro/specs/v0.9.2-classification-targets/{requirements,design,tasks}.md`，22 条验收标准 / 12 任务 / 3 Wave，任务 0/12，未改代码）。
- 状态：默认采用（待评估）
- 影响范围与修改点：未来实施落点为 `packages/data` 新增 `TaxonomyService` 与目标偏离判定、`PortfolioQueries` 的 `AllocationDimension.byTag` 与健康第 10 项 `targets`、`app` 组合页环形图 / 持仓表标签列与筛选 / `TaxonomyDialog`。要撤销时删除 `.kiro/specs/v0.9.2-classification-targets/` 并回退相关台账行。

## DEC-031 `v0.10` 现金与仓位：手工余额快照，只派生含现金总资产与仓位比例

- 日期：2027-01-02
- 阶段：设计（路线图 spec 立项）
- 来源：`docs/12` 第 8 节待拍板第 1 项；`.kiro/specs/v0.10-cash-position/`
- 需要决定什么：现金是否纳入、数据从哪来（手工余额 / 家庭资产数据.xlsx / 银行接口）、是否做现金流水账、现金参与哪些口径、入口放哪。
- 为什么需要拍板：用户此前明确「不相关表不管」且组合页以场内持仓为口径；若要算「总资产 / 仓位比例」，必须新增现金来源，但不应因此把场外资产或收益口径搅乱。
- 备选方案：
  - A（采用）：只做手工余额快照，存 `app_meta['portfolio.cash']` JSON v1（asOf + items[bank/moneyFund/cash/other]，名称 1–24 字不重名，条数 ≤50，日期 ≤今天，坏 JSON 回落且不覆盖）；snapshot 增可选 `cashBalance / totalAssets / positionRatio / cashRatio / cashAsOf / hasCash`，现金只用于显示含现金总资产与仓位比例，不进入 TWR、盈亏、归因、健康、决策、回测；未配置现金时页面与既有测试逐项保持现状；入口常驻组合页口径条（`cash-edit`）+ 「更多指标 ▾」两卡 + 过期提示，不新增导航；`CashDialog` + `AppController.loadCashSettings / saveCashSettings`。
  - B. 读取 `家庭资产数据.xlsx` 的「家庭资产」表：与「只读交易流水工作表，其它表不管」冲突，且表结构变化容易误报。
  - C. 做现金流水账 / 接银行或货币基金接口：自用场景维护成本高，记账本身不是网格盘后的日常动作。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（16 条验收标准 / 9 任务 / 3 Wave，任务 0/9，未改代码）。
- 状态：默认采用（待评估）
- 影响范围与修改点：未来实施落点为 `packages/data` 的 `PortfolioQueries` / 现金设置读写、`app` 组合页口径条与 `CashDialog`、`AppController`。要撤销时删除 `.kiro/specs/v0.10-cash-position/` 并回退台账行。

## DEC-032 `v0.10` 收益归因与月度报告：贡献法守恒归因 + 三类拆分 + 固定 Markdown / 5 sheet xlsx

- 日期：2027-01-02
- 阶段：设计（路线图 spec 立项）
- 来源：`docs/12` 第 6 节（`累计总收益 = 持仓总市值 + Σ amount`）与第 7 节；`.kiro/specs/v0.10-return-attribution/`
- 需要决定什么：归因用什么口径保证加减守恒；收益拆成哪几类、残差怎么命名；区间基准日与资金流事件窗口怎么定；月报包含什么、走什么导出；归因是否依赖 v0.9.2 分类标签；是否做基准对比 / Brinson / 定时推送。
- 为什么需要拍板：账本路径 `sell_profit` 只在事件日有值，不能直接当区间已实现收益；不同拆分若不守恒，用户会对不上组合页数字；分类标签尚未实施，归因入口不应被它阻塞。
- 备选方案：
  - A（采用）：守恒贡献法 `contribution = (endMV − startMV) + Σamount`，`periodPnl = 期末市值 − 期初市值 + 资金净流入`；三类拆分 `realized = Σ sell_profit`、`dividendNet = 现金红利 + 红利税`、`residual = contribution − realized − dividendNet`，残差明确展示为「浮动与费用差额（残差）」；区间基准日 = 严格早于 start 的最近持仓日，事件窗口 `(baseline, endDate]`；区间收益率复用 `PortfolioQueries.history` 的 TWR，不可算返回 null + 原因；归因分组按 type / indexName，不依赖分类标签；月报 = 同区间归因 + 操作明细 + 固定 Markdown + 5 sheet xlsx（概览 / 按标的 / 按类型 / 按指数 / 本月操作），走 `ExportService`；新页 `AttributionPage`（区间归因 + 月度报告两 Tab），入口在更多页 `more-attribution`；不做基准对比、Brinson、定时推送、买卖建议。
  - B. 直接累加 `sell_profit` 当区间已实现：与组合页「累计总收益」恒等式对不上，且只在事件日有值。
  - C. 先等 v0.9.2 分类标签再按赛道归因：阻塞归因上线，且按类型 / 指数已能回答「钱从哪来」。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（20 条验收标准 / 11 任务 / 3 Wave，任务 0/11，未改代码）。
- 状态：默认采用（待评估）
- 影响范围与修改点：未来实施落点为 `packages/data/lib/src/portfolio/attribution_queries.dart`（`AttributionQueries`）、导出服务月报 Markdown/xlsx、`app` 新页 `AttributionPage` 与更多页入口。要撤销时删除 `.kiro/specs/v0.10-return-attribution/` 并回退台账行。

## DEC-033 `v0.10` 决策执行复盘：不合成纪律分，只给达标率 / 有执行率 / 数量执行率与计数

- 日期：2027-01-02
- 阶段：设计（路线图 spec 立项）
- 来源：`docs/12` 第 7 节「决策-成交一致率」；`.kiro/specs/v0.10-decision-discipline/`
- 需要决定什么：是否给单一纪律分；决策动作如何拆（买入 / 建底仓 / 卖出 / 配股）；默认对比哪些动作、执行窗口多长；状态阈值；同一笔成交能否重复匹配；未到期（pending）与计划外交易怎么算。
- 为什么需要拍板：网格建议有调整项与全量项两种视角，只取一种会漏看；单一分数既不透明也会掩盖「方向做反」这类关键差异；不定义 pending，月末会把尚未到期的动作算成未执行。
- 备选方案：
  - A（采用）：不合成纪律分，只输出达标率 / 有执行率 / 数量执行率与计数；动作拆分买入侧 `buy_order_qty>0` 为 `buy`、否则 `build_base_flag && build_base_qty>0` 为 `buildBase`，卖出侧 `sell_order_qty>0` 为 `sell`，可同时两条；默认 scope `actionItems`（`adjust_flag || build_base_flag`），可选 `allWithQty`；执行窗口 = 决策日后连续 N 个交易日（默认 N=1，可 1–3）；`windowEnd > today` 或缺后续交易日为 `pending`，不计入分母；买卖匹配取 `ABS(qty)`，贪心每笔成交只消费一次；数量执行状态阈值 `0.8 / 1.2`（含端点），实际为 0 且方向相反判 `opposite`；计划外交易 = 区间内未被消费且交易日前 N 个交易日内无同代码动作覆盖的买卖 / 配股成交；新页 `DisciplinePage`，更多页入口 `more-discipline`。
  - B. 加权合成 0–100 纪律分：自用场景真正要看的是哪几笔没照做，一个总分既不透明也易误导。
  - C. 只统计调整项不含建底仓：会漏掉建底仓执行情况，而建底仓恰恰是三档价格对应的动作。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（18 条验收标准 / 9 任务 / 3 Wave，任务 0/9，未改代码）。
- 状态：默认采用（待评估）
- 影响范围与修改点：未来实施落点为 `packages/data/lib/src/portfolio/discipline_queries.dart`（`DisciplineQueries.report/month/availableMonths`）、`app` 新页 `DisciplinePage` 与更多页入口。要撤销时删除 `.kiro/specs/v0.10-decision-discipline/` 并回退台账行。

## DEC-034 `v0.10` 历史行情回补：按代码全窗口覆盖写 qfq，走势起点默认自动解析

- 日期：2027-01-02
- 阶段：设计（路线图 spec 立项）
- 来源：`docs/12` 第 7 节「历史清仓标的行情回补」；`.kiro/specs/v0.10-history-backfill/`
- 需要决定什么：哪些历史代码算缺失；怎么补（只补缺口还是整窗口覆盖）；失败与取消怎么处理；是否自动重算；组合走势起始日 `PortfolioRules.historyStart` 怎么跟随回补结果变化。
- 为什么需要拍板：前复权价格会随除权除息整体重算，只补缺口会与已有窗口不一致；`historyStart` 若写死 2022-01-04，回补后走势仍看不到更早历史；回补完成后自动触发全量计算耗时长，用户未必想立刻等。
- 备选方案：
  - A（采用）：候选 = `fact_position_daily.holding_qty>0` 经 `dim_accounts` 关联的历史代码，排除 `IgnoredCodesService.codes()`；覆盖判定 `coveredDays==0` 或（缺失 ≥5 天且缺失比 ≥20%）；按 `missingDays desc, firstHoldingDate asc, code asc` 排序；按代码全窗口 `kQuoteHistoryStart`（2019-05-01）→最新完整日串行覆盖写 qfq，复用现有源兜底 / qfq 全量管线（`HistoryBackfillService` + `MarketSyncHistoryFetcher`），代码边界可取消、失败隔离并 `redactErrorMessage`、可重试失败项、幂等，不自动运行计算，`needsRecalcCodes` 仅标当前追踪且有行情 / 复权变化者；`PortfolioRules.historyStart` 默认改为 `''`（自动），`PortfolioQueries.resolveHistoryStart()` 按与 `_history` 相同的 5% 缺失判据（`balance IS NULL && holding_qty>0` 占比 >5% 为坏日）取最后坏日之后最早 `mv>0` 日，无回补时示例仍解析为 `2022-01-04`，显式非空 `historyStart` 仍为硬下限；入口放数据管理页高级 / 维护区 `backfill-card`。
  - B. 只补缺失日期：与完整前复权窗口不一致，除权日后价格可能错位。
  - C. 回补完成自动全量重算：耗时数分钟且用户可能只是想先补数据，改为提示需重算代码、由用户手动触发。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（22 条验收标准 / 9 任务 / 3 Wave，任务 0/9，未改代码）。
- 状态：默认采用（待评估）
- 影响范围与修改点：未来实施落点为 `packages/data/lib/src/market/history_backfill.dart`（`HistoryBackfillService`）、`MarketSyncService.syncBackfillFull`、`PortfolioQueries.resolveHistoryStart()` 与 `PortfolioRules.historyStart` 默认值、数据管理页 `backfill-card`。要撤销时删除 `.kiro/specs/v0.10-history-backfill/` 并回退台账行。

## DEC-035 路线图剩余 spec：拆 `v0.10` 为四个独立 spec，连同既有 v1.1 与 v0.9.2 分批写三件套并提交

- 日期：2027-01-02
- 阶段：规划
- 来源：用户「请你撰写剩余所有的spec三件套，每完成一批三件套做一次提交」；`docs/12` 第 4.2 / 7 / 8 节；`.kiro/specs/`
- 需要决定什么：「剩余所有」覆盖哪些范围；v0.10 是一个大 spec 还是拆成多个；已存在但未跟踪的 `v1.1-valuation-autolink` 是否纳入；`docs/11` 里被标 Defer / Kill / Validate first 的畅想项是否补写；批次怎么提交。
- 为什么需要拍板：v0.10 含现金、归因、月报、决策执行、历史回补五个互不依赖的能力，塞进一个 spec 任务数与耦合面都过大；docs/11 的畅想项不在 docs/12 当前路线内，补写会越出「剩余路线」范围。
- 备选方案：
  - A（采用）：范围为 `docs/12` 路线图剩余项 —— 既有 `v1.1-valuation-autolink`（修格式后校验）、`v0.9.2-classification-targets`、`v0.10` 拆为 `v0.10-cash-position` / `v0.10-return-attribution` / `v0.10-decision-discipline` / `v0.10-history-backfill`，共 6 个 spec 三件套；每完成一个 spec 用 `check-spec.ps1` 校验 0 错误 0 警告 + 脱敏扫描后单独 git commit；最后同步决策记录、docs/12、README、CHANGELOG、docs/README、AGENTS。docs/11 的 Defer / Kill / Validate 类畅想不写三件套。
  - B. v0.10 只写一个大 spec：任务 50+、横跨数据层与四个新页，自动开发任务难以按整组交付。
  - C. 把 docs/11 全部畅想也写成 spec：篇幅大且其中多项已明确 Defer/Kill，会制造一批永远不会排期的文档负担。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（6 个 spec 三件套已全部写入并逐批提交；本轮只写文档与同步台账，未改业务代码）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`.kiro/specs/v1.1-valuation-autolink/`（格式修复）、`.kiro/specs/v0.9.2-classification-targets/`、`.kiro/specs/v0.10-{cash-position,return-attribution,decision-discipline,history-backfill}/`；台账 `docs/decision-log.md`、`docs/12`、`README.md`、`CHANGELOG.md`、`docs/README.md`、`AGENTS.md`。要撤销某 spec 时删除对应目录并回退台账行。
## DEC-036 低估比例新口径 `V_auto`（PE/PB 分位为主、股息率分位预留、缺失归一）与 `compat/legacy` 保留

- 日期：2027-01-02
- 阶段：口径
- 来源：`.kiro/specs/v1.1-valuation-autolink/design.md` §2、§4.2、§4.3、§5.1；需求 4、5（`requirements.md` AC 4.3 / 5.1 / 5.2 / 5.3 / 5.4）
- 需要决定什么：旧低估比例 V 由「PE/PB 百分位 + ROE/30% + 景气度/100」等权合成，ROE 是绝对水平不是历史分位、跨行业不可比且缺值多；自动估值源（蛋卷）提供 PE/PB 历史分位与股息率，新口径怎么合成、旧口径是否保留、U 与阈值公式改不改。
- 为什么需要拍板：V 直接进 U 与买卖量；换口径会改变历史决策对比，必须保留 PBIX 对拍原口径与可回退开关。
- 备选方案：
  - A（采用）：新增 `computeAutoLowRate(pePct, pbPct, divPct, pbPrimary)` —— 得分 `1−pePct` / `1−pbPct` / `divPct`，权重非金融 `0.45 / 0.35 / 0.20`、PB 主导（金融/周期，`isPbPrimaryIndex`）`0.15 / 0.65 / 0.20`；有效值 = 非 null、有限且在 `[0,1]`；缺失项分子分母同剔并自动归一（`divPct=null` 时精确为 `0.5625/0.4375` 与 `0.1875/0.8125`），全无效返回 null；由 `resolveValuationLowRate(mode, algo, ...)` 统一收口 —— `compat` 或 `legacy` 恒走旧公式 `lowRate ?? computeUndervalueRatio`，`v2 + auto_v2` 有有效分位优先 `V_auto`，否则回退旧值。`ThresholdEngine` 签名、`includePriceLowRatio` 与止盈/止损/减仓/建底仓公式零改动。
  - B. 只换 V 来源不改权重：旧公式的 ROE 绝对水平问题仍在，且分位与绝对水平不同量纲无法简单加权。
  - C. 直接改公式不留下旧口径：PBIX `compat` 对拍与历史建议复现立刻失败，不可接受。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。`core_calc` 新增 `valuation_percentile.dart`（`rollingPercentileRank` 只取 `date <= asOf`、10 年窗口、`minYears=3` 且样本 ≥120、`count(v<=x)/N` 夹 [0,1]、PE/PB ≤0 与截面剔除、闰日安全）与 `valuation_algo.dart`（`ValuationAlgo { legacy, autoV2 }`，存储 `legacy` / `auto_v2`，`resolveValuationLowRate`）；`thresholds.dart` 增 `ValuationRecord.pePct/pbPct/divPct` 与 `computeAutoLowRate` / `isPbPrimaryIndex`；`data` 层 `CalcPipeline._loadValuations`、`backtest_service.dart`、`portfolio_queries.dart`（`mode=v2` + 当前 algo）三处统一调 `resolveValuationLowRate`，代理估值键 `effectiveValuationKey` 一对多分发不重复写行。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/core_calc/lib/src/{thresholds,valuation_percentile,valuation_algo}.dart`；`packages/data/lib/src/calc/calc_pipeline.dart`、`backtest/backtest_service.dart`、`portfolio/portfolio_queries.dart`；`docs/05` 第 9 节；开关 `app_meta['valuation.algo_version']`。回退：切 `legacy` 即回旧口径；删除新文件与三处接入即回退（表列可保留）。

## DEC-037 股息率分位在无长历史序列时写 null，不以当日股息率绝对值冒充

- 日期：2027-01-02
- 阶段：口径
- 来源：`.kiro/specs/v1.1-valuation-autolink/design.md` §4.1、§4.2；需求 4.2 / 4.3
- 需要决定什么：蛋卷列表提供当日股息率绝对值，但不提供股息率历史序列；`div_pct` 列怎么处理。
- 为什么需要拍板：当日股息率是百分比水平、不是 0–1 分位；与 `pePct/pbPct` 同量纲混合才成立，用绝对值会造成量纲错乱。
- 备选方案：
  - A（采用）：首版 `div_pct` 恒写 null（`AutoValuationService` 历史周频与最新截面都不填），`computeAutoLowRate` 按缺失归一 —— 实际退化为 PE/PB 两项分位按 `0.45:0.35`（金融 `0.15:0.65`）归一；等蛋卷未来提供可验证的长历史再启用。
  - B. 用当日股息率绝对值折成 `divPct = min(dividendYield/10, 1)`：量纲不一致、阈值 10% 无依据，会系统性抬高 V。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（`AutoValuationService` 写 `divPct=null`；`valuation_auto_test` 有 `divPct=null` 精确归一断言）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/valuation/auto_valuation_service.dart`、`packages/core_calc/lib/src/thresholds.dart`（`computeAutoLowRate` 缺失归一）。回退：若未来启用股息率分位，只需由 provider 给出有效 `divPct`（0–1）即可，无需改公式。

## DEC-038 指数自动关联按证据分级：F10 跟踪标的与行业映射可 `high` 自动落库，复合基准与相关性只 `medium`，CKBL 不自动改、手工加锁

- 日期：2027-01-02
- 阶段：设计
- 来源：`.kiro/specs/v1.1-valuation-autolink/design.md` §3.2、§3.5、§3.6；需求 1、2、3
- 需要决定什么：自动关联的证据强度如何分级、哪一级能自动写库、手工绑定的保护与参考比例（CKBL）是否自动改。
- 为什么需要拍板：错误绑定会让 V / 指数分位 / 价格位置整条链路算错；用户手工绑定过的不允许被后台任务覆盖。
- 备选方案：
  - A（采用）：`AutoIndexLinkService.evaluateFor` 决策树 —— 基金 F10「跟踪标的」解析成功 `high`（`f10_benchmark`）；股票行业名走 `kDefaultIndustryIndexMap` 精确映射 `high`（`industry_map`）；未命中映射则查东财行业板块名精确匹配，唯一 `high`（`industry_bk`）/ 多个 `low`；本地 `suggestLinkFor` 名称精确匹配且过 30 日 ≥5 条行情闸口 `high`（`name_match`）；复合基准只拆权重大于等于 60% 的最大权益段 `medium`；相关性兜底 `r≥0.75` 且领先第二名 ≥0.05 才 `medium`，否则 `low`。**只有 `high` 自动落库**（批量弹窗在线评估后默认也只勾 high）；`automatic: true` 保存写实际来源、`index_link_locked=false`、**不碰 `refRatio`**；手工保存写 `manual` + `index_link_locked=true`，自动任务跳过锁定行与手工来源行；提供「解除锁定并恢复自动关联」。跳过规则：指数本身、手工锁、已绑定且未开重评。
  - B. 相关性 ≥0.75 自动落库：相关不等于同一指数（宽基/行业高度联动），误绑风险高，须人工确认。
  - C. 自动任务也覆盖手工绑定：不给用户最终决定权，容易产生「我改了又被改回去」。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行。`packages/data/lib/src/calc/auto_index_link_service.dart`（决策树、候选池、行情闸口）、`link_providers.dart`（`parseFundProfileHtml`、`parseBenchmarkCandidates`、`TiantianFundProfileProvider`）、`instrument_catalog.dart`（`batchUpdateIndexLinks(automatic:, includeUnlockedReevaluate:)`、`updateIndexLink(markManual:)`、`unlockIndexLinks`）；`app` 层 `IndexLinkBatchDialog`（在线自动评估按钮、进度 `i/N`、取消零写库、来源中文 Chip）、`IndexLinkDialog`（来源与锁定标识、解除锁定）、`AppController._autoLinkAfterAdd`（新标的仅 high 落库，其余静默写脱敏日志）。schemaVersion 3→4：`dim_instruments` 增 `index_link_source` / `index_link_locked`，`fact_valuations` 增 `pe_pct` / `pb_pct` / `div_pct`。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/calc/{auto_index_link_service,link_providers,instrument_catalog}.dart`、`tables/tables.dart`、`database.dart` + `database.g.dart`、`market/eastmoney_provider.dart`（f127 / 行业板块）；`app/lib/src/widgets/{index_link_batch_dialog,index_link_dialog}.dart`、`pages/data_page.dart`、`app_controller.dart`。回退：清 `dim_instruments.index_link_source/index_link_locked` 与自动写入行即可；表列保留无害。

## DEC-039 `BK` 板块指数只走东财行情源、不进腾讯备源；功能占用 `v1.1-valuation-autolink` 编号

- 日期：2027-01-02
- 阶段：技术
- 来源：`.kiro/specs/v1.1-valuation-autolink/design.md` §3.1、§6、§9；需求 1.3 / 2.1 / 2.2
- 需要决定什么：东财 `BKxxxx` 行业板块指数的行情分页与代码体系问题，备源腾讯不认 `BK`；以及这一波功能占用的 spec 编号。
- 为什么需要拍板：`BK` 指数如果进腾讯源会失败轮换并把健康度 / 同步结果污染；编号占用涉及路线图排期。
- 备选方案：
  - A（采用）：`EastMoneyProvider.secId` 对 `BK` 前缀固定 `90.BKxxxx`（放在其它前缀规则之前）；`FallbackMarketDataProvider.fetchIndexBars` 遇 `BK` 固定走东财、不轮换腾讯源；`BK` 写入 `dim_indices`（`investType='指数'`）后可进 `indexCandidates()` 并同步日 K（`beg/end` 带全）。编号用 `v1.1-valuation-autolink`，不占用已预留的 `v0.9.2`（分类与目标）。
  - B. 让腾讯源也支持 `BK`：无公开接口，做不到；放弃 `BK` 自动关联只保留行业映射表，覆盖行业变少。
- 我的建议（默认执行）：A。
- 当前决定：默认按建议执行（`fallback` 中 `BK` 分支单测；行业板块自动关联只在必要且 `high` 时落库，与 DEC-038 一致）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`packages/data/lib/src/market/eastmoney_provider.dart`、`market/market_fallback.dart`；`docs/decision-log.md` 编号。回退：若去掉 `BK` 板块路径，只需删 `AutoLinkSource.industryBk` 分支，行业映射（`industry_map`）不受影响。

## DEC-040 界面全量重设计采用 A「安静桌面 Quiet Desk」：主色 `#4475A7`、涨 `#B4541F`、预警 `#9C2B4E`

- 日期：2027-01-02
- 阶段：设计
- 来源：`docs/design/2027-01-02-direction.md`、`docs/design/v1.2-design-system.md`；需求 1、2
- 需要决定什么：视觉改造的方向——保留原种子色 `0xFF1F5F8B` 做 token 收敛（小修小补），还是推翻重做壳与语义色体系。
- 为什么需要拍板：用户 2027-01-02 明确「不惜大改、要极致界面」；但 `#1F5F8B` 已被从 `ColorScheme.fromSeed` 推导的全套 M3 色引用，改主色牵动所有表面色阶与 6 条 hex 断言。
- 备选方案：
  - A（采用）：**安静桌面**——主色蓝灰 `#4475A7`、页底 `#F6F7F9`/卡面 `#FFFFFF`、涨/正收益用赭石 `#B4541F`、跌/负收益用苔绿 `#2E7D4F`、预警用绛紫 `#9C2B4E`、留意 `#8A5A00`、良好 `#1F6B45`；首屏从 460px 收到约 320px；字号 6 档（30/20/15/14/12/11）、圆角 3 档、间距 4 基线 6 档。
  - B. **深盘终端**——深色单主题、等宽 Consolas、涨 `#F2645A`/跌 `#43B37C`；代价是逐屏核暗底对比度 + 改 6 条 hex 断言，且白天长时间看屏疲劳无依据。
  - C. 保留 `#1F5F8B` 只做 token 收敛：用户已否定的「小修小补」。
- 我的建议（默认执行）：A。
- 当前决定：A。视觉稿见 Ardot <https://ardot.tencent.com/file/764588482904985>（8 版面）；`docs/ux-guidelines.md` 随本 spec 补齐（此前被引用 4 次但从未创建）。
- 状态：默认采用（待确认 Q1–Q3 后定稿）
- 影响范围与修改点：`app/lib/src/trade_colors.dart`、`app/lib/main.dart`（3 处 `ThemeData` 收口为 1 个 `appTheme()`）、新增 `app/lib/src/theme/`、`portfolio_page.dart` 首屏段、`review_page.dart` 补页标题；`app/test/trade_colors_test.dart:51-56` 6 条 hex 断言按新值更新。回退：恢复旧 6 个 hex 与旧 `fromSeed` 即可，壳与排版改动不影响数据层。

## DEC-041 `v0.10-cash-position` AC 3.1 的「组合页首屏与现状逐项一致」改为「信息项一致」

- 日期：2027-01-02
- 阶段：设计
- 来源：`docs/design/v1.2-design-system.md` §6；`.kiro/specs/v0.10-cash-position/requirements.md` AC 3.1
- 需要决定什么：现金仓位功能尚未实施（0/9），其 AC 3.1 要求「未配置现金时首屏与现状逐项一致」；本方案要重做首屏，两者字面冲突。
- 为什么需要拍板：若不澄清，v0.10 实施时会拿旧版式当回归基线，或反之 v1.2 改版后 v0.10 的测试无从比对。
- 备选方案：
  - A（采用）：AC 3.1 措辞改为「**信息项一致**」——结论句、口径条、4 张主数字卡、更多指标展开区、资产分布、走势、健康度、持仓明细都在，版式与配色按 v1.2 设计系统；现金入口「录入现金与仓位」仍按 AC 放在口径条旁。
  - B. 维持「逐项一致」字面：v1.2 不得改首屏，等于本方案落空。
  - C. v0.10 先做、v1.2 后做并改其测试：顺序可行但 v0.10 的首屏实现会被 v1.2 再改一遍，返工。
- 我的建议（默认执行）：A。
- 当前决定：A（v0.10 requirements.md AC 3.1 在 v1.2 实施前同步改措辞）。
- 状态：默认采用（待评估）
- 影响范围与修改点：`.kiro/specs/v0.10-cash-position/requirements.md` AC 3.1 措辞；无代码改动。

## DEC-042 视觉体系仍不用 `ThemeExtension`，颜色走 `ThemeData.colorScheme` 扩展 + `UiScope`

- 日期：2027-01-02
- 阶段：技术
- 来源：`docs/design/v1.2-design-system.md` §6；`docs/decision-log.md` DEC-012
- 需要决定什么：重设计要引入语义色 token 与字号层级，是否改用 `ThemeExtension` 承载。
- 为什么需要拍板：DEC-012 曾以「避免 IndexedStack 重建」为由明确不用 `ThemeExtension`；若本方案用 `ThemeExtension` 会推翻该决策并可能引起整页重建。
- 备选方案：
  - A（采用）：继续不用 `ThemeExtension`——token 常量放 `app/lib/src/theme/tokens.dart`，主题在 `appTheme(Brightness)` 一处构造，`UiScope + AnimatedBuilder` 注入方式不变。
  - B. 改用 `ThemeExtension` 承载业务 token：与 DEC-012 冲突，且需验证 `IndexedStack` 子页是否重建。
- 我的建议（默认执行）：A。
- 当前决定：A。
- 状态：默认采用（待评估）
- 影响范围与修改点：`app/lib/src/theme/`（新增）、`app/lib/main.dart`；`UiScope`/`UiSettings` 不动。

## DEC-043 V0 竞品研究落盘；Ardot 不可用时走降级静态稿路径

- 日期：2027-01-02
- 阶段：设计
- 来源：`docs/design/competitor-ui-research.md`、`docs/design/prototypes/`、`docs/design/SCREEN_SPEC.md`；`references/ardot-design-workflow.md` §4
- 需要决定什么：专家团流程要求「V0 竞品研究（必做）→ 才能 V1 方向卡 / V3 设计图」，且本环境 Ardot 连接器不可用；是等连接器恢复、还是走降级路径把 V3 补上。
- 为什么需要拍板：没有 V0 就没有「超越点 / 差异化」的依据；没有 V3 就只剩文字描述，无法评审结构。
- 备选方案：
  - A（采用）：**先落 V0**（5 家直接竞品 + 3 家隐性替代，全部标「是否实测=否」，推断处 `[assumption]` 并给验证方式，**不编造截图 / 评分 / 用户数字**）；**Ardot 不可用 → 走强制降级**：4 组 HTML+PNG 静态稿（1440×900，token 全用 v1.2 色值）+ `SCREEN_SPEC.md`，交付**显著标注**「Ardot 连接器不可用，本图为降级静态稿；连接器恢复后应回到 Ardot 补画正式设计稿」。
  - B. 等 Ardot 恢复再出 V3：无静态稿、无逐屏规格，V4 无从评；且违反「V0 必做」。
  - C. 用 ASCII 线框代替 V3：流程明令禁止。
- 我的建议（默认执行）：A。
- 当前决定：A。连接器恢复后：回 Ardot 补画正式稿 → 替换 `SCREEN_SPEC.md` §0 替代链接 → 重跑 V4（保留本次初查为「降级稿版」记录）。
- 状态：默认采用（待评估）
- 影响范围与修改点：新增 `docs/design/competitor-ui-research.md`、`docs/design/prototypes/*`（8 文件）、`docs/design/SCREEN_SPEC.md`；`docs/design/2027-01-02-direction.md` 追加 §7；`docs/design/v1.2-design-system.md` 补文首指引与 §8。无代码改动。

## DEC-044 新增 `docs/design/SCREEN_SPEC.md` 作为逐屏规格

- 日期：2027-01-02
- 阶段：设计
- 来源：`references/screen-design-spec-template.md`；`docs/design/SCREEN_SPEC.md`
- 需要决定什么：`v1.2-design-system.md` 已有 token / 组件 / 线框，是否还需要逐屏规格、放哪。
- 为什么需要拍板：实现与验收对「状态矩阵 / 文案 / 可测验收 / 对比度实测」各自理解；`docs/` 下还没有 `SCREEN_SPEC` 惯例。
- 备选方案：
  - A（采用）：新增 `docs/design/SCREEN_SPEC.md`（组合页 v1.2-r1，模板 11 节 + 状态矩阵 11 行 + 对比度实测表 + 交接清单），`v1.2-design-system.md` 仍是设计系统不合并。
  - B. 把逐屏内容塞进 `v1.2-design-system.md`：单文件过长且职责混。
  - C. 只写 `docs/ux-guidelines.md`：那是通则，不是逐屏规格。
- 我的建议（默认执行）：A。
- 当前决定：A。对比度表用纯 Python WCAG 公式对 `tokens.dart` 实测（发现 UI-01 两条 <4.5，已记入 `review-v1.2.md`）。
- 状态：默认采用（待评估）
- 影响范围与修改点：新增 `docs/design/SCREEN_SPEC.md`；`docs/design/v1.2-design-system.md` 文首加指引；无代码改动。

## DEC-045 新建 `v1.2-design-closure` spec 承接 V0→V4 闭环与热修

- 日期：2027-01-02
- 阶段：规划
- 来源：`.kiro/specs/v1.2-design-closure/{requirements,design,tasks}.md`、`docs/design/review-v1.2.md`
- 需要决定什么：本轮「竞品分析 + 更新界面设计方案 + spec 三件套」里的 spec 三件套是**更新 `v1.2-visual-system`** 还是**新建一个**。
- 为什么需要拍板：`v1.2-visual-system` 31 AC / 18 任务已全部 `[x]`；重开或改动它有回退已完成任务的风险，且新需求（V0 / V4 / 降级稿）与「外观重设计」不是同一件事。
- 备选方案：
  - A（采用）：**新建 `.kiro/specs/v1.2-design-closure/`**（7 项任务：Wave 0–3 文档 4/4 完成、Wave 4 三条热修待做）；`v1.2-visual-system` 保持 31 AC / 18 任务原样。
  - B. 在 `v1.2-visual-system` 上追加需求 9–12：会把它从 18/18 变成未完成，`check_spec.py` 的「全部任务已勾选」结论丢失，历史交付被改。
  - C. 不建 spec，只更新文档：违反用户「创建或更新相应 SPEC 三件套」的要求。
- 我的建议（默认执行）：A。
- 当前决定：A。`check_spec.py` 对 `v1.2-design-closure` 校验通过（23 条验收标准 / 15 个任务：已完成 11 / 未完成 4）。
- 状态：默认采用（待评估）
- 影响范围与修改点：新增 `.kiro/specs/v1.2-design-closure/` 三文件；`docs/decision-log.md`、`docs/handoff/`、`docs/README.md`、`AGENTS.md`、`CHANGELOG.md`、`.kiro/steering/structure.md`、`README.md` 同步。无代码改动。

## DEC-046 V4 评审出的 3 条 P1 是否本轮一并改代码

- 日期：2027-01-02
- 阶段：设计 / 技术
- 来源：`docs/design/review-v1.2.md`（UI-01 / UI-02 / UI-04）、`docs/design/SCREEN_SPEC.md` §9
- 需要决定什么：评审发现 3 条可在 v1.2 范围内热修的 P1（买卖 chip 对比度 4.37/4.44、`circular(10)` 残余 8 处、减少动效未接线），本轮要不要顺手改掉。
- 为什么需要拍板：用户本轮明确要的是「竞品分析 + 更新界面设计方案 + spec 三件套」，未要求改代码；擅自改代码会扩大本轮范围并触碰「每完成一批提交一次」的节奏。
- 备选方案：
  - A（采用）：**本轮只交文档与 spec**；三条 P1 登记为 `v1.2-design-closure` Wave 4 待做，并给出可执行改法（含色值方案与验证断言）；暗色（UI-06）转 v1.3。复验结论保持「初查不通过」并附复验计划。
  - B. 本轮直接修三条并复验转绿：能更快通过，但超出用户本轮请求，且要改 `app/lib` 与测试。
  - C. 只登记不安排：会失去追溯。
- 我的建议（默认执行）：A；若用户同意，下一条消息即可做 Wave 4（4.1–4.4）。
- 当前决定：A。
- 状态：默认采用（待评估）
- 影响范围与修改点：`docs/design/review-v1.2.md` §4「复验 1（计划）」行；`.kiro/specs/v1.2-design-closure/tasks.md` Wave 4 保持未 `[x]`。无代码改动。


## DEC-047 Wave 4 热修按 V4 评审改法执行并重跑复验（用户拍板）

- 日期：2027-01-02
- 阶段：实现 / 复验
- 来源：`docs/design/review-v1.2.md`（UI-01 / UI-02 / UI-04）、`.kiro/specs/v1.2-design-closure/tasks.md` Wave 4、用户指令「先做 Wave 4.1–4.3 热修，做完再重跑 V4」
- 需要决定什么：三条 P1 的具体改法（UI-01 选方案 A 还是 B；UI-02 哪些归 `md` 哪些归 `pill`；UI-04 接到哪一层）。
- 为什么需要记一笔：改动触碰 `trade_colors.dart`（所有人可见的涨跌色）与 7 个页面的圆角 / 间距，虽不改口径，但需可回溯。
- 备选方案与取舍：
  - **UI-01**：A（采用）`TradeColors` 新增 `upOnSoft #A34A18`（on `#FBEEE6` = 5.20）、`downOnSoft #276B44`（on `#E9F3EC` = 5.65），`brief_page._kindChip` 用它们作前景；`intl` 方案同步对调。B（白底 + 原色 4.97/5.05）放弃：会丢掉 chip 的 soft 语义底色。
  - **UI-02**：面板 → `V2Radius.md`（`dashboard_page` 两处、`portfolio_page`、`review_page`、`ui_error`、`freshness_bar`）；胶囊 → `V2Radius.pill`（`brief_page._kindChip`、`index_link_batch_dialog` 的置信 chip）；`ErrorPanel` padding `EdgeInsets.all(14)` → `V2Space.md`（12）。
  - **UI-04**：`MediaQuery.maybeDisableAnimationsOf(context)` 读在 `TrackSpinner` / `TrackProgress` 内（两处是 app 里仅有的 `CircularProgressIndicator`/`LinearProgressIndicator`，有源码守卫测试）；减少动效时 `TrackSpinner` 输出同尺寸 / 同色 / 同描边的静态圆环，`TrackProgress` 的不确定项改为 0.2 静态填充，有值项不变。放弃另建一套「静态骨架」：现状没有 shimmer。
- 我的建议（默认执行）：A + 上述归类 + 在 `track_loading.dart` 内接线。
- 当前决定：执行。
- 状态：用户拍板·已执行
- 用户反馈：「先做 Wave 4.1–4.3 热修，做完再重跑 V4」。
- 影响范围与修改点：`app/lib/src/trade_colors.dart`、`app/lib/src/pages/brief_page.dart`、`app/lib/src/pages/dashboard_page.dart`、`app/lib/src/pages/portfolio_page.dart`、`app/lib/src/pages/review_page.dart`、`app/lib/src/ui_error.dart`、`app/lib/src/widgets/freshness_bar.dart`、`app/lib/src/widgets/index_link_batch_dialog.dart`、`app/lib/src/widgets/loading/track_loading.dart`；测试 `app/test/trade_colors_test.dart`（+2 测）、`app/test/track_loading_test.dart`（新增 4 测）。文档：`docs/design/review-v1.2.md` §3 / §4、`docs/design/SCREEN_SPEC.md` §9 / §10 / §11、`.kiro/specs/v1.2-design-closure/{requirements,design,tasks}.md`、`docs/handoff/DECISIONS.md`（D-06）。`packages/` 零改动、`Key` 零改名、无新增依赖。
- 验证：`flutter analyze` 0 issue；`flutter test` **158 passed**（155 → 158）；`grep -rn "circular(10)" app/lib` 0 命中；对比度复算 `5.20 / 5.65`。


## DEC-048 立 `v1.3-dark-and-polish` spec 承接暗色与收尾（用户拍板）

- 日期：2027-01-02
- 阶段：设计 / 规划
- 来源：`docs/design/review-v1.2.md` §3（UI-06 / UI-03 / UI-07）、`docs/handoff/DECISIONS.md` D-07、用户指令「可以，按 D-07 把 v1.3 立成新的 spec 三件套」
- 需要决定什么：`v1.2-design-closure` 已 15/15 之后，`UI-06`（暗色）、`UI-03`（筛选 chip 高度）、`UI-07`（`ErrorPanel` liveRegion）与未做的窄屏 / 真实显示器走查——怎么承接。
- 为什么需要拍板：三个都是「界面体验」上的未闭环项；若不立 spec 会散落在对话里；若并进已完成的 v1.2 spec 会把 15/15 变成未完成。
- 备选方案：
  - A（采用）：另立 `.kiro/specs/v1.3-dark-and-polish/`（需求 1–7 / 23 条 AC；4 Wave / 12 任务；带 `Task Dependency Graph`）。
  - B：追加到 `v1.2-design-closure` 的需求 8–10——破坏「全部任务已勾选」结论。
  - C：只做暗色、不做 P2——`UI-03/07` 继续挂着。
- 我的建议（默认执行）：A。
- 当前决定：A。`check_spec.py .kiro --spec v1.3-dark-and-polish` → **校验通过**（23 条验收标准 / 12 个任务：已完成 0 / 未完成 12）。
- 状态：用户拍板·已执行（Wave 1–4 完成，12/12 任务已勾，2027-01-02 定时开发）
- 用户反馈：「可以，按 D-07 把 v1.3 立成新的 spec 三件套」。
- 影响范围与修改点：新增 `.kiro/specs/v1.3-dark-and-polish/{requirements,design,tasks}.md`；`docs/decision-log.md`（本条 + 索引）；`docs/handoff/DECISIONS.md` D-07 转「已立 spec（待实施）」；`README.md` 里程碑表加 v1.3 行；`AGENTS.md` / `CHANGELOG.md` / `.kiro/steering/structure.md` 同步。**无 `app/` / `packages/` 代码改动**（Wave 1–4 待实施）。
- 关键设计事实（写入 spec）：暗色不是「接一行」——全站 24 处 `V2Colors.*` 直接引用、22 处 `StatusColors.*` 是常量（暗色下实测 2.26–2.88:1 ≪4.5）、`TradeColors._red` on 暗底 = 3.33:1；v1.3 需 `V2DarkColors` + `StatusColors` 暗色变体 + `TradeColors` 按 brightness 解析 + `appTheme` 全部分支到 `cs.*` + `chipTheme` ≥28 + `Semantics(liveRegion)`。

### 实施补记（2027-01-02 定时开发，Wave 1–4）

- 结果：`v1.3-dark-and-polish` 12/12 任务完成；`flutter analyze` 0 issue、`flutter test` **192 passed**、`flutter build windows --release` 成功；提交 `5b46ab1`（Wave 1–3 代码）已推送。
- 实现偏差（与 design.md 的差异，均不改变需求口径）：
  1. `StatusColors.of(context)` / `StatusPalette` / `BuildContext.statusColors` 放在 `app/lib/src/trade_colors.dart`（与原 `StatusColors` 同文件、同权威源），未新建 `theme/status_colors.dart`；`trade_colors.dart` 为此引入 `theme/tokens.dart` 导入。
  2. `UI-03` 选 `chipTheme.padding` 垂直 `V2Space.sm`(8)（实测高 27.4→≥28）；未改各 chip 调用点，故既有 Key 零改动。`ChipThemeData` 无 `materialTapTargetSize` 参数（该字段不在 `ChipThemeData` 上，已省去）。
  3. `review_page` 的 `chartSeries4`（MA84）暗色分支取 `#C792EA`（浅色保持 `V2Colors.chartSeries4`），作为 `V2Colors.` 守卫的唯一白名单。
  4. `StatTone.info` / 状态 chip 暗色底统一取 `V2DarkColors.surfaceAlt`（含 `upBg/downBg` 暗色组同用 `surfaceAlt`），不另设暗色 soft 底——已在 `DARK_MODE.md` 对比度表实测 ≥4.5。
  5. 浅色基线保持逐字节不变：新增 `_lightScheme()` 的 `secondaryContainer/onSecondaryContainer/errorContainer` 取 `V2Colors` 既有常量（`errorContainer` 用 `V2Colors.warn` 以避开语义色字面量守卫）。
- 未验证项：真实显示器 1440×900 浅/暗 6 页人工点检、窄屏（<1000）视觉走查、Ardot 暗色正式稿（D-08）——见 `docs/handoff/2027-01-02-v1.3-dark.md` §4。
- 文档：`docs/design/DARK_MODE.md`、`docs/handoff/2027-01-02-v1.3-dark.md`、`review-v1.2.md` §3 回填、`README.md` / `CHANGELOG.md` / `AGENTS.md` / `.kiro/steering/structure.md` / `docs/README.md`。
