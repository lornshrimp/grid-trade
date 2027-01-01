# v0.9.1 健康度深化（health-deepening）— 设计（design）

> 输入：`requirements.md`、`docs/12` 第 5.4 / 6 / 7 节、`docs/07` 第 17 节、`packages/data/lib/src/portfolio/portfolio_queries.dart`（v0.9 现状）、`packages/data/lib/src/calc/instrument_catalog.dart`、`app/lib/src/pages/portfolio_page.dart`、`app/lib/src/widgets/index_link_dialog.dart`。
> 原则：不改表结构（schemaVersion 仍 3）；不新增依赖；数据层不认识页号（沿用 `PortfolioTarget` 跳转语义）；统计只读、批量保存只走既有 `updateIndexLink` 语义。

## 1. 口径自检（需求 1）

### 1.1 公式与来源

| 量 | 公式 | 来源 |
|---|---|---|
| A1 累计总收益 | `MV = Σ balance(最新持仓日, holding_qty>0)`；`Σ amount(全部流水)`；`A1 = MV + Σamount` | 复用 `PortfolioSnapshot.marketValue` / `cumulativeTotalPnl` |
| A2 已实现+分红（显示口径） | `投入成本 + Σamount`（= `A1 − 浮动盈亏`） | `PortfolioSnapshot.investCost` + `Σamount` |
| B1 清仓/售出周期收益 | `Σ sell_profit`（`fact_position_daily`，仅 `sell_profit IS NOT NULL AND ABS(sell_profit) > 1e-9` 的行；跨账户跨日期，含已清仓标的） | `fact_position_daily.sell_profit` |
| B2 股息净额 | `Σ amount`（`fact_trades.trade_class IN ('cashDividend','dividendTax')`） | `fact_trades` |
| B 已实现路径 | `B = B1 + B2` | — |
| 差额 | `diff = A2 − B` | — |

> 背景事实（`docs/12` 第 6 节）：`fact_position_daily.sell_profit` 只在售出/清仓事件日有值（最新日汇总为 0），语义与 PBIX「区间售出收益 / 已变现总收益」相近；B1 是账本路径、独立于恒等式 A。差额可能来自：清仓后成本重置、送转/拆分、历史迁移前清仓周期、红利税单独行等——**自检只呈现不自动改数**，显示口径仍为 A。

### 1.2 模型与 API（`packages/data/lib/src/portfolio/pnl_audit.dart`，新文件，`data.dart` 导出）

```dart
enum PnlAuditConclusion { consistent, differs, insufficient }

class PnlAudit {
  final double? totalPnlIdentity;   // A1 累计总收益
  final double? realizedIdentity;   // A2 已实现+分红（显示口径）
  final double sellProfitSum;       // B1 Σ sell_profit
  final int sellProfitRows;         // 非零 sell_profit 行数
  final String? sellProfitFirstDate;
  final String? sellProfitLastDate;
  final double dividendNet;         // B2 股息净额
  final double? realizedLedger;     // B = B1 + B2
  final double? diff;               // A2 − B
  final PnlAuditConclusion conclusion; // |diff| ≤ 1 → consistent；有缺项 → insufficient；否则 differs
  final List<String> reasons;       // 命中的差异事实（只列事实，不猜）
  final String asOf;
}
```

- 入口：`PortfolioQueries.pnlAudit({String? asOf})`；`load()` 不强制带上（组合页首屏不变慢），弹窗打开时单独调用；`realizedCounts` 结果缓存在 `_PortfolioBase` 不跨调用。
- 原因清单规则（按数据事实判定，最多 4 条）：`dividendNet.abs() > 0.01` → 记「含股息/红利税净额 ¥x」；`sellProfitRows == 0` → 记「账本没有非零售出收益记录」；`sellProfitFirstDate` 晚于最早流水日 → 记「清仓收益记录从 yyyy-mm-dd 起，早于此的清仓周期未覆盖」；`diff.abs() > 1` 且以上均未命中 → 记「差额 ¥x 可能来自送转/拆分或成本重置口径」。
- 现有 `PortfolioSnapshot` 的 `realizedPlusDividend` 逻辑不动，只是 UI 标注改掉。

### 1.3 界面（`app/lib/src/pages/portfolio_page.dart`）

