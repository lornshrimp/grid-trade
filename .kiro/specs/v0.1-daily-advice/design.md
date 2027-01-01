# v0.1 盘后建议闭环 — 设计（design）

> 输入：`requirements.md`、`docs/03-技术方案.md`、`docs/04`–`docs/09`。
> 原则：纯 Dart 计算内核 + 本地物化管线 + 薄 UI；口径单一事实源；所有耗时动作可重跑、可解释。

## 1. 总体架构

```text
app/（Flutter 表现层）
  main.dart（AppShell：宽屏 NavigationRail / 窄屏 NavigationBar，5 页 IndexedStack）
  src/app_controller.dart（ChangeNotifier：_run 统一维护 busy/message/revision）
  src/pages/{dashboard, review, data, suggestions, params}_page.dart
  src/widgets/{add_tracked_dialog, line_chart}.dart
        │ 调用服务 / 读取查询
packages/data（数据层）
  CalcPipeline · SuggestionService · TrackingService · InstrumentCatalogService
  CalcQueries · ParamSetService · ImportService · MigrationService · MarketSyncService
  EastMoneyProvider · ExcelImporters · Drift AppDatabase（26 张表）
        │ 调用纯函数
packages/core_calc（计算内核，纯 Dart）
  calendar · ledger（L2/L3）· indicators（L4）· thresholds（L5）· decision（L6）
packages/core_models
  enums（TradeClass / CalcMode / …）· CalcParams（38 字段，含 compat 开关）
```

依赖方向自上而下，`core_calc` 不依赖 Flutter/Drift/网络。

## 2. 数据模型与物化分层

| 层 | 表 | 生成方 | 说明 |
|---|---|---|---|
| L0 原始 | `dim_instruments` `dim_accounts` `dim_group_coefs` `dim_calendar` `dim_indices` `tracked_instruments` `fact_trades` `fact_valuations` `fact_quote_raw` `fact_adj_factors` `fact_events` | 导入/迁移/在线同步/搜索补全/手工录入 | 幂等键：`fact_trades.dedup_key`、估值 `(index_name,date)`、行情 `(code,date)` |
| L1 | `fact_quote_adj` | MarketSyncService（qfq 指纹对账） | 前/后复权行情；指纹变化触发全量替换与 L4–L6 失效 |
| L2/L3 | `fact_position_daily` `fact_account_daily` | CalcPipeline → LedgerEngine | 逐账户、逐交易日；未追踪标的保留账本历史 |
| L4 | `fact_indicator_daily` | CalcPipeline → IndicatorEngine | 追踪标的 ∪ 关联指数；核心列 + `payload_json` |
| L5 | `fact_threshold_daily` | CalcPipeline → ThresholdEngine | 只算追踪标的；核心列 + `payload_json` |
| L6 | `fact_decision_daily` | CalcPipeline → DecisionEngine | 只算追踪标的；投资金额按追踪集合横截面分摊；`adjust_flag` 由最近 adopted/migrated 建议版本计算 |
| 版本/系统 | `param_sets` `suggestion_versions` `suggestion_items` `calc_states` `recalc_queue` `sync_logs` `import_batches` `app_meta` | 各服务 | 水位线、幂等批次、参数与建议版本 |

Drift `schemaVersion = 2`：v1 建 25 表；v2 `onUpgrade` 新增 `tracked_instruments(code PK, note, created_at)`。`openAppDatabase(DbOpenConfig(path, key))` 在连接首条语句注入 `PRAGMA key = "x'<64位hex>'"`（SQLCipher raw key，跳过 KDF），随后 WAL、`synchronous=NORMAL`、`cache_size=-64000`、`busy_timeout=5000`；无 key 仍可打开明文库以兼容测试/旧库。SQLCipher 原生库通过 `sqlite3` build hooks（`hooks.user_defines.sqlite3.source: sqlcipher`）切换，Windows release 随包分发 `sqlcipher.dll`（4.21.0 community，底层 SQLite 3.54.1），不再包含 `sqlite3.dll`。

