# v0.10 决策-成交一致率与纪律复盘（decision-discipline）— 设计（design）

> 状态：**设计完成，待实施**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–4，共 18 条验收标准）；任务见 `tasks.md`（3 个 Wave，9 项任务）。
> 设计基线（2027-01-02）：决策表 `fact_decision_daily`（主键 `(code, date)`，字段 `buy_order_qty` / `sell_order_qty` / `build_base_flag` / `build_base_qty` / `adjust_flag` / `payload_json`）；交易日历 `dim_calendar`（`date`、`is_trading_day`）；成交流水 `fact_trades`（`date`、`code`、`trade_class`、`qty`、`amount`、`price`）；更多页 `app/lib/src/pages/more_page.dart`；`AppController` / `portfolio_queries.dart` 既有模式。
> 脱敏：示例代码、数量、金额均为合成值。

## 1. 口径与核心规则

### 1.1 决策动作拆分（每行至多 2 个动作）

| 决策行字段 | 生成动作 |
|---|---|
| `buy_order_qty > 0` | `buy`：方向买，`suggestedQty = buyOrderQty`（**优先于建底仓**） |
| 否则 `build_base_flag == true && (build_base_qty ?? 0) > 0` | `buildBase`：方向买，`suggestedQty = buildBaseQty` |
| `sell_order_qty > 0` | `sell`：方向卖，`suggestedQty = sellOrderQty` |
| 以上都不满足 | 该行不生成任何动作（不进入统计） |

- 同一行可同时生成买入侧与卖出侧两条动作（网格双向挂单场景），分别匹配各自方向的成交。
- **范围**：`DisciplineScope.actionItems`（默认）只取 `adjust_flag == true || build_base_flag == true` 的决策行；`DisciplineScope.allWithQty` 取所有会产生动作的行。过滤在动作生成前作用于决策行。
- 决策行主键 `(code, date)`，排序输出：`decisionDate ASC, code ASC`，同代码两侧按 `buy/buildBase` 在前、`sell` 在后。

### 1.2 执行窗口

- 窗口 = `dim_calendar` 中 `is_trading_day = 1` 且 `date > decisionDate` 的前 `N` 个交易日（`N ∈ {1,2,3}`，默认 `1`），记 `windowStart`（第 1 个）、`windowEnd`（第 N 个）。
- `today`（默认本地日期 `YYYY-MM-DD`，可注入）：
  - 日历中不存在 `N` 个后续交易日 → `pending`，warnings 记录「交易日历缺少后续交易日」；
  - `windowEnd > today` → `pending`（窗口尚未结束，避免把还没到执行日的建议误判为未执行）；
  - 否则进入评估（`evaluated`）。
- 决策日不在 `dim_calendar`（例如手工/异常数据）时，仍按 `date > decisionDate` 取后续交易日，不要求决策日本身在日历中。

### 1.3 成交匹配与贪心消费

- 成交类别：买方向 `trade_class IN ('buy', 'rightsIssue')`；卖方向 `trade_class = 'sell'`；数量取 `ABS(qty)`；`cashDividend / dividendTax / shareBonus / shareConvert / other` 不参与。
- 同一代码同一方向的多条动作按 `decisionDate` 从早到晚贪心分配：
  1. 取该动作窗口内尚未被消费的候选成交（同代码、同方向）；
  2. 全部数量计入该动作 `actualQty`（允许部分成交；一笔成交不会拆分给两个动作，如果一笔成交跨两个窗口按“先到先得”整笔归给更早的动作——窗口重叠时以 `decisionDate` 早者优先，后者的 `actualQty` 不含该笔）；
  3. 标记这些成交为已消费。
  - 默认 `N = 1` 时相邻决策窗口无重叠，贪心结果等价于直接按 `trade.date = 下一交易日` 匹配。
