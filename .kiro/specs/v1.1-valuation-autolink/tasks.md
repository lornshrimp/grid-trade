# v1.1 估值自动化与指数自动关联（valuation-autolink）— 任务（tasks）

> 状态：**已完成（23/23）**，2027-01-02（实现 + 回归 + 迁移实测 + 文档台账同步）。
> 前置：`v1.0-ux-craft` 收口后再开工，避免并发修改 `data_page.dart`、README、CHANGELOG 与 `docs/` 台账产生冲突。
> 执行约定：中文路径下 Flutter/构建命令先 `subst X:` 到仓库或用 `pwsh -File tools/build_windows.ps1`（详见 `.kiro/steering/tech.md`）；`app/lib` 内 UI 组件用 `import 'package:material_ui/material_ui.dart';`，禁止 `SnackBar(`（统一 `showTopToast`）；`setState(() { _future = ...; })` 块内不直接返回 Future。不新增第三方依赖。
> 验收引用：每项任务末尾的需求标签指向 `requirements.md` 的 `N.M` 验收标准；完成子任务后运行所属包 `dart test` / `flutter test` 并勾选对应子任务，Wave 完成后再勾父任务。

## Wave 1：数据库 v4 迁移与指数自动关联（需求 1–3）

- [x] 1.1 升级 `schemaVersion` 3→4 并生成 Drift 代码与迁移测试
  _Requirements: 3.1, 7.2_
  - 在 `packages/data/lib/src/database.dart` 给 `dim_instruments` 增 `indexLinkSource`（TEXT 可空）、`indexLinkLocked`（BOOL 默认 false），给 `fact_valuations` 增 `pePct`、`pbPct`、`divPct`（REAL 可空），`schemaVersion => 4`，`onUpgrade` 用 `m.addColumn` 加列。
  - 运行 `dart run build_runner build` 重新生成 `database.g.dart`；新增迁移测试验证从 3 升级后旧行字段/行数不变、新列默认值正确、`PRAGMA quick_check` 正常。

- [x] 1.2 实现天天基金 F10 基金档案 provider 与纯函数解析
  _Requirements: 1.1, 1.2_
  - 新建 `packages/data/lib/src/calc/link_providers.dart`：定义 `FundProfile`、`FundProfileProvider`、`StockIndustryProvider`；实现 `TiantianFundProfileProvider`（utf-8 / gbk 解码、`fast_gbk` 兜底、20s 超时、≥300ms 限速、重试）与纯函数 `parseFundProfileHtml`、`parseBenchmarkCandidates`（权益权重 ≥60 的复合基准段提取、存款/债券段剔除）。
  - 用本地固化 HTML/合成夹具写单测覆盖完整字段、缺「跟踪标的」、HTML 标签与实体清理、复合基准不同权重场景，测试零外网请求。

- [x] 1.3 扩展东财个股行业、`BK` 板块行情支持与代码/行情可用性解析
  _Requirements: 1.3, 2.1, 2.2_
  - 修改 `packages/data/lib/src/market/eastmoney_provider.dart`：`secId` 支持 `BK` → `90.BKxxxx`，新增 `fetchStockIndustryName`（字段 `f127`）。
  - 修改 `market_fallback.dart` / `market_sync.dart`：`BK` 指数行情固定走东财、不轮换腾讯源；`BK` 写入 `dim_indices`（`investType='指数'`）后能进 `indexCandidates()` 并同步日 K（请求带 `beg`/`end`）。
  - 在 `auto_index_link_service.dart` 实现 `normalizeDanjuanIndexCode`（或共用指数代码归一工具）、`normalizeIndustryName`、内置 `defaultIndustryIndexMap`（按 design §3.4 并校验目标在蛋卷列表内，不在的剔除出估值映射子表）+ `app_meta['valuation.industry_map']` 覆盖；实现本地候选 + 蛋卷指数表 + `searchSymbols` 的名称/代码解析与「指数日 K 行情可用性闸口」。

