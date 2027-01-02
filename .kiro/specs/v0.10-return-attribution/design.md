# v0.10 收益归因与月度报告（return-attribution）— 设计（design）

> 状态：**设计完成，待实施**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–4，共 20 条验收标准）；任务见 `tasks.md`（3 个 Wave，11 项任务）。
> 设计基线（2027-01-02）：`PortfolioQueries`（`packages/data/lib/src/portfolio/portfolio_queries.dart`）、`ExportService`（`packages/data/lib/src/export/export_service.dart`）、`AppController`（`app/lib/src/app_controller.dart`）、`MorePage`（`app/lib/src/pages/more_page.dart`）、`format.dart` / `trade_colors.dart`。不依赖 `v0.9.2` / `v0.10-cash-position` / `v1.1` 的实现，可任意顺序落地。
> 脱敏：示例代码、金额、收益率均为合成值。

## 1. 设计原则与口径

### 1.1 唯一恒等式（归因的地基）

对区间 `(baseline, endDate]`（基线日收盘 → 期末日收盘）：

\[
\text{期间盈亏} = \text{期末市值} - \text{期初市值} + \sum_{\text{窗口内流水}} \text{amount}
\]

- `amount` 沿用 `fact_trades.amount` 的资金视角/方向归一后的口径（买入为负、卖出/股息为正，已含费用），与账本、组合页、`todayPnl` 同源。
- 逐标的贡献直接由上式得到：`contribution_i = (endMV_i − startMV_i) + Σ amount_i`，因此逐标的之和天然等于组合 `periodPnl`（只受 0.01 元舍入影响）。
- 三类拆分只做「解释性拆分」：`realized_i = Σ sell_profit_i`（账本口径窗口内已实现卖出收益）、`dividendNet_i = Σ amount_i`（`trade_class ∈ {cashDividend, dividendTax}`）、`residual_i = contribution_i − realized_i − dividendNet_i`。残差必然吸收未实现盈亏变化、费用与舍入差，文案统一叫「浮动与费用差额（残差）」，不宣称是纯浮盈。
- 区间收益率复用既有资金流调整 TWR（不另写公式）：`returnRate = index(endDate) − 1`，其中序列以 `PortfolioQueries.history(from: baseline)` 计算（首日指数为 1.0）。算不出返回 `null` + `returnNote`，不显示 0%。

### 1.2 边界日语义

- 输入 `start` / `end` 为闭区间日历日（`YYYY-MM-DD`）。
- `baseline` = `fact_position_daily` 中 **严格小于 `start`** 的最大 `date`；`endDate` = `fact_position_daily` 中 **≤ `end`** 的最大 `date`。
- 事件窗口：`fact_trades.date > baseline AND fact_trades.date <= endDate`。
- 月报：`start = YYYY-MM-01`、`end = 该月最后一天`；`baseline` 自动变成上个月最后一个持仓日（若存在），对应「上月末收盘 → 本月末收盘」。
- 异常：`start > end`、日期非法、`baseline == null`（start 之前无任何持仓日）、`endDate == null` 或 `endDate <= baseline`、区间内无持仓且无流水 → 返回 `AttributionReport.unavailable(reason)`，不抛异常。
- 期初/期末市值直接复用 `PortfolioQueries.holdings(asOf: baseline)` / `holdings(asOf: endDate)`（同 `_loadBase` 估值与未定价口径），避免另一套估值产生偏差。

### 1.3 不做的事（避免假精确）

- 不做基准/超额、Brinson、风险因子归因；不做实时/盘中；不做预测与建议。
- 不把现金快照计入市值或收益；不改账本、TWR、健康、决策、回测任何口径。
- 不做定时月报与推送；月报按需生成。

## 2. 数据模型与查询（`packages/data/lib/src/portfolio/attribution.dart`，`data.dart` 导出）

### 2.1 模型

