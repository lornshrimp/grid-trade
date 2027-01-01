# v0.8 交易流水自动同步（trade-autosync）— 设计（design）

> 状态：✅ 已实现（2026-12-30）。自用为最高准则；不改 Drift 表结构（schemaVersion 仍为 3），设置/状态存 `app_meta`。

## 1. 关键设计取舍

| 议题 | 选择 | 理由 |
| --- | --- | --- |
| 去重层次 | 三层：① 交割单跨文件按 `dedupKey`（含成交编号）去重；② 入库按 `dedup_key` 幂等（`fact_trades.dedup_key` 唯一）；③ 跨来源按「同日期+同代码+同方向+数量±0.001+金额差<1 元」语义一对一消耗 | Excel 是用户手工整理（列/精度/备注与交割单不同，不能用同一 dedupKey），必须靠语义匹配；实测脱敏示例数据中交割单行全部与 Excel 命中 |
| 先 Excel 还是先交割单 | 同一轮里 Excel 先、交割单后；Excel 只对 `jt-` 行语义去重，交割单对全库语义去重 | 保留用户手工整理表的来源标记（`Excel 导入`）优先；反过来（先同步交割单）也成立：Excel 晚到时会跳过与 `jt-` 重复的行 |
| 跨文件重复 | `dedupKey` 含「文件内同内容序号」而不是文件行号 | 同一笔在不同文件（带重叠尾部）键相同；同文件内真有两行完全一样（如两笔同价同量同编号分笔成交编号仍不同）靠成交编号区分，序号兜底 |
| 只增不删 | Excel 删行 / 交割单移走不删库内流水 | 避免误删事实记录；删除走手工录入删除或备份恢复 |
| 指纹 | `stat` 元数据哈希（Excel 大小+mtime；交割单候选文件 名/大小/mtime 排序；忽略代码/默认账户） | 每 15 秒只做元数据 stat，不读 11 MB 的 Excel；可重试失败时指纹置空 → 下轮重试 |
| 定时器位置 | `AppController`（`dbPath != null` 才启动，内存库测试不启） | widget 测试不会因 pending timer 失败；恢复备份 `_bind` 后自动重启定时器 |
| 交割单解析 | 纯函数 `BrokerStatementParser.parseBytes`；表头按别名识别；方向取「业务名称」；发生金额为资金视角原值 | 不写死列位置；股息的「买卖标志」也写「卖出」不可取信；发生金额已含费用，不重算避免尾差 |
| 编码 | 严格 UTF-8 失败回退 GBK（`fast_gbk`），GBK 失败再回退 latin1 | 此类导出为 GBK；兼容其它券商/用户另存的 UTF-8 |
| 交割单账户维度 | 交割单无持有人/渠道列，用设置里的默认值（默认 `我` / `示例券商`） | 不污染其它来源；可配置 |

## 2. 模块改动

| 模块 | 改动 |
| --- | --- |
| `packages/data/lib/src/importers/broker_statement.dart`（新） | `BrokerStatementParser.parseBytes / decodeBytes / cleanCell`、`BrokerStatementParseResult`；默认忽略 `949999`；`defaultHolder='我'`、`defaultChannel='示例券商'` |
| `packages/data/lib/src/importers/trade_auto_sync.dart`（新） | `TradeAutoSyncSettings`（JSON）、`TradeAutoSyncState`、`TradeAutoSyncResult`、`TradeAutoSyncService`（`loadSettings/saveSettings/loadState/fingerprintFor/sync`、`isBrokerFile`） |
| `packages/data/lib/src/import_service.dart` | `ImportSummary.semanticDuplicates`；`importTrades` 新参数 `batchPrefix`（默认 `tr`）/ `semanticSkip` / `semanticSkipBatchPrefix`；事务内语义去重索引（按 `date|code|tradeClass` 分桶一对一消耗） |
| `packages/data/lib/src/ledger/trade_ledger.dart` | `TradeSource` 增 `broker`；`kBrokerBatchPrefix='jt-'`；`tradeSourceLabel` / `describe` / `sourceCounts` SQL / `duplicable` 说明更新 |
| `packages/data/lib/src/importers/xlsx_reader.dart` | `normalizeDateText` 支持 `yyyyMMdd`（含 `.0` 尾巴），非法日期返回 null |
| `packages/data/pubspec.yaml` | 新增 `fast_gbk: ^1.0.0` |
| `app/lib/src/paths.dart` | `defaultFamilyAssetsExcelPath()`、`defaultBrokerStatementsDirPath()` |
| `app/lib/src/app_controller.dart` | `autoSync` 服务；`kAutoSyncPollInterval=15s`、`kAutoSyncFirstDelay=3s`；`defaultAutoSyncSettings / loadAutoSyncSettings / saveAutoSyncSettings / autoSyncState / autoSyncTrades({force})`；定时轮询 `_autoSyncTick`（指纹未变返回、busy 让路）；`_bind` 重启定时器、`dispose` 取消 |
| `app/lib/src/pages/data_page.dart` | 顶部「自动同步交易流水」区（开关 / Excel 路径 / 交割单文件夹 / 忽略代码 / 保存设置 / 立即检查并同步 / 上次检查与结果）；`_DataPageData` 增 `autoSettings/autoState`；输入框仅首次加载回填；交易流水来源筛选增「交割单」 |