- **反向成交**：对动作 `(code, decisionDate, 买方向)`，看同窗口内同代码卖方向且未被消费的成交；若 `actualQty == 0` 且反向数量 > 0 → 状态 `opposite`，并把这些反向成交标记为已消费（避免又进计划外清单）。若同向与反向同时存在，以同向 `actualQty` 按 1.4 判定（反向成交不消费、可能进计划外——但按 1.5 规则：同代码窗口内有可执行动作的成交不应随便算计划外；为简单一致，**计划外判定只按是否为买卖成交且是否被任何动作消费**，未消费买卖成交若其日期落在某动作窗口内且方向相反，也归为计划外交易并注明「方向与建议相反」；见 1.5）。简化规则落成实现：先按同向分配消费；再对 `actualQty==0` 的动作用反向成交判定 `opposite` 并消费；剩余未消费的 `buy/sell/rightsIssue` 成交且日期在 `[start, end]` → `extraTrades`。
- `fillRatio = actualQty / suggestedQty`（`suggestedQty > 0` 恒成立）。

### 1.4 状态判定（阈值默认 0.8 / 1.2）

| 条件 | 状态 | 中文标签 |
|---|---|---|
| 窗口未结束/无后续交易日 | `pending` | 待执行 |
| `actualQty == 0` 且反向被消费 | `opposite` | 反向 |
| `actualQty == 0` | `missed` | 未执行 |
| `0 < ratio < 0.8` | `partial` | 部分执行 |
| `0.8 ≤ ratio ≤ 1.2` | `executed` | 已执行（达标） |
| `ratio > 1.2` | `over` | 超额执行 |

- 边界：`ratio = 0.8` 与 `1.2` 均算 `executed`；比较用原始 double，不先四舍五入；数量展示用 `fmtQty`。
- 规则对象 `DisciplineRules{windowDays, minFill, maxFill}` 默认 `(1, 0.8, 1.2)`，仅用于测试注入与内部；页面窗口可选 1–3，阈值本期不做界面配置（记入 DEC）。

### 1.5 计划外交易 `extraTrades`

- 范围：请求区间 `[start, end]` 内日期（`trade.date >= start && trade.date <= end`）的 `buy/sell/rightsIssue` 成交。
- 判定：该笔成交未被任何动作的同向分配或反向判定消费，且其代码在 `[tradeDate − N 个交易日, tradeDate)` 之间没有任何可执行动作（基于同一 `scope` 与决策数据）→ 记为 `ExtraTradeRow{date, code, name, side, qty, amount, reason: '未找到对应决策'}`。
  - 反向成交已被 `opposite` 消费 → 不进计划外；测试覆盖。
  - 同一成交只出现一次；按 `date ASC, code ASC, id ASC` 排序。
- 注意：若区间内有动作被 `pending`，其窗口内的成交仍按上面规则处理（不被消费则若回看有动作则不算计划外，因为「有可执行动作」但尚未到期；具体实现：回看窗口内存在同代码任一可执行动作（含 pending）时，不将未消费成交判为计划外？需求 1.5 写「没有任何覆盖该交易日的可执行动作」，pending 动作的窗口覆盖它将来到期，因此不算计划外；实现按动作窗口 `windowStart ≤ trade.date ≤ windowEnd` 判断是否存在同代码动作（无论状态）；存在则不计计划外）。落单规则在单测锁死。

### 1.6 指标（不合成纪律分）

- `evaluated = executed + partial + over + missed + opposite`
- `pendingCount`、无动作行数不计入 `evaluated`
- `executedRate = evaluated == 0 ? null : executed / evaluated`
- `anyExecutionRate = evaluated == 0 ? null : (executed + over + partial) / evaluated`
- `quantityFillRate = Σ evaluated.suggestedQty == 0 ? null : Σ evaluated.min(actualQty, suggestedQty) / Σ evaluated.suggestedQty`
- `extraTradeCount = extraTrades.length`
- 页面展示公式说明：「达标率 = 已执行（0.8–1.2 倍）/ 已到期动作；有执行率 = （达标+部分+超额）/ 已到期动作；数量执行率 = Σmin(实际, 建议)/Σ建议；不合成综合纪律分」。
- **无单一纪律分/评分**：避免不可复核的加权。

## 2. 数据模型与查询（`packages/data/lib/src/portfolio/discipline.dart`，`data.dart` 导出）

