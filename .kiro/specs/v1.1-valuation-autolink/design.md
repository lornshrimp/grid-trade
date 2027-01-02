# v1.1 估值自动化与指数自动关联（valuation-autolink）— 设计（design）

> 状态：**设计完成，待实施**，2027-01-01。对应需求见同目录 `requirements.md`（需求 1–7，共 31 条验收标准）；任务拆分见 `tasks.md`（4 个 Wave，23 项任务）。
> 实施前置：`v1.0-ux-craft` 收口后开工。设计已核对代码现状：`database.dart` `schemaVersion = 3`、`ThresholdEngine` 从 `ValuationStore` 读 `ValuationRecord.lowRate`、`CalcPipeline._loadValuations` 通过 `dim_indices.valuation_name` 映射 `fact_valuations.index_name`。

## 1. 总体设计原则

1. **只换数据与入口，不改阈值公式数学结构**：U 与止盈/止损/减仓/建底仓公式在 `ThresholdEngine` 中原样不动。本 spec 只改变两件事：① `dim_instruments.index_code` 由自动服务给出建议并写入；② 传给 `ValuationRecord.lowRate` 的数值由统一函数 `resolveValuationLowRate` 按口径版本解析。
2. **`core_calc` 单一事实源、纯函数可测**：分位计算、缺失权重归一、新旧口径选择都放 `core_calc`（纯 Dart，无 Flutter / Drift / 网络 IO）；`data` 只负责抓数、落库与把原始字段传给 `core_calc`。
3. **PBIX 对拍与旧历史零回归**：`CalcMode.compat` 或 `legacy` 开关下走原 `lowRate ?? computeUndervalueRatio` 路径；旧的 manual/excel/migration 行三列新分位为 null，即便在 `auto_v2` 下也回退到原值。原 `IndexLinkBatchDialog` 默认构造行为不变。
4. **证据强度决定自动化程度**：硬证据（基金档案跟踪标的、个股行业精确映射）→ `high` 自动落库；弱证据（复合基准拆权重、相关性拟合、名称模糊相似）→ `medium`/`low` 进待确认列表，由人一键勾选。手工改过一次即加锁，自动任务永不回改。
5. **零新增依赖**：网络只用现有 `http` + `http_retry.dart`；HTML 用有界正则提取字段（不引 `html` 包）；字符集用现有 `fast_gbk` 兜底；`BK` 板块 K 线复用现有东财 `kline/get` 通道。

## 2. 数据模型与迁移（schemaVersion 3 → 4）

### 2.1 表结构变更（仅加列，全部有默认值或允许 NULL）

| 表 | 新增列（Drift getter / SQLite 列名） | 类型与默认 | 用途 |
|---|---|---|---|
| `dim_instruments` | `indexLinkSource` / `index_link_source` | `TEXT NULL` | `manual`（手工指定）/ `f10_benchmark` / `industry_map` / `industry_bk` / `correlation` / `name_match`；老数据迁移后为 null |
| `dim_instruments` | `indexLinkLocked` / `index_link_locked` | `BOOL NOT NULL DEFAULT false` | 手工锁：true 时自动任务一律跳过 |
| `fact_valuations` | `pePct` / `pe_pct` | `REAL NULL` | PE（TTM）滚动历史分位（0–1），与旧 `pe_pb_pct` 分开存，不混语义 |
| `fact_valuations` | `pbPct` / `pb_pct` | `REAL NULL` | PB 滚动历史分位（0–1） |
| `fact_valuations` | `divPct` / `div_pct` | `REAL NULL` | 股息率滚动历史分位（0–1）；首版自动源无股息率长历史时写 null，按缺失归一 |

迁移实现（`database.dart`）：
- `schemaVersion` 改为 `4`；`onUpgrade` 新增 `if (from < 4) { ... }`，用 Drift `m.addColumn(...)` 依次加以上 5 列。
- 不改主键、不改旧列类型、不重写任何旧行；迁移后既有 `dim_instruments.index_code` / `ref_ratio` 与 `fact_valuations.undervalue_ratio` 原封不动。
- 在 `packages/data` 执行 `dart run build_runner build` 重新生成 `database.g.dart`；新增迁移测试验证行数、默认值及 `PRAGMA quick_check`。
- `.kiro/steering/tech.md` 表格中的 `schemaVersion` 旧描述（写的是 2）在任务 4.4 一并更正为 4。

### 2.2 `app_meta` 键清单（不建额外配置表）

| Key | Value 格式 | 默认 / 读取规则 | 说明 |
|---|---|---|---|
| `valuation.algo_version` | `auto_v2` 或 `legacy` | 缺省视为 `auto_v2` | 日常 `v2` 模式低估比例合成口径；`compat` 模式忽略此键 |
| `valuation.last_auto_sync_date` | `YYYY-MM-DD` | 空 = 从未同步 | 自动估值自然日节流依据（手动强制刷新不受限） |
| `valuation.proxy_map` | JSON 对象 `{本地指数代码: 蛋卷index_code}` | `{}` | 代理估值映射，覆盖或并入内置保守默认表（AC 4.2） |
| `valuation.industry_map` | JSON 对象 `{归一后行业名: 本地指数代码}` | `{}` | 行业映射表的自定义覆盖/扩展项 |
| `valuation.pb_primary_codes` | JSON 字符串数组 `["代码", ...]` | 空 = 未显式覆盖 | 显式指定哪些本地指数按 PB 主导权重（AC 5.2） |
| `valuation.dj_index_meta` | JSON `{djCode: {name, pbFlag, updatedAt}}` | `{}` | 缓存蛋卷列表的 `name` / `pb_flag`（约 63 项，很小），供离线名称匹配与 `pbPrimary` 判定 |

## 3. 指数自动关联设计（需求 1–3）

### 3.1 模块划分与接口（`packages/data/lib/src/`）

1. **`market/eastmoney_provider.dart`（小改）**
   - `secId` 最前面加分支：`if (c.startsWith('BK')) return '90.$c';`，使 `fetchIndexBars('BK0475')` 走 `secid=90.BK0475`（现有 `_getKline` 已固定传 `beg` 与 `end`，实测可返回 2000 年以来完整日线；不传 `beg/end` 会返回 `rc:102`）。
   - 新增 `Future<String?> fetchStockIndustryName(String code)`：请求 `push2.eastmoney.com/api/qt/stock/get`（`secid=secId(code)`、`fields=f57,f58,f127`），复用类内 `_getWithRetry` 与缓存/限速，返回 `data['f127']`（如「白酒Ⅱ」），失败抛 `MarketException`（上层捕获）。
