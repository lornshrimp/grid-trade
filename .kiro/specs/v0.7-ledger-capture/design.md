# v0.7 记录成交一笔（ledger-capture）— 设计（design）

> 状态：**已立项（2026-12-27）**；对应 `requirements.md` 与 `tasks.md`

## 1. 为什么这一条排在品牌化之前

账本写入是本项目**第一次让用户往核心表里写数据**（此前所有 `fact_trades` 都来自 Excel 导入）。它决定两件事：用户能不能在应用内闭环（而不是「算完去 Excel 记一笔」），以及后面要不要做「交易流水编辑」「自动对账」——这两件事都建立在同一套写入规则上。

品牌化不阻塞任何功能，账本写入阻塞「自己愿不愿意每天用」，所以先做这条。

## 2. 关键设计取舍

### 2.1 复用导入链路，不写第二条账本逻辑

- 新方法 `ImportService.addManualTrade(...)`：内部构造 `TradeDraft` 后走与 `importTrades` **同一个写入函数**（幂等判断 → 维度补齐 → 插 `fact_trades` → 登记批次）。
- 差别只在三处：`dedup_key` 用 `manual-<ts>-<seq>`（不参与文件级去重）、批次 `kind='manual'`、`source_file='手工录入'`。
- 好处：账户/品种维度补齐、`amount` 语义、`trade_class` 取值全部只有一份实现，不会出现「导入的算得对、手工记的算得错」。

### 2.2 金额符号：界面只说人话，符号由方向推导

- 用户填「方向 + 数量 + 成交价 + 可选金额」，界面显示「你付出 / 你收到 / 不影响现金」。
- 入库时按资金视角定符号：买入 `-|amount|`、卖出 `+|amount|`、股息 `+|amount|`、红利税 `-|amount|`、送转股 `0`。这正是 `calc_pipeline._toFlow` 的假设（它会把买卖行再翻成交易视角），所以手工记录与 Excel 记录的入库形态完全一致。
- 允许手工覆盖金额：券商「发生金额」包含费用，与「数量 × 价」经常不等，强制相等会逼用户去算手续费。

### 2.3 语义查重，而不是复用文本 dedupKey

- 现有导入键是「字段文本拼接 + 文件内序号」的哈希，对文本极敏感（`买入` vs `证券买入` 就不同键）。手工记录的「买入」和券商导出的「证券买入」必然不同键，靠键去重会漏。
- 因此手工保存前走**语义查重**：`date` + `code` + `trade_class` 精确匹配，`qty`（±0.001）与 `amount`（< 1 元）容差比较。
- Excel 导入侧做反向检查：解析完成后把草稿与「来源为手工」的流水按同一规则比对，命中即从待写入集合剔除并计数，结果里提示。这样两条入口不会各自造出一笔。

### 2.4 表单：一个 Dialog，两个入口

- `ManualTradeDialog`（`app/lib/src/widgets/manual_trade_dialog.dart`）：
  - 决策台入口 `preset:` 传 `DecisionSummary`（方向、数量、参考价、代码、名称）；
  - 数据管理入口 `preset: null`，字段留空，代码走在线搜索。
- 保存动作返回 `ManualTradeResult{ok, message, inserted}`，由调用方发顶部提示并触发重算——Dialog 不自己调 controller，避免两处各写一遍重算与提示。

### 2.5 重算：必定失效，不阻塞记账成功

- 记账 = 落库（事务内）；重算 = 落库之后的事。落库成功而重算失败时**不回滚**，只提示失败原因 + 体检入口。
- 重算沿用 `invalidateLedgerAndCalc()` + 现有 `runCalc()` 增量路径，进度显示沿用 `busyLabel`。

## 3. 模块改动

| 层 | 文件 | 改动 |
| --- | --- | --- |
| data | `src/import_service.dart` | 新增 `addManualTrade(ManualTradeInput)`、`findDuplicateTrades(date, code, class, qty, amount)`；`importTrades` 增加可选「跳过集合」与疑似重复统计 |
| data | `src/ledger/…`（现有查询处） | 流水列表增加 `source` 派生列（按 `import_batch` 前缀 / 批次 kind 判断：`manual` / `tr` / 迁移） |
| app | `src/widgets/manual_trade_dialog.dart`（新） | 表单 + 校验 + 语义查重确认 + 金额预览 |
| app | `src/pages/dashboard_page.dart` | 决策明细 actions 增加「已按此单成交」，带入 `DecisionSummary` |
| app | `src/pages/data_page.dart` | 流水区「记一笔」；列表加「来源」列与筛选；删除手工记录（二次确认 + 重算） |
| app | `src/app_controller.dart` | `addManualTrade(...)`：落库 → 失效 → 重算 → 顶部提示；`deleteManualTrade(id)` 同链路 |

## 4. 数据流

```
决策台「已按此单成交」 ─┐
                       ├→ ManualTradeDialog（校验 + 语义查重）
数据管理「记一笔」 ─────┘        │
                                ├─ 命中重复 → 确认「仍要新增」/ 取消
                                ↓
        AppController.addManualTrade → ImportService.addManualTrade
                                       ├ fact_trades（dedupKey=manual-…）
                                       ├ dim_accounts / dim_instruments 补齐
                                       └ import_batches(kind='manual')
                                ↓
        tracking.invalidateLedgerAndCalc() → runCalc(增量) → revision++
                                ↓
                        顶部提示「已记账并重算 …」
```

## 5. 风险与约束

1. **这是第一次写核心表**：所有写入必须在一个事务里完成（流水 + 批次 + 维度），失败整体回滚。
2. **不新增表、不改字段**：`fact_trades` / `import_batches` 现有字段够用（`sourceRow` 手工记录留空）。
3. **不碰计算口径**：`amount` 的符号规则必须与 `calc_pipeline._toFlow` 的假设一致，用「同一笔数据手工记 vs Excel 导」的对照测试锁死。
4. **误记账的代价**：历史复盘会变。因此删除必须二次确认并说明影响，且 `import_batches` 留痕。
5. **性能**：语义查重只按 `date + code` 建查询，Data 量级（< 5,000 行/年）下可全内存比较；不引入新索引。

## 6. 打开问题

1. 「已按此单成交」是否要在当天决策里标记「已执行」，让决策台显示「今日已成交 1 笔」？——倾向：是，但作为下一轮（需要 `fact_decision_daily` 与流水的关联键，属于新字段）。
2. 是否允许把「股息 / 红利税」也做成一键入口？——倾向：表单支持，但不做专用按钮（频率低）。
3. 手工记录是否要参与「导入批次」列表展示？——倾向：参与，但用不同图标，避免用户误以为导入了文件。
