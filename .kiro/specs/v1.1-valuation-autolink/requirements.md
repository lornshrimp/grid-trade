# v1.1 估值自动化与指数自动关联（valuation-autolink）— 需求（requirements）

> 状态：**已交付（23/23，2027-01-02；三件套齐备，`check-spec` 0 错误 0 警告）**。
> 前置：`v0.9.1-health-deepening`（已交付 10/10，提供本地名称匹配 `suggestLinkFor` 与 `batchUpdateIndexLinks` 批量写入）、`v0.9-portfolio-cockpit`（已交付 14/14）。`v1.0-ux-craft` 收尾中（32/33），本 spec 实施排在 `v1.0-ux-craft` 收口之后，避免在共享页面与台账上并发返工。
> 定位：自用为最高准则（`.kiro/steering/product.md` 定位准则）。目标是**取消日常手工录入估值、取消手工逐只绑定指数**；只改变「对应指数从哪来」与「低估比例 V 从哪来」，**不改 U（含价格低估比例）及止盈/止损/减仓/建底仓阈值的数学公式本身**，并完整保留 PBIX `compat` 对拍口径与手工兜底入口。
> 脱敏约束：本文件及同目录文档中的标的/指数代码均为公开证券代码或纯合成代码；示例金额只用合成值，不出现真实流水、持仓金额、账号、姓名、券商个人名称或本机绝对路径。

## 背景与问题

1. 估值目前靠东方财富 App「指数估值」页手工抄录 PE/PB 百分位、ROE、景气度三项，再由 `computeUndervalueRatio` 合成低估比例 V。仓库 `docs/04` 记录约 8,000 行估值中 ROE 仅约 2,500 行、景气度仅约 2,000 行，多数行实际退化为 `1 − PE/PB百分位`。
2. 旧公式中 `ROE/30%` 是绝对水平而非历史分位（低 ROE 行业天然得分低、高 ROE 行业天然得分高，跨行业不可比）；PE/PB 缺失但 ROE 非空时按 `1 − (pePbPct ?? 0)` 把空缺当成 0% 分位，导致 V 虚高。景气度 0–100 缺乏客观统一口径。
3. 指数关联目前依赖 `suggestIndexLinks()` 的本地字符串匹配，候选池仅来自本地 `dim_indices` 与指数型标的；名称不含指数名的个股与行业基金难以自动绑定，存量未绑定标的仍需人工逐个处理。
4. 代码现状事实（2027-01-01 核查）：`database.dart` 当前 `schemaVersion = 3`；`fact_valuations` 主键为 `(indexName, date)`，估值通过 `dim_indices.valuation_name` 与指数代码关联；`CalcPipeline._loadValuations`、`backtest_service.dart`、`portfolio_queries.dart` 三处各自写了 `undervalueRatio ?? computeUndervalueRatio(...)` 合成逻辑；`ValuationSyncService` 已支持 `source='api'` 与 `overwriteManual=false` 保护，但要求手工填写自定义 HTTP 接口地址，默认未启用。

## 需求 1：基金 / ETF 的自动指数关联（官方档案优先）

**用户故事**：我添加或持有一只指数基金/ETF 时，软件直接读它的基金档案「跟踪标的」帮我绑好对应指数，不再靠名字猜，也不用我去下拉框里找。

**验收标准**

1.1 数据层提供基金档案模型与 provider 接口（便于单测注入假实现、不联网）：`FundProfile{fcode, name, fundType, benchmarkText, trackingTargetText}`；天天基金 F10 基本概况页 `https://fundf10.eastmoney.com/jbgk_{code}.html` 的 HTML 解析为纯函数 `parseFundProfileHtml(html, code)`，用正则提取「基金类型」「跟踪标的」「业绩比较基准」字段（去 HTML 标签、解常见实体、trim），响应按 meta/响应头声明解码（utf-8 或已有 `fast_gbk`）；字段缺失时对应属性为 null，不抛异常、不引入新第三方依赖。