2. **`market/market_fallback.dart` 与 `market_sync.dart`（小改）**
   - 指数代码以 `BK` 开头时，`MarketFallbackProvider` 不轮换到腾讯源（腾讯指数代码体系不认 `BK`），直接固定用东财 provider 拉取；若东财失败按普通同步异常记录并在 `sync_logs` 写脱敏原因。
   - `MarketSyncService` 同步指数列表中来自 `dim_indices` 的 `BK` 代码时，`fact_quote_raw` 写入 `code = 'BK0475'`（`fact_quote_adj` 因指数因子为 1，沿用 `_syncIndex` 既有写入逻辑）。
3. **`calc/link_providers.dart`（新增）**
   ```dart
   class FundProfile {
     const FundProfile({required this.code, this.name, this.fundType, this.benchmarkText, this.trackingTargetText});
     final String code; final String? name; final String? fundType;
     final String? benchmarkText; final String? trackingTargetText;
   }
   abstract class FundProfileProvider {
     Future<FundProfile?> fetchProfile(String code);
   }
   abstract class StockIndustryProvider {
     Future<String?> fetchIndustryName(String code); // 委托 EastMoneyProvider.fetchStockIndustryName
   }
   ```
   - `TiantianFundProfileProvider implements FundProfileProvider`：请求 `https://fundf10.eastmoney.com/jbgk_$code.html`（Headers 带浏览器 `User-Agent`，超时 20s，调用前 `_pace` 保证 ≥300ms 间隔，429/5xx 走 `withRetry`）。检测响应头 `charset` 或 HTML `<meta ... charset=...>`：含 `gb` 用 `fast_gbk` 解码，否则 UTF-8 解码。然后调用纯函数 `parseFundProfileHtml(html, code)`。
   - `parseFundProfileHtml`：对三个中文标签分别匹配 `RegExp(r'<th[^>]*>\s*跟踪标的\s*</th>\s*<td[^>]*>([\s\S]*?)</td>', caseSensitive: false)`（标签与字段间若有其它单元格干扰，改用定位 `<th>标签</th>` 后向后截取最近一个 `<td>...</td>` 的有界窗口 ≤ 2000 字符）；清理函数去除 `<[^>]+>`、`&nbsp;`、`&amp;` 等，折叠连续空白并 trim；抓不到返回 null。
4. **`calc/auto_index_link_service.dart`（新增，纯函数与有状态服务分离）**
   ```dart
   enum AutoLinkSource { f10Benchmark, industryMap, industryBk, correlation, nameMatch }
   class AutoLinkEvaluation {
     final String code; final String name;
     final String? indexCode; final String? indexName;
     final IndexLinkConfidence confidence; // 复用既有 high/medium/low/none
     final AutoLinkSource? source; final String reason;
     final double? correlation; final double? runnerUpCorrelation;
   }
   ```
   - 评估上下文通过构造器注入 `FundProfileProvider`、`StockIndustryProvider`（底层为东财）、指数搜索回调（默认调 `EastMoneyProvider.searchSymbols`）、指数日 K 拉取回调（默认调 `fetchIndexBars` 小窗口 60 日做可用性校验）与本地 `AppDatabase`；单测全部注入内存假实现。
   - 纯函数：
     - `normalizeIndustryName(String)`：去空格、去尾部 `Ⅱ`/`Ⅲ`/`II`/`III`。
     - `parseBenchmarkCandidates(String benchmarkText)`：按 `+` 切段，对每段用 `RegExp(r'^(.*?)[×xX*]\s*(\d+(?:\.\d+)?)\s*%')` 取名称与权重；段名含「活期 / 存款 / 货币 / 国债 / 债券 / 中债 / 回购 / 利率」且不含权益指数特征时视为非权益项剔除（「沪深300指数收益率」这类名称去掉尾部「收益率」后再匹配）。无权重写法（如「沪深300指数×95%+银行活期存款利率(税后)×5%」）同样能解析。
     - `pearsonCorrelation(List<double> a, List<double> b)`：长度不等抛 `ArgumentError` 或先由上层对齐；长度 < 2 或任一方差为 0 返回 null。
     - 收益率对齐函数 `alignDailyReturns(Map<String, double> closesA, Map<String, double> closesB)`：取两序列共同交易日升序排列，先要求相邻两日都在共同交易日集合中（避免跨长假/长期停牌缺口把多日涨幅当日收益），计算简单日收益率 `(c_t / c_{t-1} - 1)`；取最近 250 对（最少 120 对）。

### 3.2 单标的评估决策树（`evaluateFor(code)`）

顺序固定，前一步已产出可落库 `high` 即短路返回：

1. **跳过条件**：`dim_instruments` 中不存在 → 返回 `none`（reason「品种不存在」）；`investType`/`investWay` 为「指数」或为 `BK` 开头 → 返回 `none`（「指数本身无需绑定对应指数」）；`indexLinkLocked == true` → 返回 `none`（「手工指定已锁定」）；若已绑定 `indexCode` 且调用方未开启 `includeAutoReevaluate`（默认 false，开启也仅处理 `indexLinkLocked=false` 且 `indexLinkSource != 'manual'` 的行）→ 返回 `none`（「已有绑定」）。
2. **基金分支**（判断依据：`investType` 含「基金」或场内代码以 `50/51/52/56/58/15/16` 开头且 `investType != '股票'`；以 `dim_instruments.investType` 字段为主，代码段只作兜底）：
   - 调 `fundProfileProvider.fetchProfile(code)`：
     - `trackingTargetText` 非空：去掉尾部「指数」（仅做匹配用展示名，注意「沪深300指数」→「沪深300」，但不要误删「中证指数」字样中的词——只在末尾匹配一次）后走 **3.3 指数解析管线**；解析成功且行情可用 → `high`，`source = f10Benchmark`。
     - 跟踪标的为空/解析失败：调 `parseBenchmarkCandidates(benchmarkText)`，对权益权重最高段且 `weight >= 60` 的段走 **3.3 指数解析管线**；解析成功且行情可用 → `medium`（`source = f10Benchmark`，reason 注明「业绩比较基准中权重 xx% 的指数」），不自动勾选。
     - 若基金类型含「指数」且名称以某指数开头（如名称归一后含明确指数全称），可走第 5 步名称兜底提高覆盖。
