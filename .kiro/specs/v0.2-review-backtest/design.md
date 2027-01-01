# v0.2 复盘看板完善与回测 — 设计（design）

> 对应需求：`.kiro/specs/v0.2-review-backtest/requirements.md` ｜ 状态：**设计稿（可进入实现）** ｜ 更新：2026-12-23
> 设计原则：复用 v0.1 已对拍的 `core_calc` 与 `data` 能力；新增逻辑只做查询组装、模拟撮合、展示与导出，不复制阈值/决策公式；所有耗时操作走后台 isolate，不阻塞 UI；新表只增不改，不触碰 `fact_*` 生产数据。

---

## 1. 现状与改动边界

| 区域 | 现状（v0.1 已交付） | v0.2 改动 |
|---|---|---|
| 复盘看板 | `app/lib/src/pages/review_page.dart` 单页：单标的汇总卡 + 市值/成本折线 + 价格/MA7/MA84 + 最近 60 交易日明细 | 改为筛选栏 + 5 个 Tab；查询下沉到 data 层；图表复用 `widgets/line_chart.dart` 并扩展交互 |
| 查询层 | `packages/data/lib/src/calc/calc_queries.dart`（`CalcQueries`，已有 `positionSeries/indicatorSeries/quoteSeries/decisionDates/decisionsOn/thresholdOn/...`） | 新增 `review_queries.dart`（组合查询 + 模型），不改已有方法语义 |
| 计算内核 | `packages/core_calc/lib/src/{calendar,ledger,indicators,thresholds,decision}.dart` | 新增 `backtest/`（不修改既有公式文件）；`IndicatorEngine` 仅追加可选 `klinePatterns` 字段 |
| 数据表 | 26 张表，`schemaVersion = 2` | 新增 3 张 `bt_*` 表，`schemaVersion = 3`，迁移只建新表/索引 |
| 后台任务 | `app/lib/src/app_controller.dart` + `background_jobs.dart`（isolate + 进度回调），同步/重算已不卡 UI | 回测任务复用同一模式：进度、取消、错误脱敏 |
| 导出 | 无 | 新增 `packages/data/lib/src/export/export_service.dart`（xlsx/csv） |
| 估值 | 手工录入 / Excel 导入（`fact_valuations.source` 已有 `manual/import`） | 新增 `ValuationProvider` 与通用 HTTP JSON 适配器，写 `source='api'` |

**关键不变量**：① `CalcMode.compat` 对拍结果不变；② `v2` 既有 `fact_decision_daily` 指纹不变；③ 不修改 `家庭财务`；④ `bt_*` 删除/重跑不影响 `fact_*`、`calc_states`、`recalc_queue`。

---

## 2. 复盘看板设计

### 2.1 页面结构

`ReviewPage`（`app/lib/src/pages/review_page.dart`）重写为：

```
┌ 筛选栏：标的[下拉，仅显示有持仓或有指标数据的追踪标的] 账户[全部/单账户] 区间[60/120/250/全部] 刷新 ┐
├ Tab 1 持仓收益  ── KPI 行 + 成本/余额/收益曲线 + 按账户持仓表
├ Tab 2 价格与估值 ── 价格+均线(+形态标记) + 振幅 + MACD + 收盘价分布 + 估值区
├ Tab 3 售出与增量 ── 售出 KPI/趋势/明细 + 增量 KPI/趋势/明细
├ Tab 4 投资效率 ── 持有期收益 vs 价格/指数 + 买卖点/成本分布 + 决策日对比
└ Tab 5 计算过程 ── 分页宽表（价值增量/阈值/网格/建底仓）+ 导出按钮
```

- 状态：`_code`、`_accountId`（null=全部）、`_rangeDays`（60/120/250/null=全部）、`_tabIndex`、`_requestSeq`、`_loadFuture`。
- 切换筛选器或 Tab：`_requestSeq++`，只采纳最后一次请求结果；加载中显示线性进度/骨架；空数据展示明确空态（如「该区间无持仓记录」）；异常用 `fmtError` 脱敏后展示 + 重试按钮。
- 窄屏（<600）：筛选栏纵向换行，KPI 用 `Wrap`，表格横向滚动；宽屏（≥1000）：筛选栏一行，KPI 一行 4–5 卡。
- 复用 `AppController`：页面只读取 controller 的数据库/监听 `busy` 刷新；重算完成后自动重新加载当前 Tab，但运行中的旧请求由 `_requestSeq` 丢弃。

### 2.2 查询层（`packages/data/lib/src/review/review_queries.dart`）

建议类名 `ReviewQueries`（依赖 `AppDatabase`），DTO 全用不可变类；所有日期为 ISO `yyyy-MM-dd`，区间按 `limit` 取最近 N 个交易日（null=全部）。为保持 UI 流畅，宽表走分页查询，曲线最多一次返回 3000 点。

```dart
class ReviewQueries {
  ReviewQueries(this.db);

  /// 可复盘标的：持有过仓位的 ∪ 在 fact_indicator_daily 有数据的追踪标的；按代码排序。
  Future<List<DimInstrumentData>> reviewInstruments();

  /// 某标的的账户列表（来自 fact_position_daily / dim_accounts）。
  Future<List<DimAccountData>> accountsOf(String code);

  /// Tab1：账户日级序列（accountId==null 时取 fact_account_daily 汇总）与最新 KPI。
  Future<ReviewPositionData> positionReview({required String code, String? accountId, int? limit});

  /// Tab2：行情+指标（解析 payload_json → IndicatorDetail）+ 估值（按关联指数估值名称，往前取最近记录）。
  Future<ReviewMarketData> marketReview({required String code, int? limit, bool withValuation = true});

  /// Tab3：逐日售出汇总（来自 fact_position_daily 按 code/date 汇总，不读 fact_account_daily 以免重复计数）
  /// 与增量收益序列（全部账户/单账户分别从 account_daily 或 position 聚合）。
  Future<ReviewSellIncrementData> sellIncrementReview({required String code, String? accountId, int? limit});

  /// Tab4：持有期效率、买卖点、成本分布、决策日及后续 N 日涨跌。
  Future<ReviewEfficiencyData> efficiencyReview({required String code, int? limit, List<int> forwardDays = const [5, 10, 20]});

  /// Tab5：计算过程宽表分页；group 决定读取哪些表/载荷。
  Future<ReviewProcessPage> processRows({
    required String code,
    required String group, // value | threshold | grid | base
    required int page,     // 0-based
    int pageSize = 50,
  });
}
```