```dart
class CodeContribution {
  const CodeContribution({
    required this.code, required this.name, required this.type, required this.indexName,
    required this.startMarketValue, required this.endMarketValue, required this.netFlow,
    required this.contribution, required this.realized, required this.dividendNet, required this.residual,
  });
  final String code; final String name; final String type; final String indexName; // 空 = 未绑指数
  final double startMarketValue; final double endMarketValue; final double netFlow; // Σ amount
  final double contribution; final double realized; final double dividendNet; final double residual;
}

class GroupContribution {
  const GroupContribution({
    required this.label, required this.count,
    required this.startMarketValue, required this.endMarketValue, required this.netFlow,
    required this.contribution, required this.realized, required this.dividendNet, required this.residual,
  });
  final String label; final int count; // label: 类型名 / '未分类' / 指数名 / '未绑指数'
  final double startMarketValue; final double endMarketValue; final double netFlow;
  final double contribution; final double realized; final double dividendNet; final double residual;
}

class AttributionReport {
  const AttributionReport({...});
  final String start; final String end;            // 请求区间
  final String? baseline; final String? endDate;   // 实际基线/期末持仓日
  final double startMarketValue; final double endMarketValue;
  final double netFlowAmount;                       // Σ amount
  final double periodPnl;                           // end - start + netFlow
  final double? returnRate; final String? returnNote;
  final double realizedTotal; final double dividendNetTotal; final double residualTotal;
  final List<CodeContribution> byCode;              // 贡献降序（同贡献按代码）
  final List<GroupContribution> byType;             // 贡献降序
  final List<GroupContribution> byIndex;            // 贡献降序
  final List<CodeContribution> topGainers;          // contribution > 0，前 5
  final List<CodeContribution> topLosers;           // contribution < 0，前 5（升序）
  final List<String> warnings;                      // unpriced / skippedDays / 收益率为空原因等
  final String? unavailableReason;                  // 非空 = 本次不可用（其他字段为空/0）
  bool get available => unavailableReason == null;
}

class MonthTradeRow {
  const MonthTradeRow({required this.date, required this.code, required this.name, required this.tradeClassLabel,
    required this.qty, required this.price, required this.amount});
  ...
}

class MonthReport {
  const MonthReport({required this.month, required this.period, this.monthlyUnavailableReason,
    required this.availableMonths, required this.tradeCount, required this.buyAmount, required this.sellAmount,
    required this.tradeFee, required this.trades});
  final String month; final AttributionReport period;
  final String? monthlyUnavailableReason; // 该月不可用原因（period 不可用时同步写入）
  final List<String> availableMonths;     // 降序 YYYY-MM
  final int tradeCount; final double buyAmount; final double sellAmount; final double tradeFee;
  final List<MonthTradeRow> trades;
  bool get available => period.available;
}
```

### 2.2 `AttributionQueries`

```dart
class AttributionQueries {
  AttributionQueries(this.db, {PortfolioQueries? portfolio});
  Future<AttributionReport> period({required String start, required String end});
  Future<MonthReport> month({required String month});
  Future<List<String>> availableMonths();

  /// 纯函数：可复制的 Markdown 月报（不依赖 IO，确定性输出）。
  static String renderMonthReportMarkdown(MonthReport report);
}
```

实现步骤（全部只读）：

1. **日期校验与解析**：严格 `YYYY-MM-DD`（用 `DateTime.tryParse` + 回写格式化比对防止 `2026-02-30` 被宽松解析）；`start > end` 直接 `unavailable`。`baseline` / `endDate` 各一条 SQL：
   - `SELECT MAX(date) d FROM fact_position_daily WHERE date < ?`（start）
   - `SELECT MAX(date) d FROM fact_position_daily WHERE date <= ?`（end）
   - 若 `baseline == null || endDate == null || endDate <= baseline` → unavailable（原因区分：`起始日之前没有持仓记录` / `区间内没有持仓数据`）。
2. **期初/期末持仓**：`PortfolioQueries(db).holdings(asOf: baseline)` / `holdings(asOf: endDate)` → `Map<code, HoldingRow>`（含 `marketValue`、`name`、`type`、`indexName`、`unpriced`）。`startMV = Σ marketValue`，`endMV` 同理；`unpriced` 列表加入 warnings（文案 `期初 N 只缺行情，市值口径可能偏低` / `期末 ...`）。
3. **期间流水**：一条聚合 SQL 查窗口内（`date > ? AND date <= ?`）按 `code` 汇总：`SUM(amount) net_flow`、`SUM(CASE WHEN trade_class IN ('cashDividend','dividendTax') THEN amount ELSE 0 END) dividend_net`、以及总 `sum(amount)` 与笔数/买卖金额/三费；另取窗口内全部流水明细（排序 `date ASC, id ASC`）用于月报操作表。
   - 注意 `fact_trades.trade_class` 存的是 `TradeClass.name`（如 `cashDividend`）；实现时若历史库存在标签值，需按既有导入器写入口径为准并用单测锁死（夹具用 `ImportService` 生成，不手写 SQL 值）。
