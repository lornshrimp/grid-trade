# v0.4 盘后一页简报与数据体检 — 设计（design）

> 对应需求：`.kiro/specs/v0.4-post-close-brief/requirements.md` ｜ 状态：**设计稿（可进入实现）** ｜ 更新：2026-12-25
> 设计原则：只做查询组装与展示，不复制任何阈值/决策公式；简报与决策台共用同一查询与同一价格函数；不新增 `fact_*` 表；耗时查询走 `AppController` 的后台任务与 `revision` 刷新机制；导出复用既有 `ExportService`。

---

## 1. 现状与改动边界

| 区域 | 现状 | v0.4 改动 |
|---|---|---|
| 决策台 | `app/lib/src/pages/dashboard_page.dart`：按日列出 `fact_decision_daily` 的买卖量/每涨每跌/调整与建底仓标记，支持「只看需调整/建底仓」筛选与导出（`_visibleDecisions`） | 顶部加「今日动作清单」入口按钮；不改表格与筛选语义 |
| 查询层 | `packages/data/lib/src/calc/calc_queries.dart`（`CalcQueries` 已能按日取决策、阈值、指标） | 新增 `packages/data/lib/src/brief/brief_queries.dart`（`BriefQueries`：动作清单 + 摘要 + 缺口）与 `packages/data/lib/src/health/health_queries.dart`（`HealthQueries`：6 项体检） |
| 计算内核 | `packages/core_calc/lib/src/decision.dart`（决策）、`thresholds.dart`（阈值） | 新增纯函数 `brief/order_price.dart`（参考委托价）与 `brief/action_kind.dart`（动作判定），仅做「已算好的决策 → 展示口径」映射，不参与决策 |
| 数据表 | `fact_decision_daily`（`invest_amount/available_invest_amount/up_step/down_step/buy_order_qty/sell_order_qty/build_base_flag/build_base_qty/build_base_amount/adjust_flag/payload_json`）、`fact_account_daily`、`fact_valuations`、`calc_states`、`sync_logs`、`app_meta`、`dim_calendar` | **不新增表、不改 schema**（`schemaVersion` 不变），只读查询 |
| 导出 | `packages/data/lib/src/export/export_service.dart`（XLSX/CSV，`AppController.exporter`） | 新增一张「动作清单」表定义，复用现有导出与元信息格式 |
| 反馈 | `app/lib/src/widgets/top_toast.dart`（UX-13 顶部就近提示） | 简报导出/失败、体检修复跳转沿用该提示 |

**关键不变量**：① `fact_decision_daily` 行数与数值不变；② 简报不写任何表（除导出文件）；③ 体检不触发同步/重算；④ 口径与决策台一致由共用查询保证，不靠「两处都记得改」。

---

## 2. 架构与文件

```
packages/core_calc/lib/src/brief/
  action_kind.dart      // ActionKind { buy, sell, buildBase, none } + fromDecision(...)
  order_price.dart      // referenceOrderPrice(close, upStep, downStep, kind)
packages/data/lib/src/brief/
  brief_queries.dart    // BriefQueries.decisionDates() / briefOn(date) / latestDecisionDate()
packages/data/lib/src/health/
  health_queries.dart   // HealthQueries.checkAll(now) → List<HealthIssue>
app/lib/src/pages/
  brief_page.dart       // 盘后简报页（摘要 + 清单 + 导出 + 体检黄条）
app/lib/src/widgets/
  health_card.dart      // 数据管理页可折叠「数据体检」卡（与简报共用 HealthQueries）
```

依赖方向保持 `app → data → core_calc`；`core_calc` 不感知 drift，`data` 不感知 Flutter。

---

## 3. 数据与查询设计

### 3.1 动作清单模型

```dart
class BriefAction {
  final String code, name;
  final ActionKind kind;
  final double qty;          // 委托数量（>0）
  final double? refPrice;    // 参考委托价（收盘价 ± 每涨/每跌 / 建底仓价）
  final double? amount;      // 委托金额
  final double? holdingQty;  // 当前持仓
  final double? availableInvestAmount;
  final String? note;        // 资金不足 / 接近止损阈值 等
}
class BriefSummary {
  final String dataDate;
  final int buyCount, sellCount, buildBaseCount;
  final double totalBuyAmount, availableFunds, gap;
  final int? coverFirstN;    // 按金额倒序可用资金能覆盖的行数
}
```