- [x] 1.4 实现相关性兜底与统一 `AutoIndexLinkService` 决策树
  _Requirements: 2.3, 2.4, 2.5_
  - 实现纯函数 `pearsonCorrelation` 与 `alignDailyReturns`（只取共同相邻交易日、最近 250 对、最少 120 对）。
  - 实现 `AutoIndexLinkService.evaluateFor`：跳过规则（指数本身、手工锁 `indexLinkLocked`、已绑定且未开重评）→ 基金 F10 跟踪标的（high）/ 复合基准权重最大项（medium）→ 股票行业映射（high）→ 唯一精确东财 `BK` 板块（high，多匹配 low）→ 本地 `suggestLinkFor` 名称匹配（high 且过行情闸口可自动）→ 相关性（`corr≥0.75` 且领先第二名 ≥0.05 才 medium，其余 low/none），所有结果带中文 `reason` 与 `source`。
  - 覆盖纯函数与假 provider 决策树单测（含相关系数正/负/常数序列 null、行业别名归一、F10 失败降级、相关性不自动写）。

- [x] 1.5 改造 `InstrumentCatalogService` 关联持久化与手工锁保护
  _Requirements: 1.4, 3.1, 3.4, 7.2_
  - 扩展 `IndexLinkBatchEdit` 增加可选 `source`；`batchUpdateIndexLinks` 增加 `automatic` 参数（默认 false）：手工保存写 `indexLinkSource='manual'`（或传入来源）、`indexLinkLocked=true`；自动模式跳过锁定行与已绑定行（除非显式开启未锁定自动重评），写实际来源、`indexLinkLocked=false`，`refRatio` 一律保持行原值不变。
  - 新增「解除锁定并恢复自动关联」方法（清 `index_link_locked=false`、保留当前绑定与来源，下次自动评估纳入）。
  - 补充数据层测试：自动任务不碰 locked 行与 `refRatio`、手工改绑自动加锁、整批仅一次 `invalidateCalc`（只清 L4–L6）与一次 L4/L5/L6 入队、解除锁定后可被自动更新。

- [x] 1.6 实现自动关联 UI（增强批量弹窗、数据管理入口、新标的后台自动尝试）
  _Requirements: 3.2, 3.3, 3.4_
  - 增强 `IndexLinkBatchDialog`：新增 `runOnlineOnOpen`（默认 false），未开启时与 v0.9.1 渲染/Key 完全一致；加「在线自动评估」按钮、进度 `i/N` 与取消（取消不写库）、来源中文 Chip 与 `reason` 展示、参考比例只读展示；在线评估后默认只勾 high，medium/low 不默认勾；合并在线新解析的指数到候选下拉。
  - 数据管理「对应指数 / 参考比例」区新增「自动关联指数」按钮（传 `runOnlineOnOpen: true`），原入口保留手工批量维护；单条/批量关联处显示当前来源与锁定标识，支持「解除锁定并恢复自动关联」。
  - 新添加非指数标的加入追踪且未绑定指数时，后台异步执行一次 `evaluateFor`，仅 high 自动落库，medium/low/none/异常静默写脱敏日志不打扰用户。

- [x] 1.7 Wave 1 集成与 widget 测试补齐
  _Requirements: 1.1, 1.2, 1.3, 1.4, 2.1, 2.2, 2.3, 2.4, 2.5, 3.2, 3.3, 3.4, 7.1_
  - `app` 新增 widget 测试：`IndexLinkBatchDialog` 原有用例断言不变通过；在线评估渲染来源/置信度/依据、默认只勾 high、取消后零写库、保存参数带 `automatic: true` 与 source；「解除锁定」按钮交互。
  - `data` 层把 Wave 1 各分支测试串成一条内存库集成链路（模拟基金 HTML + 股票行业 + BK 行情 + 相关性兜底 → 批量保存 → `indexCandidates` 与锁定字段正确）；运行 `packages/data` `dart test` 与 `app` `flutter test` 确保全绿。

## Wave 2：自动估值源（蛋卷）与 `V_auto` 内核（需求 4–5）

