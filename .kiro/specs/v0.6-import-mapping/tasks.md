# v0.6 列映射向导（import-mapping）— 任务（tasks）

> 状态：✅ 已完成（14/14，2026-12-30）。前置：v0.5 已完成（别名、模板、文件选择器）。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.6-import-mapping`

## Wave 1：数据层（映射模型 + 单点行解析）

- [x] 1.1 新增 `trade_mapping.dart`：`TradeField`（13 项 + 中文名 + 是否必需）、`DirectionSource`、`AmountConvention`、`TradeMapping`（`sheetName` / `headerRowIndex` / `columns` / `directionSource` / `amountConvention` / `label`）、`toJson` / `fromJson`、`fingerprintOf(List<String> headers)`
  _Requirements: 3.1, 4.1, 4.3, 6.1_
- [x] 1.2 `suggestMapping(headers)`：复用 `dateAliases` / `codeAliases` / … 预选，返回字段 → 列名 + 每字段「是否自动匹配」
  _Requirements: 3.4_
- [x] 1.3 `ExcelImporters` 重构：抽出单行解析 `parseTradeRow`，新增 `parseTradesMapped(bytes, mapping)`（表头行偏移、方向来源、数量补符号、金额口径翻转），`parseTrades()` 改为「自动识别 + 默认映射」薄封装，原有行为不变
  _Requirements: 3.3, 4.1, 4.2, 4.3, 5.3_
- [x] 1.4 单测 `trade_mapping_test.dart`：指纹稳定（同表头同值、换列序不同值）、别名预选、表头行偏移、数量补符号、金额口径翻转（买卖翻转、股息/红利税不翻转）、缺必需字段报错
  _Requirements: 3.3, 3.4, 4.1, 4.2, 4.3_

## Wave 2：映射记忆

- [x] 2.1 新增 `mapping_store.dart`：`load` / `save` / `list` / `delete`，键 `import.trade_mapping.<fingerprint>`，值含 `label` 与 `last_used_at`，写入时按 `last_used_at` 保留最近 5 套
  _Requirements: 6.2, 6.4_
- [x] 2.2 单测 `mapping_store_test.dart`：存取往返、指纹不同互不影响、第 6 套淘汰最旧、删除只删记忆不动数据
  _Requirements: 6.4, 6.5_

## Wave 3：界面与接入

- [x] 3.1 新增 `import_mapping_page.dart`：第 1 步工作表下拉（带行数）+ 表头行输入 + 前 5 行只读预览；第 2 步 13 个字段下拉 + 方向来源 + 金额口径 + 三行口径样例；第 3 步汇总与预览表 + 「记住这套对应」+ 确认导入
  _Requirements: 2.1, 2.2, 2.3, 3.1, 3.2, 4.4, 5.1, 5.2, 6.2_
- [x] 3.2 选择状态与校验：必需字段缺失时禁用「确认导入」并写明原因；重复映射黄色提示；表头行越界、空表就地提示
  _Requirements: 3.2, 3.3, 7.2, 7.4_
- [x] 3.3 `data_page.dart` 接入：导入区新增「我的表列名不一样…（自定义对应）」；自动识别失败块追加「手动指定列对应」按钮；命中已存映射时提示「已套用上次的列对应（如需修改点这里）」
  _Requirements: 1.1, 1.2, 6.3_
- [x] 3.4 `app_controller.dart` 新增预览与导入方法（复用 `_run()` 忙碌态与顶部提示，成功后 `invalidateLedgerAndCalc()` + 品种补全），结果带「本次使用映射：文件 · 工作表 · 表头第 N 行」并写入批次说明
  _Requirements: 5.3, 5.4_

## Wave 4：收口与验证

- [x] 4.1 失败文案收口五类：非 xlsx、空表、解析异常、表头行可疑、体量过大；统一走顶部提示或就地错误块，不出现英文异常与堆栈
  _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5_
- [x] 4.2 「管理已保存的对应关系」：列表（标签 / 列数 / 最后使用）+ 删除单条
  _Requirements: 6.5_
- [x] 4.3 端到端验证：两份模拟券商文件（资金视角 / 交易视角，列名均非模板）分别导入，记录入库行数与符号；同一份数据两种口径导入后决策结果一致
  _Requirements: 9.1, 9.2, 9.6_
- [x] 4.4 收尾：`docs/07` 增「列映射向导」一节、`docs/README.md` 与 `README.md` 里程碑、`CHANGELOG.md` 条目；`flutter analyze` 与 `packages/data` / `app` 测试全绿；Release 重建 + 安装包重打
  _Requirements: 9.7_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4"] },
    { "wave": 2, "tasks": ["2.1", "2.2"] },
    { "wave": 3, "tasks": ["3.1", "3.2", "3.3", "3.4"] },
    { "wave": 4, "tasks": ["4.1", "4.2", "4.3", "4.4"] }
  ]
}
```

## 完成说明（2026-12-30）

- 数据层：	rade_mapping.dart（13 字段 / 方向来源 / 金额口径 / 校验 / JSON / 指纹 / suggestMapping）、mapping_store.dart（pp_meta 键 import.trade_mapping.<指纹>，保留最近 5 套）、xcel_importers.dart（parseTradesMapped 单点行解析；parseTrades 改为自动识别 + 默认映射的薄封装，原错误文案不变）。测试 	rade_mapping_test.dart 9 条、mapping_store_test.dart 4 条。
- 界面：pp/lib/src/pages/import_mapping_page.dart 三步向导（工作表 + 表头行 + 预览 → 13 字段对应 + 方向来源 + 金额口径 + 口径样例 → 汇总预览 + 记住 + 确认导入）；data_page.dart 接入「我的表列名不一样…（自定义对应）」、自动识别失败错误块（「手动指定列对应」不重选文件）、「已套用上次的列对应 … 修改列对应」提示、「管理已保存的对应关系」列表与删除。
- 控制器：previewTradeImport / importTradesWithMapping / listSavedMappings / deleteSavedMapping，importTradesExcel 先查指纹命中已存映射再退回自动识别；导入结果与批次说明带「本次使用映射：文件 · 工作表 · 表头第 N 行」。
- 端到端（任务 4.3）由 import_mapping_e2e_test.dart 覆盖：两份券商对账单（资金视角 / 交易视角，表头第 3 行、列名非模板）经列映射导入后 act_trades 与 act_decision_daily 逐行一致；说明见 docs/07 第 14 节。