3. **股票分支**（`investType` 含「股票」或代码段 `60/68/00/30` 开头）：
   - 调 `stockIndustryProvider.fetchIndustryName(code)` → `normalizeIndustryName`：
     - 查有效行业映射表（`defaultIndustryIndexMap` 并入 `app_meta['valuation.industry_map']` 覆盖）：命中本地指数代码 → 走 AC 1.3 行情可用性闸口，通过 → `high`（`source = industryMap`），未通过则继续尝试 `BK`。
     - 未命中映射表：拉东财行业板块列表（内存缓存本次运行一次即可）→ 归一名称精确匹配：唯一命中 `BKxxxx` → 写/补 `dim_indices` 后给 `high`（`source = industryBk`，reason「东财所属行业「白酒Ⅱ」→ 行业板块指数 BKxxxx」）；匹配到 ≥2 个不同板块代码 → `low`（reason「行业名对应多个板块，请人工确认」），不自动写。
4. **本地名称匹配兜底**（第 2/3 步均无 high/medium 候选时执行）：调用现有纯函数 `suggestLinkFor(name, candidates)`，原 `high` 结果再过一次 AC 1.3 行情闸口 → `high`（`source = nameMatch`）；原 `medium`/`low` 仅作 `medium`/`low` 候选保留（不直接自动写）。
5. **相关性兜底**：当上述结果为空或为 `none`，或仅有低质量 `low` 时，用本地 `fact_quote_adj.qfqClose` 对候选指数池（本地 `dim_indices` 中已有日线的指数 + 内置主要宽基 `000300/000905/000852/000016/399006` 等）算 250 日（最少 120 日）日收益相关系数：
   - 第一名 `r1 >= 0.75` 且 `r1 - r2 >= 0.05` → 返回 `medium`（`source = correlation`），不覆盖已有的 `high`/`medium` 硬证据候选（若已有 `medium` 硬证据候选则把相关性值附进 `reason` 供参考）。
   - 其余给 `low` 或 `none`（有最佳候选代码时附 `correlation` 数值便于界面展示，但默认不勾选）。

### 3.3 指数名称 → 本地指数代码解析与行情闸口

1. **候选池扩充**：不再局限于本地 `dim_indices`。匹配源依次是：① 本地 `indexCandidates()`；② 蛋卷估值指数表（用本次拉取或缓存的 `valuation.dj_index_meta`，把 `SH000300` 归一为 `000300`、`CSI930652` 归一为 `930652`，用其 `name` 做匹配）；③ 东财 `searchSymbols(keyword: 指数名, count: 10)` 在线结果（筛选 `Classify`/`SecurityTypeName` 或代码形态属于指数，且 `QuoteID` 非空；剔除 ETF/基金个股条目——注意 `searchSymbols` 返回里指数基金也会命中名称，必须优先选名称与指数名完全相等或后缀仅差「指数」、且不属于 ETF 基金类别的条目）。
2. **代码归一**：返回前统一转本地代码格式（沪 `000xxx`、深 `399xxx`、中证 `930xxx/931xxx` 等 6 位数字；`H` 开头中证代码如 `H30533` 若本地行情可取则保留原代码字符串，否则过不了行情闸口）。写入 `dim_indices` 时 `valuationName` 默认取指数名称（与既有 `_applyLinkRow` 行为一致）。
3. **行情闸口**：对解析出的候选 `idxCode` 调 `fetchIndexBars(idxCode, start: 近30日, end: 今天)`（带内存缓存，同一批 60 只标的不重复拉同一指数），返回条数 ≥ 5 才认定「行情可用」。不通过则该候选只能作为 `medium` 展示，且弹窗显示「该指数行情暂不可取，绑定后价格项将按 BLANK 处理」，绝不静默自动落库。

### 3.4 行业 → 估值指数默认映射初表（`defaultIndustryIndexMap`）

下表中的指数代码均为公开指数代码，且对应的行业方向在已实测蛋卷 63 指数列表中（不在蛋卷列表的项不写进默认表，避免映射过去仍无估值）：

| 归一后东财行业名（可含别名） | 目标本地指数代码 | 目标指数名称（估值来源） | 是否 PB 主导（金融周期默认） |
|---|---|---|---|
| 银行、股份制银行、国有大型银行 | `399986` | 中证银行 | 是（`pb_flag` 亦多为 true） |
| 证券、证券Ⅱ、多元金融 | `399975` | 证券公司 | 是 |
| 白酒、白酒Ⅱ | `399997` | 中证白酒 | 否 |
| 食品饮料、食品加工、饮料乳品 | `000932` | 主要消费 | 否 |
| 医药生物、化学制药、中药、医疗器械、医疗服务 | `000991` | 全指医药 | 否 |
| 医疗（细分优先） | `399989` | 中证医疗 | 否（医疗器械等走全指医药，避免过度具体错配） |
| 电子、半导体、元件、消费电子 | `930652` | 中证电子 | 否 |
| 计算机、软件开发、IT服务、通信设备、通信服务 | `000993` | 全指信息（或 TMT50 `399610` 作备选） | 否 |
| 国防军工、航空航天装备 | `399967` | 中证军工 | 否 |
| 煤炭、煤炭开采、焦炭 | `399998` | 中证煤炭 | 是 |
| 电力设备、光伏设备、风电设备、电池 | `399417` | 新能源车（或映射泛新能源；备注语义近似，用户可改） | 否 |
| 房地产、房地产开发 | `399393` | 国证地产 | 是 |

> 注：上表只收录「行业名与目标指数行业口径足够接近」的映射；像「有色金属 / 钢铁 / 家电 / 保险」在蛋卷当前 63 个列表中无直接同名行业指数（例如保险可归证券保险或宽基、有色暂无同口径估值指数），**宁缺毋滥**：默认表宁可不收录而落到 `industry_bk`（东财板块指数，价格位置准确，估值走 `valuation.proxy_map` 用户自选代理或 V 缺失走价格位置），也不硬塞一个不相关行业指数制造错误 V。实施时以运行期拉到的蛋卷实际 63 列表校验本表目标代码均在其中，不在的自动剔除出「有估值源映射」子表。

### 3.5 写入与批量保存改造（`instrument_catalog.dart`）