## 3. 数据流

```
AppController 定时器(15s) / 立即检查
  └─ TradeAutoSyncService.sync(force, settings)
       ├─ fingerprintFor(settings) ── 与 state.fingerprint 相同且非 force → unchanged
       ├─ Excel: File.readAsBytes → ExcelImporters.parseTrades → ImportService.importTrades(
       │        semanticSkip: true, semanticSkipBatchPrefix: 'jt-', batchPrefix: 'tr')
       ├─ 交割单目录: 按文件名排序 → 逐文件 ParseBytes → 跨文件 seenKeys 去重
       │        → ImportService.importTrades(semanticSkip: true, batchPrefix: 'jt')
       ├─ 汇总 summary；retryable ? fingerprint='' : fingerprint
       ├─ saveState(app_meta 'trade_autosync.state')
       └─ inserted>0 → TrackingService.invalidateLedgerAndCalc()（清 position/account 日表 + L4–L6 + 水位）
  └─ inserted>0 → AppController._runJob('calc') 增量计算（失败不回滚，提示体检页重试）
```

## 4. 存储（`app_meta`，不改表结构）

- `trade_autosync.settings`：`{enabled, excelPath, brokerDir, excludedCodes:[...], holder, channel}`
- `trade_autosync.state`：`{fingerprint, lastRunAt(UTC ISO8601), lastResult, lastInserted}`

## 5. 错误处理

- 文件被占用 / 读取异常（`FileSystemException`）：该文件跳过，`retryable=true`、指纹置空 → 下一轮自动重试；不丢其它文件。
- 二进制 / 非文本交割单：`parseBytes` 返回文件级错误（中文原因），计入 warnings，`retryable=false`。
- 行级错误（日期不可识别、代码为空、数量与金额都为空）：只丢该行，给出行号与原因（前 3 条进 summary）。
- 未找到 Excel / 交割单目录：warnings 提示 basename（脱敏不暴露完整路径），不阻断另一来源。
- 后台 `calc` 失败：`_run` 捕获 → 消息为「<同步结果>；但增量重算失败：…。流水已入库，请到「数据管理 → 数据体检」点「增量计算」重试」，`messageIsError=true`。

## 6. 测试策略

- 数据层纯函数单测（`broker_statement_test.dart` 9 条）+ 服务集成测试（`trade_auto_sync_test.dart` 8 条，内存库 + 临时目录），覆盖真实文件形态的 GBK / `="…"` / 949999 / 重叠文件 / 反向顺序 / 缺路径 / 坏文件 / 忽略代码变更 / 指纹。
- app：`trade_autosync_test.dart` 2 条（控制器全链路 + 数据管理页自动同步区表单保存）。
- 脱敏示例数据只读冒烟：内存库 + 真实目录（见 requirements §8.4）。

## 7. 安全与隐私

- 源目录（家庭财务）严格只读；日志/摘要只写文件名（basename）不写完整路径；错误信息走 `redactErrorMessage`；设置/状态只含路径与业务配置，不含任何密钥。