### 2.1 模型

```dart
enum DisciplineStatus { executed, partial, over, missed, opposite, pending }
enum DisciplineScope { actionItems, allWithQty }
enum DisciplineActionKind { buy, buildBase, sell }

class DisciplineRules {
  const DisciplineRules({this.windowDays = 1, this.minFill = 0.8, this.maxFill = 1.2});
  final int windowDays; final double minFill; final double maxFill;
}

class DisciplineActionRow {
  final String decisionDate; final String? windowStart; final String? windowEnd;
  final String code; final String name; final DisciplineActionKind kind;
  final double suggestedQty; final double actualQty; final double oppositeQty;
  final double? fillRatio; final DisciplineStatus status;
  // side getter: kind == sell ? sell : buy
}

class ExtraTradeRow {
  final String date; final String code; final String name;
  final String side; // 买入 / 卖出 / 配股
  final double qty; final double amount; final String reason;
}

class CodeDisciplineRow {
  final String code; final String name; final int actionCount; final int evaluated;
  final int executed; final int partial; final int over; final int missed; final int opposite; final int pending;
  final double? executedRate; final double? quantityFillRate; final int extraTradeCount;
}

class DisciplineSummary {
  final int totalActions; final int evaluated; final int pending;
  final int executed; final int partial; final int over; final int missed; final int opposite;
  final double? executedRate; final double? anyExecutionRate; final double? quantityFillRate;
  final int extraTradeCount;
}

class DisciplineReport {
  final String start; final String end; final String? month;
  final int windowDays; final DisciplineScope scope; final String today;
  final List<DisciplineActionRow> actions; final DisciplineSummary summary;
  final List<CodeDisciplineRow> byCode; final List<ExtraTradeRow> extraTrades;
  final List<String> warnings; final String? unavailableReason;
  bool get available => unavailableReason == null;
}
```

### 2.2 `DisciplineQueries`

```dart
class DisciplineQueries {
  DisciplineQueries(this.db);
  Future<DisciplineReport> report({
    required String start, required String end,
    int windowDays = 1,
    DisciplineScope scope = DisciplineScope.actionItems,
    String? today,
  });
  Future<DisciplineReport> month({
    required String month,
    int windowDays = 1,
    DisciplineScope scope = DisciplineScope.actionItems,
    String? today,
  });
  Future<List<String>> availableMonths();
}
```

实现步骤（全部只读、固定 SQL）：