**数据映射表**

| 视图 | 主数据源 | 说明 / 口径 |
|---|---|---|
| 标的/账户 | `dim_instruments`、`dim_accounts`、`fact_position_daily` | 只列追踪范围；账户过滤用 `account_id` |
| 持仓收益 | `fact_account_daily`（全部） / `fact_position_daily`（单账户） | 收益率 = `profit / invest_cost`（成本为 0 或空 → `—`）；增量收益率见下 |
| 区间增量 | 区间起点前一交易日（或区间首日）为基准：`ΣprofitDelta / (期初 balance + ΣinvestCostDelta)`；`periodDays` 取区间内 `balance>0` 的自然日天数用于年化 | 年化 = `pow(1 + r, 365 / periodDays) − 1`，`1+r<=0` 或天数=0 → `—` |
| 售出 | `fact_position_daily.sell_cost/sell_profit` 按日期+代码聚合 | 售出总收益 = `sell_profit`，售出总成本 = `sell_cost`，售出总收入 = 两者之和，收益率 = `sell_profit / sell_cost` |
| 价格/均线 | `fact_quote_adj`（qfq_open/high/low/close、volume） + `fact_indicator_daily`（ma*、payload_json） | 振幅 = `(high − low) / preClose`，`preClose` 取 `fact_quote_raw.pre_close`，缺失留空 |
| MACD/偏离度 | `fact_indicator_daily` 列（macd/macdPct、ma7/28/84/120/250、max/minClose1y）与 `payload_json`（dif/dea/difdeaPct、pos2y、ratioMa84vs1yMax、ratioMa7vs84Max 等） | payload 解析失败或字段缺失按 `null`，不抛异常 |
| 估值 | `dim_instruments.index_code` → `dim_indices.code` → `dim_indices.valuation_name` → `fact_valuations(index_name,date ≤ 当前日)` 取最近一条 | 展示 `pe_pb_pct, roe, prosperity, undervalue_ratio, source, date`；无记录整块显示「无估值数据（可手工录入）」 |
| 投资效率 | 持有期增量收益率（同 Tab3 算法按持有区间）、qfq 价格区间涨跌幅、`index_code` 行情区间涨跌幅 | 指数缺失或指数行情缺失 → `—`；买卖点来自 `fact_trades` 按日聚合 |
| 决策日对比 | `fact_decision_daily` + `fact_quote_adj` | 当日收盘、之后第 5/10/20 个交易日收盘的涨跌幅 `(后复权? 用 qfq 后价 / 当日 qfq 收盘 − 1)`；不足 N 日 → `null` 且 UI 注「数据尚未覆盖」 |
| 计算过程-价值增量 | `fact_decision_daily.payload_json`（incrementalReturn、annualizedReturn、latestReturnRate、prevStatReturnRate…）+ L2/L3 汇总值 | 分页按日期倒序；`payload_json` 容错解析 |
| 计算过程-阈值 | `fact_threshold_daily` 列 + payload（basePositionPrice、up/downBasePositionPrice 等） | 列组展示 8 个核心字段 |
| 计算过程-网格 | `fact_decision_daily` 列 + payload（avgAvailableAmount84、avgHoldQty28、downBuildQty/upBuildQty 等） | `build_base_flag`/`adjust_flag` 转为「是/否」 |
| 计算过程-建底仓 | `fact_decision_daily`（build_base_*）+ `fact_threshold_daily`（build_base_price_threshold） | 联合按 `(code,date)` 查询；任一表缺行时对应列 `—` |

> 实现要求：宽表分页查询在 SQL 层 `LIMIT/OFFSET`，先取页内日期/行再解析 JSON；`ReviewProcessPage` 返回 `total` 以支持分页控件。所有查询均需索引：`fact_*` 现有 `(code,date)` 主键/索引即可；若 `fact_account_daily` 按 code 过滤变慢，增加 `(code,date)` 查询走 join `dim_accounts`（v0.2 只加 `bt_*` 索引，不轻易改 fact 索引）。

### 2.3 图表设计（复用 `widgets/line_chart.dart`）

扩展现有自绘 `LineChart`（保留原构造兼容），新增能力：

```dart
class ChartSeries { final String name; final Color color; final List<double?> values; final bool isBar; }
class LineChart extends StatefulWidget {
  final List<String> labels;             // 交易日
  final List<ChartSeries> series;        // 折线或柱
  final List<ChartMarker> markers;       // 买卖点/形态标记（label+index+color+shape）
  final bool showCrosshair;              // 悬停/拖动十字光标 + tooltip
  final String Function(int index, double value)? valueFormatter;
}
```

- 十字光标/数值提示纯 UI 计算：`MouseRegion`/`GestureDetector` 将坐标映射到最近下标，使用已加载序列绘制竖线与浮层，不查库。无数据时绘制空态文案。
- 价格主图：收盘价 + 有值的均线；买点（红色上三角）、卖点（绿色下三角）、建底仓（“底”）来自 `fact_trades` 当日成交（按日合并，同日多笔合并显示数量）；K 线形态标记来自 `payload_json['klinePatterns']`，在主图对应日期下方显示短标签（最多显示最近 60 日的标签，避免拥挤）。
- 分布图：直方图用同一自绘组件按 `isBar` 或独立 `HistogramChart`（简单自绘）实现，按偏离度区间分箱（每箱 5% 宽度，范围覆盖 min–max）。