- `IndexLinkBatchEdit` 增加可选字段 `String? source`（默认 null）与 `bool force`（默认 false）；既有 3 参数构造调用兼容。
- `updateIndexLink`（单条手工保存）在 `_applyLinkRow` 里追加写 `indexLinkSource: Value('manual')`、`indexLinkLocked: const Value(true)`。新增可选命名参数 `bool markManual = true` 供自动/解除锁内部调用复用，外部手工调用不传保持默认 true。
- `batchUpdateIndexLinks` 增加可选参数 `bool automatic = false` 与 `bool includeUnlockedReevaluate = false`：
  - `automatic=true` 时：跳过 `index_link_locked=true` 的行；未显式开启重新评估时跳过 `index_code` 已非空的行；`refRatio` 参数一律传行内现值（保证不碰 CKBL）；写 `indexLinkSource = e.source`、`indexLinkLocked = false`。
  - `automatic=false`（手工弹窗保存勾选行）：写 `indexLinkSource = e.source ?? 'manual'`，若用户下拉改选了不同于原绑定的指数或显式保存则 `indexLinkLocked = true`（用户确认过的选择不再被后台静默覆盖，符合 AC 1.4 / 3.4）。
  - 保留整批一次 `invalidateCalc()` + 一次 L4/L5/L6 三行 `recalc_queue` 入队的既有实现不动。

### 3.6 自动关联界面与交互（`IndexLinkBatchDialog` 增强）

- 新增可选构造参数：`bool runOnlineOnOpen = false`、`bool Function()? isAutoConfirmAllHigh` 不需要（规则固定默认勾 high）。
- 未触发在线评估前：组件状态与 v0.9.1 完全一致（所有既有 widget 测试不用改断言即可通过）。
- 「在线自动评估」按钮（位于标题栏下方一行工具条，`Key('autolink-run-online')`）：
  - 点击后启动 `_runOnlineEval()`：先取当前追踪标的列表（默认筛掉已绑定与手工锁定，除非勾选「重新评估未锁定自动绑定」复选框 `Key('autolink-reeval-toggle')`），显示线性进度条与文本「正在评估 i/N（当前代码）」+「取消」按钮（`Key('autolink-cancel')`）。
  - 用 `Future` 队列串行执行（相邻任务间隔 ≥ 300ms，天然并发 = 1，比限制 ≤2 更简单也更防限流；每只标的最多 2–3 个请求，60 只首次约 40–60 秒，界面有明确进度）。用户点取消时设置 `bool _cancelled = true`，循环每步检查并 break；已收集到的评估结果留在列表中供用户勾选，**取消不触发任何写库**。
  - 回填列表行模型：保留原候选下拉（`indexCandidates()` 加上本次在线新解析出的候选合并去重），在置信度 Chip 旁加来源文字 Chip（`f10_benchmark` →「跟踪标的」、`industry_map` →「行业映射」、`industry_bk` →「行业板块」、`correlation` →「相关性」、`name_match` →「名称匹配」），鼠标悬停/点击展开显示 `reason`。默认勾选规则改为：`默认勾选 = 原默认逻辑`（未在线评估时）或 `仅 confidence == high`（在线评估后）。
  - 保存时构造带 `source` 的 `IndexLinkBatchEdit`，调 `AppController.batchIndexLinks(edits, automatic: true)`；保存结果 toast 复用现有 `showTopToast`（不用 SnackBar），若返回 `needsIndexSync` 询问或直接走现有 `syncAndCalc`（沿用原弹窗保存成功即触发同步并计算的行为，保持一处口径）。
- 入口与新增标的联动：
  - 数据管理「对应指数 / 参考比例」区加 FilledButton「自动关联指数」→ `showDialog(... IndexLinkBatchDialog(runOnlineOnOpen: true))`；旁边保留「手工批量维护」文本按钮打开原默认弹窗。
  - 组合页健康度「指数关联覆盖」入口保持打开原批量弹窗（不带自动在线触发，兼容既有测试），弹窗内一键可点「在线自动评估」。
  - 新添加标的：在 `AddTrackedDialog` 添加成功回调（或 `AppController.addTracked` 完成处）中，若新代码非指数且未绑定 `indexCode`，`unawaited` 调后台 `autoLinkOneInBackground(code)`：执行 `evaluateFor(code)`，仅当 `confidence == high` 时调 `batchUpdateIndexLinks([...], automatic: true)` 写库并触发一次轻量提示（下次手动或自动同步时补行情），失败全 catch 记脱敏日志。加 `unawaited` 不阻塞 UI。

## 4. 自动估值数据与历史分位（需求 4）

### 4.1 蛋卷接口适配器（`src/valuation/danjuan_provider.dart`）

```dart
class DanjuanIndexItem {
  final String djCode;       // 原始如 SH000300 / SZ399986 / CSI930652
  final String name;         // 如 沪深300
  final double? pe, pb, pePercentile, pbPercentile, dividendYield;
  final bool pbFlag;         // 来自 JSON pb_flag（注意 JSON 值可能是 bool）
  final int? beginAtMs;
}
abstract class DanjuanApi {
  Future<List<DanjuanIndexItem>> fetchList();
  Future<List<({int ts, double value})>> fetchPeHistory(String djCode);
  Future<List<({int ts, double value})>> fetchPbHistory(String djCode);
}
```
- 实现 `HttpDanjuanApi implements DanjuanApi`：构造接收 `{http.Client? client, Duration minInterval = const Duration(milliseconds: 300)}`，内部复用 `withRetry` 与 `_pace`（与 `EastMoneyProvider` 相同的模式），超时 20s，Headers 带 `User-Agent` 与 `Referer: https://danjuanfunds.com/`。
- 解析规则：列表读 `body['data']['items']`；`pe_percentile` / `pb_percentile` 若超出 0–1 或非 num 视为 null；`yeild` 字段名按接口原拼写读取（映射为 `dividendYield`）；`pe`/`pb` ≤ 0 时原值仍保留但不用于直接计算。
- 历史解析：读 `data['index_eva_pe_growths']` 或 `data['index_eva_pb_growths']`，元素 `{ts, pe/pb}`，`ts` 为毫秒时间戳，用 `DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true).toUtc()` 或按 UTC+8 日期格式化（注意东八区日期边界：`ts` 若为北京时间 0 点对应 UTC 前一日 16 点，必须加 `+8` 小时偏移后取日期 `yyyy-MM-dd`，单测专门断言 1483372800000 对应日期不串日；以实测返回序列相邻日期是否与周频交易日吻合校验时区换算，统一用 `DateTime.fromMillisecondsSinceEpoch(ts + 8*3600*1000, isUtc: true)` 取年月日，代码注释写清）。按日期去重升序返回。
- `normalizeDanjuanIndexCode(String raw)` 纯函数：匹配 `^(SH|SZ)([0-9]{6})$` → 第 2 组数字；匹配 `^CSI(\d{6})$` → 6 位数字；其余（如 `CSIH30533`、`HKHSI`、`SP500`）原样返回，不强行截成 6 位。