1. **参数校验**：`start/end` 严格 `YYYY-MM-DD`、`start <= end`（非法 → `unavailableReason` 中文原因，或按项目风格抛 `ArgumentError`，需单测锁定；建议与 `AttributionQueries` 一致返回不可用原因，仅 `windowDays` 非 1–3 抛 `ArgumentError`）；`today ?? 本地日期`；`windowDays` 1–3 否则 `ArgumentError('windowDays 只支持 1–3')`。
2. **交易日历**：读 `dim_calendar` 中 `is_trading_day = 1` 的日期列表（通常 2019 至今几千行，一次查询；测试可注入小日历）。
3. **决策行**：`SELECT code, date, buy_order_qty, sell_order_qty, build_base_flag, build_base_qty, adjust_flag FROM fact_decision_daily WHERE date >= ? AND date <= ?` + scope 过滤在内存（避免 SQL 兼容差异）；同时检查区间内有无任何决策行 → 无则 unavailable `该区间没有可评估的决策（可能不在追踪范围或尚未计算）`。
4. **动作生成**：按 1.1 生成动作列表并计算每个动作窗口（在内存用日历列表二分/线性取后续 N 天；窗口末日 `> today` 或缺后续 → `pending`）。
5. **成交读取**：取区间内所有买卖相关成交 + 扩展窗口所需（决策区间 `end` 之后最多 N 个交易日内的成交；范围：`trade.date >= earliestDecisionDate AND trade.date <= min(maxWindowEnd, today or far future?)`；简单起见取 `date >= start AND date <= max(windowEnd 们)` 或直接按 `date >= start AND date <= addTradingDays(end, N)`，交易日历可算；单测覆盖窗口跨区间末端）。SQL 过滤 `trade_class IN ('buy','sell','rightsIssue')`；读出 `id, date, code, trade_class, qty, amount`。
6. **匹配**：按代码分组；对每只代码的买卖方向分别按决策日升序处理动作（跳过 pending 的成交消费？pending 窗口未结束，窗口内成交不应被消费——但 pending 窗口在 `today` 之后/未结束，可能包含今天成交；规则：pending 动作不消费任何成交，不参与同向/反向匹配；其窗口内成交在计划外判定时因存在覆盖动作而不计计划外）；`actualQty` / `oppositeQty` 计算并按 1.4 判状态；记录消费集。
7. **计划外**：遍历区间内未被消费的买卖成交，检查代码在该交易日前的 `N` 个交易日内是否存在任一动作窗口覆盖该日（含 pending）→ 不存在则输出 `ExtraTradeRow`；名称映射通过 `dim_instruments`（`code → name`，一次查询；缺失回退 code）。
8. **汇总**：按 1.6 计算 summary；按 code 聚合 byCode（排序：`evaluated desc, code asc`）；动作排序 `decisionDate asc, code asc, kind order(buy/buildBase/sell)`；`extraTrades` 排序 `date asc, code asc`；生成 `warnings`（无交易日历、pending 存在时说明、缺后续交易日等）。
9. **`month(month)`**：`YYYY-MM` 校验，首日/末日调用 `report`；`month` 字段填 `month`；`availableMonths()`：`SELECT DISTINCT substr(date,1,7) m FROM fact_decision_daily ORDER BY m DESC`。
10. **性能**：约 4 条 SQL（日历、决策、成交、名称）+ 内存 O(动作数×窗口成交)；不 N+1；示例 60 只 × 1 月 <300ms。

## 3. 界面设计

### 3.1 入口（`more_page.dart`）

- 在「回测」/「收益归因与月报」附近新增卡片 `Key('more-discipline')`，标题「决策执行复盘」，副标题「软件给了建议，实际做了多少：一致率、偏差与计划外交易」；`Navigator.push` 到 `DisciplinePage(controller: controller)`；不改一级导航。

### 3.2 `DisciplinePage`（`app/lib/src/pages/discipline_page.dart`，新增）

- `Scaffold(appBar: AppBar(title: Text('决策执行复盘')))` 带自动返回；`StatefulWidget(controller)`。
- 顶部筛选栏（`Wrap`，每项有界宽）：
  - 月份 `DropdownButton<String>`（`Key('disc-month')`，items `availableMonths`，默认最新；空列表禁用并显示「还没有决策数据」）；
  - `SegmentedButton<DisciplineScope>`（`Key('disc-scope-action')` 只看需调整/建底仓 默认、`Key('disc-scope-all')` 包含全部买卖建议）；
  - 窗口 `DropdownButton<int>`（`Key('disc-window')`：1/2/3 个交易日，默认 1）；
  - 刷新 `IconButton`（`Key('disc-refresh')`）。
- 状态：`_month`、`_scope`、`_windowDays`、`_report`、`_loading`、`_error`、`_statusFilter`（`all | executed | missed | partial | over | opposite | pending | below` 其中 `below` = 未达标）、`_showAll`、请求序号 `_seq`；初始化加载 `availableMonths` 后默认最新月查询；切换条件 `_reload()`，序号不匹配丢弃旧结果；`fmtError` 展示错误；loading 进度。
- 主体（`ListView` / `SingleChildScrollView`，宽度自适应）：
  1. 汇总区：`Wrap` 数字卡（有效决策 evaluated / 达标率 / 有执行率 / 数量执行率 / 未执行 / 偏差（部分+超额+反向）/ 待执行 / 计划外交易）；`null` 显示 `—`；定义说明行（1.6 公式 + 「不合成综合纪律分」）。
  2. 动作明细卡：标题 + 状态筛选 `ChoiceChip` 行（全部 / 未达标 / 已执行 / 未执行 / 部分 / 超额 / 反向 / 待执行；`Key('disc-status-all')` 等）；表格（决策日、窗口、代码/名称、动作（买入/建底仓/卖出）、建议、实际、执行率、状态）默认 50 行 + 「展开全部 N 条」`Key('disc-show-all')`；字段用 `fmtQty`、比率保留 1 位小数/`—`；状态徽标颜色用 `StatusColors`/`context.trade`（不得新增色值字面量）。
  3. 按标的汇总卡：表格（代码、名称、动作数、已执行、部分、超额、未执行、反向、待执行、达标率、计划外笔数），`byCode` 顺序；可横向滚动。
  4. 计划外交易卡：表格（日期、代码、名称、方向、数量、金额、说明）；空显示「无计划外交易」。
  5. 空态/不可用：`!available` 显示 `unavailableReason` + 重新选择月份提示；无月份显示「还没有决策数据（先同步行情并计算）」。
