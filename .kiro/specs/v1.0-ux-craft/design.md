# v1.0 体验收口（ux-craft）— 设计（design）

> 输入：`requirements.md`、`docs/ux-review-v1.0.md`、`docs/07` §17–20（组合页与 v0.9.x 落地形态）、`docs/12`、`app/lib/src/**` 现状（基线 `a00a162`）、`packages/data/lib/src/portfolio/portfolio_queries.dart`、`packages/data/lib/src/tables/tables.dart`。
> 原则：不改表结构（schemaVersion 仍 3）、不新增第三方依赖、不改任何计算口径（账本仍是 `v2-t0-3`，`Σ amount` 与成本口径不动）；数据层不认识页号（沿用 `PortfolioTarget` 跳转语义）；设置类数据进 `app_meta`。
> 分工：本文只写「怎么实现」，指标口径见 `docs/05` / `docs/12`；问题与证据见 `docs/ux-review-v1.0.md`。

## 1. 语义色层（需求 1）

### 1.1 现状与问题

涨跌色现在散落在 5 个文件里（`0xFF1B5E20` / `0xFF2E7D32` / `cs.error`），既是「涨跌」又是「错误/危险」。没有第二套方案的可能，也没有单一改动点。

### 1.2 结构与 API

```dart
// app/lib/src/trade_colors.dart（新文件）
enum TradeColorScheme { cn, intl }        // cn = 红涨绿跌（默认）；intl = 绿涨红跌

class TradeColors {
  const TradeColors({required this.up, required this.down, required this.flat, required this.scheme});
  final Color up, down, flat;
  final TradeColorScheme scheme;

  static TradeColors resolve(TradeColorScheme scheme, ColorScheme cs) => switch (scheme) {
        TradeColorScheme.cn   => TradeColors(up: const Color(0xFFC62828), down: const Color(0xFF1B5E20), flat: cs.onSurfaceVariant, scheme: scheme),
        TradeColorScheme.intl => TradeColors(up: const Color(0xFF1B5E20), down: const Color(0xFFC62828), flat: cs.onSurfaceVariant, scheme: scheme),
      };

  /// 语义化取色：不直接比 0，先按「涨 / 跌 / 平」判定再取色，避免 -0.0 / null 的坑。
  Color forValue(double? v) => v == null ? flat : (v > 0 ? up : (v < 0 ? down : flat));
}

extension TradeColorsX on BuildContext {
  TradeColors get trade => UiScope.of(this).tradeColors;   // 依赖 InheritedWidget，切换即重建
}
```

- **传递方式**：`AppController` 新增 `UiSettings`（`ChangeNotifier`，字段 `tradeColorScheme` / `textScale` / `hiddenHoldingColumns`），读写 `app_meta`（`ui.trade_color` / `ui.text_scale` / `ui.holdings_columns`）。`GridTradeApp` 用 `AnimatedBuilder(animation: controller.ui)` 包 `MaterialApp`，并用 `MaterialApp.builder` 注入 `UiScope`（`InheritedNotifier<UiSettings>`，内部 `TradeColors` 按 `Theme.of(context).colorScheme` 解析）。
- 为什么不用 `ThemeExtension`：Material 3 的 `ThemeData.extensions` 需要重建 `ThemeData` 才能换色；`UiScope + AnimatedBuilder` 让「换配色」只重建依赖它的子树，不动主题，也不触发 `IndexedStack` 里所有页面重建整棵树。
- **语义分离规则（写进 `docs/ux-guidelines.md` 并在代码注释里重复）**：

  | 语义 | 来源 | 用途 | 可否随方案变 |
  |---|---|---|---|
  | 涨跌色 | `TradeColors` | 盈亏 / 收益率 / 今日涨跌 / 走势线 / 盈亏分桶 / 简报动作色 | 是（cn ↔ intl） |
  | 状态色 | 现有健康度三元组（`#E8F5E9/#1B5E20`、`#FFF4E5/#7A4B00`、`cs.errorContainer`） | 体检结论、数据新鲜度、错误横幅 | 否 |
  | 动作色 | `cs.error` / `cs.errorContainer` / `FilledButton` 危险样式 | 删除、恢复覆盖、不可逆操作 | 否 |

  状态色的绿与涨跌色的绿在 `cn` 方案下可能同时出现（体检「良好」绿 + 某只浮亏绿）——这是允许的，因为两者带图标与文字标签（9.4），不再靠颜色独立承载信息。

### 1.3 改造清单（每处都要改，用 grep 兜底）