- [x] 2.1 实现 `DanjuanValuationProvider` 与历史/列表解析、限速与代码归一
  _Requirements: 4.1_
  - 新建 `packages/data/lib/src/valuation/danjuan_provider.dart`：`DanjuanIndexItem`、`DanjuanApi`、`HttpDanjuanApi`（可注入 `http.Client`，20s 超时、相邻请求 ≥300ms、复用 `withRetry`、UA 与 Referer 头）；拉列表 `/dj`、历史 `pe_history/{djCode}?day=all` 与 `pb_history/{djCode}?day=all`。
  - 实现 `normalizeDanjuanIndexCode`（SH/SZ 6 位与 CSI 6 位归一，港股/美股代码不截断）与毫秒时间戳转东八区 `YYYY-MM-DD` 纯函数（写不串日边界单测）；字段名按接口原拼写 `yeild` 映射 `dividendYield`，`pe_percentile`/`pb_percentile` 越界转 null。
  - 单测全部用本地 JSON 夹具与假 `http.Client`（覆盖 `day=all` 参数断言、5xx 重试后成功、`result_code` 错误抛可读异常），零真实外网请求。

- [x] 2.2 在 `core_calc` 实现滚动分位、`computeAutoLowRate` 与 `pbPrimary` 判定
  _Requirements: 4.3, 5.1, 5.2_
  - 新建 `packages/core_calc/lib/src/valuation_percentile.dart` 并导出：`rollingPercentileRank`（只取 `date <= asOf` 且在 `windowYears=10` 窗口内样本，`minYears=3` 或样本 <120 返回 null，`count(v <= x)/N` 夹 `[0,1]`，PE/PB ≤0 样本与截面剔除，闰日边界安全）。
  - 在 `thresholds.dart` 增加 `computeAutoLowRate({pePct, pbPct, divPct, required pbPrimary})`：非金融 `0.45/0.35/0.20`、金融周期 `0.15/0.65/0.20`，对应得分 `1−pePct`、`1−pbPct`、`divPct`；null/非有限/越界项分子分母同剔并归一，全无效返回 null；`divPct=null` 精确归一为 `0.5625/0.4375` 与 `0.1875/0.8125`。
  - 实现 `isPbPrimaryIndex`：`app_meta['valuation.pb_primary_codes']` 覆盖 → 蛋卷 `pb_flag` → 内置金融/周期代码与关键词集 → false。
  - 写边界单测：无未来函数（asOf 后追加极端值结果不变）、窗口跨度不足返回 null、`pePct=0.0`（最低分位是合法值，不等于缺失）与 null（缺失剔除）严格区分、各权重组合精确小数断言。

- [x] 2.3 实现本地↔蛋卷/代理匹配与 `AutoValuationService` 入库
  _Requirements: 4.2, 4.3, 4.4_
  - 实现本地指数 ↔ 蛋卷匹配（数字代码相等 → 归一化名称相等 → `valuation.proxy_map` ∪ 内置保守代理表 → 未覆盖 `covered=false`），返回 `isProxy` 与蛋卷来源代码/名称。
  - 实现 `AutoValuationService`：只拉传入 `localIndexCodes` 关联到的估值目标；为历史周频日期逐点用 `rollingPercentileRank` 算 `pePct/pbPct`（`divPct=null`），最新日期优先用列表分位；写 `fact_valuations`（`source='danjuan'`、`index_name` 为规范估值键、`pePct/pbPct/divPct` 与 `undervalueRatio` 入库，不混写 `pePbPct`）；代理估值只按真实估值指数存一份；`overwriteManual=false` 跳过非 danjuan 已有行并计数；写 `sync_logs(kind:'valuation')` 与 `app_meta['valuation.last_auto_sync_date']`；`written > 0` 时仅调一次 `invalidateCalc`（L4–L6）。
  - 单测用内存库验证手工行跳过/显式覆盖计数、代理一行落库与节流日期读写、分位无未来函数抽样核对。

