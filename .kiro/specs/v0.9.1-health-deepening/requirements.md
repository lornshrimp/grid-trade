# v0.9.1 健康度深化（health-deepening）— 需求（requirements）

> 状态：**已交付（10/10，2026-12-30）**。总纲：`docs/12-产品规划v2-投资组合看板与网格闭环.md` 第 6 节「缺口与处理」、第 7 节实施路线。
> 前置：`v0.9-portfolio-cockpit`（已交付 14/14，健康度 8 项 / 今日变化 / 行动信号汇总已在 v0.9 落地）。
> 定位：自用为最高准则（`product.md` §定位准则）。只补 v0.9 留下的三个「数据说不清」的口子，不做新页面、不改表结构（schemaVersion 仍为 3）。

## 背景（v0.9 已做什么、本 spec 补什么）

v0.9 已落地的部分（不在本 spec 重做）：健康度 8 项检查（含「网格行动信号」汇总）、建议动作、今日变化 / 今日关注、行动信号。`docs/12` 第 7 节把 v0.9.1 写为「健康度 8 项体检 + 建议动作；今日关注；行动信号汇总；累计总收益对拍；指数关联批量入口」——前四项随 v0.9 交付，本 spec 只做剩余三项 + 由绑定带出的估值健康项：

| # | 缺口（`docs/12` 第 6 节） | 现状（v0.9） | 本 spec 处理 |
|---|---|---|---|
| 1 | 累计已实现收益口径 | 「已实现+分红」用恒等式 `累计总收益 − 浮动盈亏` 推算，界面标「口径待与 PBIX 对拍」 | 两条独立路径自检 + 可点开看的「口径自检」，与 PBIX 口径对拍后去掉「待对拍」标注 |
| 2 | 指数关联 / 参考比例 0/60 | 只有逐个标的的单条维护弹窗（`IndexLinkDialog`），60 只手工绑不现实 | 批量补齐：候选项自动建议 + 批量勾选保存 + 一次重算 |
| 3 | 绑定后补「估值分位」健康项 | 健康度只有「指数关联覆盖」，绑完没有下一步结论 | 新增第 9 项检查「估值分位」，未绑/无估值时显示「待补数据」 |

> 明确**不做**（留给 v0.9.2 / v0.10，见 `docs/decision-log.md` DEC-002）：自定义赛道/主题标签与目标占比（`docs/12` 第 8 节待拍板第 3 项，默认 v0.9.1 不做）、现金/总资产、收益归因、月度报告。

## 需求 1：累计总收益与已实现口径自检

**用户故事**：作为家庭投资者，我在组合页看到「累计总收益 +¥25.0 万」「已实现+分红 +¥30.0 万」时，希望知道这两个数是「算出来的恒等式」还是「对过账的」，差在哪里能点开看，而不是永远挂着一句「待对拍」。

**验收标准**

1.1 数据层提供口径自检（`PnlAudit`）：同时给出三条路径的数值——
  - A 现金流恒等式：`累计总收益 = 持仓总市值 + Σ amount`，`已实现+分红 = 投入成本 + Σ amount`；
  - B 已实现路径：按日账本里记录售出/清仓收益的字段（`fact_position_daily.sell_profit`）跨全部账户、全部日期汇总，另加股息类现金流（`fact_trades` 中股息与红利税净额）；
  - C 交叉项：B 与 A 的差额 `diff = A − B`，以及参与汇总的非零 `sell_profit` 行数与日期范围。
1.2 自检输出结论枚举：`consistent`（两路径差额绝对值 ≤ ¥1）、`differs`（存在差额）、`insufficient`（缺少任一路径所需数据）；`differs` 时附可读的原因清单（如「分红/红利税已计入 B 未计入 A 的项」「送转/拆分导致成本口径不同」「存在历史迁移前清仓周期」等，只列事实命中的项，不猜）。
1.3 组合页 KPI「已实现+分红」的「口径待与 PBIX 对拍」标注去掉，改为可点击的「口径自检」入口；弹窗内展示 A / B 两列数字、差额、结论与原因清单，并写明「只展示不自动改数，显示口径仍为现金流恒等式 A」。
1.4 无持仓 / 无流水 / 空库时不抛异常，自检结论为 `insufficient` 并在弹窗给出「数据不足」文案。
1.5 新增只读审计脚本 `packages/data/tool/audit_pnl.dart`：对给定库（`GRID_TRADE_DB` 或只读副本）输出 A / B / 差额 / 结论摘要；不写库、不落盘个人数据。本地库对拍结果（脱敏数字）写入 `docs/07` 第 18 节与 `docs/12` 第 6 节「核对备注」。
1.6 单元测试用内存库构造「买入 → 部分卖出 → 清仓 → 股息 → 红利税 → 再买入」流水，断言 A、B 两条路径数值与结论（含 `consistent` 与 `differs` 各一例）。

## 需求 2：指数关联批量补齐

