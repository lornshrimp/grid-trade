# v0.10 收益归因与月度报告（return-attribution）— 需求（requirements）

> 定位：回答「这段时间赚/亏的钱是哪些标的、哪类资产贡献的」并能按自然月生成一份可读、可复制、可导出的月报；只读现有账本与行情，不改任何计算口径。状态：**已立项，待实施（三件套齐备，任务 0/11）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit`（14/14）、`v0.9.1-health-deepening`（10/10）、`v1.0-ux-craft`（33/33）。本 spec **不改表结构、不新增依赖、不改计算/决策/健康口径**；不依赖 `v0.9.2-classification-targets`（按类型与已绑定指数归因，均为现有字段），也不依赖 `v1.1-valuation-autolink`。
> 定位依据：自用为最高准则（`.kiro/steering/product.md`）；`docs/12` 第 4.2 节将「收益归因 / 月度报告」列为 P2 候选，本 spec 采用「**可加总守恒的贡献归因 + 按自然月月报**」方案，记入 `docs/decision-log.md`。
> 脱敏约束：本文与同目录文档中的代码、名称、金额、收益率均为合成示例，不含真实流水、持仓金额、账号、姓名或本机绝对路径。

## 背景与问题

1. **组合页只回答「现在怎么样」**：KPI、走势、今日变化、健康度都有了，但回答不了「这个月/今年以来的盈利是谁贡献的、谁在拖累、已实现和浮盈各占多少」；`docs/12` 把这部分列为 `v0.10` 深化。
2. **手算容易口径不一致**：用「卖出价 − 买入价」逐笔加总既漏股息和税费，也漏买入卖出跨期的浮盈变化；归因必须满足一个可验证的恒等式，且和组合页的 TWR、市值口径一致。
3. **需要月度留档**：每月底想留下一份固定格式的月报（核心数字 + 归因 + Top 贡献/拖累 + 本月操作），能复制文本、导出 Excel，方便自己复盘或归档；不依赖在线服务与邮件。
4. **边界**：归因是解释过去，不是荐股；不输出买卖建议、不做业绩基准对比（本地不一定有可用基准指数行情）、不改动账本与计算；现金快照（`v0.10-cash-position`）不进入归因。

## 需求 1：区间收益归因计算与口径

**用户故事**：我选一个区间（比如本月、近 3 个月或自定义起止日），就能看到期初市值、期末市值、期间资金净流入与期间盈亏，并按标的、按资产类型、按已绑定指数看到各自的贡献，而且加起来对得上总盈亏。

**验收标准**

1.1 新增只读查询 `AttributionQueries.period({required String start, required String end})`：`start`/`end` 为 `YYYY-MM-DD` 闭区间日历日；基准日 `baseline = fact_position_daily` 中严格早于 `start` 的最大日期，期末日 `endDate = fact_position_daily` 中 ≤`end` 的最大日期；事件窗口为 `date > baseline AND date <= endDate`；返回报告含 `start`、`end`、`baseline`、`endDate`、`startMarketValue`、`endMarketValue`、`netFlowAmount`、`periodPnl`、`returnRate?`、`fromDate`/`toDate` 等字段。查询只读，不写任何表。

1.2 恒等式：`periodPnl = endMarketValue − startMarketValue + Σ amount`（`Σ amount` 为窗口内 `fact_trades.amount` 之和，按现有口径买入为负、卖出/股息为正、已含费用），与组合页/账本一致的金额精度（展示 2 位小数，内部 double）；必须满足 `|periodPnl − 逐标的贡献之和| ≤ 0.01` 元与 `|Σ amount − netFlowAmount| ≤ 0.01` 元。期初/期末市值复用 `PortfolioQueries` 同一套持仓市值口径（`holdings(asOf: baseline/endDate)`），不另写一套估值。

1.3 逐标的贡献 `contribution = (endMV − startMV) + Σ amount`（覆盖期初或期末持仓的代码 ∪ 窗口内有流水的代码；期初/期末均无持仓但期间买卖清仓的代码也计入）；每只标的再拆为：`realized`（窗口内 `fact_position_daily.sell_profit` 之和）、`dividendNet`（窗口内 `trade_class` 为 `cashDividend` 与 `dividendTax` 的 `amount` 之和）、`residual = contribution − realized − dividendNet`（界面标签「浮动与费用差额（残差）」，可在报告口径说明中解释其含未实现盈亏变化与费用/舍入残差，不伪装成精确科目）。合计项 `realizedTotal`、`dividendNetTotal`、`residualTotal` 分别等于逐标的之和，且 `realizedTotal + dividendNetTotal + residualTotal = periodPnl`（±0.01）。

1.4 分组聚合：按「资产类型」（`HoldingRow.type`，缺失归「未分类」）与按「已绑定指数」（`HoldingRow.indexName`，空归「未绑指数」）分别汇总 `startMV / endMV / netFlow / contribution / realized / dividendNet / residual`；每组贡献之和等于 `periodPnl`（±0.01）；同时给出贡献最高的前 5 只（`topGainers`，按 contribution 降序，只取 >0）与拖累最大的前 5 只（`topLosers`，按 contribution 升序，只取 <0）；为 0 的标的不进两个 Top 榜。

1.5 区间收益率 `returnRate`：复用现有资金流调整 TWR 序列（以 `baseline` 为起点的 `PortfolioQueries.history` 指数），`returnRate = 期末指数 − 1`；无法计算（`history` 空、缺 `endDate` 点、分母异常）时返回 `null` 并给出 `returnNote` 中文原因，绝不编造 0%；若区间内存在 `skippedDays > 0` 或期初/期末有 `unpriced` 标的，报告带 `warnings` 文案（例如「期初 2 只缺行情，市值口径可能偏低」「区间内有 N 个交易日缺数据已跳过」），数字仍按可得数据计算。

1.6 不可用场景明确返回原因而非抛异常或空页面：`start > end`、日期格式非法、`baseline` 不存在（`start` 之前没有任何持仓日）、`endDate` 不存在或 `endDate <= baseline`、区间内无持仓且无流水——分别给中文 `unavailableReason`，调用方据此显示空态；查询在合成示例规模（约 60 只持仓、1 年区间）响应目标 <500ms（不 N+1 查询逐只标的）。

## 需求 2：月度报告生成、复制与导出

**用户故事**：我选一个自然月，就能看到该月月报（核心数字、归因、Top 贡献/拖累、本月操作），一键复制成文字或导出 Excel 存档，下个月打开还能重看。

**验收标准**

2.1 `AttributionQueries.month({required String month})`（`month` 为 `YYYY-MM`）：把该月首日与末日作为 `start`/`end` 调用区间归因（`baseline` 自动取上月末前最后持仓日），返回 `MonthReport`：包含区间归因全部字段 + `month`、`tradeCount`、`buyAmount`、`sellAmount`、`tradeFee`（`fee + stamp_tax + transfer_fee` 之和）、`trades`（窗口内全部流水，按日期升序、同日按 id 升序：日期/代码/名称/类别中文/数量/价格/发生金额）、`availableMonths`（`fact_position_daily` 中至少有一天持仓的月份，降序）。若该月之前没有持仓日或无该月数据，返回 `unavailableReason` 中文原因；`availableMonths` 为空时返回空列表。

2.2 纯函数 `renderMonthReportMarkdown(MonthReport report)` 生成固定格式的 Markdown 文本：标题「盘后网格 · 月度报告 YYYY-MM」、口径说明（`baseline` 收盘 → `endDate` 收盘；盈亏 = 期末 − 期初 + 资金净流入；收益率 = 资金流调整 TWR）、核心数字表（期初市值/期末市值/资金净流入/期间盈亏/收益率/已实现/股息净额/浮动与费用差额/成交笔数/费用）、贡献 Top 5 与拖累 Top 5、按类型归因表、本月操作列表（无操作写「本月无交易」）；金额 2 位小数、比例 2 位小数、负号用 `−` 或 `-` 统一；文本不包含任何真实账户/姓名/本机路径，不出现买卖建议；同一 `MonthReport` 两次生成完全一致（可测）。

2.3 月度报告导出 Excel：通过现有 `ExportService.export(format: ExportFormat.xlsx, ...)` 导出 5 个 sheet——「概览」「按标的归因」「按类型归因」「按指数归因」「本月操作」；`ExportMeta.title = '收益归因月报 $month'`、`dataDate = endDate`、`range = '$baseline → $endDate'`、`watermark` 沿用统一脱敏说明；导出目录走 `AppController.exporter`（应用数据目录下 `exports`），返回 `ExportResult`，并像既有导出一样 `ExportService.revealInExplorer(res.path)`（失败则提示路径）；表头与行数为合成夹具可断言的固定结构；导出失败给出 `fmtError` 中文错误，不产生半截文件残留（写失败由 ExportService 现有行为处理）。

2.4 「复制月报文本」按钮把 `renderMonthReportMarkdown(report)` 写入系统剪贴板并顶部 toast「已复制月报文本」；写入失败显示中文错误；复制内容与页面数值一致、不复制任何未脱敏信息。

2.5 同一月份的月报与 `period(start: 该月首日, end: 该月末日)` 的核心数字（期初/期末/净流入/盈亏/收益率/归因合计）必须完全一致（同一实现，不重复计算路径）；切月后不残留上月数据，加载中禁用复制/导出按钮。

## 需求 3：页面、入口与交互

**用户故事**：入口放在「更多」里，不挤占一级导航；进去后区间归因和月度报告各一个 Tab，操作路径短，窄窗不溢出，颜色和其他页面一致。

**验收标准**

3.1 「更多」页面新增卡片 `Key('more-attribution')`：标题「收益归因与月报」，副标题「期间盈亏是谁贡献的；按月生成可复制、可导出的月报」；点击 `Navigator.push` 进入新页面 `AttributionPage`（AppBar 带返回按钮，可返回「更多」）；不改一级导航 6 项与 `NavPage` 常量。

3.2 `AttributionPage` 顶部为 `TabBar` 两个 Tab：「区间归因」（默认）与「月度报告」。区间归因 Tab：快捷区间 chip（`Key('attr-range-month')` 本月 / `Key('attr-range-prev')` 上月 / `Key('attr-range-3m')` 近 3 个月 / `Key('attr-range-ytd')` 今年以来），以数据最新持仓日（无持仓日时用今天）所在月份/年份为参照，避免打开时落到空的当前自然月；自定义起止日期输入（`Key('attr-start')`、`Key('attr-end')`，`YYYY-MM-DD`）+「查询」按钮（`Key('attr-query')`）；查询中显示进度/加载态，失败用 `fmtError` 中文提示，不可用显示 `unavailableReason` 空态；展示核心数字卡（期间盈亏、区间收益率、期初市值、期末市值、资金净流入、已实现、股息净额、浮动与费用差额）、恒等式说明行「期末 − 期初 + 资金净流入 = 期间盈亏」、warnings 提示、分组切换（「按标的 / 按类型 / 按指数」，`Key('attr-group-code' / 'attr-group-type' / 'attr-group-index')`）、归因表（代码/名称/期初/期末/资金净流入/贡献/已实现/股息/残差，按贡献降序，默认显示前 20 行 + 展开全部）与 Top 5 贡献/拖累摘要。

3.3 月度报告 Tab：顶部月份下拉（`Key('attr-month')`，选项来自 `availableMonths`，默认最新有数据的月份）+「刷新」；月报内容：标题与区间、核心数字、口径说明、贡献 Top 5 / 拖累 Top 5、按类型归因表、本月操作表（无操作显示「本月无交易」）；按钮「复制月报文本」（`Key('attr-copy-md')`）与「导出 Excel」（`Key('attr-export-xlsx')`），导出/复制后用顶部 toast 反馈（禁止 `SnackBar(`）；加载中/空月份/不可用显示对应状态；切换月份重新加载且清空旧展示。

3.4 视觉与格式统一：涨跌/盈亏颜色走 `context.trade`（`TradeColorScheme`），不在页面写死新色值字面量；金额统一 `format.dart` 两位小数（`fmtMoney` / `fmtMoneySigned`），百分比统一两位或一位小数一致；文案使用「贡献 / 拖累 / 资金净流入 / 浮动与费用差额」等中性词，不出现「建议买入/卖出/加仓」；1440×900 与 800×600 均无溢出/遮挡，表格可横向或纵向滚动。

3.5 状态与安全：进入页面才发起查询（不在启动时预加载）；切换 Tab/区间/月份时旧请求结果不得覆盖新选择（简单请求序号/`mounted` 校验）；页面只读，不触发任何计算/同步/参数失效/数据库写入；不监听或展示真实账号/姓名（操作表只含代码、名称、日期、数量、金额）。

## 需求 4：回归、测试与文档

**用户故事**：新增页面不影响现有组合/决策/复盘/健康口径与测试；归因结果有账本级单测兜底，文档同步。

**验收标准**

4.1 不改 Drift 表结构（`schemaVersion` 保持当前值）、不新增依赖、不改账本 L2–L6 / 指标 / 阈值 / 决策 / 回测 / TWR / 组合健康 / 现金口径；既有组合页、复盘、决策、数据管理测试断言不受影响；`AttributionQueries` 只读（测试用只读断言或对比写入前后表行数一致）。

4.2 数据层单测 `packages/data/test/attribution_test.dart` 用合成交易流水/行情夹具验证：① 期初买入后上涨（无买卖）→ 贡献 = 浮盈变化、residual = 贡献、收益率为涨跌幅；② 买入后部分卖出获利 → realized 与 residual 之和 = contribution；③ 现金分红与红利税计入 `dividendNet`；④ 期间建仓并清仓 → 期初/期末 MV 为 0、贡献 = 净收益；⑤ 跨账户同一代码汇总；⑥ 恒等式与总和守恒（逐标的之和 = 总贡献 = 归因三类之和 = periodPnl）；⑦ `sell_profit` 取窗口内求和；⑧ 区间起止边界（`start` 当日交易计入窗口、`baseline` 当日不计入）；⑨ 不可用场景原因；⑩ unpriced/skippedDays 警告；⑪ `month()` 与 `period()` 数字一致、`availableMonths` 排序；⑫ markdown 输出确定性快照（含无交易月份）；⑬ 导出 xlsx 5 个 sheet 的表头与行数（回读 Excel 或导出对象断言）；⑭ 性能冒烟（60 只 × 1 年 <500ms，不强制计时阈值测试以免抖动，可记录日志）。

4.3 界面测试（`app/test/attribution_page_test.dart` 新增 + 更新 `more_page` 相关测试）：更多页入口卡片存在并可进入/返回；区间 Tab 快捷 chip 结果、自定义日期、分组切换、展开全部、空态/错误态；月报 Tab 默认最新月份、切月、复制（读剪贴板）、导出调用（stub exporter）、失败提示；`SnackBar(` 扫描保持 0 命中；800×600/1440×900 无溢出。

4.4 文档收尾：`docs/07-M4桌面界面说明.md` 新增本节（口径公式、归因恒等式、界面、验证与测试计数），`docs/12` 第 4.2/7/8 节更新状态，`docs/decision-log.md` 登记本 spec 的默认决定，`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；文档与测试夹具只用公开代码与合成金额/名称，不出现真实账户、金额、本机绝对路径或机器名。

## 非目标（Out of Scope）

- 不做业绩基准对比（如沪深 300 超额收益）、不做 Brinson 行业配置/选股归因、不做风险因子模型；只做可加总守恒的贡献归因与三类拆分。
- 不做实时行情/盘中归因、不预测未来收益、不输出买卖或调仓建议。
- 不做自动定时生成/邮件推送月报；月报按需在页面查看、复制、导出 xlsx。
- 不把现金快照（`v0.10-cash-position`）计入分母或收益；不改表结构、不新增依赖、不改计算口径。