1.2 基金关联候选生成规则：
  - 优先用 `trackingTargetText`（跟踪标的）：能唯一解析到可交易行情的指数代码且指数名明确时为 `high`（`linkSource = f10_benchmark`）；
  - `trackingTargetText` 为空或无法解析时，解析复合 `benchmarkText`（形如「指数A收益率×80% + 指数B×20%」）：提取各段权重百分比，剔除存款/活期/货币/纯债券利率段落，取权益类权重最高的一段且权重 ≥ 60% 时给出 `medium`（`linkSource = f10_benchmark`），其余比例结构或全空给出 `low`/`none`；
  - 所有依据文案 `reason` 用一句中文写明（例如「基金档案跟踪标的：沪深300指数 → 000300」），不用裸英文异常或黑盒分数代替理由。

1.3 指数名称/代码解析与行情可用性闸口：解析跟踪标的名称时，先匹配本地 `indexCandidates()` 与蛋卷估值指数表（支持 `SH000300 → 000300`、`SZ399986 → 399986`、`CSI930652 → 930652` 的代码归一），再通过既有东财 `searchSymbols` 在线搜索确认正式指数代码；**只有目标指数能通过现有 `MarketSyncService` / 东财指数日线接口实际拉到日 K 时，才允许按 `high` 自动落库**；名称匹配到指数但行情验证失败（如海外/港股特殊代码无法取数）降级为 `medium` 仅作待确认候选，绝不写入拉不到行情的指数。

1.4 关联持久化与手工锁保护：扩展 `IndexLinkBatchEdit`（新增可选 `source`，默认 `manual`）及 `batchUpdateIndexLinks`：调用方手工在弹窗保存时写 `index_link_source='manual'`、`index_link_locked=true`；自动服务写入时写实际来源名且 `index_link_locked=false`。自动关联默认**只处理未绑定且未手工锁定的非指数标的**，不清除已有绑定、不覆盖 `index_link_locked=true` 的行；自动关联**永不改动非空 `refRatio`（CKBL）**，原值为 null 时也保持 null（首版不自动改参考比例）。变更后沿用既有语义：整批只清一次 L4–L6 水位与物化、入队一次，返回 `needsIndexSync` 供上层统一触发 `syncAndCalc`。

## 需求 2：个股的自动指数关联（行业归属优先，相关性兜底）

**用户故事**：我持有的个股没有一个「跟踪指数」，软件按它所属的行业帮我关联到能代表该行业估值与价格水位的指数；行业信息拿不到时，用历史走势相关性给我一个可参考的候选。

**验收标准**

2.1 个股行业归属与估值行业映射：在 `EastMoneyProvider` 增加个股所属行业查询（`push2` `stock/get` 字段 `f127`，如公开代码 600519 返回「白酒Ⅱ」），带既有超时/限速/重试与脱敏错误；提供纯函数 `normalizeIndustryName`（去首尾空白与 `Ⅱ`/`Ⅲ` 罗马数字后缀）。内置一张**保守的默认「行业 → 有自动估值源的行业指数」映射表**（初始至少覆盖银行、证券、白酒、主要消费、医药医疗、半导体/电子、军工、煤炭、有色金属、新能源、家电、房地产等行业，完整初表见 `design.md` §4.3），并允许 `app_meta['valuation.industry_map']` JSON 覆盖。行业名归一后唯一命中该映射表、且目标指数通过行情可用性闸口（AC 1.3）时为 `high`（`linkSource = industry_map`），可自动落库。

2.2 东财行业板块（`BK`）兜底与行情支持：当行业未命中估值行业映射表、或目标估值指数不可用时，查东财行业板块列表接口（`clist` `fs=m:90+t:2`），行业名精确归一后**唯一**匹配到 `BKxxxx` 板块时以该板块为候选（`linkSource = industry_bk`，唯一精确命中给 `high`，匹配到多个不同板块或仅模糊相似给 `low` 不自动写）。支持 `BK` 代码行情链路：`EastMoneyProvider.secId('BK0475', isIndex: true)` 返回 `90.BK0475`（K 线请求必须带 `beg`/`end`），`BK` 指数行情只走东财源（不轮换到不识 BK 代码的腾讯备源）；`BK` 指数写入 `dim_indices`（`investType='指数'`）后可被 `indexCandidates()` 列出并正常同步日线，不混入普通股票/基金计算。无自动估值的行业板块按 AC 4.2 代理规则或 V 缺失 BLANK 价格位置处理。