### 2.4 页面交互与性能

- 首屏先构建筛选栏 + TabBar，Tab 内容各自 `FutureBuilder`，未选中 Tab 不查询；切换 Tab 缓存最近一次结果（仅当前标的+account+range 变更时失效）。
- 数据点上限：曲线查询最多取最近 3000 个交易日（超出时提示区间过大），宽表分页 50/100。
- 所有金额展示沿用 `format.dart`（千分位、两位小数，空值 `—`）；收益率按百分比显示；UI 中不出现账号/持有人手机号等敏感信息（`dim_accounts.holder/channel` 已是业务字段，按现有页面展示）。

---

## 3. 回测设计

### 3.1 文件与公共接口（`packages/core_calc/lib/src/backtest/`）

```
backtest/
  backtest_config.dart   // 配置、枚举、JSON 序列化、校验
  backtest_models.dart   // BacktestTrade / BacktestEquityPoint / BacktestStats / BacktestResult / BacktestRequest
  backtest_engine.dart   // 事件驱动模拟
```

`core_calc.dart` 导出以上文件。接口草案：

```dart
enum BacktestFillPrice { nextOpen, close }
enum BacktestAnchor { lastFill, lastAdviceClose }

class BacktestConfig {
  final String startDate;
  final String endDate;
  final List<String> codes;            // 实际交易标的（须属于 universe）
  final CalcParams params;
  final CalcMode mode;                 // 默认 v2；compat 仅用于研究/对拍
  final BacktestFillPrice fillPrice;   // 默认 nextOpen
  final BacktestAnchor anchor;         // 默认 lastFill
  final double initialCapital;         // 默认 200000
  final double buyFeeRate;             // 默认 0.0003
  final double sellFeeRate;            // 默认 0.0013
  final String? paramSetName;          // 仅用于记录
  final int? paramSetVersion;
  Map<String, dynamic> toJson();
  factory BacktestConfig.fromJson(Map<String, dynamic> m);
  List<String> validate({required Set<String> availableCodes, required Map<String, List<String>> datesByCode});
}

class BacktestRequest {
  final BacktestConfig config;
  final List<String> calendar;                        // 全局交易日（升序，须覆盖预热区间 + 回测区间）
  final Map<String, InstrumentInfo> instruments;      // 全部追踪标的（含非投资品种，用于 indexInfoKeys）
  final Map<String, List<PriceBar>> barsByCode;       // universe 标的+对应指数（按日期升序，可含预热历史）
  final ValuationStore valuations;                    // 历史估值（按 valuationName 存）
  final String? Function(String code)? codeToIndexKey;// 若 bars 用 investIdx 作 key 可不传
}

class BacktestResult {
  final List<BacktestTrade> trades;
  final List<BacktestEquityPoint> equity;
  final BacktestStats stats;
}
```

> `universe` = `instruments.values.where((i) => i.isInvest)` 全部追踪投资标的：用于每日横截面 `computeInvestAmounts`，与生产口径一致；`tradableCodes` = `config.codes ∩ universe`，只有它们产生成交与持仓。`barsByCode` 需包含 universe 所需的全部行情（含历史预热，见 3.2）；不要求调用方预计算指标。

### 3.2 回测执行流程（`BacktestEngine.run`）

1. **校验配置**：日期合法、`codes` 非空且 ⊆ universe、资金/费率非负、`startDate ≤ endDate`；不合法抛 `BacktestConfigException(message)`。
2. **日历**：`simulationDates` = `request.calendar` 中 `startDate..endDate` 的日期；若为空报错。`historyDates` = `startDate` 之前（含预热）全部日历日期，用于对齐 `InstrumentHistory` 数组。`calendar` 建议由 data 层按 A 股交易日历或行情日期并集生成，预热至少覆盖 `max(twoYearDays, ma500)` = 500 个交易日（不足时用已有全部历史，由引擎自然产生空指标）。
3. **指标预计算**：对 `universe` 每只标的（有 bars 的）调用 `IndicatorEngine.compute(bars, mode: config.mode, params: config.params)`，按 `date` 建 `Map<String, IndicatorRow>`。指数对应指数行情同样放入 lookup，键为 `investIdx`（即 `InstrumentInfo.investIdx`，当前等于 `code`）。
4. **构造阈值引擎**：一次构造 `ThresholdEngine(params, mode, instruments, valuations, indicatorOf: (k) => indLookup[k]?[curDate], indexInfoKeys: {...})`；`curDate` 为可变闭包变量，每日更新，复用其内部缓存。
5. **逐日模拟**：维护：
   - 组合状态：`cash = initialCapital`、每代码 `qty`、`investCost`（剩余持仓成本，含买入费用）、`anchorPrice`、`lastGrid`（`GridRecord`：buyQty/sellQty/upStep/downStep）；
   - 每代码模拟账本 `List<AccountDailyRow>`（从 historyDates 开始零状态填充，每日追加当日行）；
   - 卖出记录用于胜率：每笔 `realizedPnl`。