`portfolio_page.dart`（`:378-379`、`:503-505` 保留、`:633-639` 盈亏分桶、`:680` 走势线、`:753-754`、`:904-905`）、`portfolio_snapshot_bar.dart`（`:104-106`）、`brief_page.dart`（`:390-391` 动作色）、`dashboard_page.dart`（`:404` 数据可用横幅属状态色，保留）、`review_page.dart` / `line_chart.dart`（序列色由调用方传入，改调用方）。验收方式：`grep -n "0xFF1B5E20\|0xFF2E7D32"` 在 `app/lib` 下只允许出现在 `trade_colors.dart` 与状态色常量表里。

## 2. 同步入口与任务编排（需求 2）

### 2.1 `SyncMenuButton`

```
[ 同步 ](FilledButton, 执行 syncAndCalc)  [▾](PopupMenuButton：4 项)
```
- 组件签名：`SyncMenuButton({required AppController controller, required String scope, VoidCallback? onRefreshPage, bool compact = false})`；`compact` 用于 `FreshnessBar` 内的小号形态（只有图标 + 菜单）。
- 菜单项与实现映射：

| 菜单项 | 调用 | 是否重算 | 预计耗时来源 |
|---|---|---|---|
| 只刷新本页 | `onRefreshPage` | 否 | 固定「约 1 秒」 |
| 只检查交易流水 | `controller.syncTradesOnly()`（新增） | 增量（有新流水才重算） | `ops.timing.tradesOnly` |
| 同步行情并计算 | `controller.syncAndCalc()` | 是 | `ops.timing.syncAndCalc` |
| 全量重算（清 L2/L3） | `controller.syncAndCalc(full: true)`（二次确认） | 是（全量） | `ops.timing.full` |

- 耗时估计：`AppController` 每次任务结束把分段耗时写入 `app_meta['ops.timing']`（JSON：`{"syncAndCalc":{"trades":4,"calendar":2,"quotes":22,"calc":13,"total":41},"full":{...}}`）；显示规则：有历史 → 「约 {total} 秒」；无历史 → 「数十秒」/「分钟级」。误差 >100% 只在显示时加「约」前缀，不改变实际执行。
- 删掉的入口（需求 2.2）：组合页 `AppBar` 的「刷新本页」`TextButton`（`:176-180`）、说明条内「同步」（`:320-324`）、决策台 `PopupMenuButton` 的 `sync` / `refresh` 两项（`:315-317`）、数据管理页「立即检查并同步」按钮（`:788-792`，并入菜单项②）。

### 2.2 分段进度与取消

- `AppController._run` 增加可选参数 `List<JobStage> stages`（`name` + `weight`），并维护 `busyStageIndex` / `busyStageLabel` / `busyStageDone` / `busyStageTotal`；`busyProgress` = Σ(已完成段权重) + 当前段权重 × 段内比例。
- `_runJob('syncAndCalc')` 在后台 isolate 里分四段回报：`trades`（新增笔数）/ `calendar`（写入天数）/ `quotes`（标的 i/N）/ `calc`（阶段 + 已算标的）。
- **取消语义**（关键不变式）：`cancelRequested` 只在段边界与「标的批次边界」检查。
  - `trades` 段取消：已入库的流水保留（流水是事实，不回滚），直接结束任务，不进入计算；
  - `quotes` 段取消：已写入的行情保留（行情是缓存，可重拉），不进入计算；
  - `calc` 段取消：**回滚** L2–L6 物化。实现上按现有 `CalcPipeline` 的事务边界处理——物化写入在单事务内提交，取消时抛 `JobCancelled` 让事务回滚；若取消发生在事务已提交之后（下一标的前），则把 `calc_states` 标为 `stale` 并提示「计算未完成，数据仍是上一次结果」，下次进入页面/点同步时重算。
    *（2027-01-01 实施注 / DEC-013：实际实现为「`CalcPipeline` 提供 `isCancelled` 时整次 `_runBody` 包进 `db.transaction`，取消抛 `JobCancelled` 即整体回滚」——事务提交前不存在可见的半截结果，故不设 `calc_states` 的 `stale` 标记分支；不传 `isCancelled` 的调用方行为不变。）*
  - 任何取消都**不**改 `calc.ledger_engine_version`、不写半截 `fact_decision_daily`。
- `_StatusBar` 渲染：段列表（当前段加粗 + 段内 `已完成/总计`）+ 确定进度条 + 「约剩 N 秒」（按本动作历史分段耗时 × 剩余比例）+ 「取消」。

