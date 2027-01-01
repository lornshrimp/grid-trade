# v0.8 交易流水自动同步（trade-autosync）— 任务（tasks）

> 状态：✅ 已完成（2026-12-30）。前置：v0.7 记录成交一笔 / v0.6b 列映射向导 / v0.5 交易流水导入。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.8-trade-autosync`

## Wave 1：解析与写入层

- [x] 1.1 `broker_statement.dart`：GBK / UTF-8 解码（严格 UTF-8 失败回退 GBK）、`="…"` 解包、表头别名定位、`yyyyMMdd` 归一（`normalizeDateText` 增分支）、按业务名称分类、数量/金额符号归一、忽略代码整行剔除并计数、合计行忽略、行级/文件级中文错误、`dedupKey`（含成交编号与文件内序号）
  _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.7, 3.8_
- [x] 1.2 `import_service.dart`：`ImportSummary.semanticDuplicates`；`importTrades` 新参数 `batchPrefix` / `semanticSkip` / `semanticSkipBatchPrefix`，事务内按 `date|code|tradeClass` 分桶一对一消耗语义去重
  _Requirements: 2.3, 3.6, 4.1, 4.2_
- [x] 1.3 `trade_ledger.dart`：`TradeSource.broker`（前缀 `jt-`，标签「交割单」）、`describe`、`sourceCounts` SQL 分支
  _Requirements: 3.6, 6.1_
- [x] 1.4 单测 `broker_statement_test.dart`（9 条）
  _Requirements: 8.1_

## Wave 2：自动同步服务

- [x] 2.1 `trade_auto_sync.dart`：`TradeAutoSyncSettings` / `TradeAutoSyncState` / `TradeAutoSyncResult` / `TradeAutoSyncService`；`app_meta` 键 `trade_autosync.settings` / `trade_autosync.state`
  _Requirements: 4.5, 5.1, 5.2_
- [x] 2.2 `fingerprintFor`：Excel 大小+mtime、交割单候选文件（跳 `~$` 与隐藏）名/大小/mtime 排序、忽略代码/默认账户；`sync`：未变跳过 → Excel → 交割单（逐文件读失败 retryable、坏文件警告）→ 汇总 → 保存状态（retryable 指纹置空）→ 有新增 `invalidateLedgerAndCalc()`
  _Requirements: 1.1, 1.2, 2.1, 2.2, 2.4, 3.7, 4.3, 4.4, 4.5_
- [x] 2.3 单测 `trade_auto_sync_test.dart`（8 条：重叠文件 + 跨来源语义去重、未变跳过、新文件只入新增、反向顺序、只增不删、坏文件不阻断、忽略代码可配置、指纹变化条件）
  _Requirements: 8.2_

## Wave 3：控制器与界面

- [x] 3.1 `paths.dart`：`defaultFamilyAssetsExcelPath()` / `defaultBrokerStatementsDirPath()`（按 `defaultFinanceDir()` 探测，不写死本机路径）
  _Requirements: 5.2_
- [x] 3.2 `AppController`：`autoSync` 服务、`defaultAutoSyncSettings / loadAutoSyncSettings / saveAutoSyncSettings / autoSyncState / autoSyncTrades({force})`、15 秒定时器 + 启动 3 秒首查（仅 `dbPath != null`）、busy 让路、`_bind` 重启 / `dispose` 取消、有新增 ⇒ `_runJob('calc')`（失败不回滚并提示体检页重试）
  _Requirements: 1.1, 1.3, 1.4, 1.5, 4.4_
- [x] 3.3 `data_page.dart`：顶部「自动同步交易流水」区（开关 / 路径 / 忽略代码 / 保存设置 / 立即检查并同步 / 上次检查与结果 + 说明文案）；来源筛选增「交割单」
  _Requirements: 5.3, 6.1, 6.2_
- [x] 3.4 `app/test/trade_autosync_test.dart`（2 条：控制器全链路 + 数据管理页表单保存）
  _Requirements: 8.3_

## Wave 4：验证与收口

- [x] 4.1 脱敏示例数据只读冒烟（内存库 + 真实家庭财务目录；脚本跑完已删）：脱敏示例 Excel 与交割单全部识别；交割单忽略代码整行剔除、跨文件与跨来源重复全部命中跳过（新增 0）；`949999=0`、第二轮 `unchanged=true`
  _Requirements: 8.4_
- [x] 4.2 收尾：spec 三件套 + `docs/07` 第 16 节 + `docs/README.md` / `README.md` / `CHANGELOG.md` / `AGENTS.md` 同步；`dart analyze` / `flutter analyze` 0 issue；`data` 测试 133 passed / 3 skipped、`app` 测试 45 passed；Windows Release 重建 + 安装包重打；commit + push
  _Requirements: 8.1, 8.2, 8.3, 8.4_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3"] },
    { "wave": 3, "tasks": ["3.1", "3.2", "3.3", "3.4"] },
    { "wave": 4, "tasks": ["4.1", "4.2"] }
  ]
}
```

## 完成说明（2026-12-30）

- 数据层：`packages/data/lib/src/importers/broker_statement.dart`（常见券商式 GBK 文本交割单解析）、`trade_auto_sync.dart`（设置/状态/指纹/同步编排）、`import_service.dart`（`semanticSkip` 跨来源语义去重 + `batchPrefix`）、`trade_ledger.dart`（`TradeSource.broker` / `jt-`）、`xlsx_reader.dart`（`yyyyMMdd`）；依赖新增 `fast_gbk ^1.0.0`。schemaVersion 仍为 3（设置/状态存 `app_meta`）。
- 控制器：`AppController` 增 `autoSync` 服务与 15 秒轮询 / 启动 3 秒首查（仅落盘库启动定时器，内存库测试不留定时器）；`saveAutoSyncSettings` 后 0.4 秒触发一次检查；`autoSyncTrades` 在 `_run` 内同步并接着 `_runJob('calc')`。
- 界面：数据管理页顶部新增「自动同步交易流水」卡片；交易流水来源筛选新增「交割单」；决策台 / 复盘等其它页面无需改动（通过 `revision` 自动刷新）。
- 测试：data 新增 17 条（`broker_statement_test` 9 + `trade_auto_sync_test` 8）→ 合计 133 passed / 3 skipped；app 新增 2 条 → 45 passed；`dart analyze lib test`（data）与 `flutter analyze` 均 0 issue。
- 脱敏示例数据冒烟：本地 `家庭资产数据.xlsx` 示例流水全部识别，本地 `交割单` 多个文件里 949999 整行剔除、跨文件去重后 重叠记录与 Excel 语义全部命中（新增 0），`fact_trades=入库行数`、`949999=0`；第二轮指纹未变直接跳过。说明见 `docs/07-M4桌面界面说明.md` 第 16 节。