6. **每日顺序**（避免前视偏差）：
   a. `curDate = d`；对可交易标的构建 `InstrumentHistory.fromAccount(simRows[code])`，对不可交易 universe 标的用 `InstrumentHistory.empty(calendarUpToD)`（与生产「无账本观测标的补 0」一致）。用这些 histories 新建 `DecisionEngine(params, mode, thresholds, histories)`。
   b. `investAmounts = decision.computeInvestAmounts(d, {for k in universe: k: idxOfDate(d)})`；`idx` 为该代码在日历中的下标（若该代码当日无指标则跳过）。
   c. 对每个 `tradableCode`（按代码升序，保证现金分配确定性）：
      - 若当日无行情/指标（停牌或数据缺失）→ 不产生信号、不成交，但仍追加零变动账本行。
      - `advice = decision.computeAdvice(code, d, idx, investAmount: investAmounts[code], lastGrid: lastGrid[code])`。
      - 收盘后更新 `lastGrid[code]` 为 `GridRecord(buyQty: advice.buyQty, sellQty: advice.sellQty, upStep: advice.reduceUpRatio, downStep: advice.addDownRatio)`（模拟「每日采纳建议网格」；用于下日 `adjustFlag` 计算）。
      - **信号**（用当日 qfq 收盘价 `close` 与锚定价比较）：
        - 空仓且 `advice.buildBasePosition == true` 且 `advice.buildBaseQty > 0` → `buildBase`，目标数量=`buildBaseQty`；
        - 否则若 `qty > 0` 且 `advice.reduceUpRatio != null` 且 `close ≥ anchor × (1 + reduceUpRatio)` 且 `advice.sellQty > 0` → `gridSell`，目标数量=`sellQty`；
        - 否则若 `advice.addDownRatio != null` 且 `close ≤ anchor × (1 + addDownRatio)`（`addDownRatio` 为负数，等价下跌触发）且 `advice.buyQty > 0` → `gridBuy`，目标数量=`buyQty`。
        - 锚定价为 null 时：空仓由 `buildBase` 建立锚；有持仓不应为 null（若因数据缺失则用当日 close 初始化并跳过当日交易）。
      - **成交**：`fillPrice == close` 用当日 `close` 立即成交；`nextOpen` 在下一个有交易的交易日开盘成交（见第 7 步撮合），当日先不记账。
      - 锚定价为 `lastAdviceClose` 时：在每日信号计算前把 `anchorPrice[code] = 前一交易日 close`（首日取当日 close 或无信号），成交后不改为成交价；`lastFill` 时成交后 `anchorPrice = 成交价`。
   d. 对所有可交易标的（含无信号者）追加当日 `AccountDailyRow`：`holdQty`、`investCost`、`balance = qty × close`、`profit = balance − investCost`、`prevDate`、三项 delta、`hasBuyTrade/hasSellTrade`、`todayAvgPrice`（成交均价，无成交 null）、`sellTotalCost/sellTotalProfit`。
   e. 计算当日 `equity = cash + Σ(qty × close)`；记录点（基准权益同日计算，见 3.4）。
7. **次日开盘撮合**：在交易日 d 开始时，先处理上一交易日产生的待成交信号（`nextOpen` 模式）：
   - 取当日该代码 qfq `open`；若停牌（volume≤0 或 OHLC 缺失/全相等）或买入遇一字涨停/卖出遇一字跌停 → 放弃该信号（不补单），记录诊断 `skippedReason`（只保存在内存诊断/可选 trade 表 note 不写 skipped 行）。
   - 数量约束：`sellQty = min(signalQty, qty)` 向下取整到 `minLot`；`buyQty = floor(min(signalQty, cash / (price × (1+buyFeeRate))) / minLot) × minLot`，`cash` 为当前可用现金（同一天按代码升序依次扣减）；若为 0 放弃。
   - 成交金额=`price×qty`；买入费用=`amount×buyFeeRate`，卖出费用=`amount×sellFeeRate`。
   - 买入：`cash -= amount+fee`；`investCost += amount+fee`；`qty += qty`。卖出：`avgCost = investCost / qtyBefore`；`costOut = avgCost × qtySold`；`proceeds = amount − fee`；`realizedPnl = proceeds − costOut`；`cash += proceeds`；`investCost -= costOut`；`qty -= qtySold`（qty 归零时 investCost 归 0，避免浮点残值）。`anchorPrice = 成交价`（`lastFill` 模式）。
   - 记录 `BacktestTrade(date, code, side, price, qty, amount, fee, reason, realizedPnl, cashAfter, positionAfter, note)`。
8. **进度与取消**：`run(request, {onProgress, isCancelled})`，每 5 个交易日回调 `progress ∈ [0,1]` 和阶段文案；`isCancelled()` 为 true 时抛 `BacktestCancelledException`，data 层不持久化半成品。
9. **收尾**：`endDate` 当日若为 `nextOpen` 模式，最后一个交易日产生的信号无次日可成交 → 丢弃（不计入交易）；计算 `BacktestStats`，返回结果。

**费用与最小单位口径**：`buyFeeRate/sellFeeRate` 为合并后的比例费率（佣金+过户费+印花税），不设最低佣金（与 PBIX 的近似成本补偿区分；回测可配置）。最小交易单位直接使用 `InstrumentInfo.minLot`（68 开头 200，其余 100）。买入/卖出数量由 `DecisionEngine` 已按最小单位取整，引擎再次按整手取整以防配置/未来变动。

**停牌与缺失**：`PriceBar` 的 `volume` 可空；视为停牌的条件：当日无 bar，或 `open/high/low/close` 任一为空，或 `volume <= 0`，或 `open==high==low==close`。一字板判定需 `preClose`（`PriceBar` 无 `preClose`，由引擎按上一有效收盘缓存计算）：`(open/prevClose − 1).abs() ≥ 0.095` 且 `open==high==low==close`。若 `fillPrice=close`，信号日即成交日，仍需检查停牌/一字板（涨停不买、跌停不卖）。

**无前视**：信号使用交易日 d 收盘数据；`nextOpen` 在 d+1 开盘成交；组合权益在 d 收盘按 d 收盘价估值。基准同样在 `startDate` 后首个有行情交易日按收盘价建仓（不使用未来数据）。

### 3.3 统计口径