- KPI「已实现 + 分红」卡 tooltip 改为「= 投入成本 + Σ发生金额（现金流恒等式）；点开『口径自检』看与账本清仓收益的交叉核对」；卡片上或 KPI 区右上加 `TextButton`「口径自检」→ `showDialog` 展示：
  - 标题：口径自检（as of 日期）
  - 两列表：显示口径（现金流恒等式 A） / 账本路径（B）逐项数值；差额行加粗着色（一致绿 / 有差额橙 / 数据不足灰）
  - 结论文案：`consistent`「两条路径差额 ≤ ¥1，口径一致」；`differs`「两条路径相差 ¥x，原因见下」；`insufficient`「数据不足，无法交叉核对」
  - 底部灰字「只展示不自改数；组合页显示口径始终为现金流恒等式」。
- `PortfolioTarget` 不新增成员（弹窗是页内对话框，不是跳转）。

### 1.4 审计脚本（`packages/data/tool/audit_pnl.dart`）

- 用法：`dart run tool/audit_pnl.dart <db_path> [<key_hex_path>]`（缺省读环境 `GRID_TRADE_DB`）；以只读方式打开（`openAppDatabase(..., readOnly)` 若现成可用，否则拷副本到临时目录再开、跑完删除）。
- 输出：A1 / A2 / B1（行数与起止日）/ B2 / B / diff / conclusion / reasons 的纯文本表；不写库、不打印账户名等个人信息。

## 2. 指数关联批量补齐（需求 2）

### 2.1 建议算法（纯本地字符串匹配）

- 输入：`List<InstrumentLinkView> links`、`List<IndexCandidate> candidates`（`indexCandidates()` 已有：`dim_indices` ∪ 指数型标的，含 `valuationName`）。
- 归一化 `norm(s)`：去空格、去全角括号内容`（…）`与半角`(…)`、大写、去后缀「ETF/联接/LOF/指数/基金」。
- 匹配顺序（取第一条命中）：
  1. `high`：候选名与标的名互为子串（长度 ≥ 2 汉字，如「沪深300ETF」∋「沪深300」），或候选 `valuationName` 与标的名去后缀后完全相等；
  2. `medium`：归一化后互含，或 `norm(candidate.name)` 的非空主干与 `norm(instrument.name)` 有 ≥ 3 字符公共前缀且前者长度 ≥ 4；或候选代码数字串出现在标的名中；
  3. `low`：全部候选与标的名的最长公共子串 ≥ 2 汉字；只给唯一最高分候选；
  4. 否则 `none`（无候选）。
- `reason` 模板：`名称含「沪深300」→ 000300 沪深300`、`去掉 ETF 后缀后与指数名一致`、`代码 510300 命中「沪深300」字样`、`模糊相似（公共片段「医药」）`。
- 输出排序：`isHeld` 优先 → 已绑定但 `byNameOnly` / 未绑定 → 置信度 high>medium>low>none → 市值/数量降序 → 代码。
- 已在建议里带 `indexCode`（若 `effectiveIndexCode` 已有且非 `byNameOnly`，则 `candidate` 是该指数自身，`confidence=high` 理由「已绑定」——界面默认不勾选已绑定项）。

### 2.2 数据服务（`packages/data/lib/src/calc/instrument_catalog.dart` 追加）

```dart
enum IndexLinkConfidence { high, medium, low, none }

class IndexLinkSuggestion {
  final String code; final String? name; final String? investType;
  final bool isHeld; final double heldQty; final double? heldWeight;
  final String? indexCode; final String? indexName; final double? refRatio;
  final bool byNameOnly;
  final IndexCandidate? candidate; final IndexLinkConfidence confidence; final String reason;
}

class IndexLinkBatchEdit { final String code; final String? indexCode; final double? refRatio; }

class IndexLinkBatchResult {
  final int changed; final int skipped; final int cleared;
  final Set<String> indexCodes; final bool needsIndexSync;
}
```

- `InstrumentCatalogService.suggestIndexLinks()`：
  - `links = await instrumentLinks()`；
  - `heldWeight`：查 `fact_position_daily` 最新日按代码 `Σbalance(holding_qty>0)` ÷ 合计（库空或查询失败忽略权重，置 null）；
  - 匹配函数 `suggestLinkFor(name, candidates)` 提成 `@visibleForTesting` 顶层纯函数，便于单测。
