# v0.9 投资组合看板（portfolio-cockpit）— 设计（design）

> 状态：✅ 已实现（2026-12-30）。不改 Drift 表结构（schemaVersion 仍为 3）；全部只读查询；阈值可配置存 `app_meta['portfolio.health_rules']`。

## 1. 关键设计取舍

| 议题 | 选择 | 理由 |
| --- | --- | --- |
| 首页放哪 | 新页「投资组合」置顶并做默认首页，决策台退第二 | 用户明确「组合看板每天都要看、频率高于网格建议」；先看清再决定动不动 |
| 与复盘看板的关系 | 复盘看板保留，定位「回顾过去赚了多少」；组合看板定位「现在是什么样（as-of 最新交易日快照）」 | 不把每天要看的东西埋在「复盘 → 赚了多少」Tab 里；两者口径复用 `fact_position_daily` 但不共用页面 |
| 粒度 | 组合页按 **代码** 聚合（跨账户求和）；多账户时保留账户列表 | 用户每天关心「示例科技占多少」，不是「哪个账户的哪个代码」；现有复盘表是 账户×代码，且各账户日期可能不一致 |
| 今日盈亏口径 | `MV(t) − MV(t−1) + Σ amount(t)`（amount 资金视角） | 自动剔除买卖资金进出，与 PBIX 资金视角 `fact_trades.amount` 一致；当日无成交时即纯价格波动 |
| 累计收益口径 | 累计总收益 = `MV + Σ amount`；已实现+分红 = 累计总收益 − 浮动盈亏；标「待对拍」 | 清仓会重置投入成本，只看「浮亏 −15 万」会严重低估历史成绩；会计恒等式不依赖 `sell_profit`（实测该列最新日汇总为 0，不能当累计已实现用）；待与 PBIX 对拍后去标注 |
| 历史曲线区间 | 资金流调整（TWR）指数，默认从 **2022-01-04** 起；更早不画 | `fact_quote_adj` 只保留当前追踪的 60 只行情：2020 年 6,487/16,454 行持仓市值为空、2021 年 3,864/10,495 空（52 只历史清仓标的无行情）；2022 起空值 <2%。用原始市值做回撤会得到 154.8% 的假回撤，必须做资金流调整 |
| 健康度呈现 | 分项红黄绿 + 计数概览 + 最多 3 条建议动作；**不打综合分** | 综合分是拍脑袋的假精确；规则透明（现状值/阈值/来源）才能指导行动；措辞不构成投资建议 |
| 现金/总资产 | 不纳入；卡片叫「持仓总市值（场内）」，顶部常驻「未纳入现金与场外资产」 | 库内没有任何现金数据，产品只做场内流水；措辞不误导是底线 |
| 分类维度 | v0.9 只做 类型 / 证券 / 盈亏分桶 / 账户；指数按已绑定 `index_name` 分组，未绑定显示入口 | 60/60 未绑定指数、无行业字段、`group_name` 全空；先把已有数据算好，不铺大摊子 |
| 不改表结构 | 阈值存 `app_meta['portfolio.health_rules']`（可选 JSON 覆盖），不建表不加列 | 与 v0.8 一致；v0.9 不提供阈值配置界面 |
| 刷新机制 | 页面监听 `AppController`（revision 变化重载）；顶部「同步行情并重算」复用 `syncAndCalc` | 自动同步流水/行情完成后组合页自动更新 |

## 2. 模块改动