- 响应式：1440×900 与 800×600 无溢出；表格包 `SingleChildScrollView(scrollDirection: horizontal)`；卡片/数字卡 `Wrap` 换行；禁止 `SnackBar(`。
- 控制器：`AppController` 新增 `DisciplineQueries get discipline => DisciplineQueries(db);`（与 `portfolio`/`attribution` 同模式）。

## 4. 文件与改动清单

| 文件 | 改动 |
|---|---|
| `packages/data/lib/src/portfolio/discipline.dart`（新） | 模型/枚举/规则/`DisciplineQueries`（report/month/availableMonths）与纯逻辑 |
| `packages/data/lib/data.dart` | 导出 `src/portfolio/discipline.dart` |
| `app/lib/src/app_controller.dart` | `discipline` getter |
| `app/lib/src/pages/more_page.dart` | 新增 `more-discipline` 卡片与跳转 |
| `app/lib/src/pages/discipline_page.dart`（新） | 页面：筛选、汇总、明细/状态筛选、按标的、计划外、空态 |
| `packages/data/test/discipline_test.dart`（新） | 规则与查询单测（合成夹具） |
| `app/test/discipline_page_test.dart`（新） | 页面交互/状态/布局测试 |
| `app/test/more_page_test.dart`（如存在则更新） | 入口卡片测试 |
| 文档 | `docs/07`、`docs/12`、`docs/decision-log.md`、`README.md`、`CHANGELOG.md`、`AGENTS.md`、`docs/README.md` |

## 5. 测试计划

### 5.1 数据层（`packages/data/test/discipline_test.dart`）

用内存 Drift 库直接插入合成 `dim_calendar`（连续两周交易日 + 周末非交易日）、`fact_decision_daily`、`fact_trades`、`dim_instruments`、`dim_accounts`（若外键需要）：

1. 动作抽取：只有 buyOrderQty、只有 buildBaseFlag+Qty、两者都有（buy 优先）、只有 sellOrderQty、买卖同时→2 动作、都无→0、buildBaseFlag true 但 qty=0/null→无；scope `actionItems` 过滤 adjustFlag/buildBaseFlag、`allWithQty` 包含全部。
2. 窗口：N=1 紧邻下一交易日（跳过周末）；N=2/3 跨周末/节假日；决策日在非交易日仍取后续；日历缺后续→pending；`windowEnd > today`→pending；`windowEnd == today`→评估（边界）。
3. 状态：`actual=0` 无反向→missed；`0.79→partial`；`0.8→executed`；`1.2→executed`；`1.21→over`；`actual=0` 同窗口反向→opposite；`actual>0` 且另有反向→按 actual 判并反向进计划外（按 1.5 规则）；未到期→pending。
4. 匹配：`rightsIssue` 算买入；`cashDividend/dividendTax/shareBonus` 忽略；`qty` 负数用绝对值；多笔同向求和；N=2 两决策窗口重叠时成交只被更早决策消费一次；pending 不消费成交。
5. 计划外：窗口外买入→extra；有决策但没执行（missed）→该笔成交不消费且无其它动作时仍按规则（有动作覆盖窗口则不计 extra；外加单独窗口外成交测试）；反向成交已被 opposite 消费不进 extra；extra 排序稳定。
6. 指标：已知夹具手算 executedRate / anyExecutionRate / quantityFillRate（含超额的 min 截断）；evaluated=0 → 三个率 null；pending 不计入分母；byCode 排序与聚合。
7. 可用月与区间：`availableMonths` 降序；`month('2026-12')` 与 `report('2026-12-01','2026-12-31')` 一致；非法月份不可用原因；`windowDays=0/4` 抛 `ArgumentError`；`start>end`、非法日期、无决策→unavailableReason；名称缺失回退代码；`today` 注入。
8. 只读：运行前后 `fact_decision_daily` / `fact_trades` 行数不变。