### 4.2 分位计算与权重合成（`core_calc`）

1. `rollingPercentileRank`（放 `packages/core_calc/lib/src/valuation_percentile.dart`）：
   ```dart
   double? rollingPercentileRank(
     List<({String date, double value})> series, {
     required String asOf,          // YYYY-MM-DD
     required int windowYears,      // 10
     required int minYears,         // 3
     int minSamples = 120,
   })
   ```
   - 先用日期字符串比较筛 `date.compareTo(asOf) <= 0`，并计算截止日 `cutoff = _shiftYears(asOf, -windowYears)`（处理闰日 02-29 落到 02-28），筛 `date.compareTo(cutoff) > 0`；过滤非有限值或负值估值（PE/PB ≤ 0 不参与分位样本也不作 x）。
   - 剩余样本数 < `minSamples` → null；样本按日期升序后首尾日期跨度小于 `minYears` 年（比较首尾 `DateTime` 差 `< minYears*365` 天，用精确加年判断首尾日历跨度）→ null。
   - `x` 为窗口内最新（日期最大、并列取最后一条）的 `value`；分位 = `values.where((v) => v <= x).length / values.length`，`clamp(0.0, 1.0)`。
   - 历史回填时循环每个周频日期 `d` 调用本函数（窗口内样本 ≤ 550 个，几百个周频点总计算量为几十万次比较，纯 Dart 毫秒级完成，无需预建复杂数据结构）。
2. 最新截面取值优先级：列表给的 `pe_percentile` / `pb_percentile` 有效（0–1）时优先用（蛋卷自身分位窗口 `begin_at` 约 10 年，与 10 年口径一致），同时仍拉历史序列回填 `fact_valuations` 的**历史周频日期**（历史行的分位用 `rollingPercentileRank` 自算）；若历史序列拉取失败，最新截面仍可仅凭列表自带 `pe_percentile`/`pb_percentile` 写当日一行。
3. `divPct`：当前已验证蛋卷接口无公开股息率历史序列，首版自动写入一律 `divPct = null`（列预留，接口后续可扩展）。`yeild`（当日股息率原值）不写入 `prosperity` 或 `roe` 列冒充旧指标。

### 4.3 自动估值合成 `computeAutoLowRate` 与 `pbPrimary`

放 `packages/core_calc/lib/src/thresholds.dart`（与 `computeUndervalueRatio` 并列，文件头部补公式注释）：

```
scorePe = (pePct == null || 越界) ? null : (1 - pePct)
scorePb = (pbPct == null || 越界) ? null : (1 - pbPct)
scoreDiv = (divPct == null || 越界) ? null : divPct

权重（base）：
  pbPrimary = false → wPe = 0.45, wPb = 0.35, wDiv = 0.20
  pbPrimary = true  → wPe = 0.15, wPb = 0.65, wDiv = 0.20
有效项 = score 非 null 的项；Σw = 有效项权重之和；Σw == 0 → 返回 null
V_auto = (Σ 有效项 w_i * score_i) / Σw，再 clamp(0.0, 1.0)
```

- 数值例子（纯合成）：`pePct = 0.20, pbPct = 0.40, divPct = null, pbPrimary = false` → `(0.45×0.8 + 0.35×0.6) / 0.80 = 0.57 / 0.80 = 0.7125`。
- `pbPrimary` 判定纯函数 `isPbPrimaryIndex`（放同一文件或 `valuation_percentile.dart` 并导出）：按 AC 5.2 优先级依次判断（显式 override 集合 → 来源 `pb_flag` → 默认金融周期代码/名称关键词集合 → false）。关键词匹配针对指数名称（如「银行」「证券」「保险」「地产」「煤炭」「钢铁」「有色」「化工」「建材」），默认无名称时只对代码查默认集合。

### 4.4 估值行写入、规范估值键与代理共享（关键一致性设计）

现状回顾：`CalcPipeline` 构造 `valNameByCode`（`{本地指数代码: 估值名称}`，来自 `dim_indices.valuation_name` 非空优先、否则名称），`codesByValName` 把同一个估值名称映射到**一个或多个**本地指数代码，从而把 `fact_valuations` 的一行分发给多个指数。我们完全复用这个机制，不重复存估值行：

1. **规范估值键 `canonicalValuationKey`**（纯函数）：
   - 直接命中的本地指数 `X`：估值键 = `X` 对应的本地估值名称（`dim_indices.valuation_name` 非空用它，否则 `dim_indices.name`，与现有 `valNameByCode` 完全一致）。蛋卷数据写入 `fact_valuations` 时 `index_name` 就写这个估值键，因此现有 SQL/加载 join 无需任何改动即可命中。
2. **代理估值 `isProxy = true`**（本地指数 `X` 配了 `proxy_map[X.code] = djProxyCode`）：
   - 代理蛋卷指数（如 `SH000300`）的规范估值键 = 本地已存在对应估值指数时取该本地指数的 `valuationName`（例如代理目标对应本地沪深300，其 `valuationName` 就是本地估值表用的名称），若本地尚无该指数维度则取蛋卷 `name`（如「沪深300」），并把它作为估值行的 `index_name` 存一份。
   - 本地指数 `X` 在加载估值时的「有效估值键」通过统一纯函数 `effectiveValuationKey(localIndexCode, localValName, proxyMap, proxyCanonicalKeyByDjCode)` 计算：有代理映射且该代理已成功拉到时返回代理的规范估值键；否则返回 `localValName`。
3. **三处加载如何改**：
   - `CalcPipeline._loadValuations`：构建 `valNameByCode` 时，对每个本地指数代码 `c` 存 `effectiveValuationKey(c, rawValName, ...)` 到 map 的 value 位置，后面的 `codesByValName` 分组与循环代码**一行都不用改**——多个本地指数解析出同一个代理估值键时，`codesByValName` 自然生成 `{代理估值键: [code1, code2]}`，同一份 `fact_valuations` 行自动分发给 `code1` 和 `code2`！非代理指数的 `effectiveValuationKey` 等于原 `rawValName`，行为与旧版完全一致。
   - `PortfolioQueries` 估值健康项与 `BacktestService` 估值加载同样先过这一个键解析函数，保证「组合页健康度显示的估值分位」和「决策台 U 用的 V」永远同源。
   - 对于代理估值来源追溯：界面要显示「估值参考：沪深300（代理）」，从 `valuation.proxy_map` 本地键配置反查即可，不需要在 `fact_valuations` 里额外加列。

