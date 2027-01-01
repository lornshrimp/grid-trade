# v0.9 投资组合看板（portfolio-cockpit）— 任务（tasks）

> 状态：✅ 已交付（2026-12-30，14/14 全部完成）。前置：v0.8 交易流水自动同步（已交付）、v0.2 复盘看板（已交付）。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.9-portfolio-cockpit`
> 总纲：`docs/12-产品规划v2-投资组合看板与网格闭环.md`

> 实现备注：模型最终命名为 `PortfolioSnapshot` / `HoldingRow` / `TypeAllocation` / `PositionSlice` / `PnlBucket` / `AccountSlice` / `IndexSlice` / `PortfolioAllocation` / `PortfolioPoint` / `PortfolioHistory` / `PortfolioCheck` / `PortfolioSuggestion` / `PortfolioHealth` / `ChangeContribution` / `WatchItem` / `PortfolioChanges` / `PortfolioView`；健康度规则容器为 `PortfolioRules`（默认值 + `app_meta['portfolio.health_rules']` JSON 覆盖），查询入口为 `PortfolioQueries`（`load()` 一次取全，另有 `snapshot()` / `holdings()` / `allocation()` / `accountAllocation()` / `history()` / `health()` / `changes()` 分项方法）。

## Wave 1：数据层（`packages/data`）

- [x] 1.1 `portfolio_queries.dart`（新）：模型 + `PortfolioQueries.load()` 一次取全（最新持仓日、上一持仓日、当日资金流、集中度、累计口径、新鲜度、持仓行、分布、走势、健康度、今日变化）；从 `data.dart` 导出
  _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 3.1, 3.2, 3.6, 8.1_
  完成：`packages/data/lib/src/portfolio/portfolio_queries.dart`（约 1080 行），`data.dart` 新增导出；`dart analyze lib test` 0 问题。
- [x] 1.2 `allocation()`：byType（invest_type + invest_way）/ topWeights（Top15 + 其余）/ pnlBuckets（4 档）/ byAccount / byIndex（含未绑定指数只数）
  _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5_
  完成：`PortfolioAllocation`（`types` / `positions` / `buckets` / `accounts` / `indexes` / `unboundIndexCount`）。
- [x] 1.3 `history()`：日 MV（`fact_account_daily`）、当日 flow（`fact_trades`）、空值日检测（>5% 跳过断点并按日计数）、TWR 指数/回撤、区间收益、近 20/60/250 日、当前回撤、区间最大回撤 + `window(days)`
  _Requirements: 5.1, 5.2, 5.3, 5.5_
  完成：`PortfolioHistory`（起点 2022-01-04、`skippedDays`、`index` / `drawdown` / `maxDrawdown` / `currentDrawdown` / `peakDate` / `maxDrawdownDate`）。
- [x] 1.4 健康度：`PortfolioRules`（默认阈值 + `app_meta['portfolio.health_rules']` JSON 覆盖）→ `health()` 8 项检查（状态/现状值/阈值/建议动作/入口）+ 计数概览（`summary`「X 预警 · Y 留意 · Z 良好 · W 待补数据」，**不出综合分**）+ 建议动作（alert→watch，≤3 条，不含买卖措辞）+ 行动信号汇总（`fact_decision_daily` 最新日）
  _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6_
  完成：`PortfolioLevel{good,watch,alert,missing,info}` + `PortfolioTarget`（跳转语义枚举，页面侧映射到 `NavPage`）。
- [x] 1.5 `changes()`：今日盈亏、涨跌贡献 Top3 涨/跌（`fact_quote_adj` 两日收盘差 × 数量）、今日成交（笔数/金额/来源）、新增/清仓、今日关注（临近阈值 ≤5%、单日 |≥5%|、浮亏首次破 20/30、集中度越限、数据落后）
  _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5_
  完成：`PortfolioChanges` + `ChangeContribution`（`topGainers` / `topLosers`）+ `WatchItem`（文案与目标页由数据层给出）。
- [x] 1.6 单测 `packages/data/test/portfolio_queries_test.dart`：内存 Drift 库多账户/多日/买卖/分红/零持仓/缺行情；断言 snapshot/holdings/allocation/history/health/changes，含阈值边界与 TWR 手算
  _Requirements: 8.2_
  完成：9 个用例（含 `fact_position_daily` PK 冲突与 `dim_accounts` 唯一约束的构造处理、`>5%` 断点跳过日、app_meta 阈值覆盖）；`dart test` 142 passed / 3 skipped。

## Wave 2：界面（`app`）

- [x] 2.1 `portfolio_page.dart`（新）骨架 + 顶部区（数据日期、上一持仓日、落后提示「去数据管理」、「同步行情并重算」按钮、口径提示条「未纳入现金与场外资产」）+ ① 总览 KPI（8 张卡含累计视角）+ ⑥ 持仓明细（合计行、市值降序默认、前 30 折叠/展开、**搜索框（代码/名称）+ 4 个带计数的快捷筛选（全部/浮亏/深亏>20%/盈利）+ 排序（市值/收益率/今日涨跌）+ 行详情对话框（账目 11 项）**）+ 空态 + 加载/错误态 + 监听 `controller.revision` 自动刷新
  _Requirements: 1.2, 1.4, 1.5, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 8.5_
  完成：`app/lib/src/pages/portfolio_page.dart`（约 1150 行）。**与规划的偏差（已确认采纳）**：① 行详情对话框只列这只的账（类型/数量/成本价/现价/成本/市值/权重/浮盈亏/今日/最近成交/账户数），走势与最新决策留在复盘页与决策台看，未在弹窗内嵌图表；② 未做「记一笔」入口（v0.8 已把「看流水」放在复盘页，弹窗再加一个入口只会分散路径）；③ 明细列按实际可用字段收敛为 12 列。
- [x] 2.2 ② 组合走势卡（区间 chips 60/120/250/全部、指标行、`line_chart.dart` 曲线、边界标注「2022 年起行情完整」）+ ③ 资产分布卡（类型条、Top15 + 其余、盈亏分桶、账户折叠、按指数归属 + 未绑定提示「去指数关联」）
  _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 5.1, 5.2, 5.4_
  完成：走势按百分比单序列渲染，区间切换走 `PortfolioHistory.window(days)`。
- [x] 2.3 ④ 健康度卡（概览 `summary`、≤3 条建议动作、8 行检查可点击跳转）+ ⑤ 今日变化卡（今日盈亏/成交/持仓变动 + 涨跌贡献两栏 + 今日关注可点击）
  _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 7.1, 7.2, 7.3, 7.4, 7.5_
  完成：检查行按 `PortfolioLevel` 着色圆点，点击按 `PortfolioTarget` 跳转。
- [x] 2.4 `portfolio_snapshot_bar.dart`（新）+ `nav.dart`（新，页号唯一来源 `NavPage`）+ `main.dart`：`PortfolioPage` 置首位为默认首页、`_destinations` 9 项、所有 `onOpenPage(n)` 改语义常量、宽屏 NavigationRail 9 项按高度在 all/selected 间切换防溢出；决策台与盘后简报顶部插入快照条（点击进组合页）
  _Requirements: 1.1, 1.2, 1.3_
  完成：`NavPage{portfolio=0, dashboard=1, brief=2, review=3, data=4, suggestions=5, params=6, backtest=7, help=8}`；两页 body 外层 `Column[PortfolioSnapshotBar, Expanded(...)]`。
- [x] 2.5 app widget 测 `app/test/portfolio_page_test.dart`：KPI / 健康度概览 / 分布 / 走势 / 今日关注 / 持仓明细七段文案与数字、明细搜索+筛选+行详情弹窗、快照条点击切页、空库空态；同步更新受导航顺序影响的既有测试（`widget_test.dart` 9 项导航与组合首页空态、`brief_page_test.dart` 断言 `NavPage.data`）
  _Requirements: 8.3_
  完成：4 个新用例 + 2 个既有用例更新；`flutter test` 49 passed（新增 1 个明细交互用例）。踩坑：`scrollUntilVisible` 对 `.first` finder 零命中会抛 `Bad state`（ListView 懒构建），改手动拖动 + 存在性探测；表格行在视口外需 `ensureVisible` 后再 tap。

## Wave 3：验证与收口

- [x] 3.1 本地库副本只读验证（脚本跑完删除）：snapshot 与 脱敏示例盘点（2026-12-28）一致（总市值 1,000,000.00 / 成本 1,100,000.00 / 浮亏 −150,000.00 / 60 只 / 股票 50.00% / 基金 50.00% / 最大单一 10.00% / 前五 25.00%）；history 2022 起 +15.00%、当前回撤 8.00%；首屏查询 <1s；不写本地库
  _Requirements: 5.5, 8.4, 8.5_
  完成：数据层逐项对拍一致（含今日盈亏 −8,000.00、累计净投入 750,000.00、已实现+分红 300,000.00、HHI 0.0326、最大回撤 12.00%）；健康度实测 **2 预警 · 2 留意 · 2 良好**（+1 汇总「可买 60/可卖 60/建底仓 10」），`docs/12` 附录按实测订正。
- [x] 3.2 回归：`dart test`（data）与 `flutter test`（app）全绿、`dart analyze lib test` 与 `flutter analyze` 0 问题；发布构建 `tools/build_windows.ps1 -Mode release` 成功、安装包重打
  _Requirements: 8.6_
  完成：data 142 passed/3 skipped、app 49 passed、两侧 analyze 0 issue；release 构建通过，安装包 `dist/GridTrade-Setup-0.1.0.exe` 按 v0.9 重打。
- [x] 3.3 文档收口：`docs/07` 新增投资组合看板一节、`docs/12` 状态更新、`docs/README.md` / `README.md` / `CHANGELOG.md` / `AGENTS.md` 同步；git commit + push
  _Requirements: 8.1_
  完成：全部文档已同步，改动已提交并推送。

## Task Dependency Graph

```json
{
  "waves": [
    { "name": "Wave 1 数据层", "tasks": ["1.1", "1.2", "1.3", "1.4", "1.5", "1.6"] },
    { "name": "Wave 2 界面", "tasks": ["2.1", "2.2", "2.3", "2.4", "2.5"] },
    { "name": "Wave 3 验证收口", "tasks": ["3.1", "3.2", "3.3"] }
  ]
}
```