- [x] 2.4 实现统一取值 `resolveValuationLowRate` 与估值键解析，收口三处加载点
  _Requirements: 4.5, 5.3, 5.4_
  - 在 `core_calc` 增加 `ValuationAlgo { legacy, autoV2 }`（存储字符串 `legacy` / `auto_v2` 互转）与 `resolveValuationLowRate`：compat 或 legacy 返回 `lowRate ?? computeUndervalueRatio(...)`；`v2 + autoV2` 有新分位时优先 `computeAutoLowRate`（非 null 即用），否则回退 `lowRate ?? computeUndervalueRatio(...)`。
  - 在 `data` 层实现 `effectiveValuationKey` 与 `resolveValuationKey`：代理指数映射到代理估值的规范估值键，普通指数沿用 `dim_indices.valuation_name` 非空优先否则 `name`。
  - 将 `CalcPipeline._loadValuations`、`backtest_service.dart`、`portfolio_queries.dart`（组合页健康项用 `mode=v2` + 当前 algo）三处重复 `?? computeUndervalueRatio` 替换为调用该共享函数，并利用 `codesByValName` 既有结构实现代理估值一对多分发、不重复写行；`ThresholdEngine` 签名不改。

- [x] 2.5 实现 `app_meta['valuation.algo_version']` 读写、L4–L6 失效与口径保护测试
  _Requirements: 5.4, 5.5, 7.2_
  - 实现 `ValuationAlgoSetting` 读写助手（键缺省返回 `auto_v2`）与 `AppController` 切换方法：写 `app_meta` 后调用一次 `invalidateCalc`（仅 L4–L6），不触发 L2/L3 账本重建；`CalcMode.compat` 恒忽略该键。
  - 补充测试：V 为 null（无估值关联指数）时 `ThresholdEngine` 走既有 BLANK/价格位置退化，决策每涨/每跌与买卖量不为 null/`—`；PBIX `compat` 模式在 `auto_v2` 设置下仍输出原 PBIX 口径数值；旧 manual/excel 行三新分位为 null 时输出与升级前完全一致；切换设置后 `recalc_queue` 入队不重复膨胀。

- [x] 2.6 补齐估值加载一致性、代理共享与算法切换的 data 层测试
  _Requirements: 4.2, 4.3, 4.4, 4.5, 5.3, 5.4, 7.1_
  - 编写内存库集成测试：两个本地指数配置同一代理蛋卷指数 → 只生成一条 `fact_valuations` 行 → `CalcPipeline` 加载后两个本地指数拿到相同 `lowRate` 与 V 口径；组合页 `_PortfolioBase.valuations` 健康项与管线 V 一致；`legacy` 与 `auto_v2` 切换后非 compat 计算变化符合预期，PBIX compat 对拍测试原断言全过。
  - 运行 `packages/core_calc` 与 `packages/data` 的 `dart analyze`（0 issue）与 `dart test`（全过）。

- [x] 2.7 Wave 2 内存库端到端联调测试
  _Requirements: 5.4, 5.5, 7.1_
  - 在 `packages/data` 用 `AppDatabase.memory()` 建完整链路：插入追踪标的与自动关联绑定 → `AutoValuationService`（假 `DanjuanApi`）写估值 → 跑 L4–L6 计算管线 → 检查 `fact_threshold_daily` / 决策结果非空、V 口径随 `auto_v2`/`legacy` 与手工行保护正确变化。
  - 再次确认既有 `core_calc` 45 条测试与 `data` PBIX 对拍基线零修改通过。

## Wave 3：同步编排、界面折叠与新旧口径对比（需求 5.5、6）

- [x] 3.1 接入 `AppController.syncAndCalc` 自动估值编排（节流、单指数容错、非阻断与合并重算）
  _Requirements: 6.1_
  - 在 `AppController` 增加 `AutoValuationService` 装配与 `syncAutoValuations({bool force = true, bool overwriteManual = false})` 方法；在 `syncAndCalc` 计算阶段前插入 `_syncAutoValuationIfNeeded`：仅 `auto_v2` 开启时执行，收集当前追踪范围关联到的本地估值指数代码（排除无代理的 `BK`）调用 `syncForIndices`，利用 `valuation.last_auto_sync_date` 当日节流。
  - 单指数拉取失败计入 `failedIndices` 继续其余；整体异常 catch + `redactErrorMessage` 写 `sync_logs`，显示非阻断提示「自动估值未完全更新，已沿用已有估值与价格位置继续计算」，绝不阻断后续行情同步与 L2–L6 计算；估值有写入时合并当次一次 L4–L6 重算。

