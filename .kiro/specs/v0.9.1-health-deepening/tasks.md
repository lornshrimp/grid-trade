# v0.9.1 健康度深化（health-deepening）— 任务（tasks）

> 状态：已完成（10/10，Wave 1–3 全部交付，2026-12-30）。前置：`v0.9-portfolio-cockpit`（已交付 14/14）。
> 总纲：`docs/12-产品规划v2-投资组合看板与网格闭环.md`；设计见同目录 `design.md`；范围取舍见 `docs/decision-log.md` DEC-001 / DEC-002 / DEC-003。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.9.1-health-deepening`

## Wave 1：累计总收益口径自检（需求 1）

- [x] 1.1 新增 `packages/data/lib/src/portfolio/pnl_audit.dart`（`PnlAudit` / `PnlAuditConclusion` + `PortfolioQueries.pnlAudit()`：A 现金流恒等式 / B 账本 `sell_profit` + 股息净额 / 差额 / 原因清单），从 `data.dart` 导出
  _Requirements: 1.1, 1.2, 1.4_
- [x] 1.2 单测 `packages/data/test/pnl_audit_test.dart`：买入→部分卖出→清仓→股息→红利税→再买入；断言 A/B/diff 与 `consistent` / `differs` / `insufficient` 三态及原因文案
  _Requirements: 1.2, 1.6_
- [x] 1.3 只读审计脚本 `packages/data/tool/audit_pnl.dart`：对指定库（`GRID_TRADE_DB` 或只读副本）输出 A1 / A2 / B1（非零行数与起止日）/ B2 / B / diff / conclusion / reasons；不写库、不打印个人信息
  _Requirements: 1.5_
- [x] 1.4 组合页「已实现 + 分红」去掉「口径待与 PBIX 对拍」标注，新增「口径自检」入口与弹窗（A/B 两列、差额、结论、原因清单、口径声明），并补 widget 测试
  _Requirements: 1.3, 1.4_

## Wave 2：指数关联批量补齐（需求 2）

- [x] 2.1 `InstrumentCatalogService` 新增 `IndexLinkSuggestion` / `IndexLinkConfidence` 与 `suggestIndexLinks()`（纯本地字符串匹配：high / medium / low / none + `reason` 中文依据 + 持仓与未绑定优先排序）；匹配函数提成可测纯函数
  _Requirements: 2.1, 2.2_
- [x] 2.2 `InstrumentCatalogService.batchUpdateIndexLinks(edits)`：单事务复用 `updateIndexLink` 核心（抽出 `_applyLinkRow`，单条行为不变），整批只清一次 L4–L6、入队一次，返回 `{changed, skipped, cleared, indexCodes, needsIndexSync}`；补 `index_link_batch_test.dart`
  _Requirements: 2.3, 2.6_
- [x] 2.3 界面 `IndexLinkBatchDialog`（未绑定筛选、持仓标记、候选下拉、置信度 Chip + 依据、参考比例输入、全选高置信 / 清空勾选、保存并重算）+ `AppController.batchIndexLinks(edits)`；接入组合页 `indexLink` 目标（有未绑定持仓时进批量弹窗）与数据管理页「批量补齐」按钮；补 widget 测试
  _Requirements: 2.4, 2.5, 2.6_

## Wave 3：估值分位健康项与收尾（需求 3、4）

- [x] 3.1 `PortfolioRules` 追加 `valuationGood` / `valuationWatch`（默认 0.5 / 0.3，`app_meta` 覆盖）；`_PortfolioBase` 加载各指数最新估值（`undervalue_ratio` 空时按 `computeUndervalueRatio` 合成）；`_health` 新增第 9 项 `valuation`（良好 / 留意 / 预警 / 待补数据，加权 V，分母为全部持仓）；`_suggestions` 增 valuation 文案
  _Requirements: 3.1, 3.2, 3.3, 3.4_
- [x] 3.2 单测：`portfolio_queries_test.dart` 追加估值健康项三档 + missing（未绑定 / 绑定无估值）+ 阈值覆盖；组合页 widget 测试确认第 9 行渲染与建议动作
  _Requirements: 3.5, 4.2_
- [x] 3.3 文档收尾：`docs/07` 新增第 18 节（含审计脚本本地库输出脱敏数字）、`docs/12` 第 6/7 节状态、`README.md` 进度与 spec 清单、`CHANGELOG.md`、`AGENTS.md` 下一步、`docs/README.md` 索引
  _Requirements: 1.5, 4.3_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3"] },
    { "wave": 3, "tasks": ["3.1", "3.2", "3.3"] }
  ]
}
```
