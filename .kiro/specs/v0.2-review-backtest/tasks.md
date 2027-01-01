# v0.2 复盘看板完善与回测 — 任务（tasks）

> 状态：待开发（2026-12-23 细化；对应 `requirements.md` 与 `design.md`）
> 约定：每完成一项勾选 `[x]`，并按 `.kiro/steering/documentation.md` 同步文档；全部完成后运行 `check-spec.ps1 -SpecDir .kiro/specs/v0.2-review-backtest`。

## Wave 1：复盘看板（需求 1）

- [x] 1.1 新增 `packages/data/lib/src/review/review_queries.dart` 及 DTO：`reviewInstruments`、`accountsOf`、`positionReview`（账户/全部汇总、最新 KPI、区间增量/年化）、`marketReview`（qfq 行情、指标、payload_json 容错解析、估值按关联指数最近记录、无记录返回空）
  _Requirements: 1.1, 1.2_
- [x] 1.2 在 `ReviewQueries` 补齐 `sellIncrementReview`（售出成本/收益/收益率、逐日与累计、增量三项与年化）与 `efficiencyReview`（持有期增量收益率 vs 价格/指数涨跌、买卖点、成本分布、决策日及 N=5/10/20 后续涨跌与不足提示）
  _Requirements: 1.3, 1.4_
- [x] 1.3 在 `ReviewQueries` 实现 `processRows` 计算过程分页查询（value/threshold/grid/base 四组，SQL `LIMIT/OFFSET`、固定列组、payload 缺字段容错、返回 total）
  _Requirements: 1.5_
- [x] 1.4 重构 `app/lib/src/pages/review_page.dart` 外壳：顶部标的/账户/区间筛选、5 个 Tab、`_requestSeq` 防旧请求覆盖、加载/空/错误态、监听 `AppController` 自动刷新、窄屏换行布局
  _Requirements: 1.1, 1.2, 1.6_
- [x] 1.5 实现 Tab1 持仓收益：KPI 卡（最新成本/余额/收益/收益率/增量收益率）、成本/余额/收益曲线、按账户持仓表
  _Requirements: 1.1, 1.6_
- [x] 1.6 实现 Tab2 价格与估值：价格+MA7/28/84/120/250 主图、振幅、MACD 双线+柱、28/84/120/250 收盘价分布、估值区（PE/PB 百分位、ROE、景气度、低估比例、无数据空态）
  _Requirements: 1.2, 1.6_
- [x] 1.7 实现 Tab3 售出与增量：售出 KPI、趋势、逐日明细；增量 KPI（期初余额、Σ投入成本增量、Σ收益增量、增量收益率、年化）、累计曲线与明细
  _Requirements: 1.3, 1.6_
- [x] 1.8 实现 Tab4 投资效率与复盘：持有期收益 vs 价格/指数、价格主图买卖点标注、投入成本分布、决策日选择与当日建议/后续 5/10/20 日对比表
  _Requirements: 1.4, 1.6_
- [x] 1.9 实现 Tab5 计算过程宽表：日期倒序分页（50/100）、横向滚动、固定表头与首列、四列组切换、空值 `—`；预留导出按钮回调
  _Requirements: 1.5_
- [x] 1.10 扩展 `app/lib/src/widgets/line_chart.dart`：多序列（线/柱）、标记、十字光标与浮层数值提示（纯 UI 计算不查库）；保证首屏不先查未选中 Tab 的数据
  _Requirements: 1.6, 1.2, 1.4_

## Wave 2：回测引擎、存储与界面（需求 2）

- [x] 2.1 新增 `packages/core_calc/lib/src/backtest/backtest_config.dart` 与 `backtest_models.dart`：枚举、配置序列化、校验（日期/标的/费率/资金），并导出到 `core_calc.dart`
  _Requirements: 2.2_
- [x] 2.2 实现 `BacktestEngine` 逐日模拟主循环：复用 `IndicatorEngine`（含预热）、`ThresholdEngine`（单实例+可变日期）、`DecisionEngine`（全 universe 横截面投资金额、可交易子集）、合成 `AccountDailyRow` 账本与 `InstrumentHistory` 重建；实现空仓建底仓与网格买/卖信号、每日网格采纳
  _Requirements: 2.1, 2.2, 2.3_
