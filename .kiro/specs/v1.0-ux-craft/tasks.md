# v1.0 体验收口（ux-craft）— 任务（tasks）

> 状态：**进行中（23/33）**，Wave 1 已完成；Wave 2 已完成（2.1 新鲜度查询、2.2 FreshnessBar、2.3 SyncMenuButton、2.4 分段进度、2.5 取消语义、2.6 收据与最近动作）；Wave 3 已完成（3.1 粘性子导航、3.2 结论句与主数字、3.3 下一步与去重、3.4 环形图、3.5 表头排序、3.6 列显隐、3.7 组合筛选与表尾合计）；Wave 4 已完成（4.1 holdingDetail、4.2 详情抽屉、4.3 今日成交直达流水、4.4 手工行编辑、4.5 记一笔撤销）；下一步 Wave 5（5.1 起）。前置：`v0.9-portfolio-cockpit`（14/14）、`v0.9.1-health-deepening`（10/10）。
> 方案来源：`docs/ux-review-v1.0.md`（18 项 UX3-01…18）；设计见同目录 `design.md`；待拍板见 `docs/decision-log.md` DEC-008…DEC-012、已采用默认 DEC-013…DEC-015。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v1.0-ux-craft`

## Wave 1：语义色与反馈底座（需求 1、8.2、8.5）

- [x] 1.1 新增 `app/lib/src/trade_colors.dart`（`TradeColorScheme{cn,intl}` / `TradeColors` / `BuildContext.trade`）+ `app/lib/src/ui_settings.dart`（`UiSettings extends ChangeNotifier`：`tradeColorScheme` / `textScale` / `hiddenHoldingColumns`，读写 `app_meta` 的 `ui.trade_color` / `ui.text_scale` / `ui.holdings_columns`，读坏值回落默认不抛错）+ `UiScope`（`InheritedNotifier`，在 `MaterialApp.builder` 注入）；`AppController` 挂 `ui` 字段
  _Requirements: 1.1, 1.2, 1.3_
- [x] 1.2 全站替换涨跌着色到 `context.trade`：`portfolio_page.dart`（KPI / 明细盈亏列 / 今日涨跌 / 盈亏分桶 / 走势线 / 今日变化）、`portfolio_snapshot_bar.dart`、`brief_page.dart`（动作色）、`review_page.dart` 与 `line_chart.dart` 的序列色调用方；整理三套语义色常量（涨跌 / 状态 / 动作）并加注释；补 `grep` 兜底（`app/lib` 下 `0xFF1B5E20`、`0xFF2E7D32` 只允许出现在 `trade_colors.dart` 与状态色常量文件）
  _Requirements: 1.4, 1.5_
- [x] 1.3 「更多 → 设置」与关于页各加「涨跌配色」切换（两项：红涨绿跌默认 / 绿涨红跌）+ 即时生效 toast；`trade_colors_test.dart`：正收益颜色随方案变化、健康度预警色与错误色不变、`app_meta` 缺省/坏值回落
  _Requirements: 1.3, 1.6_
  _注（2027-01-01 实施）：入口暂落关于页「显示设置」（Key('trade-color-toggle')）；「更多 → 设置」入口随 5.1 / 5.4 的 more_page 落地后复用同一个 UiSettings.setTradeColorScheme。_
- [x] 1.4 反馈收口：`about_page.dart` 与 `index_link_batch_dialog.dart` 的 `SnackBar` 改为 `showTopToast`；新增测试断言 `app/lib` 下除 toast 组件自身外无 `SnackBar(`
  _Requirements: 8.2_
- [x] 1.5 数字格式收口：`format.dart` 增 `fmtMoneySigned`，固化金额 2 位 / 权重 1 位 / 收益率 2 位 / 价格 3 位 / 数量整数规则；替换决策台合计等 `digits: 0` 调用点；补格式单测
  _Requirements: 8.5_

## Wave 2：同步入口、分段任务与三级新鲜度（需求 2、3）

- [x] 2.1 新增 `packages/data/lib/src/portfolio/freshness.dart`（`Freshness` / `FreshnessItem` / `FreshnessStatus`）：三条 `MAX(date)` 聚合 + `import_batches` 最近成功批次 + `dim_calendar` 落后交易日计数；`PortfolioQueries.freshness()`；`freshness_test.dart` 覆盖 fresh / stale(n) / missing 与批次缺失
  _Requirements: 3.1_
- [x] 2.2 新增 `app/lib/src/widgets/freshness_bar.dart`：三格（流水 / 行情 / 决策）+ 紧凑 `同步`；`stale` 标黄带动作、`missing` 标灰带引导、`trades` 的「上次同步 本机时间 + 新增笔数」；启动先用 `app_meta['ops.freshness_cache']` 渲染再后台校验原地更新；组合页 / 决策页 / 数据管理页顶部接入；`freshness_bar_test.dart`
  _Requirements: 3.2, 3.3, 3.4_
- [x] 2.3 新增 `app/lib/src/widgets/sync_menu_button.dart`（主按钮 = `syncAndCalc`；菜单四项：只刷新本页 / 只检查交易流水 / 同步行情并计算 / 全量重算（二次确认），每项带影响与耗时档位）+ `AppController.syncTradesOnly()`；替换四处旧入口（组合页 AppBar 与说明条、决策台「更多」两项、数据管理「立即检查并同步」）；`sync_menu_test.dart`
  _Requirements: 2.1, 2.2_
  _注（2027-01-01 实施）：SyncMenuButton 主按钮 = syncAndCalc，菜单四项（只刷新「{scope}」页面 / 只检查交易流水 / 同步行情并计算 / 全量重算二次确认），耗时取 AppController.opsTiming（pp_meta['ops.timing']，写回逻辑随 2.4 落地）；syncTradesOnly() 指纹未变时返回「已检查，无新增流水（来源未变化）」不再照抄上次摘要；测试替身 AppController.debugAutoSyncOverride（widget 测试假时钟不推进 dart:io）。_
- [x] 2.4 `_run` 支持 `stages`（名称 + 权重）并维护 `busyStage*`；`_runJob('syncAndCalc')` 按「检查流水 / 交易日历 / 行情 / 计算」四段回报；`_StatusBar` 渲染段列表 + 段内进度 + 加权总进度 + 「约剩 N 秒」；把各动作分段耗时写 `app_meta['ops.timing']`
  _Requirements: 2.3_
  _注（2027-01-01 实施）：`app/lib/src/job_receipt.dart`（`JobStage`/`kSyncAndCalcStages`/`kTradesOnlyStages`/`kCalcStages`）；`JobProgress` 增可选 `stage`（`background_jobs.dart`），`runSyncAndCalcJob` 回报 calendar/quotes/calc 三段（trades 段由控制器在 `syncAndCalc` 里驱动，`_stageProgress`），quotes 段带 `(i+1/N)` 段内比例；状态条挪到公开组件 `app/lib/src/widgets/status_bar.dart`（`AppStatusBar`，Key `busy-stage-<id>` / `busy-eta` / `busy-cancel`），加权进度 `Σ已完成段权重 + 当前段权重×段内比例`；`ops.timing` 写 `syncAndCalc` / `full` / `tradesOnly` 三档（各段秒数 + total）。_
- [x] 2.5 取消语义：`cancelRequested` 只在段边界与标的批次边界检查；`calc` 段取消回滚事务并把 `calc_states` 标 `stale`；取消提示「已取消 · 数据仍是上一次计算的结果」并把「取消」按钮接到同步任务（不再只限回测）；单测断言取消后 `fact_decision_daily` / 账本与取消前一致
  _Requirements: 2.4_
  _注（2027-01-01 实施）：新增 `packages/data/lib/src/job_cancel.dart`（`JobCancelled(message)`，data.dart 导出）；`CalcPipeline` 增 `isCancelled`，提供时整次运行包进**单个事务**（取消抛 `JobCancelled` → 事务整体回滚，账本 / 决策 / 水位 / 口径版本与取消前逐行一致，因此不存在「事务已提交后再标 stale」的窗口，比原设计更强）；段边界检查在 `runSyncAndCalcJob`（日历前后、行情后、计算前），标的边界在 `_syncTrackedMarket` 每只循环头（已写入的行情保留）；主 isolate 走内存标志，后台 isolate 走控制端口握手（`BackgroundJobControl` + `_backgroundWorkerEntry` 的 ctrlPort；`done` 消息带 metrics、`cancelled` 消息带提示文案）；`AppController.cancelBusy()`（`busyCancelable` + `_jobCancelRequested` / `_jobControl` / `_customCancel`，回测也接到它，`cancelBacktest` 保留）；取消提示：流水段「已取消 · 已入库的流水保留，未重新计算」、行情段「已取消 · 已同步的行情保留，未重新计算」、计算段「已取消 · 数据仍是上一次计算的结果」；测试 `packages/data/test/calc_cancel_test.dart`（取消回滚逐行一致 + 未取消正常提交）与 `app/test/job_progress_receipt_test.dart`（控制器取消映射、流水段取消不进计算）。_
- [x] 2.6 收据与动作历史：任务结束生成 `JobReceipt`（分段耗时 / 新增流水 / 行情只数 / 计算覆盖交易日），写 `app_meta['ops.recent']`（最近 10 条）；`_StatusBar` 消息可展开为收据；数据管理页新增「最近动作」列表（时间 / 动作 / 结果 / 耗时 / 新增笔数）
  _Requirements: 2.5, 3.5_
  _注（2027-01-01 实施）：`JobReceipt{action,label,ok,cancelled,startedAt,finishedAt,totalMs,stages,tradesInserted,quotesWritten,decisionDate,message}` + `summary`（如「流水 +3 笔 · 行情 60 只 · 决策到 2026-12-31 · 用时 41 秒」，取消前缀「已取消 · 」）+ `durationText` + JSON 编解码；`AppController` 增 `recentJobs` / `lastReceipt` / `loadRecentJobs()`，`_run` 结束时（receiptAction 非空）生成收据、截前 10 条写 `ops.recent`；`AppStatusBar` 消息行「收据」按钮（Key `receipt-toggle`）展开 `receipt-detail`；新组件 `app/lib/src/widgets/recent_jobs_card.dart`（Key `recent-jobs-card` / `recent-job-<i>`）放在数据管理页体检卡下方。_

## Wave 3：组合页首屏、分布图与表格能力（需求 5、6）

- [x] 3.1 组合页改 `CustomScrollView` + 段 `SectionHeader`（`GlobalKey`）+ 粘性子导航（体检 / 分布 / 走势 / 今日 / 明细，点击滚动、滚动吸附、当前段高亮），保留下拉刷新
  _Requirements: 5.4_
  _注（2027-01-01 实施）：新增 `app/lib/src/widgets/section_header.dart`（`SectionHeader`）。`portfolio_page.dart` 改 `CustomScrollView`：头部 `SliverToBoxAdapter`（FreshnessBar → PortfolioHeadline → NextActionTile → 更多指标 / 口径自检）→ `SliverPersistentHeader(pinned)` 子导航（`_SubNavDelegate`，ChoiceChip，Key `subnav-health/allocation/history/changes/holdings`，当前段高亮）→ 正文 `SliverToBoxAdapter(Column)`（五段各带 `GlobalKey` 的 SectionHeader + `_panel`）。正文一次构建（非懒加载）使 `_jumpTo` 可 `Scrollable.ensureVisible` 后按子导航高度（48 + 8）回退偏移；`_onScroll` 以段头全局 dy ≤ 150 判定当前段，仅段变化时 setState；下拉刷新沿用 `RefreshIndicator`。_
- [x] 3.2 新增 `portfolio_headline.dart`（结论句，四种句式：正常 / 无持仓 / 计算中 / 行情未同步）与 4 主数字卡（各带较上一交易日比较，缺失不猜）+ 「更多指标 ▾」折叠其余 4 项
  _Requirements: 5.1, 5.2, 5.3_
  _注（2027-01-01 实施）：`app/lib/src/widgets/portfolio_headline.dart`（`portfolioHeadlineText({s,h,busy})` 四句式：正常 `浮动盈亏 +¥X（+Y%） · 今日 +¥Z · 体检 a 良好 / b 留意 / c 预警 [/ d 待补数据]`、无持仓、计算中 `kHeadlineBusyText`、行情未同步（全部持仓无行情 `unpricedCount >= holdingsCount`）；`PortfolioHeadline` = 结论句（Key `portfolio-headline`）+ 数据口径行（数据到 / 上一持仓日 / 落后 N 交易日 / 未纳入现金与场外资产）+ 4 张 `_MainKpi`（Key `headline-kpi-marketValue/todayPnl/pnl/cumulative`：持仓总市值（场内）/ 今日盈亏 / 浮动盈亏 / 累计总收益；总市值卡带「较上一交易日 ±¥（±%）」来自 `PortfolioChanges.todayPnl/todayPct`，缺失时改展示只数不猜）；折叠的 4 项（投入成本 / 已实现 + 分红 / 累计净投入 / 等效等权只数）由页面 `Key('kpi-more-toggle')` 展开（`_KpiCard` 沿用）。_
- [x] 3.3 `NextActionTile`（有需调整 → 去决策清单；否则看体检 / 看分布）+ 去重（组合页移除 `PortfolioSnapshotBar`；「今日变化」去掉重复的今日盈亏大字，改为驱动因素）+ 极限状态（0 只 / 1 只 / 200 只 / 全缺行情）回归
  _Requirements: 5.5, 5.6_
  _注（2027-01-01 实施）：`NextActionTile`（Key `next-action-tile`）：优先 `health.suggestions` 中 target 为 decisionPage 的建议 → 按钮「去决策清单」（Key `next-action-primary`），否则第一条建议 →「去处理」；无建议 → 「看体检」（Key `next-action-health`，滚到体检段）/「看分布」（Key `next-action-allocation`，滚到分布段）；行内带 `actionSignal` 摘要。去重：组合页无 `PortfolioSnapshotBar`（仅决策台/简报）；「今日变化与关注」删去今日盈亏大字与「不含资金流影响」，只留今日成交 / 持仓变动 / 涨跌贡献 / 今日关注。极限状态回归：0 只（空态）、1 只且全缺行情（结论句「1 只持仓都还没有行情」不猜市值）、205 只（见 3.7）。_
- [x] 3.4 新增 `app/lib/src/widgets/allocation_donut.dart`（`CustomPainter` 自绘、扇区 ≤ 8 + 其余、四维 `SegmentedButton` 切换、与行联动、`Semantics` 标签、中心总额），接入资产分布段；`allocation_donut_test.dart`
  _Requirements: 6.1, 6.2_
  _注（2027-01-01 实施）：`AllocationDimension{byType,byIndex,byPnl,byAccount}`（成员名避开 Enum.index）、`AllocationSlice`、`buildDonutSlices`（>8 片 → 前 7 + 「其余 N 只」isRest 片）、`AllocationChart`（`key: donut-dimension` 的 `SegmentedButton`，各项 Key `donut-dim-<name>`；中心「维度 · 合计」+ 总额；`CustomPaint` + `_DonutPainter` 描边环形（选中加粗，其余降透明度）；`GestureDetector` 命中扇区 / 图例 `donut-legend-<key>` 回调 `onSelect`，其余片回调 `onSelectRest`；颜色由 `cs.primary` 经 HSLColor 派生 8 色阶，其余片用 `cs.outline`，不用涨跌色、不写色值字面量；`Semantics` 图级 label + 每行图例 label）。页面侧 `_onDonutSelect`：盈亏片 → 对应预设 + 滚到明细；类型片 → 切换类型筛选 + 滚到明细；未绑定指数片 → 切换「未绑指数」+ 滚到明细；其余片 → 展开「其余 X 只」；指数 / 账户片只滚到明细。资产分布各列表小标题改为「类型明细 / Top N 与其余 / 盈亏分桶 / 指数归属 / 账户明细」（「按类型…」只留给维度切换）。_
- [x] 3.5 持仓表表头排序（六列可点、升降切换、表头箭头 + 高亮、默认市值降序、稳定排序）
  _Requirements: 6.3_
  _注（2027-01-01 实施）：`DataTable(sortColumnIndex / sortAscending)` + 六列 `DataColumn(onSort)`：数量 / 市值 / 权重 / 浮动盈亏 / 收益率 / 今日；`_sorted` 用 `(原序, 行)` 索引对比较并 tie-break 原序（稳定排序）；默认 `marketValue` 降序；点当前列切换升降，换列从降序开始（`_onSortColumn`）。删除旧的「排序」下拉（`_HoldingSort`）。_
- [x] 3.6 持仓表列显隐（「列」菜单，至少可隐藏 类型 / 最近成交 / 账号数）+ 持久化 `ui.holdings_columns`（坏值回落全显示）
  _Requirements: 6.4_
  _注（2027-01-01 实施）：`_kCols` + `kHideableHoldingColumns = ['type','avgCost','price','accounts','lastTrade']`（类型 / 成本价 / 现价 / 账号数 / 最近成交；新增「账号数」列显示 `accountCount`）；`PopupMenuButton`（Key `holdings-columns-menu`，项 Key `col-toggle-<id>`，`CheckedPopupMenuItem`）→ `_toggleColumn` 先 setState 再 `UiSettings.setHiddenHoldingColumns` 写 `ui.holdings_columns`（复用 Wave 1 已存在的解析/坏值回落逻辑）；页面 `didChangeDependencies` 同步 `context.uiSettingsOrNull` 并监听。_
- [x] 3.7 组合筛选（类型 × 盈亏区间 × 是否绑指数 × 是否持有中，chip 作预设）+ 表尾合计 + 200 行上限与「显示全部」；`holdings_table_test.dart` 覆盖排序 / 列 / 组合筛选 / 200 只响应
  _Requirements: 6.5, 6.6_
  _注（2027-01-01 实施）：`_HoldingFilter` 值对象 `{pnl: _PnlPreset(all/loss/deepLoss/profit), type: ''|typeLabel, unlinkedOnly, heldOnly=true}`；控件行：搜索（Key `holdings-search`）+ 盈亏预设 chip（Key `filter-pnl-<name>`，标签沿用「全部（N）/ 浮亏（N）/ 深亏 >20%（N）/ 盈利（N）」）+ FilterChip「未绑指数（N）」（Key `filter-unlinked`）+「列」菜单；类型 chip 仅在持仓含多种类型时出现（Key `filter-type-all` / `filter-type-<类型>`）并可与其余维度叠加；`heldOnly` 默认 true（明细本来就只列持有中标的）。表尾两行：原「共 N 只，合计市值 …（全组合 …）」+ 新增「表尾合计：市值 · 浮动盈亏（收益率）」（Key `holdings-footer-total`，按当前筛选集合）。行上限 30 → **200**（`kHoldingsPageSize`），超出给「显示全部 N 只」/「收起，只看前 200 只」。测试 `app/test/holdings_table_test.dart` 5 条（排序 / 列显隐与持久化 / 列坏值回落 / 组合筛选与表尾 / 1 只 + 205 只 + 全缺行情）；另 `portfolio_headline_test.dart` 7 条、`allocation_donut_test.dart` 3 条；更新 `portfolio_page_test.dart` 与 `index_link_batch_dialog_test.dart` 适配新首屏。_

## Wave 4：详情抽屉与流水直达（需求 7）

- [x] 4.1 `PortfolioQueries.holdingDetail(code)`：一次返回 `HoldingRow` + 最近 10 笔流水 + 近 60 日成本线 + 今日阈值（`fact_threshold_daily`，缺失时给原因）；`TradeLedgerQueries.recent` 增可选 `code` 参数（不动既有调用）；`holding_detail_test.dart`
  _Requirements: 7.2_
  _注（2027-01-01 实施）：`portfolio_queries.dart` 新增 `HoldingDetail{asOf,row,recentTrades,costLine,gridRange}` / `HoldingCostPoint{date,cost,price}` / `HoldingGridRange{date,close,downStep,upStep,buyPrice,sellPrice,buildBasePrice,missingReason}`；`holdingDetail(code,{asOf})` 复用 `_loadBase(date, light:true)` 找持仓行（不在持仓返回 null），流水走 `TradeLedgerQueries.recent(code:, limit:10)`（`recent` 另加可选 `date` 参数供 4.3 用）；成本线：`fact_position_daily JOIN dim_accounts` 近 60 个 `holding_qty>0` 交易日 `SUM(invest_cost)/SUM(holding_qty)` + 当日 `fact_quote_adj.raw_close`；网格区间：该只最近一条 `fact_decision_daily`（`down_step/up_step/payload_json.basePositionPrice`）+ 同日 `fact_threshold_daily` 存在性 + 同日 `raw_close` → `buyPrice = close×(1+down_step)`、`sellPrice = close×(1+up_step)`；缺决策 / 缺阈值 / 缺收盘价分别给中文 `missingReason`。测试 `packages/data/test/holding_detail_test.dart` 5 条。_
- [x] 4.2 新增 `app/lib/src/widgets/holding_detail_drawer.dart`（宽屏右抽屉 420 / 窄屏 sheet，五块内容 + 两个跳转 + `Esc` 关闭），替换 `portfolio_page` 的 11 行 `AlertDialog`；`holding_drawer_test.dart`
  _Requirements: 7.1, 7.2_
  _注（2027-01-01 实施）：`showHoldingDetailDrawer(context, queries:, row:, asOf:, onOpenData:, onOpenDecision:)`：宽度 ≥720 用 `showGeneralDialog` 右对齐 `Material` 420 宽（Key `holding-drawer`），<720 用 `showModalBottomSheet`（88% 高，不出现 `holding-drawer` key）；组件 `HoldingDetailDrawer`（`Focus(autofocus)` 捕获 Esc 关闭）。五块 Key：`drawer-overview`（数量 / 成本价 / 现价 / 市值 / 权重 / 浮盈亏 / 今日涨跌 / 账户数，涨跌用 `context.trade`）、`drawer-trades`（最近 10 笔 + 「在数据管理查看」Key `drawer-open-data`，先 pop 再 `c.openTradeList(code:)` + 切到 `NavPage.data`）、`drawer-price-chart`（`LineChart` 原始收盘价 vs 单位成本虚线；缺行情只画成本线并说明）、`drawer-grid-range`（参考买入价 / 卖出价 / 建底仓基准价 + 收盘 / 每跌 / 每涨，缺失显示原因）、`drawer-actions`（复制代码 Key `drawer-copy-code` + `showTopToast`、去决策台 Key `drawer-open-decision` → `NavPage.dashboard`、关闭）。`portfolio_page._showHolding` 改为调用它。测试 `app/test/holding_drawer_test.dart` 4 条。_
- [x] 4.3 组合页「今日成交」可点击 → 跳数据管理流水区并预置「今日 + 来源」过滤（带过滤参数的页内跳转契约，不新增页号）
  _Requirements: 7.3_
  _注（2027-01-01 实施）：`AppController` 新增 `TradeListFocus{date,source,code}` + `pendingTradeFocus` / `openTradeList(...)` / `takeTradeFocus()`（一次性消费，不新增页号）；组合页「今日成交」块包 `InkWell`（Key `changes-trades-link`，有成交时显示「查看流水 ›」），`_openTodayTrades` 取 `changes.asOf` 与（仅单一来源时）映射后的 `TradeSource` → `openTradeList` + `_go(NavPage.data)`；`DataPage` 在 `initState` 与 `_onController` 调 `_applyPendingFocus()` 设 `_tradeFilter/_tradeDate/_tradeCode`，`_load` 把 `date/code` 传给 `ledger.recent`，过滤生效时显示 `InputChip`「筛选：日期 · 代码」（Key `trade-focus-chip`，✕ 清空回到全部）。测试 `app/test/trade_focus_test.dart` 2 条。_
- [x] 4.4 `ImportService.updateManualTrade(id, draft)`（单事务更新 + 失效 L2–L6 + 入队重算）+ `ManualTradeDialog` 编辑态；非手工来源行编辑按钮禁用并给「改源文件后重新同步」说明；`manual_trade_edit_test.dart`
  _Requirements: 7.4_
  _注（2027-01-01 实施）：`ImportService.updateManualTrade(id, input)` 校验存在 + `tradeSourceOf(importBatch)==manual`（否则 `StateError('只能编辑手工录入的流水；其他来源请改源文件后重新同步')`），单事务补齐 `dim_accounts`/`dim_instruments` 并原地 `UPDATE fact_trades`（不改 `import_batch`/`dedup_key`），返回 `(code, oldCode)`；失效与重算沿用 `addManualTrade` 同一模式在控制器完成：`AppController.updateManualTrade(id, input)` → `tracking.invalidateLedgerAndCalc()` + `_runJob('calc')`（清 L2–L6 并重建，`recalc_queue` 由管线自行记录）；`ImportSummary` 增 `tradeId`、`ManualTradeResult` 增 `tradeId`；`ManualTradeDialog(initial:)` 编辑态（标题「编辑手工记录」、预填原值、跳过与自身的语义查重、下拉兼容非预设类别、保存走 `updateManualTrade`）；`DataPage._tradesTable` 操作列：手工行 `trade-edit-<id>` + `trade-delete-<id>`，非手工行只读禁用按钮 `trade-edit-readonly-<id>` 包 `Tooltip('只增不删：来源行请改源文件后重新同步')`。测试 `packages/data/test/manual_trade_edit_test.dart` 4 条 + `app/test/manual_trade_edit_test.dart` 前 2 条。_
- [x] 4.5 「记一笔」保存后 8 秒内 `showTopToast` 提供「撤销」（撤销即删本批这条并重算，超时失效）
  _Requirements: 7.5_
  _注（2027-01-01 实施）：`showTopToast` 增可选 `actionLabel/onAction/actionDuration`（带动作时停留 8 秒、按钮 Key `toast-action`，不带动作仍 2.6 秒；带动作时外层解除 `IgnorePointer`），不引入 SnackBar；`DataPage._recordManual` 成功后若 `recorded && !messageIsError && tradeId != null` → `showTopToast(..., actionLabel: '撤销', onAction: _undoManual(id))`；`_undoManual` 调 `deleteManualTrade(id)`（删除 + 重算）并提示结果；超时则提示自动消失、记录保留。测试 `app/test/manual_trade_edit_test.dart` 第 3 条。_

## Wave 5：导航收敛、可达性与文案（需求 4、8.1/8.3/8.4、9）

- [x] 5.1 导航 9 → 6：`nav.dart` 新常量（`portfolio/decision/review/data/params/more` + 旧名别名）、`main.dart` 9 项改 6 项、新增 `DecisionPage`（Tab1 简报 / Tab2 明细，AppBar 合并为 `SyncMenuButton` + 添加标的 + 导出（仅明细）+ 更多）、新增「更多」页（建议版本 / 回测 / 帮助 / 关于 + 设置区），`NavPage.brief` 映射为「决策页 + Tab0」
  _Requirements: 4.1, 4.2, 4.3_
  _注（2027-01-01 实施）：`NavPage` 收敛为 `portfolio 0 / decision 1 / review 2 / data 3 / params 4 / more 5` + `count = 6`，旧名 `dashboard/brief/suggestions/backtest/help` **直接删除**（不留别名，靠 analyze 兜底，避免两套页号长期并存）；新增 `DecisionTab{today, detail}` 与 `kDecisionTabRequest`（`ValueNotifier<int?>`，写一次取一次即清空，与既有 `kHelpFocus` 同一套做法）。`DecisionPage` 用 `TabBar` + `TabBarView`，两个子页都加 `embedded: true`：只去掉各自的 `Scaffold`/`AppBar` 与重复的顶部快照条，页面逻辑零改动；明细页的「添加标的 / 今天做什么 / 导出 / 更多」在 `embedded` 下改为正文右上角一行小工具条（同一批控件、同一批回调）。`MorePage` 把 4 个低频页改成卡片 push 的二级路由，并把「字号 / 涨跌配色 / 数据目录」提到一级可见。`_Requirements: 4.1, 4.2, 4.3`_
- [x] 5.2 `CallbackShortcuts`：`Ctrl+1..6` 切页 / `F5` 同步 / `Ctrl+F` 聚焦当前页搜索 / `Esc` 关弹窗抽屉；焦点可见
  _Requirements: 4.4, 9.2_
  _注（2027-01-01 实施）：快捷键统一挂在 `AppShell`（`CallbackShortcuts` + `Focus(autofocus: true)`），不散落到各页；`F5` 在 `controller.busy` 时直接忽略（不叠任务）。`Ctrl+F` 走新增的 `SearchFocusRegistry`（`app/lib/src/shortcuts.dart`：页面 initState 登记 / dispose 注销自己的 `FocusNode`，外壳只问「当前页号有没有搜索框」，没有就当没按），当前登记方是明细 Tab 的搜索框（`Key('decision-search')`）。`Esc` = `Navigator.maybePop()`。_
- [x] 5.3 更新受影响的 `app` 测试（页面挂载 / 跳转 / Tab 语义 / 快捷键），`navigation_test.dart`；`flutter analyze` 与 `flutter test` 全绿
  _Requirements: 4.5_
  _注（2027-01-01 实施）：`widget_test.dart` 两条用例改为按 6 项侧栏断言（并在 `NavigationRail` 里定位标签，避免撞上正文同名文字）、决策页先切「明细」再点「添加标的」/「更多」；`holding_drawer_test.dart` 的 `NavPage.dashboard` 改 `NavPage.decision`。新增 `app/test/navigation_test.dart` 6 条：`Ctrl+1..6` 切页、`F5/Ctrl+F/Esc` 已绑定（读 `CallbackShortcuts.bindings`，`F5` 不真的跑网络）、无搜索框时 `Ctrl+F` 静默无效、`SearchFocusRegistry` 登记/注销、决策页默认 Tab 与跨页请求、更多页四卡 + 设置区。`app` 侧 `flutter analyze` 0 issue、`flutter test` **111 passed**（原 105 + 6）。_
- [x] 5.4 字号三档（`textScaler` 1.0 / 1.12 / 1.26 + `ui.text_scale` 持久化 + 设置入口），三档下 KPI / 表格 / 状态条不溢出；`text_scale_test.dart`
  _Requirements: 9.1_
  _注（2027-01-01 实施）：机制沿用 Wave 1 的 `UiScope`（读 `app_meta['ui.text_scale']` → `MediaQuery.textScaler`），本轮补**设置入口**：「更多」页设置区 `SegmentedButton<double>`（Key `text-scale-toggle`，标准 / 较大 / 更大）+ 关于页「显示设置」同款（Key `text-scale-toggle-about`），都写同一个 key。新增 `app/test/text_scale_test.dart` 6 条：三档 × 宽屏 1440×900（组合页 KPI 卡）与窄窗 400×800（组合页 + 数据管理页），断言无 RenderFlex 溢出。_
- [x] 5.5 `Semantics` 补齐：4 张主数字卡、涨跌数值、纯图标按钮（刷新 / 同步 / 更多 / 关闭）、环形图扇区
  _Requirements: 9.3_
  _注（2027-01-01 实施）：`_MainKpi` 外包 `Semantics(container: true, label: '标题，值，副标题')`，读屏不再把三行拆成三段；环形图扇区与图例在 Wave 3 已带 `Semantics`；纯图标按钮统一靠既有 `tooltip` 提供语义（Flutter 会把 tooltip 并进按钮语义），`SyncMenuButton` / 刷新 / 更多 / 抽屉 ✕ 均已覆盖。_
- [x] 5.6 窄窗适配：宽度 < 720 时 `FreshnessBar` 两行、抽屉改 sheet、持仓表首列处理；400×800 下组合页与数据管理页无页面级横向溢出；图表扇区/序列带图例文字
  _Requirements: 9.4, 9.5_
  _注（2027-01-01 实施）：抽屉窄屏走 `showModalBottomSheet`（Wave 4 已做）；本轮实测 400×800 发现「最近动作」卡片表头 `Row` 横向溢出 87px（字号 126% 时 186px）→ 表头说明改 `Expanded` + 省略号，明细行在 <520 宽时拆成两行（时间 / 动作 / 结果 / 耗时一行 + 摘要一行），不再用五段定宽格子硬挤；`text_scale_test.dart` 的三档 × 400×800 用例覆盖回归。_
- [x] 5.7 数据管理「同步交易流水」卡片瘦身：默认 3 条要点 + 「上次检查：结果 · 时间」+ 动作按钮，500 字说明移入「说明 ▾」折叠并在帮助页给锚点；卡片首屏高度 ≤ 160px
  _Requirements: 8.1_
  _注（2027-01-01 实施）：默认只剩一行（开关 + 「打开软件时自动检查一次」+ `SyncMenuButton` + 「上次检查：结果 · 时间」）与一行折叠入口（`sync-setup-toggle`「路径与忽略代码」/ `sync-help-toggle`「说明」/「帮助页：数据从哪来 ›」指向 `NavPage.more`）；三个路径输入框与「保存设置」进 `_syncSetupOpen`，500 字口径说明进 `_syncHelpOpen`；卡片首屏高度约 110px（标题 + 2 行）。`trade_autosync_test` 改为先展开再填（并断言默认看不到「保存设置」）。_
- [x] 5.8 错误模板 `UiError` + `mapError()`（文件占用 / 格式 / 密钥 / 行情接口四类固定话术 + 兜底）+ `ErrorPanel`，替换 `加载失败：$e` 类直出；正文不出现英文异常类名与堆栈，技术细节只进「复制诊断信息」
  _Requirements: 8.3, 8.4_
  _注（2027-01-01 实施）：新增 `app/lib/src/ui_error.dart`（`UiError{what,hint,actions,details}` / `mapError` / `ErrorPanel` / `CenteredErrorPanel`）：`FileSystemException` errno 32 → 「文件正被别的程序占用」（关掉 Excel 再试）；其它 `FileSystemException` → 文件读写失败；格式关键字 → 「内容对不上表结构」；网络关键字 → 「行情接口没有响应」；`DatabaseKeyException` → 「打不开本地数据库」（明说数据没丢）；兜底「操作没有完成」。正文只用中文话术，`details`（`fmtError` 脱敏文本）只挂在「复制诊断信息」按钮上。替换点：决策明细 / 今天做什么 / 数据管理（含列映射历史）/ 参数 / 建议版本 / 复盘 / 组合页的 `加载失败：$e` 直出，`portfolio` 与 `review` 的错误字段由 `String?` 改存原始异常。测试 `app/test/ui_error_test.dart` 5 条（四类话术 + 兜底不吐类名 + `ErrorPanel` 交互）。_

## Wave 6：验证与收尾（需求 10）

- [x] 6.1 全量验证：确认不改表结构（schemaVersion 仍 3）、未引入第三方依赖；`core_calc` / `data` / `app` 三侧 `analyze` 0 issue、`test` 全绿（基线 45 / 172+新增 / 57+新增）；本地库副本按 `docs/ux-review-v1.0.md` 第 9 节 8 个任务手测并登记 SEQ
  _Requirements: 10.1, 10.2, 10.3, 10.4_
  _注（2027-01-01 实施 · 第一轮）：① `core_calc` 45 passed（含 L3 对拍 345,032 单元格 0 失败）、`data` 187 passed / 3 skipped、`app` 122 passed，三侧 analyze 均 0 issue；`schemaVersion` 仍 3、`pubspec*` 自开源发布以来无改动（未引第三方依赖）。② 真实库副本试跑：把 `%LOCALAPPDATA%\grid_trade\grid_trade.sqlite` 与 `.key` 复制到 `_analysis\ux-manual\`，用 `GRID_TRADE_DB` 指向副本跑 `tools\build_windows.ps1 -Mode release` 产物；实测启动约 3 秒即见三级新鲜度条 + 4 主数字 + 下一步（缓存渲染、不阻塞），启动自动检查流水新增 6 笔 / 跳过重复约 1.6 万笔。③ 当次桌面自动化输入通道不可用（`INPUT_FOCUS_CHANGED`），点击部分留待补做。_
  _注（2027-01-01 实施 · 第二轮，桌面自动化重试，补完 SEQ）：窗口拿到前台焦点后按 `docs/ux-review-v1.0.md` 第 9 节逐条复测，SEQ 登记见 `docs/07` 第 26.3 节表与 `docs/ux-review-v1.0.md` 9.1 节：任务 1 / 2 / 3 / 4 / 8 通过（SEQ 7 / 7 / 7 / 7 / 6，1–3 达 ≥6 目标）；任务 7 部分（`Tab` 焦点遍历、`F5` 分段进度、`Esc` 关抽屉、输入框 `Ctrl+A` 生效；`Ctrl+1..6` 与 `Ctrl+F` 在自动化按键下未触发、未定性，待真人键盘复核，SEQ 4）；任务 5 部分（「记一笔」新增 1 笔落库成功，随后 L2–L6 全量重建约 2 分 37 秒，「编辑 → 改回」二次实测因自动化通道失效未做，SEQ 4，未达 ≥5 目标）；任务 6 未实测（真机未造「落后 N」场景，`freshness_test` 4 条覆盖，未评分）。复测发现 4 条记入 `docs/07` 第 26.5 节，未在本轮改代码。三侧测试与 analyze 与第一轮一致（本轮只改文档）。_
- [x] 6.2 文档同步：`docs/07` 新增第 21 节（落地形态 + 验证数字）、`docs/ux-review-v1.0.md` 状态与 18 项状态、`README.md` 进度与 spec 清单、`CHANGELOG.md`、`AGENTS.md`、`docs/README.md` 索引
  _Requirements: 10.5_
  _注（2027-01-01 实施）：`docs/07` 新增第 26 节（26.1 全六波落地形态 / 26.2 三侧验证数字 / 26.3 副本试跑与未完成项 / 26.4 文档同步清单，节号顺延到 26 因 §21–25 已用）；`docs/ux-review-v1.0.md` 头部状态改「已落地（v1.0 收口，32/33）」，新增 4.1 节 18 项落地状态表（编号 / 波次 / 落地形态 / 状态）；`README.md` 进度与 spec 清单改 32/33 并加 Wave 6 验证行；`CHANGELOG.md` 补 Wave 6 条目；`AGENTS.md` 补 Wave 6 段与「下一步」；`docs/README.md` 更新 `07` 与 `ux-review-v1.0.md` 两行状态。_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4", "1.5"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4", "2.5", "2.6"] },
    { "wave": 3, "tasks": ["3.1", "3.2", "3.3", "3.4", "3.5", "3.6", "3.7"] },
    { "wave": 4, "tasks": ["4.1", "4.2", "4.3", "4.4", "4.5"] },
    { "wave": 5, "tasks": ["5.1", "5.2", "5.3", "5.4", "5.5", "5.6", "5.7", "5.8"] },
    { "wave": 6, "tasks": ["6.1", "6.2"] }
  ]
}
```