- `InstrumentCatalogService.batchUpdateIndexLinks(List<IndexLinkBatchEdit> edits)`：
  - `edits` 为空直接返回全 0；
  - 单事务：对每条读当前 `dim_instruments` 行，若 `indexCode`（大写去空白）与 `refRatio` 与现值相同则 `skipped++`；否则复用现有单条保存逻辑抽出的私有核心 `_applyLinkRow(...)`（补 `dim_indices`、写 `index_code`/`index_name`/`ref_ratio`、记录 `indexChanged`/`needsIndexSync`）；
  - 有任何变更时：事务后清一次 L4–L6 物化与水位（复用 `TrackingService.invalidateCalc()` 的同一 SQL，不经 `TrackingService` 实例以免循环）、`recalc_queue` 入队一次；`indexChanged` 的指数收集进 `indexCodes`，`needsIndexSync = indexCodes.isNotEmpty`。
  - 注意：`updateIndexLink` 改为委托 `_applyLinkRow`，行为与现有测试（`instrument_catalog` 相关用例）保持一致。

### 2.3 界面（`app/lib/src/widgets/index_link_batch_dialog.dart`，新文件）

- `showDialog` 弹窗（`Dialog` + 宽 720 / 高 640，`Flexible` 内的 `ListView.builder`）：
  - 顶部：说明「按名称推荐对应指数，只在本机匹配，不联网」+ 开关「只显示未绑定」+ 按钮「全选高置信建议」「清空勾选」；
  - 行：`Checkbox` + 代码 名称（持仓标记「持仓」）+ 当前绑定摘要（未绑定 / 仅按名称 / 已绑定 xxx）+ `DropdownButton`（候选列表 + 「不绑定」）+ 置信度 Chip（高/中/低/无，含 `reason` tooltip）+ 参考比例 `TextField`（有界宽 `SizedBox(width: 96)`，可空，0–100 数字校验）；
  - 底部：`取消` / `保存并重算（计算 N 只）`；保存时把勾选行组成 `List<IndexLinkBatchEdit>` 调 `AppController.batchIndexLinks(edits)`；成功后 `Navigator.pop` 并 `ScaffoldMessenger` 显示返回消息。
- `AppController.batchIndexLinks(edits)`：`_run('批量保存指数关联并重算…', ...)`：调 `catalog.batchUpdateIndexLinks`；`changed == 0` 直接返回「未变化」；否则 `needsIndexSync ? await _runJob('syncAndCalc') : await _runJob('calc')`，返回「已更新 N 只（清除 M 只），跳过 K 只；已失效 L4–L6 并重算：…」。
- 入口：
  - `portfolio_page.dart` `_handleTarget`：`PortfolioTarget.indexLink` 且当前有未绑定持仓 → 打开 `IndexLinkBatchDialog`；否则仍打开现有单条 `IndexLinkDialog`（保持原行为与测试）。
  - `data_page.dart`「③ 对应指数 / 参考比例」行旁加「批量补齐」按钮 → 打开同一弹窗。
  - 健康度建议动作文案在 `_suggestions` 里对 `indexCoverage` 改为「指数关联 X/Y 只未绑定，去批量补齐指数与参考比例」。

## 3. 估值分位健康项（需求 3）

- `PortfolioRules` 追加：`valuationGood = 0.5`、`valuationWatch = 0.3`（`fromJson` 同名键覆盖；`toJson` 同步）。
- 数据加载（`_PortfolioBase` 追加 `Map<String, double> valuations`：key = `index_name`，value = 最新 `undervalue_ratio`）：
  - SQL：对 `fact_valuations` 取每个 `index_name` 的最新 `date` 行；`undervalue_ratio` 为空时按 `computeUndervalueRatio(pePbPct, roe, prosperity)`（`core_calc.thresholds`，已接入管线兜底）合成；两者皆空则不计入；
  - 对齐方式：持仓 `HoldingRow.indexName` 直接匹配 `fact_valuations.index_name`（`dim_indices.valuation_name` 与 `index_name` 的映射已在管线里处理；若两侧名称不同，再经 `dim_indices` 的 `name→valuation_name` 兜底）。
