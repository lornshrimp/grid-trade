---
inclusion: always
---

# 技术规范（Tech）

## 技术栈（以代码现状为准）

| 项 | 现状 |
|---|---|
| 语言 / 运行时 | Dart 3.14.3（`sdk: ^3.14.3`）、Flutter 3.50.3（`Flutter SDK 本地目录`） |
| UI | Flutter Material 3；必须 `import 'package:material_ui/material_ui.dart';`（`package:flutter/material.dart` 已废弃，会出 deprecated 告警） |
| 状态管理 | `AppController`（`ChangeNotifier`）+ 页面 `FutureBuilder`/`setState`；未使用 Riverpod（与 docs/03 初版选型的偏差，以现状为准） |
| 图表 | 自绘折线图 `app/lib/src/widgets/line_chart.dart`（未引入 fl_chart） |
| 本地数据库 | **SQLCipher 4.21.0**（底层 SQLite 3.54.1，WAL）+ Drift `^2.36.0`（`sqlite3 ^3.9.3`，经 `hooks.user_defines.sqlite3.source: sqlcipher` 切换为预编译 SQLCipher 原生库，Windows 产物为 `sqlcipher.dll`）；`schemaVersion = 4`（v1 25 表 + v2 `tracked_instruments` + v3 回测三表 `bt_runs/bt_trades/bt_equity` + v4 加列 `dim_instruments.index_link_source/index_link_locked` 与 `fact_valuations.pe_pct/pb_pct/div_pct`） |
| Excel 读取 | 自研轻量 xlsx 读取器（`archive` + `xml`）+ 可选 `excel` 包；不使用 Python 运行时 |
| 网络 | `http ^1.7.0`；东财公开接口（行情、交易日历、搜索建议、行业 `stock/get f127`、行业板块 `clist/get fs=m:90+t:2`）为首选，腾讯公开行情（`web.ifzq.gtimg.cn` / `ifzq.gtimg.cn` / `proxy.finance.qq.com` 三镜像域名，WAF 501 冷却轮换）为备用；整批探测选源后固定使用；请求带限速+指数退避重试；行情只拉最近窗口（`kQuoteHistoryStart = 2019-05-01` 起）。`BK` 行业板块指数只走东财（`secId=90.BKxxxx`）、不轮换腾讯源。蛋卷公开指数估值（`danjuanfunds.com/djapi/index_eva/dj`、`pe_history`/`pb_history?day=all`）作自动估值源，与行情同规则限速（相邻 ≥300ms、20s 超时、5xx/429 重试）；天天基金 F10 基金档案（跟踪标的 / 业绩比较基准）作基金自动关联源（utf-8 / gbk 解码、`fast_gbk` 兜底） |
| 加密 | `cryptography ^2.9.0`：备份文件 `.gtbackup` 使用 AES-256-GCM + PBKDF2-HMAC-SHA256（210,000 次）口令派生。本地库已启用 SQLCipher（`packages/data/lib/src/security/db_crypto.dart`）：32 字节随机密钥以 64 位 hex raw key 通过连接首条 `PRAGMA key` 传入；Windows 用 DPAPI（`dart:ffi` + `crypt32.dll` `CryptProtectData`，固定 entropy `grid_trade.db_key.v1`）将密文写入 `<db>.key`，macOS 用 `security` CLI 写 Keychain（未实机验证），其它平台写权限受限的 `<db>.key` 兜底；首次启动校验 `PRAGMA cipher_version`，明文旧库自动 `sqlcipher_export` 迁移并校验/回滚；`ffi ^2.1.4` 为 data 直接依赖 |
| 平台 | `app/` 含 windows / macos / android / ios 四端壳；仅 Windows 构建已验证 |

## 模块依赖方向

```
core_models（纯 Dart：枚举、CalcParams）
   ▲            ▲
core_calc ──────┘（纯 Dart：账本/指标/阈值/决策，禁止 import Flutter 或 data）
   ▲
data（Drift 表、导入/迁移、行情适配、CalcPipeline / Tracking / Suggestion / Queries）
   ▲
app（Flutter 界面 + AppController）
```

禁止反向依赖；禁止 `core_calc` 引入 Flutter / 数据库 / IO。

## 关键约束

1. **中文路径构建**：项目路径含中文，Windows 构建/运行必须走 ASCII 盘符别名：
   `subst X: <仓库所在目录>` 后在 `X:\app` 执行；或直接 `pwsh -File tools\build_windows.ps1`。直接构建会报 `Unable to read file: D:\????\...app.dill`。