- [x] 2.3 实现回测撮合：次日开盘/当日收盘两种成交口径、上次成交价/上次建议日收盘两种锚定、整手与现金约束、停牌与一字板不成交且不补单、买入/卖出费用与 `realizedPnl`、锚定更新、进度回调与取消异常
  _Requirements: 2.2, 2.3_
- [x] 2.4 实现回测输出：逐日权益曲线（现金/市值/权益/基准/回撤）、逐笔成交、`BacktestStats`（总收益/年化/最大回撤/胜率/换手/费用/已实现/未实现/基准）与等权买入持有基准
  _Requirements: 2.4_
- [x] 2.5 在 `tables.dart` 新增 `bt_runs/bt_trades/bt_equity`，`schemaVersion` 升到 3、`onUpgrade` 建表、追加两个 `(run_id,date)` 索引并重生成 `database.g.dart`；新增 `BacktestRepository`（保存/查询列表/加载/事务删除，不触碰 fact 表）
  _Requirements: 2.4_
- [x] 2.6 新增 `packages/data/lib/src/backtest/backtest_service.dart`：参数与估值加载（抽取 `loadValuationStore` 与 `CalcPipeline` 共用）、universe 与指数行情装配、预热窗口、数据指纹、isolate 执行、进度/取消、事务落库、失败回滚
  _Requirements: 2.1, 2.2, 2.3, 2.4_
- [x] 2.7 新增 `app/lib/src/pages/backtest_page.dart` 并接入导航与 `AppController`：配置表单（区间预设/自定义、标的多选、参数方案、成交价/锚定、资金、费率）、校验、后台进度/取消、结果 KPI、策略 vs 基准权益曲线与回撤曲线、成交/权益分页表、运行历史打开/删除
  _Requirements: 2.5, 2.4_
- [x] 2.8 回测结果页接入导出（调用 3.4 的 `ExportService`，含摘要/成交/每日权益/配置）与「数据指纹已变化，可重跑」提示
  _Requirements: 2.5, 3.3_

## Wave 3：扩展能力（需求 3）

- [x] 3.1 新增 `packages/core_calc/lib/src/kline_patterns.dart` 实现 12 种 K 线形态识别；`IndicatorRow` 追加可选 `klinePatterns`（默认空），`IndicatorEngine.compute` 填充，`calc_pipeline._indicatorToJson` 写入 `klinePatterns`；不改阈值/决策公式
  _Requirements: 3.1_
- [x] 3.2 复盘看板 Tab2 主图与最新指标区展示 K 线形态标记/标签（最近 60 日限流显示）；形态字段缺失时正常渲染
  _Requirements: 3.1, 1.2_
- [x] 3.3 新增 `ValuationProvider` + `HttpJsonValuationProvider` + 设置（`app_meta` 保存 endpoint/token 脱敏）+ `ValuationSyncService`（多指数批量、范围校验、`computeUndervalueRatio` 合成、默认不覆盖手工、失败写脱敏 `sync_logs`、成功后触发受影响 L5/L6 重算）；数据管理页增加「估值接口设置」与「从估值接口更新」入口
  _Requirements: 3.2_
- [x] 3.4 新增 `packages/data/lib/src/export/export_service.dart`：`ExportMeta` 元信息行、xlsx（多 sheet）/csv（UTF-8 BOM）生成、空数据只含表头、统一写入 `<appDataDir>/exports/`、文件名时间戳；Windows 打开所在文件夹辅助
  _Requirements: 3.3_
- [x] 3.5 各页面接入导出：决策台（当前筛选全部行）、计算过程表（当前 group 全量）、复盘看板（当前 Tab 全量）、建议版本明细（当前版本全部行）、回测结果（2.8）；导出成功提示路径与敏感提示，异常经 `fmtError`
  _Requirements: 3.3, 1.5, 2.5_

## Wave 4：质量、回归与文档（需求 4）

- [x] 4.1 `packages/core_calc/test/backtest_engine_test.dart`：覆盖建底仓、跌买涨卖、现金约束整手、68→200/其余→100、停牌/一字板、费用与已实现收益、两种成交价、两种锚定、统计公式、基准、取消；固化一个黄金场景断言成交日期/数量/价格/最终权益
  _Requirements: 4.1, 2.1, 2.3_