4. **已实现收益**：一条 SQL：`SELECT p.code, SUM(p.sell_profit) sp FROM fact_position_daily p JOIN dim_accounts a ON a.id = p.account_id WHERE p.date > ? AND p.date <= ? GROUP BY p.code`（跨账户、跨日期求和）。窗口内 `sell_profit` 为账本每日卖出收益（未卖为 0/null 视同 0）。
5. **合并标的集合**：`codes = startHoldings.keys ∪ endHoldings.keys ∪ netFlow.keys ∪ realized.keys`；对每个 code 计算 `startMV_i=startHoldings[code]?.marketValue ?? 0`、`endMV_i` 同理、`contribution_i = endMV_i − startMV_i + netFlow_i`、`realized_i=sp`、`dividendNet_i=div`、`residual_i = contribution_i − realized_i − dividendNet_i`；`name/type/indexName` 优先取期末持仓、再取期初、再取 `dim_instruments`（一条查询），缺失时 `name=code`、`type='未分类'`、`indexName=''`。
6. **排序与分组**：`byCode` 按 `contribution desc, code asc`；`byType` / `byIndex` 按 label 聚合（`type.trim()` 空 → `未分类`；`indexName.trim()` 空 → `未绑指数`），按贡献降序；`topGainers = byCode.where(>0).take(5)`，`topLosers = byCode.where(<0)` 取升序前 5（即最负的 5 只按升序展示）。
7. **收益率**：`final h = await portfolio.history(from: baseline)`；找 `points` 中 `date == endDate` 的点；`returnRate = point.index - 1`；若 `h.points.isEmpty` 或找不到该日或 `point.index <= 0` → `returnRate = null`，`returnNote = '区间内缺少连续行情，暂无法计算资金流调整收益率'`；若 `h.skippedDays > 0` warnings 追加 `区间内 N 个交易日缺数据已跳过`；`returnNote` 同步放 warnings。
8. **不可用（无持仓无流水）**：若 `codes.isEmpty && periodTrades.isEmpty && startMV==0 && endMV==0` → unavailable `区间内没有持仓与交易记录`。
9. **恒等式自检**：`periodPnl = endMV − startMV + netFlowAmount`；`sum(byCode.contribution)` 应等于 `periodPnl`（测试断言 ±0.01）；`realizedTotal/dividendNetTotal/residualTotal` 为逐 code 求和。
10. **性能**：固定 5–6 条 SQL（日期 2、holdings 2 内部各若干条既有查询、流水 1–2、sell_profit 1、名称 0–1）+ 内存聚合；不按 code 循环查库。

### 2.3 `month()` 与可用月份

- `month` 格式校验 `YYYY-MM`，用 `DateTime(year, month+1, 0).day` 得月末日；`start='$month-01'`、`end='$month-${lastDay}'`，调用 `period`。
- `availableMonths()`：`SELECT DISTINCT substr(date,1,7) AS m FROM fact_position_daily WHERE date IS NOT NULL ORDER BY m DESC`（空表返回 `[]`）；也可包含 `fact_trades` 的月份但以持仓月份为主（测试锁定）。
- 窗口流水明细：`SELECT date, code, name, trade_class, qty, price, amount, fee, stamp_tax, transfer_fee FROM fact_trades WHERE date > ? AND date <= ? ORDER BY date ASC, id ASC`；`tradeFee` 为三费字段非空求和；`buyAmount = Σ amount where trade_class IN ('buy','rightsIssue')`（取绝对值展示）、`sellAmount = Σ amount where trade_class='sell'`；`tradeCount` 为窗口内流水总笔数；`tradeClassLabel` 用 `TradeClass.values` 中文标签（未知回退原值）。
- 月报不可用：`period.unavailableReason != null` 时 `monthlyUnavailableReason = period.unavailableReason`，`trades=[]`、各项 0；`availableMonths` 仍返回列表供界面选择其他月。

### 2.4 Markdown 渲染（`renderMonthReportMarkdown`）

固定结构（示例仅示意）：