- [x] 3.2 改造数据管理估值卡：自动估值摘要 + 算法切换 + 手工/自定义接口默认折叠
  _Requirements: 5.5, 6.2_
  - 在 `data_page.dart` 估值卡顶部新增自动估值摘要组件：显示当前算法版本、已覆盖估值的关联指数 X/Y、代理估值 Z 只、未覆盖 W 只代码（前若干 +「等 N 个」）与「未覆盖按价格位置计算，无需手工补录」说明、最近估值日期、「立即同步估值」按钮（`Key('valuation-sync-now')`）与进度、算法下拉选择器（`Key('valuation-algo-selector')`，切换调控制器写 `app_meta` 并触发 L4–L6 失效）。
  - 将原三项手工录入表单与原自定义 HTTP 接口地址/Token 设置整块包进默认收起的 `ExpansionTile`（`Key('valuation-manual-advanced')`，标题「高级：手工估值与自定义接口」），保留全部原控制器、校验、保存逻辑与原控件 Key。

- [x] 3.3 编写只读新旧口径对比脚本 `compare_valuation_algos.dart`
  _Requirements: 6.3_
  - 在 `packages/data/tool/compare_valuation_algos.dart` 实现参数/环境变量取库路径；安全保护：先把库复制到 `Directory.systemTemp` 临时副本，对副本只读查询，绝不写原库文件（不调用写库的 `CalcPipeline.run`）。
  - 内存分别构造 legacy `ValuationStore`（仅 `source != 'danjuan'` 记录 + legacy 公式）与 auto `ValuationStore`（danjuan 新记录 + 分位），用同一 `ThresholdEngine` / `DecisionEngine` 跑阈值与信号，输出各估值指数最新 V、近 250 日均值与中位 V、U 差值中位/P10/P90 与决策方向不一致标的-天数汇总；不输出持仓金额/股数/账号/姓名，只有显式 `--out` 才写临时文件，运行后清理临时库副本。

- [x] 3.4 更新估值卡与同步编排测试（折叠展开交互、非阻断容错）
  _Requirements: 6.1, 6.2, 7.1_
  - 更新 `data_page` 相关 widget 测试：参考 `trade_autosync_test` 先展开 `valuation-manual-advanced` 再对原控件做可见性/输入/保存断言；新增摘要指标渲染、算法选择器切换回调、「立即同步估值」按钮触发控制器方法断言。
  - 新增 `AppController` 测试：假自动估值服务在 `syncAndCalc` 中抛异常或部分指数失败时，行情同步与 L2–L6 计算仍被调用且不抛未捕获异常；当日非强制重复调用被节流，手动 force 绕过节流。
  - 运行 `app` `flutter analyze` 与 `flutter test` 全绿。

- [x] 3.5 在库临时副本实跑对比脚本并记录脱敏结论，确认阈值公式未改
  _Requirements: 6.3, 6.4, 7.3_
  - 在本机真实库的临时副本（或合成/脱敏副本）运行 `dart run tool/compare_valuation_algos.dart`，核对 V 差值区间、U 差值分布与信号变化计数输出合理且无异常栈/路径泄露；记录到实施 PR 描述或开发记录时只写区间化脱敏数字（如「V 差值中位数约 ±0.0x、P90 在 ±0.x 以内」），不贴真实持仓金额或盈亏。
  - `git diff` 核对 `ThresholdEngine.includePriceLowRatio` 与止盈/止损/减仓/建底仓公式行零改动，确认未自动重算改写历史已采纳建议（`suggestion_version`）表。

## Wave 4：全量回归、迁移实测、脱敏检查与文档收尾（需求 7）

- [x] 4.1 三侧全量静态检查与测试回归
  _Requirements: 5.3, 7.1_
  - 分别执行 `core_calc`、`data` 的 `dart analyze`（0 issue）+ `dart test`（全过）与 `app` 的 `flutter analyze`（0 issue）+ `flutter test`（全过），中文路径问题按 `tech.md` 用 `subst X:` 或 `tools/build_windows.ps1` 解决。
  - 确认 PBIX `compat` 对拍测试断言未删且全过、v0.9.1 `IndexLinkBatchDialog` 原有 widget 测试全过、手工估值与自定义接口原有校验测试全过。