## 3. 计算口径与关键决策

| 决策点 | 方案 | 依据/取舍 |
|---|---|---|
| 双口径 `CalcMode` | `compat` 复刻 PBIX（自然日窗口、原 MAX/MIN 笔误式、公司行为混算）；`v2` 为日常（交易日窗口、clamp 修正、公司行为单独入账） | 一份代码两种模式，`compat` 只服务于对拍；对拍 CSV 不存在时相关测试自动跳过 |
| 账本 v2 日内顺序 | 公司行为 → 卖出 → 买入 | 现金类进收益增量不改数量/成本；送转/折算只调数量；配股按买入 |
| 最低价/收盘价 | 直接用东财前复权日线，不再模拟 PBIX「下一交易日昨收」 | 旧口径仅保留在 compat 对拍 |
| 缺失数据 | DAX BLANK 语义：加减视同 0、乘除得空；`InstrumentInfo.ckbl = refRatio ?? 0.0`；`computedValuation` 均值回退只取 >0 | 无指数/估值/参考比例不阻断决策，实数据决策表空值 41,435 → 0 |
| 低估比例 | `computeUndervalueRatio` 公式，接入 Excel 导入（单元格有值优先）、手工录入（只读自动显示）、管线加载兜底 | 原 Excel 列为公式无缓存值，导入为空 |
| 指数/估值映射 | `dim_indices` 为空时用「指数类标的名称 ↔ `fact_valuations.index_name`」；`index_code` 为空时用 `index_name ↔ 指数类标的 name` | `InstrumentCatalogService.updateIndexLink` 支持绑定/清除指数与参考比例（0–10），新指数自动补 `dim_indices`；变化时失效 L4–L6；指数同步同时补 `fact_quote_adj`（qfq=raw、factor=1） |
| 流水金额符号 | 管线转换 `fact_trades.amount`（资金视角）为内核 `TradeFlow.amount`（交易视角）：buy/sell 取反，现金类不翻转 | 实数据冒烟发现的口径差异 |
| 追踪范围 | `TrackingService.trackedCodes()`；`CalcPipeline.isInvest = tracked.contains(code)`；L4 含关联指数，L5/L6 仅追踪标的；L2/L3 全账户 | 移除持仓标的抛 `StateError`；增删后 `invalidateCalc()` 清 L4–L6 水位并增量重算；流水变化 `invalidateLedgerAndCalc()` 清 L2–L6 |
| 建议版本 diff | 比较 `upStep / downStep / buyOrderQty / sellOrderQty`（容差 1e-9）；基准为 `effective_date < 本期` 的最近 adopted/migrated（否则最近任意版本）的未移除明细 | 同日重复生成整批重建保证幂等；`adopt` 改状态 |
| 在线搜索 | 东财 `searchapi.eastmoney.com/api/suggest/get`；`SymbolSuggestion.isOnExchange` 只留 A 股（含科创板/北交所）与场内基金 | `InstrumentCatalogService.upsertFromSuggestion / resolveCode / resolveMissing` 只补空字段，不覆盖指数映射 |
| 状态管理 | `AppController`（ChangeNotifier）+ 页面 `FastFutureBuilder`/`setState`，不用 Riverpod | 与 docs/03 初版的偏差：减少依赖，当前页面规模足够 |
| 图表 | 自绘 `LineChart`（虚线、空值断点、首尾日期标签） | 与 docs/03 的 fl_chart 偏差：零第三方依赖 |

## 4. 界面与交互流程

**首次使用**：新库首次启动自动进入三步向导（`OnboardingPage`：导入交易流水 → 同步行情并计算 → 进入应用；右上角可跳过，`app_meta.onboarding_completed=1` 记录；已有决策数据的老库自动标记完成不误弹）→ 数据管理 → ① 导入交易流水（Excel，唯一必须导入，导入后自动解析缺失品种类型）→ ② 同步行情并计算（交易日历 2019-05-01 起 → 追踪标的+关联指数前复权行情，东财失败自动切腾讯 → 计算）→ ③（不定期）手工录入股指估值；追踪标的的对应指数/参考比例通过决策台 AppBar 或数据管理页「指数关联」维护（`IndexLinkDialog`）；PBIX 历史迁移与旧估值 Excel 导入收在「高级 / 可选：旧数据迁移」折叠区。