```markdown
# 盘后网格 · 月度报告 2026-12

> 口径：2026-11-28 收盘 → 2026-12-31 收盘；盈亏 = 期末市值 − 期初市值 + 资金净流入（Σ发生金额）；收益率 = 资金流调整 TWR（区间指数 − 1）。金额单位：元。

## 核心数字

| 指标 | 数值 |
|---|---:|
| 期初市值 | 1,000,000.00 |
| 期末市值 | 1,020,000.00 |
| 资金净流入 | -5,000.00 |
| 期间盈亏 | 15,000.00 |
| 收益率 | 1.50% |
| 已实现 | 3,000.00 |
| 股息净额 | 500.00 |
| 浮动与费用差额（残差） | 11,500.00 |
| 成交笔数 | 4 |
| 交易费用 | 12.35 |

## 贡献 Top 5
1. 510300 示例宽基ETF：+8,000.00

## 拖累 Top 5
1. 512010 示例医药ETF：-2,000.00

## 按资产类型归因
| 类型 | 贡献 | 已实现 | 股息净额 | 残差 |

## 本月操作
| 日期 | 代码 | 名称 | 类别 | 数量 | 价格 | 发生金额 |
```

- 不可用月份输出标题 + `> 不可用原因：{reason}`，不输出其它表。
- 浮点统一 `toStringAsFixed(2)`，千分位可选在纯函数里实现简单分组或统一 `format.dart` 的纯 Dart 版本（避免 data 依赖 app；在 `attribution.dart` 内部实现 `_fmt2` 并在测试锁定）。负号统一 `-`。

## 3. 导出设计（`ExportService`）

- `AppController.exporter` 已存在（`ExportService(outputDir: appDataDir/exports)`）；页面调用 `controller.exporter.export(format: ExportFormat.xlsx, baseName: '收益归因月报_${report.month}', meta: ExportMeta(title: '收益归因月报 ${report.month}', exportedAt: ..., dataDate: report.period.endDate, range: '${report.period.baseline} → ${report.period.endDate}', watermark: 统一脱敏说明), tables: [...])`。
- 5 个 sheet 与表头：
  1. `概览`：指标/数值（期初/期末/资金净流入/期间盈亏/收益率/已实现/股息净额/残差/成交笔数/买入金额/卖出金额/交易费用/区间与口径）+ warnings 行。
  2. `按标的归因`：代码/名称/类型/指数/期初市值/期末市值/资金净流入/贡献/已实现/股息净额/残差（按贡献降序）。
  3. `按类型归因`：类型/只数/期初市值/期末市值/资金净流入/贡献/已实现/股息净额/残差。
  4. `按指数归因`：同上，label 指数名/未绑指数。
  5. `本月操作`：日期/代码/名称/类别/数量/价格/发生金额/费用。
- 导出完成后 `ExportService.revealInExplorer(res.path)`（已有静态方法）；若返回 false 仍 toast 提示成功与路径；失败捕获异常 `fmtError`。
- 复杂度低、不新增 ExportService 能力；测试可直接调用 `ExportService(outputDir: tempDir)` 回读 API 或断言 `ExportResult.rows`。

## 4. 界面设计

### 4.1 入口与导航

- `more_page.dart` 在「历史网格 / 回测 / 帮助 / 关于」卡片列表适当位置（建议「回测」之后、帮助之前）新增：
  - `Key('more-attribution')`，title「收益归因与月报」，subtitle「期间盈亏是谁贡献的；按月生成可复制、可导出的月报」，点击 `Navigator.of(context).push(MaterialPageRoute(builder: (_) => AttributionPage(controller: controller)))`。
- 不修改 `NavPage`/`main.dart` 一级导航；`AttributionPage` 使用 `Scaffold(appBar: AppBar(title: Text('收益归因与月报')))`，自动带返回按钮，Esc 返回由路由默认或 `PopScope` 沿用其他子页。

### 4.2 `AttributionPage`（`app/lib/src/pages/attribution_page.dart`，新增）

- `StatefulWidget(controller)` + `DefaultTabController(length: 2)` / `TabBarView`：
  - Tab 1「区间归因」`Key('attr-tab-period')`
  - Tab 2「月度报告」`Key('attr-tab-month')`