| 指标 | 公式 |
|---|---|
| 总收益率 | `endEquity / initialCapital − 1` |
| 年化收益率 | `pow(endEquity / initialCapital, 250 / tradingDays) − 1`，`endEquity<=0` → `-1`；`tradingDays = equity.length` |
| 最大回撤 | 遍历 equity：`dd = 1 − equity / runningPeak`（runningPeak 初始为 initialCapital），取最大值 |
| 胜率 | `realizedPnl > 0 的卖出笔数 / 卖出笔数`；无卖出 → `null` |
| 换手率 | `Σ(买入 amount + 卖出 amount) / 平均权益`，平均权益 = equity 各日 `equity` 均值；无数据 → 0 |
| 费用合计 | `Σ trades.fee` |
| 已实现收益 | `Σ sell trades.realizedPnl` |
| 未实现收益 | `期末持仓市值 − 期末 investCost`（或 `endEquity − cash − investCost`，两者一致；用于展示） |
| 交易笔数 | `trades.length`（买+卖） |
| 基准收益 | `benchmarkEnd / initialCapital − 1`；基准曲线每日记录 |

**买入持有基准**：取 `config.codes` 中在 `startDate` 起首个有有效行情的标的（全部等权）；`startDate` 首个交易日按 qfq 收盘价买入，每个标的分配 `initialCapital / n`，扣除 `buyFeeRate`（允许小数份额，避免整手现金拖累）；此后持有不动，每日按 close 估值至 `endDate`；无有效标的时基准恒为 `initialCapital`，并在 stats 里标注 `benchmarkAvailable=false`。

### 3.4 数据层服务（`packages/data/lib/src/backtest/backtest_service.dart`）

职责：把数据库内容装配成 `BacktestRequest`、在 isolate 跑 `BacktestEngine.run`、保存结果。

```dart
class BacktestRunRequest {
  final String name;
  final BacktestConfig config;
  final int? paramSetId;
}

class BacktestService {
  BacktestService(this.db);
  /// 加载：参数方案（默认 param_sets.is_default=1）、全部追踪标的与关联估值、universe 行情（qfq 从 startDate−预热 到 endDate）、
  /// 交易日历（dim_calendar ∪ 行情日期）、估值历史（按 valuation_name）；计算 dataFingerprint（见下）。
  /// 装配后把纯数据请求传给 isolate 执行 `BacktestEngine.run`，回调 onProgress；成功后事务写入 bt_*。
  Future<BacktestRunSummary> run(BacktestRunRequest request, {void Function(String stage, double progress)? onProgress, CancelToken? cancel});
  Future<List<BacktestRunSummary>> listRuns();
  Future<BacktestResult?> loadRun(int runId);
  Future<void> deleteRun(int runId);
}
```

- **参数快照**：读取 `param_sets` 默认记录（不存在时用 `CalcParams()` 默认值并记录 `paramSetId=null`、version=1）；把 `CalcParams.toJson()` 存入 `bt_runs.params_json`。`calcMode` 固定存 `'v2'`（界面不开放 compat，避免误用；`BacktestConfig` 保留枚举供测试）。
- **行情口径**：`barsByCode` 使用 `fact_quote_adj` 的 qfq OHLC + `volume`；查询范围从「`startDate` 往前推 `max(twoYearDays, 500)` 个有行情的交易日」到 `endDate`。日历为 `dim_calendar` 中该范围内的日期 ∪ 各代码行情日期；若某代码在回测区间内有缺失交易日，视为停牌/无信号，不阻塞其它代码。
- **指数行情**：为 `universe` 标的 `index_code` 对应的 `DimIndices` 也加载 qfq bars（作为 `IndicatorEngine` 可用的 `investIdx` 行情），`instruments` 中包含这些指数条目（`isInvest=false`），因为 `ThresholdEngine` 的估值修正/指标差比例会查对应指数指标。
- **估值**：`fact_valuations` 全量（或从预热起点至今）按 `valuation_name` 装入 `ValuationStore`（复用 `core_calc` 现有 `ValuationRecord/ValuationStore` 语义；`source` 不影响取数优先级，同日多条按现有加载规则去重——与 `CalcPipeline._loadValuations` 保持一致，抽取共享方法 `loadValuationStore(db, valNameByCode)` 到 `calc_data_loader.dart`，管线与回测共用）。
- **数据指纹**：`sha256(canonicalJson({startDate,endDate,codes,params,mode,fillPrice,anchor,initialCapital,feeRates, lastQuoteDatesByCode, barsCountByCode, valuationsMaxDate}))`；结果页若当前库指纹≠运行记录指纹，显示「输入数据已变化，可重跑」提示。
- **隔离线程**：沿用 `background_jobs.dart` 的 isolate 入口模式；`BacktestRequest` 由基本类型/可序列化模型组成，跨 isolate 传递（`Isolate.run` 或现有 `compute` 封装）。取消通过 `SendPort`/`CancelToken` 轮询；取消/异常时不写 `bt_*`（或只写 `status='failed'` 的 run 记录？**决定：不写任何记录**，界面提示已取消；仅调试日志写 `sync_logs` 以外不落表）。
- **持久化事务**：成功后单事务插入 `bt_runs`、批量 `bt_trades`（每 500 条）、`bt_equity`（每 500 条）；失败回滚，不留孤儿。

### 3.5 数据库表与迁移（`packages/data/lib/src/tables/tables.dart`）

```dart
class BtRuns extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get createdAt => text()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text()();
  TextColumn get codesJson => text()();          // ["510300","510500"]
  IntColumn get paramSetId => integer().nullable()();
  TextColumn get paramSetName => text().nullable()();
  IntColumn get paramVersion => integer().nullable()();
  TextColumn get paramsJson => text()();
  TextColumn get mode => text().withDefault(const Constant('v2'))();
  TextColumn get fillPrice => text()();          // nextOpen | close
  TextColumn get anchorMode => text()();         // lastFill | lastAdviceClose
  RealColumn get initialCapital => real()();
  RealColumn get buyFeeRate => real()();
  RealColumn get sellFeeRate => real()();
  TextColumn get summaryJson => text()();        // BacktestStats 序列化
  TextColumn get dataFingerprint => text().nullable()();
  TextColumn get note => text().nullable()();
}

class BtTrades extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get runId => integer()();
  TextColumn get date => text()();
  TextColumn get code => text()();
  TextColumn get side => text()();                // buy | sell
  TextColumn get reason => text()();              // buildBase | gridBuy | gridSell
  RealColumn get price => real()();
  RealColumn get qty => real()();
  RealColumn get amount => real()();
  RealColumn get fee => real()();
  RealColumn get realizedPnl => real().nullable()();
  RealColumn get cashAfter => real()();
  RealColumn get positionAfter => real()();
  TextColumn get note => text().nullable()();
}

class BtEquity extends Table {
  IntColumn get runId => integer()();
  TextColumn get date => text()();
  RealColumn get equity => real()();
  RealColumn get cash => real()();
  RealColumn get marketValue => real()();
  RealColumn get benchmark => real()();
  RealColumn get drawdown => real()();            // 0~1
  @override
  Set<Column> get primaryKey => {runId, date};
}
```

