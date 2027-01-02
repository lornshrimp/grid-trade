# v0.10 收益归因与月度报告（return-attribution）— 任务（tasks）

> 状态：**待实施（0/11）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit` / `v0.9.1-health-deepening` / `v1.0-ux-craft` 已交付；不依赖 `v0.9.2-classification-targets`、`v0.10-cash-position` 或 `v1.1-valuation-autolink` 的实施顺序。
> 执行约定：中文路径 Flutter 命令按 `.kiro/steering/tech.md` 走 `subst X:` 或 `tools/build_windows.ps1`；`app/lib` 用 `package:material_ui/material_ui.dart`，禁止 `SnackBar(`（统一 `showTopToast`）；涨跌色只经 `context.trade`，不写新色值字面量；`Wrap` 内控件有界宽；不新增依赖、不改表结构与计算口径。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.10-return-attribution`

## Wave 1：归因口径、查询与月报纯函数（数据层）

- [ ] 1.1 新增 `packages/data/lib/src/portfolio/attribution.dart` 模型（`CodeContribution` / `GroupContribution` / `AttributionReport` 等）与 `AttributionQueries.period(start, end)`：日期校验、`baseline/endDate` 解析、期初/期末持仓复用 `PortfolioQueries.holdings`、窗口流水聚合、`sell_profit` 求和、逐标的 `contribution/realized/dividendNet/residual`、恒等式自检与不可用原因
  _Requirements: 1.1, 1.2, 1.3, 1.5, 1.6, 4.1_
  - 查询只读、固定少量 SQL 不 N+1；单测用合成夹具覆盖单边上涨、部分卖出、股息/红利税、期间建仓清仓、跨账户、边界日（start 当日计入 / baseline 当日不计入）、±0.01 守恒、不可用场景；`attribution_test.dart` 新建。

- [ ] 1.2 实现分组与排序聚合：`byType`（`type` 空→未分类）、`byIndex`（`indexName` 空→未绑指数）、`byCode` 按贡献降序、`topGainers` 前 5 正贡献、`topLosers` 前 5 负贡献（升序）、0 不进榜；缺失名称/类型回退
  _Requirements: 1.3, 1.4_
  - 单测覆盖 7 正 6 负的排序与截断、分组和等于 `periodPnl`、名称/类型缺失回退不抛异常。

- [ ] 1.3 接入区间收益率与警告：以 `baseline` 调用 `PortfolioQueries.history` 取 `endDate` 点计算 `returnRate = index − 1`；无历史点/缺当日点/指数异常返回 `null` + `returnNote`；`unpriced` 与 `skippedDays` 生成中文 warnings
  _Requirements: 1.4, 1.5_
  - 单测覆盖正常收益、无点/null、缺行情警告、skippedDays 警告；不得编造 0%。

- [ ] 1.4 实现 `AttributionQueries.month(month)`、`availableMonths()`、窗口流水明细（`MonthReport`/`MonthTradeRow`，含 `tradeCount/buyAmount/sellAmount/tradeFee` 与类别中文）、纯函数 `renderMonthReportMarkdown`、`buildMonthExportTables`（5 个 `ExportTable`）；由 `data.dart` 导出
  _Requirements: 2.1, 2.2, 2.5, 4.2_
  - 单测覆盖：`month()` 与 `period()` 同月数字完全一致、`availableMonths` 降序、空月份不可用原因、本月无交易文案、markdown 确定性快照、5 个 sheet 名称/表头/行数、只读断言（运行前后表行数不变）。

## Wave 2：控制器、入口与页面（界面层）

- [ ] 2.1 `AppController` 增 `attribution` getter（`AttributionQueries(db, portfolio: portfolio)`）与 `exportMonthReport(MonthReport)`（调用 `exporter.export` 生成 5-sheet xlsx，元信息 `title/dataDate/range/watermark` 正确）；`MorePage` 增 `Key('more-attribution')` 卡片并跳转 `AttributionPage`
  _Requirements: 2.3, 3.1_
  - 不新增后台 job、不改一级导航；测试覆盖 getter 可用、导出对象/参数正确、更多页卡片存在与跳转返回。

- [ ] 2.2 新增 `app/lib/src/pages/attribution_page.dart`：带返回按钮的 `Scaffold` + 两个 Tab（`Key('attr-tab-period')` / `Key('attr-tab-month')`）；区间 Tab 快捷 chip（本月/上月/近 3 个月/今年以来，以最新持仓日为参照）、自定义起止（`attr-start`/`attr-end`/`attr-query`）、加载/错误（`fmtError`）/不可用空态、请求序号防旧结果覆盖
  _Requirements: 3.1, 3.2, 3.5_
  - 进入页面才查询，不在启动时预加载；切区间旧请求不覆盖新选择；不触发任何写入/同步/计算。

- [ ] 2.3 区间归因 Tab 内容：核心数字卡（期间盈亏、区间收益率、期初/期末市值、资金净流入、已实现、股息净额、浮动与费用差额残差，`returnRate null` 显示 `—` + 原因）、恒等式说明行、warnings 提示、分组切换（`attr-group-code/type/index`）、归因表（按标的列期初/期末/净流入/贡献/已实现/股息/残差，默认 20 行 + 展开全部 `attr-show-all`；按类型/指数列只数与各项）、Top 5 贡献/拖累摘要；颜色走 `context.trade`、金额两位小数
  _Requirements: 3.2, 3.4_
  - 文案中性（贡献/拖累），不出现买卖建议；800×600 与 1440×900 不溢出。

- [ ] 2.4 月度报告 Tab 内容：月份下拉（`attr-month`，默认最新可用月）+ 刷新、核心数字、口径说明、Top 5 贡献/拖累、按类型归因表、本月操作表（无交易显示「本月无交易」，>50 行折叠）；「复制月报文本」（`attr-copy-md`，`Clipboard.setData` + `showTopToast('已复制月报文本')`）、「导出 Excel」（`attr-export-xlsx`，`controller.exportMonthReport` + `ExportService.revealInExplorer` + toast，失败 `fmtError`）；loading/unavailable 禁用按钮；切月清空旧数据
  _Requirements: 2.3, 2.4, 3.3, 3.4_
  - 不使用 `SnackBar(`，不硬编码新色值；复制内容与页面数字一致。

- [ ] 2.5 界面测试：新增 `app/test/attribution_page_test.dart` 并更新更多页测试，覆盖入口/返回、快捷区间与自定义查询、分组切换、展开全部、月报默认月/切月、复制（剪贴板）、导出（stub exporter 成功/失败）、空态/错误态、竞态保护、800×600/1440×900 无溢出；扫描无 `SnackBar(` 与新增色值字面量
  _Requirements: 3.2, 3.3, 3.4, 3.5, 4.3_
  - 复用测试用内存库/假控制器模式；金额均为合成值。

## Wave 3：全量回归与文档收尾

- [ ] 3.1 全量回归：`packages/data` `dart analyze lib test` + `dart test`、`app` `flutter analyze` + `flutter test` 全绿；确认 Drift 表定义/`schemaVersion`/`pubspec*` 未改；运行只读断言与性能冒烟（合成 60 只 × 1 年区间，记录耗时），把测试计数与结果写入 `docs/07`
  _Requirements: 4.1, 4.3_
  - 既有组合页/复盘/决策/数据管理/健康测试不受影响；新增测试数记录在案。

- [ ] 3.2 文档与台账收尾：`docs/07-M4桌面界面说明.md` 新增本节（口径公式、恒等式、界面、验证）、`docs/12` 第 4.2/7/8 节改状态、`docs/decision-log.md` 登记 DEC-032 及索引、`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；脱敏扫描后提交
  _Requirements: 4.4_
  - 文档与测试夹具只用公开代码与合成金额/名称，不出现真实账户、金额、本机绝对路径或机器名。

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4", "2.5"] },
    { "wave": 3, "tasks": ["3.1", "3.2"] }
  ]
}
```