- State 字段：`_latestPositionDate`（来自 `controller.portfolio.latestPositionDate()` 或组合查询，加载一次）、`_periodRange`、`_periodFuture` / `_periodReport`、`_periodLoading`、`_periodError`、`_groupMode`（`code|type|index`）、`_showAll`、`_month`、`_monthReport`、`_monthLoading`、`_monthError`、请求序号 `_periodSeq` / `_monthSeq`。
- 参照日期：最新持仓日所在月/年（无持仓日则今天）；快捷 chip：
  - 本月：`start = YYYY-MM-01`, `end = 该月末日`
  - 上月：上个月首末日
  - 近 3 个月：参照月往前 2 个月的 1 号 → 参照月末
  - 今年以来：`YYYY-01-01` → 参照月末
  - 自定义：两个 `TextField`（`Key('attr-start')`、`Key('attr-end')`，`width ~140`）+ 查询按钮（`Key('attr-query')`）。
- 区间 Tab 主体：
  - 数字卡两行/`Wrap`：期间盈亏（`fmtMoneySigned`，颜色 `context.trade.forValue`）、区间收益率（`returnRate == null ? '—' : '${...2}%'`，null 时副标题 `returnNote`）、期初市值、期末市值、资金净流入、已实现、股息净额、浮动与费用差额（残差）；每卡有界宽（`SizedBox(width: ...)`），窄窗换行。
  - 恒等式说明行：`期末市值 − 期初市值 + 资金净流入 = 期间盈亏`（可显示数值一起验算）。
  - warnings：`StatusColors.warn` 开头 `Icons.info_outline` 列表。
  - 分组 `SegmentedButton<_GroupMode>`（`Key('attr-group-code')` 等 3 个 `ButtonSegment`）；表格列：
    - 按标的：代码/名称 | 期初 | 期末 | 资金净流入 | 贡献 | 已实现 | 股息 | 残差；按贡献降序，默认前 20 行 + 「显示全部 N 只」按钮（`Key('attr-show-all')`）；行可点? 不需要。
    - 按类型/指数：分组名 | 只数 | 期初 | 期末 | 资金净流入 | 贡献 | 已实现 | 股息 | 残差。
    - 表格包 `SingleChildScrollView(scrollDirection: horizontal)` + `DataTable` 或自绘行（复用组合页持仓表风格），金额右对齐 2 位。
  - 空态/错误态：`_periodError` 用 `fmtError`；`!available` 显示 `unavailableReason` 居中说明 + 建议改区间；loading 显示 `CircularProgressIndicator`。
- 月报 Tab 主体：
  - 顶部行：`DropdownButton<String>`（`Key('attr-month')`，items = `availableMonths`，默认取最新；空列表禁用并提示「还没有持仓月份」）+ 刷新按钮（`Key('attr-month-refresh')`）。
  - 内容滚动：标题（月份 + 区间）、8 个核心数字（同区间卡，另加成交笔数/费用）、口径说明文本、Top 5 贡献/拖累两列或两段、按类型归因表、本月操作表（`DataTable` 日期/代码/名称/类别/数量/价格/发生金额，>50 行折叠为前 50 + 展开）、空操作显示「本月无交易」。
  - 操作按钮行：`FilledButton.icon` 复制月报文本（`Key('attr-copy-md')`）→ `Clipboard.setData(ClipboardData(text: renderMonthReportMarkdown(r)))` + `showTopToast(context, '已复制月报文本')`；`OutlinedButton.icon` 导出 Excel（`Key('attr-export-xlsx')`）→ `await controller.exporter.export(...)` → `ExportService.revealInExplorer(res.path)` + toast「已导出月报 Excel」（失败 `fmtError`）；按钮在 loading/unavailable 时禁用。
  - 切月：`_monthSeq++`，加载完仅当序号一致才 `setState`。

### 4.3 控制器与导出接线

- `AppController` 新增：
  - `AttributionQueries get attribution => AttributionQueries(db, portfolio: portfolio);`（与 `portfolio` getter 同模式；db 未打开时抛同样状态错误）
  - `Future<ExportResult> exportMonthReport(MonthReport report)`：构造 `ExportMeta` 与 5 张 `ExportTable` 调 `exporter.export(xlsx)`（把 Excel 表构建放 `packages/data/lib/src/portfolio/attribution_export.dart` 或 `AttributionQueries.buildMonthExportTables(report)` 纯函数，便于 data 层单测；app 只负责 meta/调用/提示）。