### 3.2 查询要点

- `latestDecisionDate()`：`SELECT MAX(date) FROM fact_decision_daily`；为空即空态。
- `briefOn(date)`：一条 SQL 连接 `fact_decision_daily` + `dim_instruments`（名称）+ 当日 `fact_quote_adj.qfq_close`（收盘价）+ `fact_account_daily` 汇总（可用资金、持仓）。**筛选条件与决策台「需调整/建底仓」一致**，`buy_order_qty`/`sell_order_qty` 为 0 或 null 且非建底仓的行不返回。
- 可用资金：优先 `fact_decision_daily.available_invest_amount` 求和；为空时回退 `fact_account_daily` 的可用金额字段（若不存在则记 `null` 并在摘要显示「可用资金未知」）。
- 排序：总览默认「建底仓 → 卖出 → 买入」，同组按委托金额倒序；提供「按金额倒序」「按代码」切换。
- 计算放在 data 层返回 DTO，UI 不再做金额/缺口二次计算（保证与摘要一致）。

### 3.3 体检查询

`HealthQueries.checkAll()` 顺序执行 6 条聚合 SQL（各一条，避免 N+1）：

| 检查 | 数据源 | 判定 |
|---|---|---|
| 行情缺失 | `fact_quote_adj` × 追踪/持仓标的集合 | 最新交易日缺少记录的标的数 > 0 |
| 估值过期 | `fact_valuations` × `dim_instruments.index_code → dim_indices.valuation_name` | 最新日期 < 最新交易日 − 30 天，或无记录 |
| 复权告警 | `app_meta` 中 `qfq_alert:%` | 条目数 > 0 |
| 计算层过期 | `calc_states` | L4/L5/L6 `last_date` < 最新交易日，或 `status='error'` |
| 同步失败 | `sync_logs` | 近 7 天 `ok=0` 条数 > 0（取最近一条的 kind/time/message） |
| 日历不完整 | `fact_quote_adj` × `dim_calendar` | 行情日期未标记交易日，或最新行情日期不在日历 |

每条返回 `HealthIssue{ kind, severity, title, impact, scopeText, fixAction }`；`fixAction` 是枚举（去同步/去重算/去录估值/看日志/看复权说明），由 UI 映射到跳转或展开，不在 data 层持有 Navigator。

---

## 4. 算法（纯函数 + 单测）

### 4.1 动作判定

```dart
ActionKind fromDecision({double? buyQty, double? sellQty, bool buildBase}) {
  if (buildBase) return ActionKind.buildBase;      // 建底仓优先展示
  if ((sellQty ?? 0) > 0) return ActionKind.sell;
  if ((buyQty ?? 0) > 0) return ActionKind.buy;
  return ActionKind.none;
}
```
数量取整/精度沿用决策台展示格式（`fmtQty`），不做四舍五入到整百。

### 4.2 参考委托价

```dart
double? referenceOrderPrice({required double close, double? upStep, double? downStep, required ActionKind kind, double? buildBasePrice})
```
- `sell`：`close + upStep`；`buy`：`close - downStep`；`buildBase`：优先决策台已给的建底仓价（`payload_json` 或列），缺失时按同一公式（`close - downStep`）计算并在备注写明「按每跌推算」；`upStep/downStep` 缺失时返回 `null`，该行参考价显示 `—` 并备注「缺少每涨/每跌，无法给出委托价」。
- **首个实现任务必须先对拍**：用本地库中最近 3 个交易日，与 PBIX `家庭投资网格` 的委托价/决策台「每涨每跌」展示逐条比对；不一致则以 PBIX 为准修正函数并补测试，禁止 UI 内联公式。

### 4.3 资金缺口与覆盖行数

```dart
gap = Σ amount(buy) + Σ amount(buildBase) - availableFunds;   // >0 才算缺口
coverFirstN = 按金额降序累加，首次超过 availableFunds 的行号 - 1
```
单行金额 > 可用资金时该行 `note = '单笔超过可用资金'`；总额不足时摘要 `note = '缺口 X 元，建议优先执行金额较小的前 N 只'`（只提示，不改数量）。

---

## 5. UI 设计

### 5.1 简报页（`brief_page.dart`）