2.3 相关性兜底（仅 medium/low，不静默自动落库）：对 AC 1.2、2.1、2.2 与 AC 2.4 名称匹配均未给出可自动写入的 `high` 的标的，用本地 `fact_quote_adj.qfqClose` 计算标的与候选指数最近 250 个共同交易日（最少 120 日，不足返回 null）的日收益率 Pearson 相关系数；候选指数池 = 本地 `dim_indices` 中有行情的指数 ∪ 默认主要宽基指数。取相关系数最高者：若 `corr ≥ 0.75` 且领先第二名 `≥ 0.05` 给 `medium`（`linkSource = correlation`），否则 `low` 或 `none`（仍给最佳候选但 `reason` 写明相关性数值偏低/差距过小，不默认勾选）。相关性候选只进入待确认列表，不自动写库。

2.4 本地名称匹配置于末位兜底：现有 `suggestLinkFor` 与 `suggestIndexLinks` 保留可用（不破坏既有单测）；在新的自动关联服务中仅当 F10 与行业路径均无结果时调用。原名称匹配 `high` 且通过 AC 1.3 行情闸口的可自动写入（`linkSource = name_match`），名称匹配 `medium`/`low` 只作待确认候选不自动写。

2.5 相关性纯函数可测：`pearsonCorrelation(List<double> a, List<double> b)`（等长、长度 <2 或任一序列方差为 0 时返回 null）放在 `packages/data` 纯 Dart 文件中，单测用合成序列覆盖完全正相关（=1）、负相关（=−1）、近零相关、常数序列（null）与共同日期交集对齐逻辑。

## 需求 3：自动关联的触发、界面与可追溯

**用户故事**：存量未绑定的持仓我能一键跑出建议并看到理由；新添加的标的最好后台自动就绑好；软件自己能判断错的，我改过一次之后它别再给我改回去。

**验收标准**

3.1 数据库轻量迁移（schemaVersion 3 → 4，仅加列不改旧数据）：`dim_instruments` 新增 `index_link_source`（TEXT 可空）与 `index_link_locked`（BOOL 默认 false）；`fact_valuations` 新增 `pe_pct`、`pb_pct`、`div_pct`（三个 REAL 可空，存 PE/PB/股息率的历史分位，`pe_pb_pct` 旧列语义保持不变、不混写新分位）。迁移后旧表行数与关键字段不变，`build_runner` 重新生成 `database.g.dart`。

3.2 存量一键自动关联弹窗：数据管理「对应指数 / 参考比例」区新增主按钮「自动关联指数」，复用/增强 `IndexLinkBatchDialog`（新增可选参数 `runOnlineOnOpen`，默认 `false`；弹窗内也可手动点「在线自动评估」触发）。**未触发在线评估前，弹窗展示与既有 v0.9.1 行为保持一致**；触发在线评估后对未绑定（或开启「包含已自动绑定但未锁定」选项）的非指数标的逐只评估，显示进度 `i/N` 与「取消」按钮（取消后已返回结果保留可查看、不写库），相邻网络请求限速 ≥ 300ms、并发上限 ≤ 2。列表每行显示当前绑定、建议指数、来源中文标签（基金跟踪标的 / 行业映射 / 行业板块 / 相关性 / 名称匹配）、置信度 Chip、依据文案与参考比例展示；**默认只勾选 `high`**，`medium`/`low` 默认不勾选但可手勾或下拉改选；保存只提交勾选行并复用 `batchUpdateIndexLinks`，需要新指数行情时关闭后触发一次 `syncAndCalc`。

3.3 新添加标的的后台自动尝试：通过「添加标的」弹窗成功加入追踪的非指数标的，若当前未绑定对应指数，后台自动执行一次 `evaluateFor`（不阻塞添加动作与弹窗关闭）；返回 `high` 时自动写入关联并随下一次同步补指数行情，返回 `medium`/`low`/`none` 或网络失败时静默保留未绑定（只记脱敏日志），不弹打断式报错。