**日常盘后**：数据管理 → 同步行情并计算（或仅同步行情 + 增量计算）→ 决策台看决策；需要留存时到「建议版本」生成草稿（与上期对比 added/changed/removed）→ 需要时采纳。

**添加标的**：决策台 AppBar「添加标的」→ `AddTrackedDialog`（280ms 防抖）→ 点击候选 → `AppController.addTrackedFromSearch`：upsert 品种 → `TrackingService.add`（L4–L6 失效）→ 无日历则同步交易日历（2019-05-01 起）→ 同步该标的行情（qfq 对账）→ 增量重算（约 1 分钟，状态条显示阶段）。

**数据库路径**：`GRID_TRADE_DB` > `%LOCALAPPDATA%\grid_trade\grid_trade.sqlite`（Windows）/ `~/Library/Application Support/grid_trade/`（macOS）/ `~/.local/share/grid_trade/`（Linux）。密钥存储：Windows 用当前用户 DPAPI 加密写入同目录 `<db>.key`；macOS 写入 Keychain；其它平台为权限受限的 `<db>.key` 兜底。

**首次启动/迁移**：`main()` 进入 `DatabaseBootstrapApp`（加载页 → 错误重试页）→ `assertSqlCipherAvailable()`（内存连接查 `PRAGMA cipher_version`，为空拒绝继续）→ `loadOrCreateDatabaseKey(dbPath)`（首次生成 32 字节随机密钥并保存；若是明文旧库则 `sqlcipher_export` 迁移到临时加密库、校验 `quick_check` 与 `sqlite_master`、原子替换原库并清理临时/明文/WAL 文件，失败回滚并删除刚生成的密钥）→ 用 key 打开库并校验 `databaseCipherVersion` 非空 → 进入 `GridTradeApp`。

## 5. 测试与验证策略

- `core_calc`：公式单测（窗口口径、公司行为、阈值、决策全链路、BLANK 语义、低估比例公式）+ PBIX 对拍（L2 344,896 / L3 345,032 行 0 差异；CSV 缺失自动跳过）。共 22 条。
- `data`：内存库/临时文件库测迁移、Excel 导入幂等、东财解析与重试（含 `LIVE_MARKET=1` 实盘搜索/行情，默认跳过）、腾讯备用源（符号映射/后向分页缓存/qfq 回退/复权因子/三镜像域名 WAF 冷却切换）、整批探测选源、qfq 指纹对账与历史窗口、管线物化与水位（含窗口裁剪）、参数变更自动失效与重算、SQLCipher 密钥存储/加密写入/明文旧库自动迁移、加密备份往返/错误口令/篡改拒绝/加密库跨密钥恢复、追踪/目录服务与指数关联维护、脱敏工具与日志脱敏、建议版本、查询与参数集。64 条（3 条实盘跳过）。
- `core_models`：枚举与参数等值比较等 1 条。
- `app`：7 条（widget 4：宽屏/窄屏、向导跳过、指数关联弹窗；后台 isolate 1（加密库 + dbKey）；`AppController` 参数保存自动重算/加密备份与原地恢复 2；不依赖网络）。
- 实数据冒烟工具：`packages/data/tool/smoke_m3.dart`、`smoke_onboarding.dart`、`smoke_missing_fallback.dart`（输出到 `_analysis/*.sqlite`，不入库）。
- 交付门槛：`analyze` 0 问题 → 全部测试通过 → `pwsh -File tools\build_windows.ps1` 成功；安装包 `pwsh -File tools\package_windows.ps1` → `dist/GridTrade-Setup-<版本>.exe`（Inno Setup 6，自带简体中文语言文件）。

## 6. 安全与隐私现状