```
AppBar：盘后简报        [日期选择 ▾]  [导出 XLSX] [导出 CSV]
黄条（仅当体检有阻断/警告）：⚠ 数据不完整，清单可能不准确 → 查看数据体检
摘要卡：明日 6 只可动 · 3 买 2 卖 1 建底仓 · 合计 12,480 元 · 资金充足（剩余 3,520 元）
排序切换：建底仓→卖出→买入 / 金额倒序 / 代码   [ ] 显示全部（含无需动作）
表格：代码 名称 动作 数量 参考价 金额 当前持仓 可用资金 备注
底部：口径说明一行（参考价 = 收盘价 ± 每涨/每跌；缺口 = 买入+建底仓 − 可用资金）
```

- 动作徽标：买入（`cs.primary`）、卖出（`cs.error`）、建底仓（`cs.tertiary`）、无需动作（灰）。
- 空态：图标 + 「YYYY-MM-DD 没有可执行动作（已计算的 N 只标的均无需操作）」；无任何决策数据 → 「还没有决策数据」+「去同步行情并计算」「打开数据体检」两个按钮。
- 宽窄屏：`LayoutBuilder` 700px 断点；窄屏表格横向滚动，摘要卡换行堆叠；导出按钮并入 AppBar 溢出菜单。

### 5.2 数据体检卡（`health_card.dart`）

- 折叠标题：`数据体检 · ⚠ 2 项需处理`（无问题时 `✓ 全部通过`，阻断时 `⛔`）。
- 展开后：结论行 + 6 项列表（图标 + 标题 + 影响一句话 + 范围 + 「去处理」按钮）；「查看同步日志」展开最近 5 条脱敏记录。
- 监听 `AppController.revision`：修复动作完成后自动重查，无需手动刷新。

### 5.3 决策台入口

`dashboard_page.dart` 顶部工具区新增 `OutlinedButton.icon(Icons.today_outlined, '今日动作清单')` → `Navigator.push(BriefPage)`；同时在 `main.dart` 侧边导航增加「盘后简报」项（位置在「决策台」之后）。

---

## 6. 错误处理与脱敏

| 场景 | 处理 |
|---|---|
| 无决策数据 / 无行情 | 简报空态（不抛错）；体检「行情缺失」为阻断项并给同步入口 |
| 参考价缺每涨/每跌 | 该行显示 `—` + 备注，不阻断整页 |
| 可用资金未知 | 摘要显示「可用资金未知」，缺口一栏显示 `—`，不显示 0 或负数 |
| 导出失败（文件占用/无权限） | 顶部 `showTopToast(isError: true)` + 脱敏原因，保留页面数据 |
| 体检查询异常（表缺失/版本旧） | 卡片内显示「体检不可用：<脱敏原因>」，不影响决策台与简报 |

所有日志只落 kind/条数/状态与脱敏后的 message（沿用 `SensitiveRedactor`），不落具体金额与持仓。

---

## 7. 测试策略

| 层 | 用例 |
|---|---|
| `core_calc` | `fromDecision` 4 种组合、建底仓优先；`referenceOrderPrice` 买/卖/建底仓、缺 step 返回 null、与对拍样例一致 |
| `data` | `briefOn` 混合数据行集合/排序/金额/缺口/coverFirstN；`latestDecisionDate` 空库；`checkAll` 6 项各 2 条边界（阈值前一天/当天、有/无记录） |
| `app` | 决策台入口存在；简报空态两按钮；摘要与清单数字一致；体检卡折叠标题随问题数变化；导出返回行数（临时目录） |
| 一致性 | 同一快照下简报行集合 == 决策台「只看需调整/建底仓」行集合（代码+方向+数量） |

---

## 8. 兼容、迁移与打开问题

- **无 schema 变更**：不新增表、不加列，`schemaVersion` 保持不变，老库直接可用。
- **无数据迁移**：简报完全由既有表推导；历史日期可切换查看（复用同一查询）。
- 打开问题（实现前需确认）：
  1. 决策台当前是否已展示「参考委托价」？若已展示，简报直接复用其字段与格式，`order_price.dart` 只保留一个入口。
  2. 建底仓价在 `payload_json` 的键名与是否可能为空；为空时是否允许「按每跌推算」（建议允许 + 备注）。
  3. 估值过期阈值 30 天是否按指数可配（v0.4 先全局常量）。