**用户故事**：作为家庭投资者，60 只持仓的「对应指数」一只都没绑，健康度里一直是「0/60 预警」。我不想一只一只点，希望软件先按名称给出候选、我扫一眼批量确认，几秒钟补完大半。

**验收标准**

2.1 数据层 `InstrumentCatalogService` 新增 `suggestIndexLinks()`：对全部追踪标的（或仅未绑定 / 仅按名称匹配的）返回 `IndexLinkSuggestion{code, name, investType, isHeld, heldWeight?, indexCode?, indexName?, refRatio?, candidate, confidence, reason}`；候选来自 `indexCandidates()`（`dim_indices` ∪ 指数型标的），匹配依据只限本地可得的名称/代码字符串（标的名称含指数名、指数名含标的名称、估值表名相同、代码前缀规则），**不发网络请求**。
2.2 每条建议的置信度只取三档：`high`（名称包含或完全一致）、`medium`（去括号/去后缀后一致或代码规则命中）、`low`（仅模糊相似）；无法给出候选时为 `none`，`reason` 用一句中文说明依据（如「名称含『沪深300』→ 000300 沪深300」）。
2.3 数据层新增 `batchUpdateIndexLinks(List<({String code, String? indexCode, double? refRatio})> edits)`：单事务逐条复用 `updateIndexLink` 的保存语义（补 `dim_indices`、写 `index_code` / `index_name` / `ref_ratio`），整批完成后 L4–L6 物化只清一次、`recalc_queue` 只入队一次，返回 `{changed, skipped, indexCodes, needsIndexSync}`。
2.4 界面新增批量弹窗 `IndexLinkBatchDialog`：列出追踪标的一行一只（代码 / 名称 / 当前绑定 / 建议候选 / 置信度 / 参考比例输入 / 是否应用勾选），默认按「持仓优先 + 未绑定优先」排序，支持「全选高置信建议」「清空勾选」「只显示未绑定」；候选可下拉改选或选「不绑定」；保存时只提交勾选行，保存成功后若 `needsIndexSync` 触发一次同步并计算流程（复用现有 `syncAndCalc`），弹窗关闭并提示「已更新 N 只」。
2.5 入口：组合页健康度「指数关联覆盖」的建议动作 / 检查行在有未绑定持仓时打开批量弹窗（其余情况仍进单条维护 `IndexLinkDialog`）；数据管理页「③ 对应指数 / 参考比例」旁增加「批量补齐」按钮。
2.6 单测：`suggestIndexLinks` 的 high / medium / none 三档与排序；`batchUpdateIndexLinks` 的空 edits、部分未变化跳过、一次清 L4–L6、返回 `needsIndexSync` 正确；widget 测试覆盖批量弹窗渲染、套用高置信、保存调用控制器。

## 需求 3：估值分位健康项（绑定后生效）

**用户故事**：给持仓绑上对应指数后，我想在健康度里直接看到「按估值修正后贵不贵」，而不是绑完还是只能回决策台逐只看。

**验收标准**

3.1 健康度新增第 9 项检查（key `valuation`，标题「估值分位」）：以已绑定 `index_name` 的持仓为分母，用每只持仓对应指数的**最新一条** `fact_valuations` 记录（同 `index_name` 或 `valuation_name` 对齐）——有估值的持仓数、市值占比、估值合成值 `undervalue_ratio`（缺失时按 `core_calc.thresholds.computeUndervalueRatio` 合成）的市值加权均值。
3.2 判定：加权均值 ≥ `valuationGood` 为良好（低估）、≥ `valuationWatch` 为留意（合理）、否则预警（高估）；未绑定或全部无估值记录时为 `missing`「待补数据」，文案写明「已绑定 X 只，其中 Y 只有估值记录」；**不打综合分**。
3.3 阈值进 `PortfolioRules`（`valuationGood` 默认 0.5、`valuationWatch` 默认 0.3，可被 `app_meta['portfolio.health_rules']` 覆盖）；`ruleText` 写清三档。
3.4 建议动作：仅当 `valuation` 为预警且无更高优先级预警时给一条「估值偏高（加权 V=x.xx），看估值分布 / 去录入估值」建议，跳转数据管理估值区；措辞不含买卖建议。
3.5 单测：绑定且有估值（良好 / 留意 / 预警三例）、绑定但无估值（`missing`）、未绑定（`missing`）、阈值覆盖生效。

## 需求 4：质量与文档

4.1 不改表结构（schemaVersion 仍 3）；不新增第三方依赖；查询只读，批量保存只走既有服务语义。
4.2 受影响验证全部通过：`packages/data` `dart analyze lib test` 与 `dart test`、`app` `flutter analyze` 与 `flutter test`；v0.9 原有 `portfolio_queries_test` / `portfolio_page_test` 不回归。
4.3 文档同步：`docs/07` 新增第 18 节（落地形态 + 验证数字）、`docs/12` 第 6/7 节状态更新、`README.md` 进度表与 spec 清单、`CHANGELOG.md`、`AGENTS.md` 下一步、`docs/README.md` 索引。

## Task Dependency Graph

见 `tasks.md` 末尾 JSON。