### 4.5 自动估值写入与节流（`AutoValuationService`）

入口：`syncForIndices({required Set<String> localIndexCodes, bool force = false, bool overwriteManual = false, bool includeBackfillHistory = true})`：
1. 非强制且 `app_meta['valuation.last_auto_sync_date'] == today` → 直接返回 `skipped: true` 摘要，不发网络请求。
2. 拉一次 `danjuan.fetchList()`（约 30KB，1 个请求），更新 `valuation.dj_index_meta` 缓存。按 AC 4.2 规则为集合内每个 `localIndexCode` 解析出直接/代理蛋卷目标（未覆盖的记入 `uncovered` 列表）。
3. 对去重后的每个蛋卷目标（只有被关联用到的才拉，不拉无关指数）：
   - 拉 `pe_history` 与 `pb_history`（2 个请求；若当天非首次且本地已有该估值键近期周频历史，可选只拉列表写最新截面——但实现统一拉历史并 `insertOnConflictUpdate` 同批覆盖 `source='danjuan'` 的行更幂等、更简单；30 个估值指数 × 2 = 60 请求，300ms 间隔约 20–25 秒，仅每天第一次或手动强制时发生；日常非首次同日已节流跳过，盘中多次点同步不重复拉）。
   - 按周频日期逐点计算 `pePct`、`pbPct`（`divPct = null`）与 `lowRate = computeAutoLowRate(...)`；最新日期若列表给了 `pe_percentile/pb_percentile` 则优先采用列表值，并 upsert 当天日期行（日期取列表 `ts` 转东八区日期）。
   - 写入 `fact_valuations`：`source='danjuan'`、`pePct/pbPct/divPct` 入库、`undervalueRatio` 写入合成值、`pePbPct` 保持 null（只针对本次插入的 danjuan 行，绝不清已有手工行的列）。同一 `(indexName, date)` 若已存在 `source != 'danjuan'` 且 `overwriteManual == false` → 跳过计入 `skippedManual`。
   - 单指数失败：catch 后记录到 `failedIndices`，继续下一个。
4. 事务与失效：所有写入在一个 DB 事务内提交，成功后 `syncLogs` 插一条（`kind='valuation'`、`target='auto:danjuan'`、`rows=written`、message 汇总抓取/写入/跳过手工/失败只数），写 `valuation.last_auto_sync_date`（仅当整体非全败时更新；全部失败不更新节流日期以便下次重试）。若 `written > 0`，调用一次 `TrackingService(db).invalidateCalc()`（只清 L4–L6 与水位，不碰 L2/L3），因为调用场景总是在 `syncAndCalc` 计算阶段之前，后续计算会一次性把 L4–L6 算好，不会多跑。

## 5. 估值口径统一与算法开关（需求 5、6）

### 5.1 `ValuationAlgo` 与 `resolveValuationLowRate`

在 `core_calc`（`thresholds.dart` 或新 `valuation_algo.dart` 导出）定义：
```dart
enum ValuationAlgo { legacy, autoV2 }
// 序列化字符串：'legacy' / 'auto_v2'，提供 parse / toStorage 扩展，勿把枚举成员命名为 index

double? resolveValuationLowRate({
  required CalcMode mode,
  required ValuationAlgo algo,
  double? lowRate, double? pePbPct, double? roe, double? prosperity,
  double? pePct, double? pbPct, double? divPct,
  bool pbPrimary = false,
}) {
  double? legacyValue() => lowRate ?? computeUndervalueRatio(pePbPct: pePbPct, roe: roe, prosperity: prosperity);
  if (mode == CalcMode.compat || algo == ValuationAlgo.legacy) return legacyValue();
  final hasAuto = pePct != null || pbPct != null || divPct != null;
  if (hasAuto) {
    final v = computeAutoLowRate(pePct: pePct, pbPct: pbPct, divPct: divPct, pbPrimary: pbPrimary);
    if (v != null) return v;
  }
  return legacyValue();
}
```
- 取值规则严格按 AC 5.3 代码执行（不做额外的 `source` 分支，保持函数纯粹）。语义边界：danjuan 行入库时 `lowRate` 列本身存的就是按 `computeAutoLowRate` 算出的合成值，`lowRate` 始终兜底非空。
- 干净的「纯旧口径 vs 纯新口径」对比由 `compare_valuation_algos.dart` 在内存构造两个独立 `ValuationStore` 完成：`legacyStore` 只装 `source != 'danjuan'` 的旧估值记录（`lowRate` 用 `computeUndervalueRatio` 合成），`autoStore` 装 danjuan 新估值与分位记录（用 `resolveValuationLowRate` 得 `lowRate`）。两个 store 分别喂给同一个 `ThresholdEngine`（相同 `CalcMode`）跑阈值与信号，不改 `ThresholdEngine` 内部实现。界面算法开关下拉文案写清「原 Excel 三指标合成（对手工/导入估值；自动蛋卷记录沿用其入库 V）」避免歧义。

### 5.2 三处加载接入点

| 位置 | 原代码（约行） | 改法 |
|---|---|---|
| `packages/data/lib/src/calc/calc_pipeline.dart` `_loadValuations` | `final low = v.undervalueRatio ?? cc.computeUndervalueRatio(...)` | 读取 `valuation.algo_version`（注入或查 `app_meta`）得 `algo`；用 `mode`（管线构造时传入或读取当前运行口径）与 `v.pePct/v.pbPct/v.divPct` 调 `cc.resolveValuationLowRate`；估值键先经 `effectiveValuationKey` 解析 |
| `packages/data/lib/src/backtest/backtest_service.dart`（约 131 行） | 同上的 `?? computeUndervalueRatio` | 同样调 `resolveValuationLowRate`（回测默认 `CalcMode.v2` 与配置的 algo） |
| `packages/data/lib/src/portfolio/portfolio_queries.dart`（约 1338 行） | 合成 latest V 处 | 同样调 `resolveValuationLowRate`（固定 `mode: CalcMode.v2` + 当前 algo），保证组合页「估值分位」与决策一致 |