| 项 | 现状 | 状态/说明 |
|---|---|---|
| 本地库 | 已启用 SQLCipher 4.21.0（raw key 64 位 hex）：`security/db_crypto.dart` 生成/保存密钥（Windows DPAPI 密文写 `<db>.key`；macOS Keychain 经 `security` CLI，未实机验证；其它平台受限文件兜底），启动校验 `cipher_version`，明文旧库自动迁移并校验回滚；`database.dart` 连接首条 `PRAGMA key`；后台 isolate 与恢复/回滚全部传递 `dbKey` | 已实现（任务 2.2） |
| 备份 | `.gtbackup` v1：`magic \| salt(16) \| nonce(12) \| mac(16) \| ciphertext`，AES-256-GCM + PBKDF2-HMAC-SHA256（210,000 次）口令派生；zip 内含 `manifest.json` + gzip 后的数据库快照（加密库通过 `ATTACH ... KEY ''` + `sqlcipher_export` 导出明文一致性快照）；恢复先解压并用 raw sqlite3 校验 `quick_check` 与 `app_meta`，再按目标机 `targetKey` 重新加密，关库原子替换并重新绑定 `AppController`；口令不保存、错误口令/篡改统一拒绝且不破坏当前库；支持跨机器/跨密钥恢复 | 已实现（任务 2.3，已适配 SQLCipher） |
| 日志/错误 | 无持久化日志文件；`sensitive_redactor.dart` 掩码金额/市值/余额/盈亏/价格/比例/持仓/股数/账号/卡号/手机号/身份证/姓名及英文 secret/token/password 等，保留股票代码/日期；`redactErrorMessage` 去堆栈/压行/截断 240 字；`sync_logs`、备份异常、后台任务与所有页面错误统一经 `fmtError` / `redactSensitiveText` 输出 | 已实现（任务 2.4） |
| 网络 | 东财公开接口（行情/日历/搜索）为首选 + 腾讯公开行情备用（3 个镜像域名按序列整条固定域名轮换，WAF 501 冷却 90 秒切下一域名）；搜索固定东财；无遥测 | 限速+指数退避重试；整批同步前探测一次（上证指数 2019-05 起日线≥20 条）并按上次成功的源优先选中可用源、整批固定并写入 `app_meta['market_source']`；失败记录 `sync_logs` |

## 7. 风险与已知限制

- 东财公开接口字段或风控变动：适配器集中在 `EastMoneyProvider`（重试）与 `TencentProvider`（备用，3 镜像域名、行情/日历覆盖，不支持搜索），`FallbackMarketDataProvider` 整批探测选源；失败记录 `sync_logs`。备用源前复权同为减法口径，切换时首次会对受影响标的全量替换并重算 L4–L6。网络环境可能对东财大请求重置连接、对腾讯高频请求返回 WAF 501（实测约数百次/轮后触发，冷却数分钟）——整批同步按约 300ms 限速，首次全窗口约 3–5 分钟，日常尾段约 1–2 分钟。
- 全量重算约 70–100 秒（纯 Dart 单线程），增量约 3 秒；参数变更会在保存事务内清空 L4–L6 与水位并入 `recalc_queue`，随后自动后台重算 L4–L6（L2/L3 保留）；参数未变化不触发重算。计算与行情默认只覆盖 2019-05-01 起的窗口（约 1,850 个交易日），首次全窗口同步后日常仅抓 45 天尾段。
- `recalc_queue` 已接入参数变更消费者（`paramsRecalc` 后台任务写入 `state=done/failed`）；`ParamSetService` 仅单条默认参数集、无历史参数集列表。
- 3 个非 Windows 端未构建验证（见 `v0.3-multiplatform`）。
- Windows 发布包为 Inno Setup 安装程序（非 MSIX，无签名证书/商店分发）；`app` 版本已对齐 `0.1.0+1`，但 `packages/*` 的 `0.1.0-m3` 标签与 `kCalcVersionTag` 尚未统一修改。
- 项目无 LICENSE（见 `docs/00-项目现状盘点与规范化记录.md`）。