3.4 来源展示与手工改绑入口：在指数关联维护界面（单条 `IndexLinkDialog` 或批量弹窗行详情）能查看当前关联来源与锁定状态（如「手工指定（已锁定，自动任务不改）」或「基金跟踪标的」）；任何通过单条/批量手工保存的改绑自动置为手工锁定；提供「解除锁定并恢复自动关联」操作（清除 lock 并将下次自动评估纳入范围，不清除原关联直至新建议保存）。

## 需求 4：自动估值数据获取（蛋卷公开接口，零配置）

**用户故事**：关联好指数后，软件自己从公开接口拉 PE/PB 估值和分位数据写进估值表，我不填接口地址、不填 token、不抄数字。

**验收标准**

4.1 免配置 `DanjuanValuationProvider`：支持拉取列表 `GET https://danjuanfunds.com/djapi/index_eva/dj`（含 `index_code`、`name`、`pe`、`pb`、`pe_percentile`、`pb_percentile`、`yeild`、`pb_flag`、`begin_at` 等字段）与历史序列 `GET .../index_eva/pe_history/{djCode}?day=all`、`.../pb_history/{djCode}?day=all`。复用项目 `http` 与 `http_retry.dart` 风格：超时 20 秒、相邻请求间隔 ≥ 300ms、5xx/429 指数退避重试、非 200 与 JSON 解析失败抛可读 `ValuationException`（经 `redactErrorMessage` 处理）；构造函数支持注入 `http.Client` 便于测试；单测全部使用本地 JSON 夹具 + 假 `http.Client`，**单元测试与 CI 测试零真实外网请求**。提供纯函数 `normalizeDanjuanIndexCode`（`SH000300→000300`、`SZ399986→399986`、`CSI930652→930652`，非沪深 A 股指数代码单独处理不强行截断）。

4.2 本地指数与估值源的匹配/代理规则：匹配顺序为 ① 本地指数数字代码与蛋卷 `index_code` 归一后相等 → 直接命中（非代理）；② 归一化名称与蛋卷 `name` 完全一致 → 直接命中；③ 未直接命中时查代理映射表（内置保守默认表 ∪ `app_meta['valuation.proxy_map']`，结构 `{本地指数代码: 蛋卷index_code}`）→ 命中给 `isProxy=true` 与代理来源代码/名称；④ 都不命中 → `covered=false`，不写入任何估值行，界面如实显示「自动估值源未覆盖，按价格位置计算」，不伪造 ROE 或景气度。

4.3 历史分位纯函数（无未来函数）：`core_calc` 新增 `rollingPercentileRank`（输入有序或无序 `(date, value)` 历史序列、截面日期 `asOf`、`windowYears=10`、`minYears=3`）：仅取 `date <= asOf` 且落在滚动 `windowYears` 窗口内的样本，剔除无效值；窗口内样本最早与最晚日期跨度不足 `minYears` 年（或样本数 < 120）返回 null；分位定义为 `count(value <= x) / N` 并夹在 `[0, 1]`。回填历史周频估值点时为每个截面日期用截至该日的窗口计算 `pePct`/`pbPct`；最新截面可用列表 `pe_percentile`/`pb_percentile`（须落在 0–1，否则用历史序列自算值）。**股息率分位 `divPct` 在只有当日股息率 `yeild` 而无股息率历史序列时写 null**（后续若接入股息率历史序列，填入 `div_pct` 即自动按 AC 5.1 恢复三项权重，无需改算法代码）。

4.4 估值入库与手工保护：`AutoValuationService` 将自动估值写入 `fact_valuations`，`source='danjuan'`，`pe_pct/pb_pct/div_pct` 与 `undervalue_ratio`（写入时按 `computeAutoLowRate` 算出的值）同步落列，`pePbPct` 列不混写（保持 null 或旧语义）。`fact_valuations.index_name` 使用**规范估值键**（直接命中的本地估值名称，或代理估值在本地对应的规范估值名称；详细规则见 `design.md` §5.3），保证 `_loadValuations` 的键映射能命中；代理估值只按真实估值指数存一份，不复制成多行。默认 `overwriteManual=false`：同一 `(indexName, date)` 已存在 `source != 'danjuan'`（如 manual/excel/migration）的行跳过并计入 `skippedManual`；仅显式传 `overwriteManual=true` 才覆盖。批量写入结束后写 `sync_logs`（kind `valuation`）与 `app_meta['valuation.last_auto_sync_date']`；**当 `written > 0` 且写入/改动了早于或等于当前计算覆盖范围的估值日期时，触发一次 `invalidateCalc`（仅失效 L4–L6，不动 L2/L3 账本）**，与紧随其后的计算步骤合并为一次重算，不重复触发。