### 5.2 界面（`app/test/discipline_page_test.dart`）

- 更多页 `more-discipline` 卡片存在，点击进入并返回；
- 默认月份/范围/窗口加载，切换月份/范围/窗口触发重新查询（假控制器或临时库），竞态序号生效；
- 汇总数字/`—` 空分母、指标公式说明可见；
- 状态筛选 chip 过滤行数与「未达标」聚合（部分+超额+反向+未执行）；
- 明细默认 50 行 + 展开全部；按标的汇总渲染；计划外表格与无计划外空态；
- 不可用/错误/无月份空态；800×600 与 1440×900 无溢出；扫描无 `SnackBar(`、无新增色值字面量。

### 5.3 验收命令

- `cd packages/data; dart analyze lib test; dart test`（基线 209 passed / 3 skipped + 新增）
- `cd app; flutter analyze; flutter test`（基线 134 passed + 新增）
- `check-spec.ps1 -SpecDir .kiro/specs/v0.10-decision-discipline`：0 错误 0 警告，18 项验收标准全部被任务引用。
- 性能冒烟：合成 60 只 × 1 月决策 + 500 笔成交记录耗时（目标 <300ms，仅记录日志）。

## 6. 风险、边界与回滚

| 风险 | 处理 |
|---|---|
| 决策每天都有买卖量，一致率可能很低引起误解 | 默认只看「需调整 / 建底仓」（actionItems），可切「包含全部买卖建议」；页面标明口径与分母；pending 不计分母 |
| 多日窗口成交重复消费导致比率虚高 | 贪心按决策日升序、每笔成交只消费一次；单测覆盖 N=2/3 重叠窗口 |
| 盘后决策当天无成交被误判未执行 | 窗口从下一交易日算起；窗口未结束（`windowEnd > today`）为 pending |
| 同一行买+卖/建底仓+买入语义歧义 | 规则固定并文档化：买入侧 `buy` 优先于 `buildBase`；买卖两侧各自独立动作；单测锁死 |
| 没有日历/没有决策/没有成交时崩溃或显示 0% | 返回 unavailableReason/warnings；比率分母 0 → null → `—` |
| 引入新「纪律分」造成不可复核 | 明确非目标；仅展示分类计数与可定义比率，页面附公式说明 |
| 反向/计划外规则边界 | 单测覆盖 opposite 消费后再判 extra、pending 窗口内不判 extra 等 |

**回滚**：纯新增只读查询与页面；回滚删除 `discipline.dart`、`discipline_page.dart`、更多页卡片与控制器 getter 即可，无 schema 迁移与数据变更。

## 7. 记录到决策日志的默认决定（DEC-033）

1. 不设单一「纪律分」：只呈现达标率、有执行率、数量执行率与分类计数，页面写明公式。
2. 决策动作：买入侧 `buy_order_qty>0`（buy）优先于 `build_base_flag & build_base_qty>0`（buildBase）；卖出侧独立；买卖可同时成两条动作。
3. 默认范围只含「需调整/建底仓」（`adjust_flag || build_base_flag`），默认执行窗口 = 下一个交易日（N=1，可调 1–3）；窗口未结束记「待执行」不计分母。
4. 状态阈值固定 0.8–1.2 倍（端点含）；`actual=0` 且有反向成交判「反向」；每笔成交至多被一个动作消费。
5. 计划外交易 = 区间内未被任何动作消费、且其交易日不被任何同代码动作窗口覆盖的买卖/配股成交。