### 2.3 收据与最近动作

- 任务结束构造 `JobReceipt{action, ok, startedAt, finishedAt, stages: [(name, ms)], tradesInserted, quotesWritten, decisionDate, message}`；汇总成一句：`流水 +3 笔 · 行情 60 只 · 决策到 2026-12-31 · 用时 41 秒`。
- 持久化：`import_batches` 已记录 `trades` / `quote` / `calendar` 各批次，收据只把「本次任务」的批次 id 列表与分段耗时写 `app_meta['ops.recent']`（保留最近 10 条 JSON），**不新增表**。
- 展示：`_StatusBar` 的消息行可展开为收据；数据管理页「最近动作」列表读同一份 JSON + 关联批次（时间/动作/结果/耗时/新增笔数）。

## 3. 数据新鲜度（需求 3）

### 3.1 模型与查询

```dart
// packages/data/lib/src/portfolio/freshness.dart（新文件，data.dart 导出）
enum FreshnessStatus { fresh, stale, missing }

class FreshnessItem {
  final String key;           // 'trades' | 'quotes' | 'decisions'
  final String label;         // 「交易流水」「行情」「决策」
  final String? date;         // 数据自身的最后日期
  final FreshnessStatus status;
  final int staleTradingDays; // 落后交易日数（0 = 最新）
  final String? lastSyncedAt; // 仅 trades：最近一次成功批次 finished_at（UTC）
  final int? lastInsertedRows;
  final String summary;       // 一句中文：如「流水 12-30 · 上次同步 12-31 21:04（+3 笔）」
}

class Freshness { final FreshnessItem trades, quotes, decisions; final String tradingDate; }
```

查询（全只读，单次 3 条聚合 + 1 条日历）：

| 项 | SQL 要点 |
|---|---|
| `trades.date` | `SELECT MAX(date) AS d FROM fact_trades` |
| `trades.last*` | `SELECT finished_at, inserted_rows, source_file FROM import_batches WHERE ok = 1 AND kind IN ('trades') ORDER BY COALESCE(finished_at, started_at) DESC LIMIT 1` |
| `quotes.date` | `SELECT MAX(date) AS d FROM fact_quote_raw` |
| `decisions.date` | `SELECT MAX(date) AS d FROM fact_decision_daily` |
| 最新交易日 | `SELECT MAX(date) AS d FROM dim_calendar WHERE is_trading_day = 1` |
| 落后交易日数 | `SELECT COUNT(*) FROM dim_calendar WHERE is_trading_day = 1 AND date > ?data AND date <= ?latest` |

- `status` 判定：`date == null` → `missing`；`staleTradingDays == 0` → `fresh`；否则 `stale`。
- 口径说明（写进 `summary` 与 tooltip）：`quotes` 与 `decisions` 用「最新交易日」比较；`trades` 用「上一个已结束的交易日」比较（交割单通常次日出，落后 1 天属正常，不标黄）。

### 3.2 组件与缓存

- `FreshnessBar({required Freshness? cache, required Freshness? live, required SyncMenuButton sync, bool compact})`：优先渲染 `live`，为空时用 `cache`（启动先用上次落盘的 `app_meta['ops.freshness_cache']`，避免空白闪烁），并在右上角给一个 `刷新` 小按钮（失败时不覆盖缓存）。
- 刷新时机：`AppController.revision` 变化（任何计算/导入完成）、窗口重新获得焦点时（可选，V1 不做定时器，遵守 DEC-007）。
- 三格布局：宽屏横向三格 + 同步；窄屏两行（第一行流水/行情，第二行决策 + 同步）。

## 4. 组合页首屏（需求 5）

### 4.1 段落与顺序（替换现有 `ListView` 七段）