- [x] 4.2 `packages/data/test/backtest_service_test.dart` 与 `backtest_tables_test.dart`：schema 2→3 迁移、run 落库/加载/删除且 fact 行数不变、参数快照、指纹变化、估值读取与管线一致、取消不落半成品
  _Requirements: 4.1, 4.3, 2.4_
- [x] 4.3 `packages/data/test/review_queries_test.dart`：内存库覆盖各 Tab 查询、账户过滤、区间、payload 缺字段、卖出/增量不重复计数、估值无记录、决策日后 N 日不足；`export_service_test.dart` 覆盖 xlsx/csv 元信息、多 sheet、空数据、转义；`valuation_sync_test.dart` 用本地 HttpServer 覆盖成功/不覆盖手工/失败回退；`kline_patterns_test.dart` 覆盖 12 形态正反例
  _Requirements: 4.2, 4.1, 3.1, 3.2, 3.3_
- [x] 4.4 `app/test/review_page_test.dart`、`backtest_page_test.dart`：5 Tab 切换、筛选重载、加载/空/错态、宽屏与窄屏（<600）不溢出、决策日对比表、回测配置校验/进度/取消/结果表、导出按钮（mock 导出服务）
  _Requirements: 4.2, 1.6, 2.5_
- [x] 4.5 回归：在 v0.1 代码基线导出 `v2` 最新交易日 `fact_decision_daily` 关键字段指纹并固化为断言；运行 compat 对拍确认结果不变；执行 `dart analyze`、`flutter analyze`、四个包全量测试、Windows release 构建
  _Requirements: 4.3, 4.1, 4.2_