| 模块 | 改动 |
| --- | --- |
| `packages/data/lib/src/portfolio/portfolio_queries.dart`（新） | `PortfolioQueries(db)`；模型 `PortfolioSnapshot`、`HoldingRow`、`AllocationSlice`、`TypeAllocation`、`PnlBucket`、`PortfolioPoint`、`PortfolioHistory`、`HealthCheck`、`HealthReport`、`DailyChanges`、`WatchItem`；方法 `snapshot()`、`holdings()`、`allocation()`、`history({from})`、`healthChecks()`、`dailyChanges()`；阈值常量 + `app_meta` 覆盖 |
| `packages/data/lib/data.dart` | 导出 `portfolio/portfolio_queries.dart` |
| `app/lib/src/pages/portfolio_page.dart`（新） | 6 块：总览 KPI、组合走势、资产分布、健康度体检、今日变化/关注、持仓明细；顶部数据日期 + 口径提示 + 同步按钮；空态 |
| `app/lib/src/widgets/portfolio_snapshot_bar.dart`（新） | 组合快照条（可点击跳「投资组合」页） |
| `app/lib/main.dart` | `_pages` 首位插入 `PortfolioPage`，初始 `_index = 0`；`_destinations` 同步；宽屏 `NavigationRail` 包一层 `SingleChildScrollView` / 紧凑高度以容纳 9 项；`PortfolioPage` 接收 `onOpenPage` |
| `app/lib/src/pages/dashboard_page.dart`、`brief_page.dart` | 顶部加 `PortfolioSnapshotBar` |
| `docs/07`、`docs/12`、`docs/README.md`、`README.md`、`CHANGELOG.md`、`AGENTS.md` | 实现收口时同步 |

## 3. 数据流

```
AppController（db / revision）
  └─ PortfolioPage
       ├─ PortfolioQueries.snapshot()      — 最新持仓日 KPI + 今日盈亏 + 累计口径 + 集中度
       ├─ PortfolioQueries.holdings()      — 按代码聚合明细（含 todayPct / lastTradeDate / indexName）
       ├─ PortfolioQueries.allocation()    — byType / topWeights / pnlBuckets / byAccount / byIndex
       ├─ PortfolioQueries.history()       — 2022-01-04 起 TWR 指数 + 回撤 + 区间收益
       ├─ PortfolioQueries.healthChecks()  — 8 项检查 + 概览计数 + 建议动作
       └─ PortfolioQueries.dailyChanges()  — 今日盈亏 / 贡献 Top3 / 今日成交 / 持仓变化 / 今日关注
  顶部 [同步行情并重算] → AppController.syncAndCalc() → revision++ → 页面重载
```

## 4. 查询口径（SQL 草图）

**基础约定**：`asOf = MAX(date) FROM fact_position_daily`（可传参覆盖）；持仓 = `fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id` 且 `p.holding_qty > 0`；聚合到代码用 `a.code`。

### 4.1 `snapshot()`

- 当日：`SELECT a.code, SUM(p.holding_qty) qty, SUM(p.balance) bal, SUM(p.invest_cost) cost, SUM(p.open_avg_cost*qty)/SUM(qty)` 按 `a.code`；`holdingsCount`、`stockCount/fundCount` 由 `dim_instruments.invest_type` 分组。
- 上一交易日：`SELECT MAX(date) FROM fact_position_daily WHERE date < asOf`；`MV_prev = SUM(balance)`（同日 `holding_qty>0`）。
- 当日资金流：`SELECT COALESCE(SUM(amount),0) FROM fact_trades WHERE date = asOf`（无当日流水则为 0）。
- 今日盈亏 = `MV − MV_prev + flow`；今日涨跌 = `todayPnl / MV_prev`（`MV_prev > 0`，否则 null）。
- 累计：`flowAll = SUM(amount) FROM fact_trades`；`cumulativeNetInvest = −flowAll`；`cumulativeTotalPnl = MV + flowAll`；`realizedAndDividend = cumulativeTotalPnl − (MV − cost)`。起点说明：取 `MIN(date)`（当前 2020-01-10）。
- 集中度：按代码市值排序，`top1Weight / top5Weight / top10Weight / hhi`。
- 数据新鲜度：`calendarLatest = MAX(date) FROM dim_calendar`；`staleDays` = 交易日历中 `(asOf, calendarLatest]` 的交易日数。

### 4.2 `holdings()`

```sql
SELECT a.code, COALESCE(i.name, a.code) name, COALESCE(i.invest_type,'') type,
       COALESCE(i.invest_way,'') way, COALESCE(i.index_name,'') indexName,
       SUM(p.holding_qty) qty, SUM(p.balance) bal, SUM(p.invest_cost) cost,
       SUM(p.open_avg_cost * p.holding_qty) / NULLIF(SUM(p.holding_qty),0) avgCost,
       COUNT(DISTINCT CASE WHEN p.balance IS NOT NULL THEN p.account_id END) pricedAccounts,
       GROUP_CONCAT(DISTINCT p.account_id) accountIds
FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id
LEFT JOIN dim_instruments i ON i.code = a.code
WHERE p.date = ? AND p.holding_qty > 0
GROUP BY a.code
```