```
FreshnessBar
结论句（PortfolioHeadline）
4 主数字卡 + 「更多指标 ▾」
下一步（NextActionTile）
── 粘性子导航：体检 · 分布 · 走势 · 今日 · 明细
[SectionHeader 体检] 健康度卡片（不变）
[SectionHeader 分布] 环形图 + 现有分布表
[SectionHeader 走势] 现有走势卡（不变）
[SectionHeader 今日] 驱动因素 + 关注清单（去掉重复的今日盈亏大字）
[SectionHeader 明细] 现有持仓表（新增排序/列/筛选）
```
- `PortfolioHeadline`（新 widget，纯展示）：入参 `PortfolioSnapshot` + `PortfolioHealth`，输出一句：`浮动盈亏 +¥12,345（+0.94%）· 今日 +¥3,210 · 体检 5 良好 / 3 留意 / 1 预警`；空态/计算中/行情未同步由同一函数给句式（不拼条件分支到页面里）。
- `NextActionTile`：`health.suggestions` 首条优先 → 有「需调整/建底仓」标的时给 `去决策清单`（`PortfolioTarget.decisionPage`），否则 `看体检`（滚动到体检段）或 `看分布`。
- 4 主数字取值：`marketValue` / `todayPnl`（+`todayPct`）/ `pnl`（+`pnlRate`）/ `cumulativeTotalPnl`；「较上一交易日」用 `PortfolioChanges` 已有字段，缺失时省略对比（不猜）。
- 折叠：`MemoryKeepAlive` 局部状态 `_showMoreKpi`（默认 false），不影响其它段刷新。

### 4.2 粘性子导航

- 用 `Scrollable.ensureVisible` + `GlobalKey` 到每段 `SectionHeader`；吸附用 `SliverPersistentHeader`（把现有 `ListView` 改为 `CustomScrollView` + slivers）。
- 当前段高亮：`ScrollController` 监听 + 段 key 位置比较（阈值：视口顶部 + 48px）。避免 setState 抖动（只在段变化时 setState）。

### 4.3 去重矩阵（一份信息只出现一次）

| 信息 | 唯一位置 | 其它位置的处理 |
|---|---|---|
| 总市值 | 主数字卡 | 快照条不在组合页；明细表尾合计保留（表内语义） |
| 今日盈亏 | 主数字卡 | 「今日变化」段只说驱动因素与关注项 |
| 浮动盈亏 | 主数字卡 | 走势段只讲区间收益/回撤 |
| 健康度计数 | 结论句 + 体检卡 | 结论句是摘要，体检卡是明细（允许摘要重复，口径同源） |

## 5. 分布环形图（需求 6.1–6.2）

- `AllocationChart`（新文件 `app/lib/src/widgets/allocation_donut.dart`）：`CustomPainter` 画环形，扇区按 `weight` 取角度；上限 8 片 + 「其余」合成片（`restValue`）；中心显示当前维度与总额。
- 维度切换用 `SegmentedButton`（按类型 / 按指数 / 按盈亏 / 按账户）；数据全部来自 `PortfolioAllocation` 与 `accountAllocation()`（已存在，不新增查询）。
- 交互：`Listener`/`GestureDetector` 命中测试 → 计算扇区索引 → 高亮对应行（`hoveredIndex` 状态）；点「其余」片 → 等价 `_showRestSlices = true`；点具体片 → 若该片有对应行则滚动到行首并短暂高亮。
- 颜色：从 `cs.primary` 派生的 8 色阶（`HSLColor` 调亮度），**不用**涨跌色，避免与盈亏语义混淆；图例文字带名称与占比（9.5）。
- 无障碍：每个扇区给 `Semantics(label: '名称 市值 占比')`。

## 6. 持仓表（需求 6.3–6.6）

- 状态模型：`HoldingTableState{String sortKey; bool ascending; Set<String> hiddenColumns; HoldingFilter filter}`；`HoldingFilter` 从枚举改为值对象（`types` / `pnlBucket` / `linkedIndex` / `heldOnly` 四个可选维度 + 4 个预设 chip）。
- 排序：`DataColumn` 的 `onSort` 回调（Material 自带表头排序语义），稳定排序用 `sortKey` + 原序 tie-break；默认 `marketValue` 降序。
- 列显隐：`PopupMenuButton` 勾选列 key；持久化 `app_meta['ui.holdings_columns']`（JSON 数组），反序列化失败回落默认全显示。
- 性能：`visible = matched.take(200)`，超过给「显示全部 N 只」（沿用现有 `_showAll`）；排序/筛选在内存完成（`List<HoldingRow>` ≤ 数千行，无需索引）。

## 7. 详情抽屉（需求 7）