4.5 代理估值的一对多共享：在 `data` 层提供统一的估值键解析（纯函数/静态方法），使多个本地指数若配置了同一个代理蛋卷指数，读取估值时解析到同一个 `fact_valuations.index_name` 键，并利用 `codesByValName` 既有的一对多结构把同一份估值分发给所有映射到该估值键的本地指数代码，同时兼容未走代理的普通本地指数（`dim_indices.valuation_name` 非空优先、否则 `dim_indices.name`）。修改 `_loadValuations` 与组合页估值查询时保持非代理旧数据的映射结果与现状完全一致。

## 需求 5：自动低估比例算法（`V_auto`）与统一取值口径

**用户故事**：有了自动分位数据后，低估比例 V 自动反映「当前估值比过去 10 年便宜多少」，不再受 ROE 绝对值高低和主观景气度干扰；旧 Excel/PBIX 口径仍然能对拍。

**验收标准**

5.1 `core_calc` 纯函数 `computeAutoLowRate({double? pePct, double? pbPct, double? divPct, required bool pbPrimary})`：
  - 三项基础权重（对应得分分别为 `1 − pePct`、`1 − pbPct`、`divPct`）：`pbPrimary=false` 时为 `0.45 / 0.35 / 0.20`；`pbPrimary=true` 时为 `0.15 / 0.65 / 0.20`；
  - 任一输入为 null、非有限数或超出 `[0,1]` 时，该项权重从分子与分母同时剔除，剩余项按 `w_i / Σw` 归一后加权平均；三项全无效返回 null；返回值夹在 `[0,1]`；
  - 当前自动源 `divPct=null` 时自然归一为：`pbPrimary=false` 即 `0.5625×(1−pePct) + 0.4375×(1−pbPct)`，`pbPrimary=true` 即 `0.1875×(1−pePct) + 0.8125×(1−pbPct)`；无 `ROE/30%`、无绝对水平项、缺失永不当作 0% 分位。

5.2 `pbPrimary`（PB 主导）判定：纯函数 `isPbPrimaryIndex(indexCode, {pbFlagFromSource, overrideCodes, defaultKeywordsOrCodes})`——`app_meta['valuation.pb_primary_codes']`（JSON 数组，本地指数代码）显式配置优先；其次采用蛋卷列表 `pb_flag`（缓存于 `app_meta['valuation.dj_index_meta']`）；仍无则回退内置金融/周期行业关键词或代码默认集（银行、券商/证券、保险、地产、煤炭、钢铁、有色、化工、建材等）；再取不到默认 `false`。结果可单测。

5.3 统一估值取值纯函数 `resolveValuationLowRate`（放 `core_calc`，签名用纯标量参数、不依赖 Drift 类型）：
  - 输入含 `mode`（`CalcMode`）、`algo`（`ValuationAlgo { legacy, autoV2 }`）及记录各原始字段（`lowRate, pePbPct, roe, prosperity, pePct, pbPct, divPct, pbPrimary`）；
  - 当 `mode == CalcMode.compat` **或** `algo == legacy`：返回 `lowRate ?? computeUndervalueRatio(pePbPct:, roe:, prosperity:)`（旧口径行为与现状完全一致）；
  - 当 `mode == CalcMode.v2` 且 `algo == autoV2`：若 `pePct/pbPct/divPct` 至少一项有效非空，返回 `computeAutoLowRate(...)`（结果非 null 即采用）；若新分位全空或 `computeAutoLowRate` 返回 null，回退 `lowRate ?? computeUndervalueRatio(...)`；
  - 旧 manual/excel/migration 行没有新分位（三列 null），因此即使 `autoV2` 下取值也与现状 100% 一致。