- 不新增后台 job；不在启动时预查询。

## 5. 文件与改动清单

| 文件 | 改动 |
|---|---|
| `packages/data/lib/src/portfolio/attribution.dart`（新） | 模型、`AttributionQueries.period/month/availableMonths`、`renderMonthReportMarkdown`、`buildMonthExportTables`、纯函数格式化 |
| `packages/data/lib/data.dart` | 导出 `src/portfolio/attribution.dart` |
| `app/lib/src/app_controller.dart` | `attribution` getter、`exportMonthReport`（或页面直接用 `exporter` + data 纯函数） |
| `app/lib/src/pages/more_page.dart` | 新增 `more-attribution` 卡片与跳转 |
| `app/lib/src/pages/attribution_page.dart`（新） | 双 Tab 页面：区间归因 + 月度报告、快捷区间、分组切换、复制/导出 |
| `packages/data/test/attribution_test.dart`（新） | 账本级归因、恒等式、月报、markdown、导出表结构测试 |
| `app/test/attribution_page_test.dart`（新） | 入口/返回、区间/分组/月报/复制/导出/空态/错误/布局测试 |
| `app/test/more_page_test.dart`（如存在则更新） | 入口卡片存在与跳转 |
| 文档 | `docs/07`、`docs/12`、`docs/decision-log.md`、`README.md`、`CHANGELOG.md`、`AGENTS.md`、`docs/README.md` |

## 6. 测试计划

### 6.1 数据层（`packages/data/test/attribution_test.dart`）

用 `ImportService` 写合成流水 + 手工灌合成日线/持仓（或跑 `CalcPipeline` 到 L2/L3 生成 `fact_position_daily`；若用管线更真实但慢，建议直接构造少量 `fact_position_daily`/`fact_quote_adj`/`fact_trades` 夹具，确保口径与字段名真实）：

1. **单边上涨**：期初持有 1000 份 @10（市值 10,000），期末 @12（12,000），无流水 → `periodPnl=2,000`、`contribution=2,000`、`realized=0`、`dividendNet=0`、`residual=2,000`；`returnRate=20%`（TWR 用合成行情/历史点或 stub `PortfolioQueries`? `PortfolioQueries` 真查 `fact_position_daily` + 行情，夹具准备完整 2 日即可）。
2. **部分卖出获利**：期初 1000 份 @10，期间卖 500 份 amount=+6,000，`sell_profit` 当日=1,000，期末 500 份 @12（6,000）→ `endMV−startMV+netFlow = 6,000−10,000+6,000=2,000`；`realized=1,000`、`residual=1,000`。
3. **股息与红利税**：`cashDividend +200`、`dividendTax −20` → `dividendNet=180`，residual 相应减少。
4. **期间建仓清仓**：期初无、买入 amount=−5,000、卖出 +5,500、期末无 → `contribution=500`、`realized=500`（夹具 sell_profit=500）、residual=0。
5. **跨账户同代码**：两账户合计 MV/sell_profit/amount 合并到一行。
6. **分组与守恒**：两只不同 `type`/`indexName`（含空值→未分类/未绑指数），各组贡献和 = periodPnl；byCode 和 = periodPnl；三类合计和 = periodPnl；±0.01。
7. **排序/Top**：构造 7 只正贡献 + 6 只负贡献 → topGainers 5 只降序、topLosers 5 只升序仅负值，0 不进榜。
8. **边界**：`start` 当日流水计入、`baseline` 当日流水不计入；`endDate` 为 ≤end 的最近持仓日；`start > end`、非法日期（2026-02-30）、无 baseline、无 endDate、endDate<=baseline 的不可能但覆盖可用性、无数据不可用原因。
9. **warnings / returnRate null**：期初无行情标的（unpriced 在 holdings 中）→ warnings 含 `期初 1 只缺行情`；构造无历史点/缺 endDate 点 → returnRate null + returnNote。
10. **月报**：`month('2026-12')` 与 `period('2026-12-01','2026-12-31')` 全部核心数字一致；`availableMonths` 降序；窗口流水排序、类别中文、tradeCount/buyAmount/sellAmount/tradeFee 正确；空月份返回 monthlyUnavailableReason。
11. **Markdown**：确定性输出快照；不可用月份只含标题+原因；含本月无交易；负号/千分位/2 位小数规则。
12. **导出表**：`buildMonthExportTables` 返回 5 个 `ExportTable`、sheetName 与表头固定、行数 = 数据行数；用 `ExportService(outputDir: tempDir)` 真导出 xlsx 可读回（可选，若 excel 读取可行）；`ExportMeta` 字段正确。
13. **只读**：运行前后表行数（fact_trades/fact_position_daily）不变。

