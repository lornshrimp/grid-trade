# v0.1 盘后建议闭环 — 任务（tasks）

> 状态：全部完成（2026-12-23，M0–M4 + Wave 2–3 收尾）。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.1-daily-advice`

## Wave 1：数据、内核、管线与桌面界面（已完成）

- [x] 1.1 建立 Flutter monorepo（app + core_models/core_calc/data）、ASCII 盘符别名构建脚本 `tools/build_windows.ps1`
  _Requirements: 6.2_
- [x] 1.2 Drift 25 表（schemaVersion 1）+ `tracked_instruments`（schemaVersion 2，onUpgrade 建表）+ `openAppDatabase`（PRAGMA key 预置、WAL）
  _Requirements: 2.1, 5.1_
- [x] 1.3 自研 xlsx 读取器 + `ExcelImporters`（交易流水/旧估值/网格历史 diff）+ 幂等去重 + `ImportService`
  _Requirements: 1.1, 1.6_
- [x] 1.4 `EastMoneyProvider`（未复权/前复权日线、指数日线、交易日历、搜索建议）+ `MarketSyncService`（qfq 指纹对账、qfq_alert、同 code 串行锁）
  _Requirements: 1.2, 1.3_
- [x] 1.5 `tools/export_pbix_assets.py` 导出 `tools/migration_data/*.csv` + `MigrationService` 幂等全量迁移
  _Requirements: 1.6_
- [x] 1.6 `core_calc` 内核（calendar / ledger / indicators / thresholds / decision）+ `CalcMode.compat/v2` 双口径 + L2/L3 对拍 0 差异
  _Requirements: 2.2, 2.3, 6.1_
- [x] 1.7 缺失数据 BLANK 语义修复 + `computeUndervalueRatio` 接入 Excel 导入 / 手工录入 / 管线加载三处
  _Requirements: 1.5, 2.4_
- [x] 1.8 `CalcPipeline` 物化 L2–L6 + 六层水位 `calc_states` + 增量/全量幂等
  _Requirements: 2.1, 2.5_
- [x] 1.9 `TrackingService`（追踪范围 = 持仓 ∪ 手动，invalidateCalc / invalidateLedgerAndCalc）+ `InstrumentCatalogService`（在线搜索补全维度）
  _Requirements: 1.2, 1.4_
- [x] 1.10 `SuggestionService`（生成草稿、与上期对比 added/changed/removed/none、同日幂等、adopt）
  _Requirements: 3.3, 3.4_
- [x] 1.11 五页桌面界面（决策台/复盘看板/数据管理/建议版本/参数）+ `AddTrackedDialog` + 自绘 `LineChart` + `CalcQueries`/`ParamSetService`
  _Requirements: 3.1, 3.2, 4.1, 4.2_
- [x] 1.12 `AppController` 编排（导入交易流水、在线搜索添加标的、同步行情并计算、估值录入、生成/采纳建议、参数保存）
  _Requirements: 1.1, 3.1_
- [x] 1.13 测试基线（core_calc 22 / data 40 含 3 实盘跳过 / app 2）+ `analyze` 0 问题 + Windows release 构建成功
  _Requirements: 6.1, 6.2_
- [x] 1.14 行情同步稳健化与历史窗口：HTTP 限速+指数退避重试、腾讯备用源（3 个镜像域名整序列固定域名 + WAF 501 冷却切换 + 序列内不复用跨域名缺口）与整批探测选择可用源（记住首选源）、`kQuoteHistoryStart`（2019-05-01）窗口下载（首次窗口全量 / 之后 45 天尾段增量）、旧库全历史 qfq 自动裁剪、`CalcPipeline` 窗口裁剪、新增基准/复权变化后清 L4–L6 水位重算；qfq 全量校验允许窗口内 ≤1%（至少 5 天）历史缺口
  _Requirements: 1.2, 1.3, 2.1_

## Wave 2：安全与口径收尾

- [x] 2.1 参数变更自动失效重算：保存默认参数后标记 L4–L6 失效、入 `recalc_queue` 并自动增量重算，参数页显示受影响范围
  _Requirements: 4.3_
- [x] 2.2 数据库加密：SQLCipher 启用、首次启动生成 32 字节密钥存系统凭据库、明文旧库加密迁移
  _Requirements: 5.2_
- [x] 2.3 加密备份/恢复：`.gtbackup`（zip + AES-256-GCM，口令派生密钥）导出与恢复，导出文件敏感提示
  _Requirements: 5.3_
- [x] 2.4 日志与错误信息脱敏核查：不落金额、股数、账号；异常信息展示前过滤敏感数值
  _Requirements: 5.4_
- [x] 2.5 「对应指数 / 参考比例」关联维护界面：新添加品种可绑定指数与参考比例，使估值修正项生效
  _Requirements: 1.7_

## Wave 3：发布与文档

- [x] 3.1 Windows 发布包（MSIX/Inno Setup）+ 首次使用向导（导入交易流水 → 同步行情并计算）+ app 版本号与里程碑对齐
  _Requirements: 6.4_
- [x] 3.2 建立并维护文档体系：`.kiro/steering`、`.kiro/specs`、`docs/README.md` 索引、`CHANGELOG.md`、`CONTRIBUTING.md`，功能变更按同步清单更新
  _Requirements: 6.3_

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4", "1.5", "1.6", "1.7", "1.8", "1.9", "1.10", "1.11", "1.12", "1.13", "1.14"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4", "2.5"] },
    { "wave": 3, "tasks": ["3.1", "3.2"] }
  ]
}
```