2. **镜像环境变量**（用户级已设）：`PUB_HOSTED_URL=https://pub.flutter-io.cn`、`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`。
3. **Drift 表定义变更后**：在 `packages/data` 执行 `dart run build_runner build` 重新生成 `database.g.dart`；改表结构同步升 `schemaVersion` 并在 `onUpgrade` 写迁移。
4. **Flutter 3.50 写法**：`setState(() { _future = _load(); })` 不能写成箭头函数（返回 Future 会触发 assert）；新枚举成员不要命名为 `index`（与 `Enum.index` 冲突）。
5. **数据口径单一事实源**：指标/阈值/决策只在 `core_calc` 实现一份，供管线、界面、回测、对拍复用；`compat` 与 `v2` 通过 `CalcMode` 切换，不得复制两套代码。
6. **本地优先与隐私**：数据只存本机，无遥测、不上传；日志不落金额/股数；不把脱敏示例数据库、密钥、账号信息提交进 git。
7. **只读目录**：「家庭财务」源目录（`%OneDrive%\Documents\家庭财务` 或 `GRID_TRADE_FINANCE_DIR`）严禁写入；需要处理时先复制到项目目录。
8. **`_analysis/`** 为分析草稿区，新产物不入库（已在 `.gitignore` 忽略；历史已跟踪的解析脚本保持不变）。
9. **数据库路径与密钥**：数据库路径环境变量 `GRID_TRADE_DB` 优先；否则 Windows `%LOCALAPPDATA%\grid_trade\grid_trade.sqlite`（macOS `~/Library/Application Support/grid_trade/`，Linux `~/.local/share/grid_trade/`）。密钥密文文件为同目录 `<db>.key`（Windows DPAPI 绑定当前用户；不提交 git、不随备份复制）；丢失密钥文件或换 Windows 用户后加密库无法打开（用 `.gtbackup` 恢复）。
10. **SQLCipher 构建注意**：`app/pubspec.yaml` 与 `packages/data/pubspec.yaml` 都声明 `hooks.user_defines.sqlite3.source: sqlcipher`；切换/首次启用后必须清 `app/build` 重建，避免 release 目录残留旧 `sqlite3.dll` 或指向明文库的 `native_assets.json`。

## 常用命令

```powershell
# 依赖
cd app; flutter pub get
cd packages\core_models; dart pub get
cd packages\core_calc; dart pub get
cd packages\data; dart pub get

# 静态检查 / 测试（在各自目录）
flutter analyze ; flutter test                         # app：0 问题 / 7 条（widget 4 + 后台任务 1 + 参数/备份 2）
dart analyze ; dart test                               # core_models：0 问题 / 1 条
dart analyze ; dart test                               # core_calc：0 问题 / 22 条
dart analyze ; dart test                               # data：0 问题 / 64 条（3 条实盘默认跳过，LIVE_MARKET=1 才跑）

# Drift 代码生成（改表后）
cd packages\data; dart run build_runner build

# Windows 构建（release / debug 运行）
pwsh -File tools\build_windows.ps1
pwsh -File tools\build_windows.ps1 -Mode debug -Run

# Windows 安装包（release 构建 + Inno Setup 6，输出 dist\GridTrade-Setup-<版本>.exe）
# 前置：winget install --id JRSoftware.InnoSetup -e --scope user（或已装 ISCC.exe）
pwsh -File tools\package_windows.ps1

# 构建产物
app\build\windows\x64\runner\Release\grid_trade_app.exe
dist\GridTrade-Setup-<版本>.exe
```

## 禁止事项

- **推送 GitHub 前必须脱敏（红线）**：禁止推送真实交易流水、持仓、金额、收益率、成交编号、账户/券商/个人姓名、本机绝对路径、机器名、数据库/备份、`*.xlsx`/`*.pbix`、密钥与 `tools/migration_data/*.csv`；文档/测试/示例只用合成值；每次 push 前检查暂存内容并做敏感扫描，旧历史泄漏须先重写并清理远端。

- 禁止在 `core_calc` 引入 Flutter、Drift 或网络依赖。
- 禁止绕过 `CalcMode` 双口径直接改动 `compat` 公式（对拍基准，改动需同步对拍报告）。
- 禁止写入只读资料目录；禁止把密钥/本地库文件/敏感导出提交到 git。
- 禁止在未跑 `analyze` + `test` + Windows release 构建的情况下宣称功能完成。
- 禁止使用已废弃的 `package:flutter/material.dart` 导入；禁止新增第三方图表/状态库而不更新 `docs/03-技术方案.md` 与 `.kiro/steering/tech.md`。
## v0.2 增补
- core_calc 新增 acktest/ 与 kline_patterns.dart；data 新增 eview/、acktest/、aluation/、xport/，schemaVersion=3。
- 改表后生成代码：cd packages\\data; dart run build_runner build --force-jit（若 AOT 写入失败）。
- 测试基线更新：core_models 1 / core_calc 27 / data 72+3 skip / app 9。


## v1.1 增补（2027-01-02，schemaVersion 4）
- `core_calc` 新增 `valuation_percentile.dart`（`rollingPercentileRank` / `shiftDateYears` / `isPbPrimaryIndex`）与 `valuation_algo.dart`（`ValuationAlgo`、`resolveValuationLowRate`）；`thresholds.dart` 增 `ValuationRecord.pePct/pbPct/divPct` 与 `computeAutoLowRate`。
- `data` 新增 `valuation/{danjuan_provider,auto_valuation_service,valuation_algo_settings}.dart`、`calc/{link_providers,auto_index_link_service}.dart`；`instrument_catalog.dart` 增 `batchUpdateIndexLinks({automatic, includeUnlockedReevaluate})` / `unlockIndexLinks` / 来源与锁定字段；`eastmoney_provider.dart` 增 `fetchStockIndustryName` / `fetchIndustryBoards` / `secId` 支持 `BK`；`market_fallback.dart` 对 `BK` 固定走东财。
- `app` 新增 `widgets/index_link_batch_dialog.dart` 在线模式、`index_link_dialog.dart` 解除锁定、`data_page.dart` 自动估值摘要 + 折叠手工区（`Key('valuation-manual-advanced')`）、`app_controller.dart` 自动估值编排与新标的后台自动关联。
- 测试基线更新：`core_calc` 59 passed / `data` 231 passed + 3 skipped / `app` 142 passed；三侧 analyze 0 issue。