### 6.2 界面（`app/test/attribution_page_test.dart`）

- 更多页出现 `more-attribution`，点击进入 `AttributionPage`，AppBar 返回可回更多页。
- 区间 Tab：默认区间非空（基于最新持仓日）；点「近 3 个月」/自定义查询刷新卡片与表格；分组切换表格列与行变化；展开全部；空数据/非法日期/查询异常显示中文错误/空态；`returnRate = null` 显示 `—` + 原因。
- 月报 Tab：默认选最新可用月；切月重载且旧内容清空；复制按钮将 markdown 写入剪贴板（mock `SystemChannels.platform` 或读 `Clipboard.getData`）；导出按钮调用注入的 stub exporter 并提示，失败提示；不可用月份禁用按钮并显示原因。
- 布局：800×600 与 1440×900 无 overflow 异常；扫描 `app/lib` 无 `SnackBar(`、颜色字面量仅 `trade_colors.dart`（沿用 Wave 1 测试）。
- 控制器：`exportMonthReport` 产出的 meta/tables 正确（可放 app controller test 或 data 测试）。

### 6.3 验收命令

- `cd packages/data; dart analyze lib test; dart test`（基线 209 passed / 3 skipped + 新增）
- `cd app; flutter analyze; flutter test`（基线 134 passed + 新增）
- `check-spec.ps1 -SpecDir .kiro/specs/v0.10-return-attribution`：0 错误 0 警告，20 项验收标准全部被任务引用。
- 性能冒烟：合成 60 只 × 250 交易日区间查询耗时记录（目标 <500ms，不作为硬门禁避免 CI 抖动）。

## 7. 风险与回滚

| 风险 | 处理 |
|---|---|
| `sell_profit` 不是窗口内每日值导致已实现口径偏差 | 单测用真实 `CalcPipeline`/夹具锁死；若 `sell_profit` 语义与假设不符，以 `fact_trades` 卖出行与账本成本另算并在实施时回写本设计（但默认先按现有 `sell_profit` 校验；数据层单测以真实管线生成的 `fact_position_daily` 断言） |
| TWR 与区间起止日缺行情导致为空 | `returnRate=null` + `returnNote`，页面显示「—」与原因，不显示 0% |
| 行情缺失使期初/期末市值偏低 | 复用组合页 `unpriced` 标记，warnings 明示；不猜价格 |
| 标的名称/类型缺失 | 回退 code / 未分类 / 未绑指数，不抛异常 |
| 重复计算/漂移（月报和区间用两套公式） | `month()` 直接调用 `period()`，单测断言完全一致 |
| 请求竞态（快速切月/切区间旧结果覆盖） | 请求序号 + `mounted` 校验，widget 测试覆盖 |
| 页面导出写文件异常 | 复用 ExportService 与 `fmtError`；不手写路径逻辑 |

**回滚**：纯新增只读查询与页面；回滚删除 `attribution.dart`、`attribution_page.dart`、更多页卡片与控制器方法即可，无数据库迁移、无数据变更。

## 8. 记录到决策日志的默认决定（DEC-032）

1. 归因采用**可加总守恒的贡献法**：`contribution = Δ市值 + Σamount`，`periodPnl = 期末 − 期初 + 资金净流入`；三类拆分中残差明确标注「浮动与费用差额（残差）」，不冒充精确浮盈。
2. 区间基准日 = 严格早于 `start` 的最近持仓日；事件窗口 `(baseline, endDate]`；月报边界自动对齐上月末与本月末持仓日。
3. 区间收益率直接复用资金流调整 TWR；无法计算返回空值 + 原因，不显示 0%。
4. 月报 = 同一区间归因 + 交易明细 + 固定 Markdown 文本 + 5-sheet xlsx 导出；不做定时推送、基准对比、Brinson 归因与任何买卖建议。
5. 入口放「更多」，不改一级导航；不依赖 `v0.9.2` 分类标签（按类型与已绑定指数即可）。