- `price = bal / qty`；`weight = bal / totalBal`；`pnl = bal − cost`；`rate = pnl / cost`。
- 今日涨跌%：`fact_quote_adj` 该代码 `date = asOf` 与上一交易日 `raw_close`（或 `adj_close`）比值 − 1；无则 null（显示「—」）。
- 最近成交日：`MAX(date) FROM fact_trades WHERE code = ? AND date <= asOf`。
- 展示层：市值降序；`weight < 0.005` 折叠；搜索与筛选在内存完成。

### 4.3 `allocation()`

- `byType`：按 `invest_type + invest_way` 合并（`股票/场内`、`基金/场内`）；未识别归「其他」。
- `topWeights`：按市值降序前 15 + 其余合并（`restCount`, `restValue`）。
- `pnlBuckets`：按 `rate` 分桶 `profit (>0)`、`loss0to10`、`loss10to20`、`lossOver20`；每桶 只数、市值、市值占比。
- `byAccount`：`dim_accounts.id` 分组；单账户时 UI 折叠。
- `byIndex`：`index_name` 非空按指数分组；为空计数 `unclassifiedCount`。

### 4.4 `history({from = '2022-01-04'})`

1. `mvRows`：`SELECT date, SUM(balance) mv FROM fact_account_daily WHERE date >= ? GROUP BY date ORDER BY date`（也可用 `fact_position_daily` 按 date 聚合 `holding_qty>0` 的 balance；两者应一致，取 `fact_account_daily` 单表更快）。
2. 空值完整度：`SELECT date, COUNT(*) total, SUM(CASE WHEN balance IS NULL AND holding_qty > 0 THEN 1 ELSE 0 END) nulls FROM fact_position_daily WHERE date >= ? GROUP BY date`；`nulls/total > 5%` 的日子标记缺日，曲线断点。
3. `flows`：`SELECT date, SUM(amount) FROM fact_trades WHERE date >= ? GROUP BY date`。
4. 迭代：首个有效日 `index = 1.0`；对每个后续有效日 `t`：若 `prevMV <= 0` 或 `t` 被标记缺日 → 不更新指数、不改变 `prevMV`（断点）；否则 `r = (MV_t − prevMV + flow_t) / prevMV`，`index *= 1 + r`；`peak = max(peak, index)`；`dd = 1 − index / peak`；记录 `PortfolioPoint(date, mv, cost, index, drawdown)`。
5. 汇总：区间收益 = 末指数 / 首指数（区间起点处的指数） − 1；当前回撤；区间最大回撤及日期；近 20/60/250 日（按有效交易日数回看）。
6. 起点早于 2022-01-04 时仍截断到 2022-01-04，并在 UI 固定文案标注边界。

### 4.5 `healthChecks()`

阈值（默认，`_HealthRules` 可由 `app_meta['portfolio.health_rules']` JSON 覆盖）：

| # | key | 指标 | 良好 | 留意 | 预警 |
| --- | --- | --- | --- | --- | --- |
| 1 | `top1` | 最大单一权重 | ≤0.10 | ≤0.15 | >0.15 |
| 2 | `top5` | 前五权重和 | ≤0.40 | ≤0.60 | >0.60 |
| 3 | `deepLoss` | 浮亏 >20% 的持仓市值占比 | ≤0.10 | ≤0.25 | >0.25 |
| 4 | `lossBreadth` | 浮亏只数 ÷ 持仓只数 | ≤0.50 | ≤0.70 | >0.70 |
| 5 | `drawdown` | 当前回撤（TWR 指数） | ≤0.10 | ≤0.20 | >0.20 |
| 6 | `freshness` | 落后交易日数 / 最新日估值空值数 | 0 天且空值 0 | ≤2 天 | ≥3 天或空值 >0 |
| 7 | `indexCoverage` | 已绑定 `index_name` 且有估值名的只数占比 | ≥0.50 | >0 | 0（且显示「待补数据」标记） |
| 8 | `actionSignal` | 最新决策日：可买 / 可卖 / 建底仓 / 持有或暂无 | 汇总（非红黄绿） | | |