5.4 三处估值加载收口且结果一致：`CalcPipeline._loadValuations`、`backtest_service.dart` 估值加载与 `portfolio_queries.dart` 组合页「估值分位」健康项三处，全部改为调用同一个 `resolveValuationLowRate`（配 `resolveValuationKey` 代理键解析），删除三处散落的重复 `?? computeUndervalueRatio` 分支；组合页健康项按 `CalcMode.v2` + 当前 `valuation.algo_version` 取 V。当某标的关联指数无估值（V 为 null）时，U 继续按既有 DAX BLANK 语义退化为自身价格位置（或回退均值规则）计算，决策结果每涨/每跌、买卖量**不因 V 缺失而变成 null/`—`**（沿用现有回归断言）。

5.5 算法版本开关与默认：`app_meta['valuation.algo_version']` 取值 `auto_v2` / `legacy`，键不存在时按 `auto_v2` 处理（升级后默认启用新算法）；提供读写方法与切换入口。切换算法版本时调用 `invalidateCalc` 使 L4–L6 失效并在下一次计算统一重算（不触发 L2/L3 账本重建）；`CalcMode.compat`（PBIX 对拍）无视该键恒按 AC 5.3 的 compat 分支走旧规则，既有 PBIX 对拍测试断言不受影响。

## 需求 6：自动同步编排、手工降级与新旧口径对比

**用户故事**：每天点「同步行情并计算」时估值也顺手更新；接口挂了照样能出今日决策；切换新算法前我能先看到新旧口径差多少。

**验收标准**

6.1 跟随「同步行情并计算」自动更新估值：在 `AppController.syncAndCalc`（或统一调度入口）中，当 `valuation.algo_version == auto_v2` 时，在计算阶段前先尝试执行自动估值同步——**只针对当前追踪范围实际关联到的估值指数集合拉取**（1 次列表请求 + 覆盖到的 K 个估值指数历史序列，不全量拉无关指数）；按 `valuation.last_auto_sync_date` 做自然日节流：同一自然日已完成过自动同步且非手动强制刷新时跳过历史重复拉取（首次同步需回填历史分位故拉历史）。单指数历史拉取失败只记录失败列表并继续其余指数；整体异常被捕获、经 `redactErrorMessage` 写 `sync_logs`，弹非阻断提示「自动估值未完全更新，已沿用已有估值与价格位置继续计算」，**绝不阻断后续行情同步与 L2–L6 计算**。提供手动「立即同步估值（强制刷新）」入口绕过当日节流。

6.2 数据管理估值卡改版（默认零手工）：估值卡顶部展示自动估值摘要（当前算法版本、已覆盖估值的关联指数数 X / 已关联指数总数 Y、其中代理估值 Z 只、未覆盖 W 只及列表、最近估值日期、「立即同步估值」按钮与进度）；原「PE/PB 百分位 / ROE / 景气度手工录入表单」与「自定义 HTTP 估值接口地址 / Token」整体放入默认收起的 `ExpansionTile`「高级：手工估值与自定义接口」。折叠仅改变默认显隐，不删除原有功能、字段校验与原控件 Key；既有测试在展开该折叠后仍能操作原控件（参考 v1.0 Wave 5.7 `trade_autosync_test` 先展开再填的做法）。

6.3 只读新旧口径对比脚本：新增 `packages/data/tool/compare_valuation_algos.dart`，支持通过参数或环境变量指定数据库路径，**以只读方式打开（或先复制到临时目录后操作临时副本），严禁直接写入用户当前正在使用的数据库文件**。脚本在内存中分别构造 `legacy` 与 `auto_v2` 两套 `ValuationStore` 调用同一套 `ThresholdEngine` / 计算内核，输出：① 各关联估值指数的 `V_legacy` 与 `V_auto`（最新值、近 250 交易日均值与中位数）；② `U`（含价格低估比例）差值分布（中位数、P10、P90）；③ 买卖方向/建议标签发生变化的标的-交易日数量汇总。不在标准输出打印持仓金额、股数、账号或姓名；默认只打印到控制台，`--out` 显式指定时才写临时文本文件；对拍结论写入仓库文档时只用区间化/合成示例数字。