- `HoldingDetailDrawer`（`showModalBottomSheet` 宽屏用 `showDialog` + 右侧 `Align`？——统一用 `showGeneralDialog` 配 `Align(alignment: Alignment.centerRight)` + 宽度 420 `/` 窄屏 `showModalBottomSheet(isScrollControlled: true)`），由 `PortfolioPage._showHolding` 调用替换。
- 数据：`PortfolioQueries` 新增只读方法 `holdingDetail(code)`，返回 `{HoldingRow row, List<TradeRowView> recentTrades(10), List<double?> costLine(近 60 日), Decisions? todayThreshold}`；一次查询、避免抽屉打开时多次往返。
  - 最近流水复用 `TradeLedgerQueries.recent(source: null, limit: 10, code: code)`（若现签名无 `code` 参数则新增可选参数，不改既有调用）。
  - 网格区间取 `fact_threshold_daily` 当日该 code 的 `buyPrice/sellPrice/buildBasePrice`（字段名以现状为准），缺失时给「该只今日没有阈值数据（可能不在追踪范围）」。
- 迷你图：复用 `LineChart`（单序列，`height: 120`），成本线用第二条虚线序列（颜色用 `onSurfaceVariant`，不与涨跌色冲突）。

## 8. 手工行编辑与撤销（需求 7.4–7.5）

- 编辑：`ManualTradeDialog` 增 `initial` 参数（编辑态预填）；保存走新增的 `ImportService.updateManualTrade(id, draft)`（单事务：更新 `fact_trades` 行 → 失效 L2–L6 → 入队重算），返回 `{affectedCodes, recomputed}`。
- 撤销：`_recordManual` 保存成功后把「本次写入的 trade id(s)」放进 `AppController.lastManualInsert`，8 秒内 `showTopToast(..., action: '撤销')`；撤销调用 `deleteManualTrade(id)` 并重算。超出窗口或页面销毁后撤销自动失效。
- 只读来源：`trade_class` 之外，用 `import_batch` 反查来源（`manual` 批次才可编辑），非手工行按钮 `disabled` + tooltip「来源行请改源文件后重新同步」。

## 9. 导航收敛（需求 4）

### 9.1 页号映射（唯一来源 `nav.dart`）

| 新常量 | 值 | 页面 | 旧页号 |
|---|---|---|---|
| `portfolio` | 0 | 组合 | 0 |
| `decision` | 1 | 决策（Tab1 简报 / Tab2 明细） | 1（决策台）+ 2（简报） |
| `review` | 2 | 复盘 | 3 |
| `data` | 3 | 数据 | 4 |
| `params` | 4 | 参数 | 6 |
| `more` | 5 | 更多（建议版本 / 回测 / 帮助 / 关于 / 设置） | 5、7、8 + 新增 |

- `NavPage` 里保留旧名作别名以降低改动面：`static const int dashboard = decision;`、`static const int data = 3;`……但**页面内跳转一律改到新常量**，别名只用于过渡（W5 结束时删除别名并让 analyze 兜底）。
- 「决策」页：`DecisionPage`（新壳）= `TabBar(今天做什么 | 明细)`；Tab1 内容 = 现 `BriefPage` body，Tab2 = 现 `DashboardPage` body（两者 AppBar action 合并到一个：`SyncMenuButton` + 「添加标的」+ 「导出」（仅明细 Tab 可见）+ 「更多」）。
- `NavPage.brief` 语义入口：`openDecisionPage(tab: 0)`；`PortfolioTarget.brief` 之类的既有目标按「决策页 + Tab」映射，`kHelpFocus` 不变。
- 「更多」页：4 个入口卡片（建议版本 / 回测 / 帮助 / 关于）+ 设置区（字号 / 涨跌配色 / 数据目录）；宽屏侧栏底部同步给 4 个次级入口（24px 图标 + tooltip）。

### 9.2 快捷键

`CallbackShortcuts` 包 `AppShell`：`Ctrl+1..6` → 切页；`F5` → `controller.syncAndCalc()`（执行中忽略）；`Ctrl+F` → 当前页搜索框 `FocusNode.requestFocus()`（页面通过 `SearchFocusScope` 注册，无注册则不响应）；`Esc` → `Navigator.maybePop()`（弹窗/抽屉）。焦点可见性用默认 `focusColor` + 外框。

## 10. 文案、错误与格式（需求 8）

### 10.1 错误模板

```dart
class UiError { final String what; final String hint; final List<({String label, VoidCallback? onPressed})> actions; final String? details; }
```
- `mapError(Object e, {AppController? c})`：按异常类型/消息关键字映射四类已知错误（文件占用 `errno=32` / `PathAccessException`、格式、密钥 `DatabaseKeyException`、行情接口），其余走兜底话术「操作没有完成：{脱敏摘要}」。界面统一 `ErrorPanel(UiError)`：标题（what）+ 一行 hint + 动作按钮（如「关掉 Excel 后重试」「另存为 .xlsx 再试」）+ 「复制诊断信息」。
- 禁止把 `e.toString()` 直接放进正文（`fmtError` 仍保留给「复制诊断信息」用）。

