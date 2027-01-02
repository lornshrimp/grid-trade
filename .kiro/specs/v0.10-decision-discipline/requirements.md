# v0.10 决策-成交一致率与纪律复盘（decision-discipline）— 需求（requirements）

> 定位：对照「软件在某交易日盘后给出的买卖/建底仓建议」与「之后实际发生的成交」，透明地呈现执行一致率、偏差类型与计划外交易；只做复盘事实，不打不可解释的综合分、不构成新的买卖建议。状态：**已立项，待实施（三件套齐备，任务 0/9）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit`、`v1.0-ux-craft` 已交付；决策数据已在 `fact_decision_daily`（M2/M3 计算管线）落库，交易日历在 `dim_calendar`，成交在 `fact_trades`。本 spec **不改表结构、不新增依赖、不改任何计算口径**，不依赖 `v0.9.2` / `v0.10-cash-position` / `v0.10-return-attribution` / `v1.1` 的实施顺序。
> 定位依据：自用为最高准则（`.kiro/steering/product.md`）；`docs/12` 第 4.2 节把「决策-成交一致率 / 纪律评分」列为 P2 候选。本 spec 采用「**可复核的分类计数 + 一致率/数量执行率，不合成纪律分**」方案，记入 `docs/decision-log.md`。
> 脱敏约束：本文与同目录文档中的代码、名称、数量、金额均为公开代码或合成示例，不含真实流水、持仓金额、账号、姓名或本机绝对路径。

## 背景与问题

1. **建议与实际执行之间没有对照**：决策页每天给出「买入量 / 卖出量 / 建底仓」建议并落库到 `fact_decision_daily`，实际成交在 `fact_trades`；目前没有任何地方能回答「软件昨天说建底仓/卖出，我到底做了没有、做了多少、有没有反向或计划外操作」。
2. **「一致率 / 纪律评分」容易变成黑箱**：把「执行了多少、超没超、有没有漏」揉成一个 0–100 分既不可复核也会误导；本 spec 只给出定义清楚的计数与比率（达标、部分、超额、未执行、反向、待执行、计划外），并在页面写明每个指标公式。
3. **撮合语义要贴合真实使用**：决策是**盘后**用当日数据算出的，最早只能在**下一个交易日**执行；如果下一个交易日还没到，这条决策应算「待执行」而不是「未执行」；建议可能同时给买、卖两侧（网格双向挂单），应按方向分别对照。
4. **边界**：只读 `fact_decision_daily` / `fact_trades` / `dim_calendar` / `dim_instruments`，不改计算与决策；不输出「你应该买/卖」；忽略清单/追踪范围变化导致的决策行缺失按现状数据如实呈现。

## 需求 1：决策动作抽取、执行窗口与成交匹配

**用户故事**：我想让软件按统一的、能讲清楚的规则，把每天的决策拆成可执行的动作，再去对后面几天实际成交，告诉我哪些做到了、哪些做多了、做少了、做反了或没做，以及哪些成交是决策里没有的。

**验收标准**

1.1 新增只读查询 `DisciplineQueries`（`packages/data/lib/src/portfolio/discipline.dart`）。每条 `fact_decision_daily` 决策（代码 × 日期）最多拆成两个可执行动作（`DisciplineAction`）：
   - **买入侧**：`buy_order_qty > 0` → 动作 `buy`（建议数量 `buyOrderQty`）；否则若 `build_base_flag = true` 且 `build_base_qty > 0` → 动作 `buildBase`（建议数量 `buildBaseQty`）；否则无买入侧动作。
   - **卖出侧**：`sell_order_qty > 0` → 动作 `sell`（建议数量 `sellOrderQty`）。
   - 两侧都满足则产生两条动作；没有任何动作的决策行不进入统计。
   - 范围（`DisciplineScope`）默认 `actionItems`：只包含 `adjust_flag = true` 或 `build_base_flag = true` 的决策行；可选 `allWithQty`：包含所有存在买入/卖出数量或建底仓的决策行。界面默认 `actionItems`。

1.2 执行窗口：决策日 `T` 的窗口为其后在 `dim_calendar.is_trading_day = 1` 中严格晚于 `T` 的连续 `N` 个交易日（默认 `N = 1`，可选 1–3）；窗口首日 `windowStart`、末日 `windowEnd`。若日历中不存在这些交易日，或窗口末日 `> today`（`today` 可注入，默认本地日期），该动作状态为 `pending`（待执行/窗口未结束），**不计入** `evaluated` 与任何比率的分母，只计入 `pendingCount`。

1.3 成交匹配：只匹配同一 `code`、落在执行窗口内（`windowStart ≤ trade.date ≤ windowEnd`）、方向一致的交易：买入侧取 `trade_class IN ('buy','rightsIssue')`，卖出侧取 `trade_class = 'sell'`，数量用 `ABS(qty)` 求和；分红/红利税/送股/转增/拆分等非买卖类别不参与匹配；同一笔交易在同一代码同一方向上至多被一条决策动作消费（`N > 1` 时按决策日从早到晚贪心分配，避免重复计数）。`actualQty` 为分给该动作的成交数量之和；`fillRatio = actualQty ÷ suggestedQty`（`suggestedQty > 0` 否则动作不生成）。

1.4 状态分类（阈值默认 `minFill = 0.8`、`maxFill = 1.2`，允许测试注入规则）：
   - `missed`（未执行）：`actualQty = 0` 且同窗口内**反向方向**成交数量为 0；
   - `opposite`（反向）：`actualQty = 0` 且同窗口内反向方向存在买入/卖出成交（反向成交被该动作消费，不再计为计划外）；
   - `partial`（部分执行）：`0 < fillRatio < 0.8`；
   - `executed`（达标）：`0.8 ≤ fillRatio ≤ 1.2`（边界含端点）；
   - `over`（超额）：`fillRatio > 1.2`。
   状态中文标签固定：已执行（达标）/ 部分执行 / 超额执行 / 未执行 / 反向 / 待执行；比较按原始数量不做四舍五入。

1.5 计划外交易：统计请求区间内（交易日 `date` 落在 `[start, end]`）所有 `buy/sell/rightsIssue` 成交，若某笔交易未被任何决策动作消费（既未作为同向成交计入任何动作，也未作为反向成交消费）且其代码在回看 `N` 个交易日内没有任何覆盖该交易日的可执行动作 → 记为 `ExtraTradeRow`（日期、代码、名称、方向、数量、金额、原因「未找到对应决策」）；按日期升序。已被动作消费的成交不重复出现在计划外列表。

1.6 汇总指标（`DisciplineSummary`，全部给出定义，页面展示公式说明；**不计算也不展示单一「纪律分」**）：
   - `evaluated = executed + partial + over + missed + opposite`（不含 pending 与无动作行）；
   - `executedRate = executed ÷ evaluated`（达标率，0 分母为 `null` 显示 `—`）；
   - `anyExecutionRate = (executed + over + partial) ÷ evaluated`（有执行率）；
   - `quantityFillRate = Σ min(actualQty, suggestedQty) ÷ Σ suggestedQty`（仅 evaluated，0 分母为 `null`）；
   - `extraTradeCount` 与 `extraTrades` 列表；`pendingCount` 单列；
   - 按标的汇总 `byCode`（代码、名称、动作数、evaluated、各状态计数、达标率/数量执行率、计划外笔数），按 `evaluated` 降序、再按代码升序。

## 需求 2：查询接口、模型与边界

**用户故事**：我想按自然月查看，也能改执行窗口 N 与范围；没有决策或没有成交时清楚告诉我原因，而不是崩溃或给假 100%。

**验收标准**

2.1 模型与枚举：`DisciplineStatus`（`executed/partial/over/missed/opposite/pending` 及中文标签）、`DisciplineScope`（`actionItems/allWithQty`）、`DisciplineActionRow`（决策日、窗口起止、代码、名称、动作类型/方向、建议数量、实际数量、反向数量、`fillRatio?`、状态、来源决策日期）、`DisciplineReport`（`start/end/month?`、`windowDays`、`scope`、`today`、`actions`、`summary`、`byCode`、`extraTrades`、`unavailableReason?`、`warnings`）；均不可变、可测试、只含公开代码与合成示例的 doc 注释。

2.2 查询 API：
   - `Future<DisciplineReport> report({required String start, required String end, int windowDays = 1, DisciplineScope scope = DisciplineScope.actionItems, String? today})`（`start/end` 为闭区间决策日期；`windowDays` 仅接受 1–3，否则抛中文 `ArgumentError`；`today` 缺省为本地日期 `YYYY-MM-DD`）；
   - `Future<DisciplineReport> month({required String month, int windowDays = 1, DisciplineScope scope = DisciplineScope.actionItems, String? today})`（`YYYY-MM` 首日到末日，复用 `report`）；
   - `Future<List<String>> availableMonths()`（`fact_decision_daily` 中存在的月份降序，空表返回 `[]`）。
   - 所有查询只读，不写任何表；日期/参数非法、无数据时返回 `unavailableReason` 中文原因（或抛参数错误区分：`windowDays` 非法抛 `ArgumentError`，数据缺失走 reason）。

2.3 边界与健壮性：同一决策行同时有买/卖建议 → 两条动作分别评估；`build_base_flag` 为真但 `build_base_qty ≤ 0` 不生成动作；决策日不在 `dim_calendar`（非交易日）时窗口取其后最近交易日，仍能计算；`dim_calendar` 为空或无后续交易日 → 所有动作为 pending 且 warnings 说明「交易日历缺少后续交易日，暂无法评估」；`today` 早于窗口结束 → pending；没有决策行 → `unavailableReason = '该区间没有可评估的决策（可能不在追踪范围或尚未计算）'`；没有成交 → 所有已到期动作记为 missed（只要窗口已过），不报错；名称缺失回退代码；区间跨月/跨年正常。

2.4 性能与一致性：报告查询固定少量 SQL（决策行、日历窗口、区间成交、名称映射），不逐笔 N+1；合成示例（60 只 × 1 个月决策、约 500 笔成交）目标 <300ms；同一请求两次调用结果确定一致（排序稳定：动作按决策日、代码、动作类型排序；计划外按日期、代码）。

## 需求 3：页面、入口与交互

**用户故事**：入口放在「更多」里；进去后选月份/范围/窗口就能看总览和异常清单，颜色格式跟其它页面一致，窄窗不溢出。

**验收标准**

3.1 「更多」页新增卡片 `Key('more-discipline')`：标题「决策执行复盘」，副标题「软件给了建议，实际做了多少：一致率、偏差与计划外交易」；点击进入新页面 `DisciplinePage`（AppBar 带返回按钮可回「更多」）；不改一级导航 6 项与 `NavPage`。

3.2 页面顶部控件：月份下拉（`Key('disc-month')`，选项来自 `availableMonths`，默认最新月；无月份显示空态「还没有决策数据」）；范围分段按钮（`Key('disc-scope-action')`「只看需调整/建底仓」默认 / `Key('disc-scope-all')`「包含全部买卖建议」）；执行窗口下拉（`Key('disc-window')`，1/2/3 个交易日，默认 1）；刷新按钮（`Key('disc-refresh')`）。切换任一条件重新查询；请求序号防止旧结果覆盖新选择；加载中显示进度，失败 `fmtError` 中文提示，`unavailableReason` 显示空态说明。

3.3 报告呈现：① 汇总数字卡（有效决策、达标率、有执行率、数量执行率、未执行、偏差（部分+超额+反向）、待执行、计划外交易；`null` 比率显示 `—`）与指标定义说明行（公式 + 「不合成综合纪律分」说明）；② 状态图例与动作明细表（决策日/窗口/代码/名称/动作/建议数量/实际数量/执行率/状态），状态筛选 chip（全部 / 未达标（部分+超额+反向+未执行）/ 已执行 / 未执行 / 部分 / 超额 / 反向 / 待执行，`Key('disc-status-all')` 等），默认「全部」按决策日降序、默认显示 50 行 + 「展开全部 N 条」(`Key('disc-show-all')`)；③ 按标的汇总表（代码/名称/动作数/达标/部分/超额/未执行/反向/待执行/达标率/计划外）；④ 计划外交易表（日期、代码、名称、方向、数量、金额、说明），无则显示「无计划外交易」；⑤ 空态（无决策/无成交）与窄窗布局。

3.4 视觉与格式统一：状态色只用既有 `StatusColors`（良好/留意/预警/中性）或 `context.trade`，不写新色值字面量；数量用 `fmtQty`、金额两位小数、比率 1 位小数（`—` 表示无分母）；文案用「建议 / 实际 / 达标 / 偏差 / 计划外」，不出现新买卖建议；不使用 `SnackBar(`（需要反馈用 `showTopToast`）；1440×900 与 800×600 无溢出/遮挡；页面只读，不触发计算/同步/写入。

## 需求 4：回归、测试与文档

**用户故事**：这只是只读复盘，不影响既有决策/组合/健康结果；规则有单测锁定，文档同步。

**验收标准**

4.1 不改 Drift 表结构（`schemaVersion` 保持当前值）、不新增依赖、不改账本 L2–L6 / 指标 / 阈值 / 决策 / 回测 / TWR / 组合健康 / 现金 / 归因口径；`fact_decision_daily` / `fact_trades` / `dim_calendar` 既有测试断言不受影响；查询只读（运行前后表行数一致）。

4.2 数据层单测 `packages/data/test/discipline_test.dart`（合成决策/日历/成交夹具）覆盖：① 动作抽取（buy / buildBase 优先级 / sell / 双侧同时 / 无动作 / build_base_qty≤0）；② scope `actionItems` vs `allWithQty` 过滤；③ 窗口 N=1/2/3 与周末/节假日跳过（用合成日历）、`pending`（窗口未结束或无后续交易日）不计入分母；④ 状态边界：fillRatio 0.79→partial、0.8→executed、1.2→executed、1.21→over、0→missed、反向→opposite；⑤ 反向成交被消费且不重复计计划外；⑥ 计划外交易识别与回看窗口；⑦ N>1 贪心分配不重复消费同一笔成交；⑧ 多条决策同日多只代码排序稳定；⑨ 指标公式（达标率/有执行率/数量执行率/0 分母 null）与按标的汇总；⑩ `availableMonths` 降序、`month()` 边界与 `report()` 一致；⑪ 不可用原因与警告、非法 `windowDays` 抛错、`today` 注入；⑫ 只读断言。

4.3 界面测试：新增 `app/test/discipline_page_test.dart` 并更新更多页测试，覆盖入口/返回、默认筛选、切换月份/范围/窗口触发查询、状态筛选、展开全部、按标的汇总、计划外表/无计划外、空态/错误态、竞态保护、800×600/1440×900 无溢出；扫描无 `SnackBar(` 与新增色值字面量。

4.4 文档收尾：`docs/07-M4桌面界面说明.md` 新增本节（规则定义、状态分类、指标公式、界面、验证与测试计数），`docs/12` 第 4.2/7/8 节更新状态，`docs/decision-log.md` 登记本 spec 的默认决定，`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；文档与测试夹具只用公开代码与合成值，不出现真实账户、金额、本机绝对路径或机器名。

## 非目标（Out of Scope）

- 不做不可解释的单一「纪律分」、不做排行榜/惩罚机制、不做买卖建议或自动下单。
- 不匹配成交价格/价位是否优于建议价（决策只给数量，不给限价单价格；不比滑点）。
- 不做跨决策周期的长期跟踪（同一笔持仓只按窗口内成交对照，不做路径依赖匹配）。
- 不改表结构、不新增依赖、不改任何计算/决策口径；不做页面导出（后续需要再加）。