- 检查项（插在 `indexCoverage` 之后、`actionSignal` 之前，key `valuation`，标题「估值分位」）：
  - 分母 = 全部持仓只数；`linked = indexName 非空`；`valued = linked 且有估值`；加权均值 `Σ(V_i × MV_i) / Σ MV_i`（仅 valued 持仓）。
  - `valued == 0` → `missing`，`valueText = '已绑定 $linked 只，其中 0 只有估值记录'`，`detail` 提示去数据管理录入估值 / 绑定指数；
  - 否则 `level = V ≥ good ? good : (V ≥ watch ? watch : alert)`；`valueText = 'V ${V.toStringAsFixed(2)}（$valued/$holdingsCount 只有估值）'`；`ruleText = '加权 V ≥ 0.50 良好（低估） · ≥ 0.30 留意（合理） · < 0.30 预警（偏高）'`（用 rules 实际值格式化）；`target = PortfolioTarget.dataPage`。
  - `PortfolioTarget` 复用 `dataPage`（估值录入在数据管理页），不新增枚举成员。
- 建议动作：`_suggestions` 的 `switch` 增 `'valuation' => '估值加权 V=x.xx 偏高（Y/Z 只有估值），去核对或补录估值'`；因 `_suggestions` 已按 level rank 排序并取前 3，无需额外优先级逻辑。
- 概览计数 `summary` 保持现有逻辑（`indexCoverage` 仍为 alert 时可能占前位；`valuation` 为 missing 不计入问题）。

## 4. 测试计划

| 层 | 文件 | 用例 |
|---|---|---|
| data | `test/pnl_audit_test.dart`（新） | 恒等式与账本一致（`consistent`）；含股息/无 sell_profit（`differs` + 原因）；空库（`insufficient`）；合成 `undervalue_ratio` 为空但 PE/ROE 有值时按公式补齐 |
| data | `test/index_link_batch_test.dart`（新） | `suggestLinkFor` high/medium/low/none + 归一化去后缀与括号；`suggestIndexLinks` 排序（持仓/未绑定优先）；`batchUpdateIndexLinks`：空 edits、未变化 skipped、批量变更后 L4–L6 物化清空、`needsIndexSync` 为真且 `indexCodes` 含新指数 |
| data | `test/portfolio_queries_test.dart`（追加） | 健康度第 9 项：良好/留意/预警/missing（未绑定、绑定无估值）/阈值覆盖；`suggestions` 含 valuation 文案 |
| app | `test/portfolio_health_test.dart`（新）或并入 `portfolio_page_test.dart` | 口径自检弹窗渲染 A/B/结论；批量弹窗渲染、全选高置信、保存调用 `batchIndexLinks`（用假 controller 或真实内存库）；indexLink 目标在有未绑定持仓时进批量弹窗 |
| app | 现有 `index_link_dialog` / `data_page` 相关测试 | 不回归 |

## 5. 风险与边界

- `sell_profit` 历史语义未经 PBIX 实际值验证：本 spec 只做「两条路径并列展示 + 原因说明」，不承诺把 B 作为显示口径；若本地库长期 `differs`，后续（v0.10 候选）再决定是否改口径。
- 批量绑定一次可能涉及数十只指数 → 首次同步行情耗时；保存后走后台 `syncAndCalc`（已有隔离 isolate 与进度），界面显示忙碌态即可，不阻塞 UI。
- 名称匹配是启发式：默认只「全选高置信」，medium/low 需用户自己勾；弹窗明示「推荐仅供参考，可逐行改选」。
- `updateIndexLink` 重构为共用 `_applyLinkRow` 时必须保持现有单条行为（单测 + 现有 dialog 测试回归）。
- 估值分位分母用全部持仓（与 `indexCoverage` 同口径），避免「只对已绑定持仓算比例得出 100% 良好」的假绿。

## 6. 文档同步点

- `docs/07` 新增「## 18. v0.9.1 健康度深化」：口径自检弹窗、批量弹窗、估值健康项、审计脚本输出摘要、验证数字。
- `docs/12` 第 6 节表格「后续」列与第 7 节 v0.9.1 行标为已交付并注明由 `v0.9.1-health-deepening` 落地。
- `README.md`（进度表加 v0.9.1 行、spec 清单加 0/10→交付数、下一步改）、`CHANGELOG.md`、`AGENTS.md` 下一步、`docs/README.md` 索引（新增 `docs/decision-log.md`）。