- 状态枚举：`good / watch / alert / missing / info`；`missing` 用于数据不可算（不算良好）。
- 每项输出 `valueText`、`ruleText`、`detail`、`targetPage`（跳转目标：0 本页明细筛选 / 数据管理 / 决策台 / 指数关联对话框）。
- 建议动作：按 `alert → watch` 顺序，最多 3 条；模板示例：`落后 N 个交易日，去同步行情`、`指数关联 N/M 只未绑定，去补齐`、`N 只浮亏超过 20%，查看清单`。
- 行动信号判定：`buy_order_qty > 0` → 可买；`sell_order_qty > 0` → 可卖；`build_base_flag == 1` → 建底仓；其余 → 持有/暂无（具体以现有决策表字段语义为准，实现时对照 `docs/05`）。

### 4.6 `dailyChanges()`

- 今日盈亏复用 snapshot 结果。
- 贡献 Top3：对每只持仓 `delta = (close_t − close_{t−1}) × qty`（`fact_quote_adj` 取 `date = asOf` 与上一交易日），排序取正前三与负前三；无行情跳过。
- 今日成交：`SELECT COUNT(*), SUM(ABS(amount)), GROUP_CONCAT(DISTINCT import_batch) FROM fact_trades WHERE date = asOf`。
- 持仓变化：对比 `asOf` 与上一持仓日的 `a.code` 集合，得到新增与清仓列表。
- 今日关注：
  - 阈值临近：`fact_threshold_daily` / `payload_json` 的 `up_step` / `down_step`（或决策表字段）换算触发价，现价距离 ≤5%；
  - 异动：`|todayPct| ≥ 5%`；
  - 浮亏首次破 20%/30%：对比上一日该代码 `rate` 与当日跨越阈值；
  - 集中度越限与数据落后：直接引用 `healthChecks()` 结果；
  - 每条 `WatchItem(kind, code?, text, target)`。

## 5. UI 结构（`portfolio_page.dart`）

- **AppBar 区**：标题「投资组合」；右侧数据日期 badge（落后时橙色 + 「去同步」）、`[同步行情并重算]` 按钮（`busy` 时禁用并转圈）。
- **口径提示条**：常驻 `未纳入现金与场外资产，以下为「场内持仓」口径`。
- **① KPI 卡**：`Wrap`/`GridView` 自适应 3 列（宽）或 2 列（窄）：持仓总市值、投入成本、浮动盈亏、今日盈亏、持仓只数、集中度；每卡大数字 + 小字说明（如「相对上一交易日」「60 只：股 24 · 基 36」「最大 10.0% · 前五 25.0%」）。累计口径折叠在「累计视角」一行：`累计净投入 · 累计总收益 · 已实现+分红（待对拍）`。
- **② 走势 / ③ 分布**：宽屏两栏（`Row`，各 `Expanded`）：左侧走势卡（区间 chips + 指标行 + `LineChart`）；右侧分布卡（类型条、Top15 条、盈亏分桶条）。
- **④ 健康度卡**：概览 chips + 建议动作 + 8 行检查（状态图标、现状值、阈值、入口按钮）。
- **⑤ 今日变化卡**：盈亏与贡献、今日成交、持仓变化、今日关注 chips/列表。
- **⑥ 持仓明细卡**：工具条（搜索框、筛选 chips、折叠开关）+ `DataTable`/自建表格（列多时可横向滚动）；合计行；点击行 → `showDialog` / 侧栏详情。
- **空态**：无持仓时仅显示说明 + 两个按钮（去数据管理导入 / 记一笔），不渲染空表。
- **加载与错误**：首次加载显示 `CircularProgressIndicator`；查询异常用 `fmtError` 脱敏显示 + 重试按钮。
- 数字格式统一 `app/lib/src/format.dart`（`fmtMoney` / `fmtPct` / `fmtNum` / `fmtQty`）；颜色沿用主题（涨跌不强制红绿，与现有页面一致）。

## 6. 导航改动细节（`main.dart`）

