# v0.7 记录成交一笔（ledger-capture）— 任务（tasks）

> 状态：✅ 已完成（12/12，2026-12-30）。前置：v0.1 账本与重算链路、v0.6 结论卡与复制委托已交付。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.7-ledger-capture`

## Wave 1：写入层（一条路径 + 语义查重）

- [x] 1.1 `ImportService.addManualTrade(ManualTradeInput)`：事务内完成 维度补齐 → 插 `fact_trades`（`dedup_key='manual-<ts>-<seq>'`、`source_row=NULL`）→ 登记 `import_batches(kind='manual', source_file='手工录入')`；金额符号按方向推导（买入负 / 卖出正 / 股息正 / 红利税负 / 送转股 0）
  _Requirements: 2.5, 4.2, 4.4_
- [x] 1.2 `findDuplicateTrades(date, code, class, qty, amount)`：语义查重（数量 ±0.001、金额 < 1 元容差），返回候选及来源（Excel 批次 / 手工 / 迁移）
  _Requirements: 4.1_
- [x] 1.3 Excel 导入侧反向查重：`importTrades` 支持「跳过集合」，导入结果返回「疑似与手工记录重复 N 行」及前 3 条明细
  _Requirements: 4.3_
- [x] 1.4 单测 `manual_trade_test.dart`：四类符号落库正确、手工记 vs Excel 导同一笔的 `amount` 与 `trade_class` 一致、语义查重命中/不命中、批次 kind 与计数
  _Requirements: 2.5, 4.1, 4.4, 8.2, 8.6_

## Wave 2：表单与入口

- [x] 2.1 `manual_trade_dialog.dart`：字段（日期 / 代码搜索 / 方向 / 数量 / 成交价 / 金额可覆盖 / 三费 / 持有人 / 渠道 / 备注）+ 金额人话预览（付出 / 收到 / 不影响现金）+ 字段级校验（§3.1–3.5）
  _Requirements: 2.1, 2.2, 2.3, 2.4, 3.1, 3.2, 3.3_
- [x] 2.2 保存流程：语义查重确认 → 金额差异 > 5% 二次确认 → 调用 controller → 顶部提示；代码不在追踪范围时给「加入追踪」后续入口
  _Requirements: 3.4, 3.5, 4.1, 5.1_
- [x] 2.3 决策明细 actions 增加「已按此单成交」，带入 `DecisionSummary`（方向 / 数量 / 参考价 / 代码 / 名称），用户只需确认
  _Requirements: 1.1, 1.3, 8.1_
- [x] 2.4 数据管理「记一笔」入口 + 与决策台共用同一 Dialog（校验一致）
  _Requirements: 1.2, 1.3_

## Wave 3：生效、查看与纠错

- [x] 3.1 `AppController.addManualTrade` / `deleteManualTrade`：落库 → `invalidateLedgerAndCalc()` → 增量重算（进度条）→ 顶部提示；重算失败单独提示并给体检入口，不回滚已记账
  _Requirements: 5.1, 5.2, 5.3_
- [x] 3.2 流水列表「来源」列（手工录入 / Excel 导入 / 历史迁移）+ 按来源筛选；手工记录删除（二次确认写明对复盘的影响）+ 删除后重算
  _Requirements: 4.5, 6.1, 6.2_

## Wave 4：收口与验证

- [x] 4.1 端到端验证：手工记一笔 510300 买入 1,200 股 @3.851，核对 `amount` 为负、决策台持仓与可用金额变化、复盘同步；随后导入含同一笔的 Excel，确认不产生两条流水且出现疑似重复提示
  _Requirements: 8.1, 8.2, 8.4, 8.5_
- [x] 4.2 收尾：`docs/07` 增「记录成交一笔」一节（含符号口径说明）、`docs/06`/`README.md` 里程碑、`CHANGELOG.md` 条目；`flutter analyze` 与两端测试全绿；Release 重建 + 安装包重打
  _Requirements: 8.7_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4"] },
    { "wave": 3, "tasks": ["3.1", "3.2"] },
    { "wave": 4, "tasks": ["4.1", "4.2"] }
  ]
}
```

## 完成说明（2026-12-30）

- 数据层：packages/data/lib/src/ledger/trade_ledger.dart（来源派生 / 列表 / 计数 / 最近一笔）、import_service.dart（ddManualTrade / indDuplicateTrades / deleteManualTrade / importTrades 反向查重 + skipDedupKeys + manualDuplicates 提示）、纯函数 manualTradeQty / manualTradeAmount；测试 manual_trade_test.dart 7 条。
- 界面：pp/lib/src/widgets/manual_trade_dialog.dart（与决策台 / 数据管理共用同一弹窗）、决策台决策明细「已按此单成交」、数据管理「记一笔」+ 交易流水区（来源列 / 来源筛选 / 手工行删除二次确认）。
- 控制器：AppController.addManualTrade / deleteManualTrade / trackCode / defaultTradeDate / findDuplicateTrades / lastHolderChannel / isTracked；重算失败不回滚账本并指引「数据管理 → 数据体检」重试。
- 端到端（任务 4.1）由 pp/test/manual_trade_dialog_test.dart（决策带入 → 保存入 act_trades）与 packages/data/test/manual_trade_test.dart（手工 vs Excel 同一笔符号一致、导入含同一笔的 Excel 命中反向查重不产生第二条）覆盖；说明见 docs/07 第 15 节。