6.4 计算内核公式边界声明：`ThresholdEngine.includePriceLowRatio`（U）及止盈/止损/减仓/建底仓阈值公式代码不做数学改动（本次仅 `ValuationStore` 中 `lowRate` 的来源由 5.4 统一解析给出）；本 spec 不自动重估历史正式建议版本（`suggestion_version`），新计算结果只体现在当前增量/全量重算与回测对比中，文档中说明这一点避免用户误以为历史已采纳建议被改。

## 需求 7：质量、迁移与文档收尾

**用户故事**：升级后老库数据不丢、PBIX 对拍不坏、公开仓库里没有任何我的真实数据。

**验收标准**

7.1 三侧自动化检查全绿：`packages/core_calc` `dart analyze` 0 issue 且 `dart test` 全过；`packages/data` `dart analyze` 0 issue 且 `dart test` 全过（既有实盘跳过条件不新增对真实个人数据的硬依赖）；`app` `flutter analyze` 0 issue 且 `flutter test` 全过（中文路径构建按 `tech.md` 走 `subst X:` 或 `tools/build_windows.ps1`）。原 PBIX `compat` 对拍测试与 v0.9.1 `IndexLinkBatchDialog` 既有测试不删除有效断言且全部通过。

7.2 迁移与锁定保护测试：覆盖 schemaVersion 3 → 4 升级（老行 `index_link_source` 为 null、`index_link_locked` 为 false、`pe_pct/pb_pct/div_pct` 为 null，行数不变）；`index_link_locked=true` 的标的在批量自动应用与后台自动尝试中均被跳过；手工改绑后自动置锁，解除锁定后可再次被自动任务更新；`fact_valuations` 中 `source != 'danjuan'` 行在 `overwriteManual=false` 下不被覆盖。

7.3 脱敏与推送红线自查：所有新增测试夹具、spec、design、文档示例只使用公开指数/基金代码与合成金额/合成名称（默认忽略代码 `949999` 等合成示例口径），不含真实流水、持仓金额、成交编号、账户、个人姓名、本机绝对路径、机器名、接口 Token；不提交 `.gitignore` 已排除的 `tools/migration_data/*.csv`、数据库、`.xlsx`、`.pbix` 或密钥文件。任何推送到 GitHub 的动作前按 `AGENTS.md`「推送 GitHub 前必须脱敏」红线检查暂存区并扫描（本 spec 编写阶段不执行推送）。

7.4 文档与配置同步（实施收尾时完成）：按 `.kiro/steering/documentation.md` 清单更新：`docs/05` 第 9 节追加 `auto_v2` 公式与缺失归一说明（保留 legacy 公式）、`docs/04` 补 schemaVersion 4 加列说明、`docs/06` 补估值自动同步与 L4–L6 失效链路、`docs/07` 补自动关联弹窗与自动估值摘要操作说明、`docs/02` R-02 备注改「自动抓取为主、手工兜底」、`docs/decision-log.md` 顺延最新编号登记关键取舍（含 `v1.1` 编号不占用 `v0.9.2` 分类目标预留号）、`CHANGELOG.md`、`README.md`、`AGENTS.md`、`docs/README.md` 及 `.kiro/steering/{product,tech,structure}.md`（顺带修正 `tech.md` 中滞后的 schemaVersion 数值为 4，更新 product.md 核心能力中「股指估值人工录入」的旧表述）。完成 Windows release 构建与临时空库/库副本启动冒烟，并勾选 `tasks.md` 与更新本文件状态。

## 非目标（Out of Scope）

- 不改 U、止盈/止损/减仓/建底仓阈值的公式结构与 `0.67` 底仓基准比例；不自动修改 `refRatio`（CKBL）。
- 不做赛道/主题自定义标签与目标占比（仍为预留的 `v0.9.2`）；不做现金/场外总资产、收益归因、月度报告、决策-成交一致率（仍为 `v0.10` 候选）。
- 不做场外基金净值估值（QDII 仅按可取的指数行情处理）、不接券商交易接口、不做盘中分钟级实时估值推送、不引入机器学习黑盒估值模型或新的第三方网络/HTML 解析依赖。
- 不删除手工估值录入与既有自定义 HTTP 估值适配器，仅将其降级为默认折叠的高级兜底。