- [x] 4.2 旧库副本 schema 3→4 迁移实测与覆盖/锁定终验
  _Requirements: 3.1, 7.2_
  - 在真实老库（schema 3）的**临时副本**（非原文件）上启动升级迁移，核对 `dim_instruments` 与 `fact_valuations` 行数与升级前一致、`PRAGMA quick_check` = `ok`、原 `index_code` / `ref_ratio` / `undervalue_ratio` 未变。
  - 复验手工锁定标的在批量自动关联、新标的后台尝试与「重新评估未锁定自动绑定」下均不被改写；非 danjuan 估值行在 `overwriteManual=false` 下零覆盖。

- [x] 4.3 推送红线脱敏自查与 Windows 打包及启动冒烟
  _Requirements: 7.3_
  - 按 `AGENTS.md`「推送 GitHub 前必须脱敏」红线检查 `git status` 与待提交 diff：不含 `tools/migration_data/*.csv`、数据库、xlsx/pbix、token/密钥、个人姓名/真实金额/本机绝对路径/机器名；扫描所有新增 fixture 与文档示例代码仅为公开指数代码或合成代码。
  - 运行 Windows release 构建（走 `subst X:` 或 `tools/build_windows.ps1`），用临时空目录配置分别跑「全新空库首次启动」与「老库副本迁移启动 + 模拟自动估值同步」冒烟，确认界面正常、异常不崩、日志脱敏。

- [x] 4.4 同步项目文档、steering 与台账
  _Requirements: 6.4, 7.4_
  - 按 `documentation.md` 清单更新：`docs/05` 第 9 节保留 legacy 公式并新增 `auto_v2` 公式、权重与缺失归一表（注明 U 与阈值公式未改）、`docs/04` 补 schemaVersion 4 与 5 个新列、`docs/06` 补自动估值同步节流/非阻断与 L4–L6 失效链路、`docs/07` 补自动关联弹窗在线模式、自动估值摘要与高级折叠区操作说明、`docs/02` R-02 备注改为自动抓取为主手工兜底。
  - 更新 `CHANGELOG.md`（Unreleased/新版本条目）、`README.md`（功能概览中指数关联与估值改为自动化）、`AGENTS.md`（必要时补口径红线/开关说明）、`docs/README.md`、`.kiro/steering/product.md`（核心能力中「股指估值人工录入」旧表述改为「蛋卷公开估值自动分位为主、手工兜底」）、`structure.md`（新增 valuation/calc 文件）、`tech.md`（修正滞后 schemaVersion 为 4、补蛋卷/F10/东财 f127 接口约束）。
  - 在 `docs/decision-log.md` 顺延当时最新编号登记 design §9 的 4 条决策草案（不占用 `v0.9.2` 预留号）；勾选本文件全部已完成任务，更新 `requirements.md` 顶部状态。

## Task Dependency Graph

```json
{
  "waves": [
    {"wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4", "1.5", "1.6", "1.7"]},
    {"wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4", "2.5", "2.6", "2.7"]},
    {"wave": 3, "tasks": ["3.1", "3.2", "3.3", "3.4", "3.5"]},
    {"wave": 4, "tasks": ["4.1", "4.2", "4.3", "4.4"]}
  ]
}
```

> 依赖说明：Wave 2 依赖 Wave 1 的 schemaVersion 4 新列与 `index_code` 自动绑定结果（代理分位 `pePct/pbPct/divPct` 落库依赖 `fact_valuations` 新列）；Wave 3 依赖 Wave 2 的 provider、`AutoValuationService` 与 `resolveValuationLowRate`；Wave 4 在 Wave 1–3 全部完成后收尾。
> 参考校验命令（若本机已安装 kiro-project-manager）：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v1.1-valuation-autolink`；未安装该脚本时用等价的 ID 覆盖、waves 与围栏配对自检脚本核对。