`ThresholdEngine` 与 `ValuationRecord` **不需要改构造签名**（`lowRate` 在进 store 前已解析好），因此 `core_calc` 45 条既有测试与所有对拍测试基线不受影响。

### 5.3 `AppController` 与同步编排（需求 6.1）

- `AppController.syncAndCalc` 中，在触发计算任务（`_runJob('calc')` 或对应统一入口）之前插入 `await _syncAutoValuationIfNeeded(force: false)`：
  - 先读 `valuation.algo_version`，为 `auto_v2` 才执行；从当前追踪/持仓范围（`TrackingService(db).list()` ∪ 持仓代码）收集所有非空 `indexCode`（排除 `BK` 开头板块指数——`BK` 板块本身不在蛋卷，直接跳过，若配了代理则按代理拉），作为本次 `localIndexCodes` 传给 `AutoValuationService.syncForIndices`。
  - 整个调用包在 `try/catch` 里；内部按指数粒度 catch；任何未预期异常 → `fmtError`/`redactErrorMessage` 写 `sync_logs`，返回 false 让外层弹一个非阻断提示（复用现有状态栏/顶部提示机制，不打断后续 `calc`）。计算完成后若自动估值曾部分失败，在结果提示末尾附「估值部分未更新，详见同步日志」。
- 手动「立即同步估值」按钮：`AppController.syncAutoValuations({bool force = true, bool overwriteManual = false})`，在 UI 忙碌态/进度条下执行，完成后触发 `calc`（若写入了新估值），并刷新页面 Future。
- 算法切换 UI：放在数据管理估值卡摘要行右侧下拉/分段按钮（`Key('valuation-algo-selector')`，选项文案「自动分位估值（推荐）」/「原 Excel 三指标合成」）。切换时调 `AppController.setValuationAlgoVersion`：写 `app_meta`，调用 `invalidateCalc()`，提示「已切换低估比例口径，将在下次同步计算时重算阈值与决策」（也可立即询问执行同步计算）。PBIX `compat` 对拍走 `CalcMode.compat`，无视该设置。

### 5.4 数据管理估值卡折叠布局（需求 6.2）

- 在 `data_page.dart` 估值卡内顶部加 `_AutoValuationSummaryCard`：
  - 文案行：「低估比例口径：自动分位估值 · 已覆盖关联估值指数 X/Y（其中代理估值 Z 只）· 未覆盖 W 只 · 最近估值日期 YYYY-MM-DD」；未覆盖代码列出前若干 +「等 N 个」，配一句说明「未覆盖指数自动按价格位置计算，无需手工补录」。
  - 操作行：「立即同步估值」按钮（`Key('valuation-sync-now')`）+ 算法选择器（`Key('valuation-algo-selector')`）。
- 原有三项手工表单（`_valPe`、`_valRoe`、`_valProsperity` 等）与原自定义接口地址/Token 输入区整体移入同一个 `ExpansionTile`（`Key('valuation-manual-advanced')`，`initiallyExpanded: false`，标题「高级：手工估值与自定义接口」）。所有原 TextField 的 controller 保留在 `_DataPageState`（State 不因折叠而 dispose 文本值），原保存按钮 Key 与校验函数原样保留；若有既有 widget 测试直接找保存按钮，按 v1.0 Wave 5.7 惯例在测试里先 `tester.ensureVisible(find.byKey(Key('valuation-manual-advanced')))` + `tap` 展开再断言。

### 5.5 新旧口径对比脚本（`packages/data/tool/compare_valuation_algos.dart`）

- 参照现有 `packages/data/tool/audit_pnl.dart` 的写法：从 `--db <path>` 或环境变量 `GRID_TRADE_DB` 取路径；安全保护：拒绝接受非显式传入的默认生产路径直接写操作——脚本只执行 `SELECT`（Drift 以只读/不触发写迁移方式打开内存连接副本；最稳妥是先 `File(src).copySync` 到 `Directory.systemTemp` 下的临时文件，对临时副本跑查询与内存计算，结束后删除临时文件）。脚本内绝不调用 `CalcPipeline.run` 写库，只读取行情/阈值所需历史输入与 `fact_valuations` 在内存构造两套 `ValuationStore` 跑 `ThresholdEngine`（或直接读取最近 250 个交易日的行情与指标后内存计算 U）。
- 输出纯文本表格（仅公开指数代码/估值名称与统计指标）：
  - 每个估值名称：`dateLatest / V_legacy_last / V_auto_last / mean(V_legacy) / mean(V_auto) / median(diff)`；
  - U 差值汇总：全样本 `median(U_auto − U_legacy)`、`P10`、`P90`；
  - 决策信号差异计数：用同一 `DecisionEngine` 在两套阈值输入下跑内存序列，统计「买入/卖出/不操作标签不一致的标的-天数」（只输出代码与天数，不输出持仓股数与金额）。
- 在 `docs/07` 或 `docs/05` 写验证结论时只写脱敏聚合描述（例如「多数指数 V 差值在 ±0.2 内；高股息行业 V 更平稳」这类结论须基于真实运行观察，或写合成示例标注「示例数值」），不粘贴真实持仓盈亏。

## 6. 网络容错、限流与性能预算

| 场景 | 超时 / 重试 | 限速与缓存 | 失败表现 |
|---|---|---|---|
| 蛋卷列表 / PE/PB 历史 | 20s；429/5xx/连接重置指数退避（复用 `RetryPolicy`） | 同实例请求间隔 ≥ 300ms；一次运行内列表缓存 1 次 | 单指数失败跳过并计数；列表整体失败则本轮不更新估值，沿用库内旧估值与价格位置计算 |
| 天天基金 F10 HTML | 20s；同策略 | 批量弹窗评估串行（间隔 ≥ 300ms）可取消；单只基金结果本次运行内存缓存 | 返回 null，进入行业/名称/相关性兜底，不弹错 |
| 东财 `stock/get`（`f127`）与板块 `clist` | 沿用 `EastMoneyProvider._getWithRetry` | `clist` 板块全表每次在线评估只拉 1 次缓存于内存；`f127` 按标的缓存本次运行 | 行业查询失败跳到名称/相关性兜底 |
| 指数日 K 可用性探测 | 20s | 同一指数代码一次运行只探测一次 | 不过闸口的候选降级 `medium`，不自动写库 |
| 新添加标的后台关联 | 单次尽力而为 | 不阻塞 UI，失败只写 `sync_logs` | 标的保持追踪未绑定，用户随时可在数据管理点自动关联 |

