# v0.6 列映射向导（import-mapping）— 设计（design）

> 状态：**已立项（2026-12-27）**；对应 `requirements.md` 与 `tasks.md`

## 1. 为什么现在做

v0.5 把「照着模板填的人」放进来了：别名、表名扫描、模板下载、文件选择器。但真实用户手上是**券商导出的表**——`成交日期`、`发生金额`、`买卖标志`、前两行是账户标题——现在的解析器认不出时就只剩「缺列，请改文件」，等于把活推回给最不会改表的人。

判定这一条值得单独做，是因为它**不只是界面**：券商导出与本项目假设有三处符号/方向差异，现在的代码是「默默按自己的假设解释」，导进去不报错但算错。向导是唯一能把这三处显式化的地方。

## 2. 关键设计取舍

### 2.1 把「列对应」变成数据，而不是再加一堆别名

- 新增 `TradeMapping`（纯数据 + JSON）：`sheetName`、`headerRowIndex`、`columns: Map<TradeField, String?>`、`directionSource`、`amountConvention`、`label`。
- 解析器改为：映射决定「哪一列是什么」，`ExcelImporters` 只负责「按映射把一行读成 `TradeDraft`」。
- 现有 `parseTrades()` 保留为薄封装：自动识别工作表 → `suggestMapping(headers)` → 走**同一条**行解析路径。这是为了避免「向导导入对、模板导入错」这类分叉——行解析只能有一份实现。

### 2.2 三处静默错误必须显式化

| 坑 | 现状假设 | 券商常见实际 | 处理 |
| --- | --- | --- | --- |
| 数量符号 | 买入正 / 卖出负 | 数量恒为正，方向另列 | 按方向补符号，预览提示已补 |
| 金额符号 | 资金视角（买入为负），`calc_pipeline._toFlow` 依赖此假设 | 部分导出为交易视角（买入为正） | 口径二选一，导入时统一翻转买卖行 |
| 金额/数量列错位 | 无任何校验 | 列名相似（成交金额 / 成交净值） | `数量 × 价格 ≈ |金额|` 抽样体检，只提示 |

只做「能导入」而不做这三点的向导，会在用户不知情时把账算错——比导不进去更糟。

### 2.3 映射存 `app_meta`，不新建表

- 键 `import.trade_mapping.<fingerprint>`，值 JSON（含 `label`、`last_used_at`）。
- 上限 5 套（自用只有 1–2 种导出），写入时按 `last_used_at` 清理最旧；**不动 `tables.dart`**，不需要 schema 迁移。
- 指纹 = 归一化表头（去 BOM / 空格 / 全角括号、小写）列表的 `fnv1a64Hex`。选哈希而非明文列名，是因为键要能当 `app_meta.key` 用，且列名可能很长。

### 2.4 界面用独立页，不用对话框

13 个字段 + 预览表格，对话框会被挤成滚动条地狱。做 `ImportMappingPage`：自绘三步条（不用 `Stepper`，它在本项目 `Material3` 下的密度不可控），内容区按步骤替换。移动端（v0.3）天然是全屏页，结构不用改。

## 3. 模块改动

| 层 | 文件 | 改动 |
| --- | --- | --- |
| data | `src/importers/trade_mapping.dart`（新） | `TradeField`（13 项 + 中文名 + 必需标记）、`DirectionSource`、`AmountConvention`、`TradeMapping`、`suggestMapping()`、`fingerprintOf()`、`toJson/fromJson` |
| data | `src/importers/excel_importers.dart` | 抽出 `parseTradeRow(row, header, opts)`；新增 `parseTradesMapped(bytes, mapping)`；`parseTrades()` 改为「自动识别 + 默认映射 + 同一路径」 |
| data | `src/importers/mapping_store.dart`（新） | `TradeMappingStore(db)`：`load` / `save` / `list` / `delete`，读写 `app_meta`，上限淘汰 |
| data | `src/import_service.dart` | 写入逻辑不变；`importTrades` 增加可选 `note`，写进 `import_batches.message` |
| app | `src/pages/import_mapping_page.dart`（新） | 三步向导；口径样例；预览表；记住映射 |
| app | `src/pages/data_page.dart` | 导入区加入口；识别失败块加「手动指定列对应」；命中记忆时提示可改 |
| app | `src/app_controller.dart` | `previewTradeImport(path, mapping)`、`importTradesWithMapping(path, mapping, {remember})`，复用 `_run()` 忙碌态 |

## 4. 数据流

```
选文件 → XlsxWorkbook.decode(bytes)
       → 列出工作表（名 + 行数）与前 20 行（供表头行定位）
       → 用户选表 + 表头行 → headers[]
       → fingerprintOf(headers)
           命中 app_meta → 直接 parseTradesMapped → 预览 → 确认
           未命中        → suggestMapping(headers) 预填 → 用户调整 → parseTradesMapped（内存）
       → 预览（行数 / 跳过原因 / 前 10 行 / 口径三样例 / 一致性体检）
       → 确认 → ImportService.importTrades(drafts, note: '工作表 X · 表头第 N 行')
              → invalidateLedgerAndCalc() → 品种信息补全
       → remember ? mappingStore.save(mapping) : skip
```

## 5. 风险与约束

1. **不得有第二条写库路径**：幂等去重、批次登记、维度补齐、失效重算这四件事都在 `ImportService.importTrades` 里，向导只能调用它。
2. **口径翻转只发生在导入边界**：不在 `ImportService` 或 `calc_pipeline` 里加「智能猜测」，否则同一份数据不同入口会得到不同结果。
3. **不改表结构**：`app_meta` 已有 key/value，`import_batches.message` 已存在。
4. **不碰计算**：`core_calc` 一行不改；回归口径是「同数据两种口径导入 → 决策一致」。
5. **性能**：现有 `XlsxWorkbook` 是 DOM 解析，20,000 行以内同步解析可接受；超出给提示，本轮不做流式。
6. **误映射的代价**：映射错误会写进真实的 `fact_trades`。因此预览必须能看清「前 10 行解析结果」，且导入结果要留下本次映射的说明，便于事后定位与重导。

## 6. 打开问题

1. 映射向导要不要也放进首启向导？——倾向不：首启已有三个入口，向导是「失败之后的路」，放进去反而增加首启噪声。
2. 允许一列映射到多个字段吗（如「成交金额」同时当金额与手续费）？——倾向禁止，重复只给黄色提示不阻断。
3. 是否提供全局默认口径（用户只设一次）？——倾向：口径随映射存（不同券商不同），不设全局默认，避免「换个文件沿用错口径」。