- 注册到 `@DriftDatabase(tables: [...])`；`schemaVersion = 3`；`onUpgrade` 增加 `if (from < 3) { await m.createTable(btRuns); await m.createTable(btTrades); await m.createTable(btEquity); }`；`_indexStatements` 追加：
  - `CREATE INDEX IF NOT EXISTS idx_bt_trades_run_date ON bt_trades(run_id, date)`
  - `CREATE INDEX IF NOT EXISTS idx_bt_equity_run_date ON bt_equity(run_id, date)`
- `bt_equity` 主键 `(run_id,date)` 已覆盖按 run 查询；`onCreate` 走 `m.createAll()` + `_createIndexes()`。**不要**给 `bt_*` 建外键级联（Drift 默认无 FK 声明；删除时显式三表同事务删除，避免迁移差异）。
- 运行 `dart run build_runner build --delete-conflicting-outputs` 重新生成 `database.g.dart`；测试用 `AppDatabase.memory()` 建表，迁移测试用 `NativeDatabase` 临时文件从 schema 2 建旧表再 `openAppDatabase` 升级。

### 3.6 回测界面（`app/lib/src/pages/backtest_page.dart`）

- 导航：`app.dart` 现有 5 页加入第 6 页「回测」（图标 `Icons.science_outlined` 或 `show_chart`）；`AppController` 暴露 `backtestService`/任务状态。
- 配置区（Card）：
  - 区间：SegmentedButton（近 1 年 / 近 3 年 / 全部 / 自定义），自定义时两个日期选择器；默认「近 1 年」，结束日=最新交易日。
  - 标的：`Wrap` 多选 Chips（来自追踪标的且 `is_invested=true`），附「全选」「清空」；默认全选。
  - 参数方案：下拉显示 `param_sets` 默认方案（名称 + version）；下方灰字展示 `beta/关键参数` 摘要；不提供编辑（去参数页改，提示「修改参数后需重新运行」）。
  - 成交价口径：Radio（次日开盘=默认 / 当日收盘）；锚定价：Radio（上次成交价=默认 / 上次建议日收盘）。
  - 初始资金（默认 200000）、买入费率（0.0003）、卖出费率（0.0013）输入框，带范围校验（0~0.05）。
  - 「开始回测」按钮；运行中变为进度条（stage + `x/y 交易日`）+「取消」按钮；禁用表单。通过 `AppController.runBacktest` 调 `BacktestService.run`，不阻塞其他页面。
- 结果区（选中的 run）：
  - 顶部：运行名/时间/区间/参数版本/成交口径/锚定 + 若指纹变化显示提示；KPI 卡：总收益率、年化、最大回撤、胜率、换手率、费用、成交笔数、基准收益（策略 vs 基准差）。
  - 图表：权益曲线（策略 vs 买入持有）+ 回撤曲线（复用 `LineChart`，十字光标）。
  - Tab：成交明细（日期倒序分页 50，列：日期/代码/方向/原因/价格/数量/金额/费用/已实现收益/成交后现金/成交后持仓）、每日权益（日期/现金/市值/权益/基准/回撤）。
  - 按钮：「导出结果」（3.3）、「删除本次运行」（确认对话框，提示只删回测结果不影响生产数据）。
  - 右侧/下方：历史运行列表（时间、区间、标的数、总收益、基准、年化、最大回撤），点击打开、删除；空列表显示引导。
- 空态/错误态：未选标的/区间不合法在表单内联提示，不发请求；后端异常经 `SensitiveRedactor` 后展示 SnackBar/错误卡；取消后保留表单与上次结果。

### 3.7 性能目标与优化点

- 1 年 × 80 标的回测目标 ≤ 5s（桌面）；10 年 × 80 标的 ≤ 30s。
- 热点：每日重建 `DecisionEngine` 与 `InstrumentHistory`。首版按口径正确优先；若超预算，按以下顺序优化：① 复用 `ThresholdEngine`（已设计一次构造）；② `InstrumentHistory` 增量维护而非每日从 0 构建（需保证与 `fromAccount` 输出完全一致，加对拍测试）；③ 指标预计算已一次完成；④ 批写入 `bt_*` 每 500 行。
- isolate 传参避免传巨大对象多次拷贝：把 `BacktestRequest` 合成为单次 `Isolate.run` 闭包参数；进度节流为每 5 个交易日或 ≥200ms 一次 `SendPort` 消息。

---

## 4. 扩展能力设计

### 4.1 K 线形态（`packages/core_calc/lib/src/kline_patterns.dart`）

```dart
class KlinePatternEngine {
  /// 对每根 K 线（下标 i）给出当日确认的形态名（中文或稳定枚举字符串），按 bars 顺序返回与 bars 等长的列表。
  static List<List<String>> recognize(List<PriceBar> bars);
}
```