### 10.2 格式规范

| 类型 | 规则 | 函数 |
|---|---|---|
| 金额 | `¥#,##0.00`；≥100 万时同一屏也用 2 位（不混用 `digits: 0`） | `fmtMoney(v)` |
| 有符号金额 | 正数带 `+` | `fmtMoneySigned(v)`（新增） |
| 权重/占比 | 1 位小数 | `fmtPct(v, digits: 1)` |
| 收益率 | 2 位小数 + 符号 | `fmtPct(v, signed: true)` |
| 价格 | 3 位小数 | `fmtPrice(v)` |
| 数量 | 整数 + 千分位 | `fmtQty(v)` |
| 时间 | 本地时间 `MM-DD HH:mm` | `fmtLocalTime` |

- 现有 `digits: 0` 的调用点（如 `dashboard_page.dart:679`）改为统一规则，差异只允许出现在「导出文件」（导出可保留更高精度）。

## 11. 可达性（需求 9）

- 字号：`MaterialApp.builder` 内包 `MediaQuery(data: mq.copyWith(textScaler: TextScaler.linear(ui.textScale)))`；三档 1.0 / 1.12 / 1.26，写 `app_meta['ui.text_scale']`。大档的回归点：KPI 卡 `Wrap` 自动换行、持仓表横向滚动不溢出、`FreshnessBar` 折行。
- `Semantics`：主数字卡 `Semantics(label: '持仓总市值 1,000,000 元')`；涨跌数值 `label: '浮动盈亏 +12,345 元，上涨'`；纯图标按钮全部已有 `tooltip`，补 `Semantics(button: true)`。
- 窄窗：`FreshnessBar` < 720 两行；抽屉改 sheet；表格首列固定用 `DataTable` + 左侧 `SizedBox` 覆盖方案（自绘固定列成本高，V1 用「横向滚动 + 首列重复一列 sticky 摘要」的轻实现，若溢出则退化为只横向滚动并在表头给代码列高亮）。

## 12. 风险与兼容

| 风险 | 影响 | 处理 |
|---|---|---|
| 导航重排牵动 `app` 57 条测试与大量 `NavPage.x` 引用 | 中 | 保留旧常量别名 + 一次性 grep 替换；W5 单独一个提交，先改测试再改实现 |
| `CustomScrollView` 替换 `ListView` 影响现有段内 `RefreshIndicator` 与滚动位置 | 中 | 保留 `RefreshIndicator` 包 `CustomScrollView`；段 key 用 `GlobalKey`，首屏渲染后不再重建 |
| 取消计算导致账本/决策半截 | 高（数据正确性） | 取消只在事务边界；`calc_states` 标 `stale` + 下次进入强制重算；单测覆盖「取消后 `fact_decision_daily` 与取消前一致」 |
| `app_meta` 存 JSON 设置损坏 | 低 | 读取失败回落默认值并 `log` 一条，不抛异常（单测覆盖） |
| 环形图自绘的可读性 | 低 | 扇区 ≤ 8 + 图例文字 + 中心总额；色阶不用涨跌色 |
| 文本缩放后布局溢出 | 中 | 三档各跑一遍 `app` widget 测试（400×800 与 1440×900） |

## 13. 测试计划

- `packages/data` 新增：`freshness_test.dart`（三态 + 落后交易日 + 缓存回退）、`manual_trade_edit_test.dart`（编辑后 L2–L6 失效、只读来源拒绝）、`holding_detail_test.dart`（最近 10 笔、阈值缺失、成本线）。
- `app` 新增/改造：`trade_colors_test.dart`（两方案 + 健康度不变）、`sync_menu_test.dart`（四项与禁用态）、`freshness_bar_test.dart`（三格 + 动作）、`portfolio_headline_test.dart`（四种句式）、`allocation_donut_test.dart`（扇区命中 + 其余联动）、`holdings_table_test.dart`（排序升降 + 列显隐 + 组合筛选）、`holding_drawer_test.dart`（五块 + 跳转）、`navigation_test.dart`（6 项 + 快捷键 + Tab 语义）、`text_scale_test.dart`（三档不溢出）。
- 手测（按 `docs/ux-review-v1.0.md` 第 9 节 8 个任务）：本地库副本跑一遍，登记 SEQ。
- 基线：`core_calc` 45 / `data` 172(+新增) / `app` 57(+新增)，三侧 analyze 0。