- [x] 4.6 文档同步：`docs/04-数据模型`（bt_* 表）、`docs/05-算法口径`（回测/形态/统计）、`docs/06-数据接入`（估值 JSON 适配器）、`docs/07-界面设计`、`docs/09-用户手册`、`docs/03` 第 11 节、`.kiro/steering/tech.md`、`README.md`、`CHANGELOG.md`、`AGENTS.md`；勾选本 tasks 并运行 `check-spec.ps1`
  _Requirements: 4.3_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4", "1.5", "1.6", "1.7", "1.8", "1.9", "1.10"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4", "2.5", "2.6", "2.7", "2.8"] },
    { "wave": 3, "tasks": ["3.1", "3.2", "3.3", "3.4", "3.5"] },
    { "wave": 4, "tasks": ["4.1", "4.2", "4.3", "4.4", "4.5", "4.6"] }
  ]
}
```

## 需求覆盖映射（实现时逐项核对）

| 验收标准 | 对应任务 |
|---|---|
| 1.1 | 1.1, 1.4, 1.5 |
| 1.2 | 1.1, 1.4, 1.6, 1.10, 3.2 |
| 1.3 | 1.2, 1.7 |
| 1.4 | 1.2, 1.8, 1.10 |
| 1.5 | 1.3, 1.9, 3.5 |
| 1.6 | 1.4, 1.5, 1.6, 1.7, 1.8, 1.10, 4.4 |
| 2.1 | 2.1, 2.2, 2.6, 4.1 |
| 2.2 | 2.1, 2.2, 2.3, 2.6 |
| 2.3 | 2.2, 2.3, 2.6, 4.1 |
| 2.4 | 2.4, 2.5, 2.6, 2.7, 4.2 |
| 2.5 | 2.7, 2.8, 3.5, 4.4 |
| 3.1 | 3.1, 3.2, 4.3 |
| 3.2 | 3.3, 4.3 |
| 3.3 | 2.8, 3.4, 3.5, 4.3 |
| 4.1 | 4.1, 4.2, 4.3, 4.5 |
| 4.2 | 4.3, 4.4, 4.5 |
| 4.3 | 4.2, 4.5, 4.6 |

## 补记（2026-12-25）：验收点补齐

> 交付后复核发现以下 4 个验收点在勾选时实际尚未落地，已按需求原文补齐；任务勾选状态不变。

- 需求 1.6 十字光标与悬停数值提示：`app/lib/src/widgets/line_chart.dart` 改为有状态组件，鼠标悬停/拖动显示十字光标与日期+各序列数值浮层，`showCrosshair` 可关闭；覆盖测试 `app/test/line_chart_test.dart`。
- 需求 1.4 价格主图买卖点标注：新增 `ReviewQueries.tradeMarks`（仅 buy/sell 流水）与 `review_page.dart` 的 `_priceMarkers`（红买绿卖三角，纵坐标取当日收盘价，提示中显示实际成交价与股数）；测试 `packages/data/test/review_queries_test.dart`。
- 需求 3.1 价格图 K 线形态标记与最新形态提示：`MarketSeriesData.patterns / latestPatternIndex` + 形态空心圆标记 + 图上方“最新形态：…（日期）· 买卖点 N 个”提示。
- 需求 2.5 回测阶段进度与取消：`core_calc` 新增 `BacktestStage` 与 `BacktestEngine.run(onStage:)`；`BacktestService.run(onStage:, isCancelled:)` 后台改为 `Isolate.spawn` 端口回报进度，取消即 kill 且不落 bt_* 结果；`AppController.backtestRunning / cancelBacktest()` 与回测页阶段文案+进度条+「取消回测」；测试 `packages/data/test/backtest_service_test.dart`。

## 补记（2026-12-25）：UX 评审「先做」批次修复

> 依据 `docs/ux-review.md` §5 优先级计划，本轮修复 6 组 P1 体验问题；对应任务（1.9 / 2.7 / 3.3 / 3.5）勾选状态不变，验收口径以本节为准。

- UX-01（tasks 2.7）：回测历史删除前弹确认框（名称/区间/收益/成交笔数），取消不删除；`app/lib/src/pages/backtest_page.dart` `_confirmDelete`。
- UX-03（tasks 2.7）：标的区默认折叠 + 代码/名称搜索 + 全选/清空；「开始回测」移入固定底部操作栏（`_pinnedActionBar`，Key `backtest-pinned-bar`）。
- UX-15（tasks 2.7）：`LayoutBuilder` 断点 700px，窄屏「配置 / 结果」分段切换；测试 `app/test/backtest_page_test.dart` 窄屏 400×800。
- UX-06（tasks 3.5）：决策台导出复用 `_visibleDecisions`，元信息含筛选与行数；导出为空时提示且不生成文件。
- UX-09（tasks 1.9）：`kProcessColumnLabels` 中文表头（界面与导出共用），振幅图标题改「单日振幅（%）」；测试 `app/test/review_page_test.dart` 列名映射。
- UX-10 / UX-11（tasks 3.3）：数据管理主区收敛为 ①导入 ②同步计算 ③股指估值，其余收进「维护与配置（按需）」与「高级：接口同步」折叠；估值字段级校验（日期、0–1 比例、0–100 景气度）与卡内成功反馈；测试 `app/test/data_page_validation_test.dart`（非法不落库、合法保存成功）。

## 补记（2026-12-25 第二轮）：UX 评审剩余 6 项 + UX-14 分轴

- UX-12 在线估值同步：`data_page.dart` 接口配置拆「地址 + 访问令牌（密文可显隐）+ 保存配置 / 测试连接」，同步后输出逐指数结果表（指数/抓取/写入/跳过手工/状态/说明）；`AppController.syncValuations` 返回 `List<ValuationSyncResult>`，新增 `testValuationEndpoint`，`ValuationSyncService.readToken()`。
- UX-07 复盘导出作用域：导出按钮 Tooltip + 工具栏下常驻「导出范围＝当前 Tab · 标的 · 账户 · 区间（与界面筛选一致；计算过程最多 500 行）」。
- UX-13 就近反馈：新增 `widgets/top_toast.dart`（root overlay 顶部提示），数据页/回测页 `_toast` 全量改走顶部，底部状态条保留为历史消息。
- UX-04 回测字段级校验：`_validateForm / _fieldDec / _formErrors`，日期/资金/费率字段红字，区间级错误进固定操作栏 `_runError`。
- UX-05 指纹真实比对：`BacktestService._buildRequest + currentFingerprint`，回测结果页按「✓ 一致 / ⚠ 可能过期 / 无法核对」显示。
- UX-16 建议版本空态文案去迁移前置；UX-14 新增 `ChartAxis` 双 y 轴、线型图例、稀疏序列打点，复盘持仓图浮动盈亏改右轴。
- 验证：`analyze` 0 问题；`app` 19 条、`data` 72 条测试全过；Release 重建后沙箱外实跑正常。