- 判定使用 qfq `open/high/low/close`（无复权信息时直接用传入 bars）；`body=|close−open|`，`range=high−low`，`upper=high−max(open,close)`，`lower=min(open,close)−low`，方向 `bull=close≥open`（十字星用 `body <= 0.1×range`）。
- 12 种形态与规则（阈值常量集中定义，便于微调；所有比例均以 `range>0` 为前提，`range==0` 跳过）：
  1. **十字星**：`body ≤ 0.1×range`。
  2. **锤子线**：`lower ≥ 2×body` 且 `upper ≤ 0.25×range` 且 `body/range ≤ 0.35`（出现在下跌后：前 3 日累计跌幅<0，非必须但用于区分上吊线）。
  3. **上吊线**：同锤子线实体条件，但出现在上涨后（前 3 日累计涨幅>0）且 `close<open`。
  4. **流星线**：`upper ≥ 2×body` 且 `lower ≤ 0.25×range` 且 `body/range ≤ 0.35`，出现在上涨后。
  5. **倒锤子**：同上影线条件，出现在下跌后。
  6. **看涨吞没**：前阴后阳，`open_t ≤ close_{t−1}` 且 `close_t ≥ open_{t−1}`，两实体均非十字星。
  7. **看跌吞没**：前阳后阴，`open_t ≥ close_{t−1}` 且 `close_t ≤ open_{t−1}`。
  8. **乌云盖顶**：前阳后阴，后开盘高于前收盘，后收盘 < 前实体中点且 > 前开盘。
  9. **刺透**：前阴后阳，后开盘低于前收盘，后收盘 > 前实体中点且 < 前开盘。
  10. **孕线**：`max(open_t,close_t) ≤ max(open_{t−1},close_{t−1})` 且 `min(open_t,close_t) ≥ min(open_{t−1},close_{t−1})`，且后实体 < 前实体。
  11. **启明星**：3 根，前大阴、中十字星/小实体（`body≤0.3×range` 且收盘低于前收盘），后阳且收盘 > 前实体中点。
  12. **黄昏星**：3 根，前大阳、中十字星/小实体（收盘高于前收盘），后阴且收盘 < 前实体中点。
- 输出：`IndicatorRow` 新增 `List<String> klinePatterns = const []`；`IndicatorEngine.compute` 末尾调用 `KlinePatternEngine.recognize(bars)` 填充；`calc_pipeline._indicatorToJson` 追加 `'klinePatterns': r.klinePatterns`。**不**写新列，不改 `FactThresholdDaily/FactDecisionDaily`；指标列表/导出可展示该字段。
- 兼容性：只新增可选字段，所有现有构造调用无需修改（默认 `const []`）；对拍/决策不受影响。

### 4.2 估值自动抓取（`packages/data/lib/src/sync/valuation_provider.dart` 或 `valuation/`）

```dart
class ValuationInput {
  final String indexCode; final String date;
  final double? pePbPct, roe, prosperity;
}
abstract class ValuationProvider {
  String get name;
  Future<List<ValuationInput>> fetch(String indexCode, String indexName, {required String startDate, required String endDate});
}

/// 通用 HTTP JSON 适配器：GET {endpoint}?indexCode=...&indexName=...&start=...&end=...
/// 期望返回 {"data":[{"date":"2026-12-22","pePbPct":0.35,"roe":0.12,"prosperity":55}]}，HTTP 200 且 data 为数组。
class HttpJsonValuationProvider implements ValuationProvider { ... }
```

- 配置来源：`app_meta` 表键 `valuation_api.endpoint`、`valuation_api.token`（可选，请求头 `Authorization: Bearer <token>`）；数据管理页「估值接口设置」弹窗填写并保存（token 脱敏展示，不写日志）；未配置 endpoint 时入口禁用并提示「未配置估值接口」。
- 服务 `ValuationSyncService`：参数为 `{indexNames: 选中的估值名称列表, start, end, overwriteManual=false}`；对每个指数调用 provider，逐条校验日期格式/数值范围（`pePbPct,roe ∈ [0,1]`，`prosperity ∈ [0,100]`），用 `computeUndervalueRatio(pePbPct, roe, prosperity)` 合成 `undervalue_ratio`（`core_calc` 已导出，data 可依赖）；以 `(index_name,date)` 判断是否存在：若已存在且 `source != 'api'` 默认跳过并计数 `skippedExisting`；若已存在且 `source=='api'` 则更新；新增/更新统一 `batchId = 'val_${timestamp}'`、`source='api'`。
- 失败处理：单指数失败记 `sync_logs(kind='valuation_api', target=indexName, ok=false, message=脱敏)`；全部失败/网络超时（超时 10s、单次重试 1 次）返回失败清单，界面提示「可继续手工录入」；不删已有估值。
- 重算触发：估值变化后调用现有 `TrackingService.invalidateCalc`/`CalcPipeline` 逻辑（与手工录入路径一致）；若无法确定受影响标的，全量重算 L5/L6 并说明。新增条目不影响 `fact_quote_*` 与 L2/L3。

### 4.3 统一导出（`packages/data/lib/src/export/export_service.dart`）

```dart
enum ExportFormat { xlsx, csv }
class ExportMeta {
  final String title;           // 如「复盘-持仓收益」「决策台」「回测结果」
  final String exportedAt;      // ISO
  final String dataDate;        // 最新数据日期
  final String? paramName; final int? paramVersion; final String? mode;
  final String? instrument; final String? range;
  final String? watermark;      // 「敏感数据：含家庭持仓与交易信息，请勿外传」
}
class ExportService {
  ExportService({required this.exportDir});
  Future<File> exportTable({required String baseName, required ExportMeta meta, required List<List<Object?>> rows, ExportFormat format = ExportFormat.xlsx, Map<String, List<List<Object?>>>? extraSheets});
  Future<File> exportReviewTab({...});
  Future<File> exportBacktest(int runId, {ExportFormat format});
}
```