- `_pages`：`[PortfolioPage(controller: c, onOpenPage: _open), DashboardPage(...), BriefPage(...), ReviewPage(...), DataPage(...), SuggestionsPage(...), ParamsPage(...), BacktestPage(...), HelpPage(...)]`。
- `_index` 初始 0；`_open(int i)` 的索引随新顺序调整：组合 0、决策台 1、简报 2、复盘 3、数据管理 4、建议版本 5、参数 6、回测 7、帮助 8。**所有调用 `onOpenPage(n)` 的既有页面需同步改编号**（grep 全仓 `onOpenPage(` 与硬编码索引，改成语义常量 `kPagePortfolio` 等）。
- 宽屏 `NavigationRail`：外层加 `LayoutBuilder` / `SingleChildScrollView`，或当高度不足时改为 `labelType: all` + `minWidth` 紧凑；确保 9 项在 1280×720 可用。
- `PortfolioSnapshotBar` 需要 `AppController`（读取 snapshot）+ `onTap`；`dashboard_page.dart` / `brief_page.dart` 顶部插入；自身加载失败不影响宿主页面。
- `_destinations` 文案：「组合」「决策台」「简报」「复盘」「数据」「建议」「参数」「回测」「帮助」（保持 2 字）。

## 7. 错误处理与边界

| 场景 | 行为 |
| --- | --- |
| 最新持仓日无任何持仓 | 空态，不报错 |
| 只有 1 个持仓日（无上一日） | 今日盈亏/涨跌「—」，涨跌贡献与持仓变化为空 |
| `balance` 为 null 的持仓行 | 市值按已计价账户汇总；若某代码全体 null，计入 `unpricedCount` 并在 KPI 旁提示「N 只无行情未计价」 |
| 无 `fact_trades`（新库仅手动持仓） | 累计口径隐藏或显示「—」 |
| 历史数据全为空 | 走势卡片显示「暂无可用历史行情（2022 年起）」 |
| 缺少 `dim_calendar` | 新鲜度降级为「—」 |
| 同步/重算失败 | 错误由 `AppController` 状态条提示；组合页保留上次结果 |
| 多账户同一代码 | 聚合为一行，展开显示各账户数量/市值 |
| 权重合计因舍入 99.99/100.01 | 展示层用 `fmtPct` 保留 1 位；单测容差 0.1pp |

## 8. 测试策略

- **data 单测**（`packages/data/test/portfolio_queries_test.dart`）：内存 Drift 库构造 2 个账户、3–4 个代码、跨 4 个交易日 + 买卖 + 分红 + 1 只零持仓 + 1 只缺行情；断言：
  - `snapshot`：总市值/成本/浮盈/今日盈亏（含当日买入流）/集中度/累计三项；
  - `holdings`：按代码聚合、权重、过滤零持仓；
  - `allocation`：类型占比合计 100%、TopN + 其余 = 合计、盈亏分桶；
  - `history`：手算 TWR 指数与回撤（含买入日收益为 0 的断言）、跳过空值日、区间收益/近 N 日；
  - `healthChecks`：各阈值边界值（恰好 = 阈值归「良好」侧）、缺失项 `missing`、建议动作排序；
  - `dailyChanges`：贡献 Top3、今日成交、新增/清仓、关注项。
- **app widget 测**（`app/test/portfolio_page_test.dart`）：带种子数据的 `AppController` 内存库 → 渲染 6 块关键文案与数字；空库空态；默认首页为组合页；快照条存在且 tap 后切页（通过 `onOpenPage` 回调或 shell 状态断言）；决策台/简报测试仍通过（更新既有断言中的首页假设）。
- **本地库副本验证**：复制 `%LOCALAPPDATA%\grid_trade\grid_trade.sqlite`（只读打开副本），脚本打印 snapshot 与 脱敏示例盘点（2026-12-28）值对比；脚本跑完删除，不提交、不写本地库；记录耗时。
- **回归**：`dart test`（data）、`flutter test`（app）、`dart analyze lib test`、`flutter analyze`；`tools/build_windows.ps1 -Mode release`；安装包重打。

## 9. 非目标（本 spec 不做）

- 现金/场外资产与仓位比例；自定义赛道标签（v0.9.2 待定）；收益归因、月度报告、决策-成交一致率；历史清仓标的行情回补（2020–2021）；健康阈值配置界面；移动端布局适配（v0.3）。