错误脱敏：所有网络异常进入 UI 或 `sync_logs` 前经 `redactErrorMessage`（既去除栈信息又截断到安全长度）；日志里只出现公开指数代码、标的代码与 HTTP 状态码，不出现完整含个人信息的请求参数（本功能接口参数本身只有公开代码，风险低）。

## 7. 测试与验证方案

1. **`core_calc`（新增 `test/valuation_auto_test.dart`）**
   - `rollingPercentileRank`：构造 4 年历史序列验证窗口只取近 10 年、`asOf` 之后的数据改变结果不影响当日分位（无未来函数断言）、不足 3 年或样本 <120 返回 null、`v <= x` 并列值规则、闰日窗口。
   - `computeAutoLowRate`：`pbPrimary=false/true` 全齐三值精确数值断言；`divPct=null` 归一为 0.5625/0.4375 与 0.1875/0.8125 精确断言；缺 `pePct` 只剩两项归一；全 null / 越界值（如 −0.1 或 1.2）返回 null；`pePct=0` 时 `1−0=1` 不被误判为缺失（注意区分「分位值为 0」与「分位缺失」——0 是合法的最低分位，旧公式的坑在于把 PE/PB **缺失 null** 当 0 处理，新公式用 null 判断、0 值正常参与！单测专门写 `pePct=0.0` 断言）。
   - `resolveValuationLowRate`：`mode=compat` 忽略新分位；`algo=legacy` 走旧式；`autoV2 + 手工行(新分位全null)` 与旧合成值一致；`autoV2 + 新分行` 取 `V_auto`；`V_auto` 为 null 时回退旧值。
2. **`data`（新增 `test/auto_index_link_test.dart`、`test/auto_valuation_service_test.dart`、`test/schema_v4_migration_test.dart`）**
   - F10 HTML 解析：固化的模拟 HTML（用公开 ETF 结构或合成表格片段，含 `<th>跟踪标的</th><td>沪深300指数</td>`、跨行属性、缺字段、复合业绩基准）断言字段提取与实体清理。
   - 复合业绩基准权重解析：95/5 权益存款、70/30 双权益、无百分号或权重 <60 的 medium/none 分支。
   - `normalizeIndustryName` 与行业映射、`BK` 唯一/多匹配、`BK0475` 的 `secId` = `90.BK0475`、相关性函数数值与共同交易日缺口对齐。
   - 估值写入：`source != 'danjuan'` 手工行 `overwriteManual=false` 跳过计数、显式 true 覆盖；代理一行分发到两个本地指数代码（验证 `codesByValName` 一对多）；日期时区转换断言。
   - `schemaVersion` 3→4 迁移：用旧版 DDL 建内存库或迁移前插入行后升级，验证新列默认值与旧列值不变。
   - `batchUpdateIndexLinks(automatic: true)` 跳过锁定/已绑定行且不碰 `refRatio`；手工改绑写 `manual` + lock。
   - 全程使用 `AppDatabase.memory()` 与假 HTTP client，不碰真实数据库文件、不发外网请求。
3. **`app`（widget 测试更新/新增）**
   - `IndexLinkBatchDialog`：原有测试不改断言全过；新增点击「在线自动评估」按钮（注入控制器假评估流）显示进度、默认只勾 high、medium 不勾、取消不写库、保存调用控制器参数正确。
   - `data_page`：估值卡默认折叠显示摘要（`valuation-sync-now`、`valuation-algo-selector` 可见）；点开 `valuation-manual-advanced` 后原 PE/ROE/景气度输入与保存可用；算法切换回调触发控制器方法。
   - `syncAndCalc` 容错测试：假估值服务抛异常时，控制器仍调用行情同步与计算流程且不抛未捕获错误。

## 8. 风险与回滚

| 风险 | 影响 | 缓解与回滚 |
|---|---|---|
| 蛋卷接口字段改名、限流或停服 | 自动估值当日拉不到新数据 | 库内已有估值与手工兜底仍在；失败非阻断沿用旧估值 + 价格位置；`valuation.algo_version` 可一键切回 `legacy`，完全回到旧算法 |
| 新 V 分布比旧公式更居中或偏移，阈值灵敏度变化 | 止盈/止损、减仓阈值与每涨每跌幅度变化 | 上线前必跑 AC 6.3 只读对比脚本看 `V`/`U`/信号差异分布；`legacy` 一键回退；切换不清账本 L2/L3，重算可逆 |
| F10 HTML 结构变动或反爬 | 基金跟踪标的解析失败率上升 | 解析失败有行业映射、BK 板块、名称与相关性四级兜底；手工下拉绑定保留；解析失败不自动乱绑（闸口拦住 low/medium 静默落库） |
| 行业估值映射表语义偏差（如细分电子映射太宽） | V 参考的指数偏离个股本身行业 | 只把高把握项放默认映射表；来源 Chip 与依据文案明示；用户可在下拉里改选并加锁 |
| schemaVersion 升 4 后迁移失败 | 老库打不开 | 仅 `addColumn` 无数据重写，风险极低；沿用项目既有备份机制，实施前在真实库**副本**上先验证迁移再跑真库（真库由用户正常启动应用时自动迁移） |

## 9. 关键取舍与后续登记（实施时写入 `docs/decision-log.md`）

本 spec 实施收尾时在 `docs/decision-log.md` 顺延当前最新编号（编写本文件时最新为 DEC-017，若中间新增则顺延）登记 4 条决策草案：
1. 低估比例新口径用「PE/PB 分位为主、股息率分位预留可扩展、缺失归一」替代「ROE/30% + 景气度/100」，并通过 `resolveValuationLowRate` 保留 `compat/legacy` 原口径。
2. 股息率分位在无已验证长历史序列时写 null 而不是用当日股息率绝对值冒充，保持「同量纲分位混合」的原则。
3. 指数自动关联按证据分级：基金 F10 跟踪标的、行业精确映射可 `high` 自动落库；相关性拟合与复合基准拆权重只到 `medium` 待确认；CKBL 不自动改、手工保存加锁。
4. `BK` 板块指数只走东财行情源，不进腾讯备源；本功能占用 `v1.1-valuation-autolink` 编号，不占用已预留的 `v0.9.2`（分类与目标）编号。