- xlsx 生成复用 `excel` 包（data 已在依赖中）：首 sheet 为数据；前 5 行为元信息（标题、导出时间、数据日期、参数方案/版本、口径/区间/标的、敏感提示），第 6 行为表头；`extraSheets` 用于回测（`摘要`、`成交明细`、`每日权益`、`配置`）与计算过程分组。CSV 为 UTF-8 with BOM（Excel 中文兼容），同样前 5 行元信息、双引号转义。
- 导出范围：决策台当前筛选后的全部行、计算过程当前 group 全部行（按页循环查询或专用全量查询，避免只导出当前页）、复盘当前 Tab 的全部序列/明细、建议版本当前版本全部明细、回测摘要+成交+权益。空数据：仍生成只含元信息+表头的文件。
- 目录：`<appDataDir>/exports/`（通过 `paths.dart` 的应用数据目录，不用 `家庭财务`）；文件名 `{baseName}_{yyyyMMdd_HHmmss}.{xlsx|csv}`；界面显示完整路径；「打开所在文件夹」调用 `Process.run('explorer.exe', ['/select,', file.path])`（Windows；非 Windows 平台显示路径即可）。
- 与页面集成：各页面导出按钮异步调用 `ExportService`，成功后 SnackBar（含路径与敏感提示），失败用 `fmtError`。

---

## 5. 测试设计

| 层 | 文件（建议） | 覆盖 |
|---|---|---|
| `core_calc` 回测单测 | `packages/core_calc/test/backtest_engine_test.dart` | 建底仓、买/卖触发、现金不足、最小 68=200/其余=100、停牌/一字板、费用/realizedPnl、两种锚定/两种成交价、统计（年化/回撤/胜率/换手）、基准、取消异常、黄金场景 |
| `core_calc` 形态单测 | `packages/core_calc/test/kline_patterns_test.dart` | 12 种形态正反例、边界（range=0、样本不足）、`IndicatorEngine` 输出带字段但不改变既有指标数值 |
| data 回测服务/表 | `packages/data/test/backtest_service_test.dart`、`backtest_tables_test.dart` | 内存库 run 落库/读取/删除、删除不影响 fact 表、v2→v3 迁移、参数快照、数据指纹变化、估值加载与管线一致 |
| data 复盘查询 | `packages/data/test/review_queries_test.dart` | 各 Tab 查询、账户过滤、区间、空值/JSON 缺字段容错、卖出/增量不重复计数、决策日不足 N 日、估值无记录 |
| data 导出 | `packages/data/test/export_service_test.dart` | xlsx/csv 元信息行、表头、空数据、多 sheet、文件名/目录、CSV 转义 |
| data 估值接口 | `packages/data/test/valuation_sync_test.dart` | 本地 HttpServer mock：成功写 `source='api'`、不覆盖手工、失败写日志并保留手工、范围校验、未配置 endpoint |
| app widget | `app/test/review_page_test.dart`、`backtest_page_test.dart`、`export_button_test.dart` | 5 Tab 切换、加载/空/错误、窄屏不溢出、筛选重载、配置校验、进度/取消态、结果 KPI 与成交表、导出按钮调起（mock service） |
| 回归 | 现有 `tools/parity` 流程 + 新增 `v2` 指纹脚本（或测试） | compat 对拍不变；v2 最新交易日决策关键字段哈希与 v0.1 基线一致；schema 迁移后 fact 表行数不变 |

**回归基线方法**：合入前在 v0.1 代码上导出/硬编码一份 `v2` 决策指纹（对测试库或本地库最新日 `fact_decision_daily` 按 `(code,date)` 排序，取 `buy_order_qty, sell_order_qty, up_step, down_step, build_base_flag, adjust_flag` 等序列化 SHA-256），写入 `core_calc`/`data` 的黄金测试或 `tools/parity` 断言；不得用「重新计算后的结果」自证，应与 v0.1 构建产物比对。K 线字段追加不参与指纹字段集合。

---

## 6. 风险、取舍与未决项

1. **回测与生产账本的差异**：回测采用合成单账户账本、费用合并费率与 qfq 价格，不模拟真实交易流水中的除权行/红利税；结果用于参数相对比较而非精确复刻实盘账户。设计上在回测结果页显式标注口径，并把配置快照存入 `bt_runs`。
2. **每日重建 `DecisionEngine` 的性能**：见 3.7；若优化导致口径变化，必须用历史回测结果对拍（同配置下优化前后 trades/equity 完全一致）。
3. **`ParamSet` 只有默认一条**：v0.2 不扩展多方案管理；回测 UI 选择默认方案并快照。若用户需要保存多套参数，单独立需求（可放 v0.3）。
4. **需要核实的小口径**：`IndicatorEngine` 现有 `IndicatorRow` 是否已有波动率字段名（`vol1d/vol7d`），振幅展示若缺 `preClose` 用 `fact_quote_raw.pre_close` 而非猜测；`DecisionEngine` 的 `buildBasePosition` 当前不检查持仓数量——回测按需求 2.3 显式限定「空仓时才建底仓」，这是回测规则，不修改生产公式。
5. **估值接口**：不指定具体供应商，不内置抓取网页爬虫；通用 JSON 适配器需要用户自备端点与数据格式，文档在 `docs/06` 给出示例。
6. **导出文件位置**：统一放应用 `exports/` 而非系统保存对话框（暂不引入文件选择插件），用户可打开所在文件夹；如后续需要任意路径另存，再单独引入 `file_selector`。

---

## 7. 文档同步清单（实现完成时）

- 口径/回测公式 → `docs/05-算法口径`、本 design、`docs/03` 第 11 节；本次如不改既有公式则只需补回测与形态说明到 `docs/05`。
- 数据流/新表 → `docs/04-数据模型`、`docs/06-数据接入`、`.kiro/steering/tech.md`。
- 界面 → `docs/07-界面设计`、`docs/09-用户手册`、`README.md`。
- 进度 → `.kiro/specs/v0.2-review-backtest/tasks.md` 勾选、`CHANGELOG.md`、`AGENTS.md`；运行 `check-spec.ps1` 确认 0 错误 0 警告。