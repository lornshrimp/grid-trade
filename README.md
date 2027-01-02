# 盘后网格（Grid Trade）

**自用**的本地家庭场内投资「**盘后算建议 + 复盘看板**」应用（Flutter 3.50 + Dart 3.14，Windows 桌面端已可用）。把原 Power BI 报告 `家庭投资分析-网格交易版.pbix` 的账本引擎与网格决策引擎搬出来：每天盘后用前复权行情与最近一次录入的股指估值，为每只追踪标的算出「每下跌 / 每上涨 / 买入委托量 / 卖出委托量 / 建底仓」，并留存正式建议版本与上期对比。

> **定位（2026-12-27 确认）**：本软件**不作为商品**——不上架、不销售、不做授权与收费，也没有商业化路线。最高准则是「自用」：功能只按「我自己哪一天会用到」取舍，通用性让位于顺手。见 `.kiro/steering/product.md` §定位准则。

> **开源说明**：作者编写的代码与文档以 MIT 许可公开，供参考与自取所需；这是作者的自用工具，**不接定制需求，也不承诺回应 Issue / PR**。软件只做盘后计算与复盘，**不提供投资顾问服务，也不构成投资建议**——不对外提供选股、买卖点或投资咨询，据此交易的风险与合规责任自负。行情与交易日历来自公开网络接口，由使用者本机直接请求，仅供个人学习与研究使用，请自行遵守数据来源的使用条款。仓库不含真实交易流水、持仓数据、数据库与密钥；文档、测试夹具与示例中的代码、名称、金额均为脱敏示例（`_analysis/` 与 `tools/migration_data/*.csv` 不入库）。仓库内第三方组件（微软 VC 运行库、Inno Setup 语言文件、Flutter 默认图标等）**不在 MIT 范围内**，详见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。

## 当前状态（2027-01-01）

| 里程碑 | 内容 | 状态 |
|---|---|---|
| M0 | Flutter monorepo 脚手架、Windows 构建脚本 | ✅ 完成 |
| M1 | Drift 26 表、Excel 导入、PBIX 迁移、东财行情与 qfq 指纹对账 | ✅ 完成 |
| M2 | `core_calc` 计算内核（账本/指标/阈值/决策，compat + v2 双口径），L2/L3 对拍 0 差异 | ✅ 完成 |
| M3 | `CalcPipeline` L2–L6 物化 + 水位增量 + `SuggestionService` 建议版本对比 | ✅ 完成 |
| M4 | Windows 五页桌面界面（决策台/复盘看板/数据管理/建议版本/参数）、追踪标的、在线搜索添加标的 | ✅ 完成 |
| v1.2 | 视觉体系全量重设计「安静桌面」：`app/lib/src/theme/` 令牌与 `appTheme()` 单一主题、语义色重排、6 页页头统一、组合页首屏重排（≤370px）、空态/徽标/加载三态组件收口、`top_toast` 顶部 56 | ✅ 完成（18/18） |
| v1.2 设计闭环 | V0 竞品研究（8 家）+ 方向卡 §7 回填 + **V3 降级静态稿**（`docs/design/prototypes/` 4 屏，Ardot 连接器不可用期间替代）+ `SCREEN_SPEC.md` + V4 评审（`UI-01…UI-07`）+ `v1.2-design-closure` spec（`docs/design/`、`docs/handoff/`） | ✅ 完成（7/7）：V0→V4 文档 + Wave 4 热修（UI-01 5.20/5.65 · UI-02 圆角归 token · UI-04 减少动效），复验 1 通过；UI-06 暗色转 v1.3 |
| 口径收尾 | 缺失数据按 BLANK 语义计算、低估比例按 Excel 公式自动合成 | ✅ 完成 |
| 安全与发布 | 本地库 SQLCipher 加密（DPAPI 密钥）、加密备份/恢复、参数变更自动重算、日志/错误脱敏、对应指数/参考比例维护、首次向导与 Windows 安装包 | ✅ 完成（v0.1 全部收尾，2026-12-23） |
| v0.2 | 复盘看板完善（PBIX 第 2–14 页等价）、回测引擎与界面、K 线形态、估值自动抓取 | ✅ 完成（2026-12-25，29/29） |
| v0.3 | macOS / Android / iOS 构建验证 | ⏳ 规划（`.kiro/specs/v0.3-multiplatform`，0/6） |
| v0.4 | 盘后一页简报 / 明日动作清单 + 数据体检（6 项只读判定与修复入口） | ✅ 完成（2026-12-25，19/19） |
| v0.5 | 上手体验：首启三入口（一键体验 / 导入 Excel / 先随便看看）、导入别名与模板、决策台新鲜度横幅、去 PBIX 术语 | ✅ 完成（2026-12-26，19/19） |
| v0.6 | 看懂 · 能动手 · 说得一致：术语层与帮助页、参数简单/高级、决策结论卡与复制委托、反馈/时间/数字/复盘/体检收口 | ✅ 完成（2026-12-27，17/17） |
| v0.6b | 列映射向导：任意券商 xlsx 不改文件也能导入（工作表/表头行/13 字段映射、方向与金额口径、映射记忆） | ✅ 完成（2026-12-30，14/14） |
| v0.7 | 记录成交一笔（应用内记账 + 语义查重 + 自动重算）、轻品牌与关于页（图标/版本单一来源/关于页）；2026-12-29 应用定名「盘后网格」 | ✅ 完成：记录成交一笔 12/12（2026-12-30）、轻品牌与关于页 8/8（2026-12-31 用户安装后人工验收通过） |
| v0.8 | 交易流水自动同步：持续监视 `家庭资产数据.xlsx`（只读交易流水表）与 `交割单` 文件夹（常见券商式 GBK 文本 .xls），文件变动自动入库并增量重算；跨文件 / 跨来源语义去重；忽略代码 949999 整行剔除；路径 / 忽略代码可配置 | ✅ 完成（2026-12-30，`.kiro/specs/v0.8-trade-autosync`） |
| v0.9 | 投资组合看板：持仓总市值 / 成本 / 浮盈 / 今日盈亏、按类型与证券的分布、资金流调整走势与回撤、健康度体检、今日变化与关注、持仓明细；置顶并做默认首页；决策台/简报加组合快照条 | ✅ 完成（2026-12-30，`.kiro/specs/v0.9-portfolio-cockpit` 14/14，总纲 `docs/12`、界面 `docs/07` 第 17 节） |
| v0.9.1 | 健康度深化：累计总收益口径自检（恒等式 vs 账本清仓收益）、指数关联批量补齐（本地候选建议 + 批量保存一次重算）、健康度第 9 项「估值分位」 | ✅ 完成（2026-12-30，`.kiro/specs/v0.9.1-health-deepening` 10/10，界面与验证 `docs/07` 第 18 节） |
| v1.0 | 体验收口（ux-craft）：涨跌语义与语义色分离、单一同步入口 + 分段进度可取消 + 收据、流水/行情/决策三级新鲜度、导航 9→6、组合页首屏（结论句 + 4 主数字）、分布环形图与表格排序/列/筛选、持仓详情抽屉与流水直达、错误口径模板、字号三档与窄窗适配 | ✅ 完成（2027-01-01：**33/33**——Wave 1–6 全部完成（1.1–1.5 语义色与反馈 / 2.1–2.6 新鲜度·统一同步·分段进度·取消·收据 / 3.1–3.7 组合页结论句·主数字·下一步·环形图·排序·列显隐·组合筛选 / 4.1–4.5 详情抽屉·今日成交直达流水·手工行编辑·记一笔撤销 / 5.1–5.8 导航 9→6 与决策页两 Tab·更多页·快捷键·字号三档·窄窗·同步卡片瘦身·错误口径模板 / 6.1 全量验证 + 8 条复测 SEQ 登记 / 6.2 文档同步）；复测 1–4、8 通过，5 / 7 部分、6 未实测，发现记入 `docs/07` §26.5；方案 `docs/ux-review-v1.0.md`、记录 `docs/07` §21–26） |
| v1.1 | 估值自动化与指数自动关联（自动抓取为主、手工兜底）：蛋卷公开估值自动分位 `V_auto`（PE/PB/股息率分位，非金融 0.45/0.35/0.20、PB 主导 0.15/0.65/0.20，缺项归一）、`valuation.algo_version` 口径开关（`legacy` 恒旧公式、`compat` 对拍不变）、基金 F10 / 行业映射 / 东财 BK 板块 / 名称 / 相关性分级自动关联指数（high 自动、手工加锁、可解锁）；`schemaVersion` 3→4 仅加 5 列 | ✅ 完成（2027-01-02，`.kiro/specs/v1.1-valuation-autolink` 23/23，`docs/07` 第 27 节、`docs/05` 第 11 节） |

| v1.3 暗色与收尾 | 暗色主题落地（`V2DarkColors` 令牌 + `StatusColors` 暗色变体 + `TradeColors` 按 brightness 取组 + `ThemeMode.system` + `ui.theme_mode` 偏好）、`UI-03` chip 可点高 ≥28、`UI-07` `ErrorPanel` liveRegion、`dark_theme_test` 16 测 + 源码守卫、`docs/design/DARK_MODE.md` | ✅ 完成（12/12）：`flutter analyze` 0 · `flutter test` 192 通过 · release 构建成功（`5b46ab1`）；遗留：真实显示器 6 页点检与窄屏视觉走查、Ardot 暗色正式稿（见交接 §4） |
| 规划（2027-01-02） | ~~`v1.1-valuation-autolink`~~ ✅ 已完成（2027-01-02，23/23，见 `docs/07` 第 27 节与 `docs/05` 第 11 节）；`v0.9.2-classification-targets`（分类与目标，22 AC / 12 任务）；`v0.9.2-classification-targets`（分类与目标，22 AC / 12 任务）；`v0.10` 拆为四个 spec：`v0.10-cash-position`（现金与仓位，16 AC / 9 任务）、`v0.10-return-attribution`（收益归因与月度报告，20 AC / 11 任务）、`v0.10-decision-discipline`（决策执行复盘，18 AC / 9 任务）、`v0.10-history-backfill`（历史行情回补，22 AC / 9 任务） | ⏳ 三件套已立项（`check-spec.ps1` 全部 0 错误 0 警告），待实施 |

> **自用定位下的执行顺序**（2027-01-02 更新，`docs/12`）：`v0.8-trade-autosync` ✅ → **`v0.9-portfolio-cockpit` ✅（每天都要看的组合看板，已置顶为默认首页）** → **`v0.9.1-health-deepening` ✅（口径自检 · 指数关联批量补齐 · 估值分位）** → **`v0.7-brand-identity` ✅（3.2 安装后人工验收 2026-12-31 通过，8/8 收尾）** → **`v1.0-ux-craft` ✅（体验收口 33/33）** → 下一批（三件套已立项，待实施）：`v1.1-valuation-autolink` / `v0.9.2-classification-targets` / `v0.10-cash-position` / `v0.10-return-attribution` / `v0.10-decision-discipline` / `v0.10-history-backfill` → `v0.3-multiplatform`（有 Mac / 想在手机看组合时）。

- 全量验证（2027-01-02，v1.1 估值自动化与指数自动关联）：`core_calc` 59 passed / `data` 231 passed + 3 skipped / `app` 142 passed，三侧 analyze 0 issue；`schemaVersion` 4（3→4 仅加 5 列，旧行不变、`quick_check ok`）；`check-spec.ps1` 任务 23/23、0 错误 0 警告。
- 全量验证（2027-01-01，v1.0 Wave 6，33/33）：`core_calc` 45 passed（L3 对拍 345,032 单元格 0 失败）、`data` 187 passed / 3 skipped、`app` 122 passed，三侧 `analyze` 0 issue；`schemaVersion` 仍 3、`pubspec*` 无改动（未引第三方依赖）；Release 包 + 本地库副本（`_analysis\ux-manual\`，原库只读）实跑：启动约 3 秒见首屏三级新鲜度 / 4 主数字 / 下一步，启动自动同步新增 6 笔、跳过重复 约 1.6 万笔；8 条复测已登记 SEQ（1 / 2 / 3 / 4 / 8 通过，SEQ 7 / 7 / 7 / 7 / 6；7 部分 SEQ 4、5 部分 SEQ 4、6 未实测，见 `docs/ux-review-v1.0.md` 9.1 节与 `docs/07` §26.3 / §26.5）；`check-spec.ps1` 任务 33/33、0 错误 0 警告。
- 自动化验证（2027-01-01，v1.0 Wave 5 完成 31/33）：`app` 新增 `navigation_test.dart` 6 条（Ctrl+1..6 切页 / 快捷键绑定 / Ctrl+F 静默无效 / SearchFocusRegistry / 决策页 Tab 语义 / 更多页）、`text_scale_test.dart` 6 条（三档 × 1440×900 与 400×800 无溢出）、`ui_error_test.dart` 5 条，更新 `widget_test.dart`（6 项侧栏 + 决策页 Tab）、`trade_autosync_test.dart`（先展开「路径与忽略代码」再填）、`holding_drawer_test.dart`（`NavPage.decision`）→ **app 122 passed**；`data` 187 passed / 3 skipped、`core_calc` 45 未改动；两侧（含 data）analyze 0 issue；`check-spec.ps1` 任务 31/33、0 错误 0 警告。
- 自动化验证（2027-01-01，v1.0 Wave 4 完成 23/33）：`data` 新增 `holding_detail_test.dart` 5 条、`manual_trade_edit_test.dart` 4 条 → **187 passed / 3 skipped**；`app` 新增 `holding_drawer_test.dart` 4 条、`trade_focus_test.dart` 2 条、`manual_trade_edit_test.dart` 3 条 → **105 passed**；两侧 analyze 0 issue；`core_calc` 45 未改动；`check-spec.ps1` 任务 23/33、0 错误 0 警告。
- 自动化验证（2027-01-01，v1.0 Wave 3 完成 18/33）：`app` 新增 `portfolio_headline_test.dart` 7 条、`allocation_donut_test.dart` 3 条、`holdings_table_test.dart` 5 条，更新 `portfolio_page_test.dart` / `index_link_batch_dialog_test.dart` 适配新首屏 → `flutter analyze` 0 issue、`flutter test` **96 passed**；`data` 178 passed / 3 skipped、`core_calc` 45 未改动；`check-spec.ps1` 任务 18/33、0 错误 0 警告。
- 自动化验证（2027-01-01，v1.0 Wave 2 完成 11/33）：`data` 新增 `freshness_test.dart` 4 条 + `calc_cancel_test.dart` 2 条 → **178 passed / 3 skipped**；`app` 新增 `freshness_bar_test.dart` 2 条、`sync_menu_test.dart` 4 条、`job_progress_receipt_test.dart` 7 条并更新 `trade_autosync_test` / `background_job_test` 各 1 处回调签名 → `flutter analyze` 0 issue、`flutter test` **80 passed**；`core_calc` 未改动（45）；`check-spec.ps1` 任务 11/33、0 错误 0 警告。
- 自动化验证（2027-01-01，v1.0 Wave 1）：`app` 新增 `test/trade_colors_test.dart` 10 条 + 更新 `brief_page_test` / `index_link_batch_dialog_test` 各 1 处 → `flutter analyze` 0 issue、`flutter test` **67 passed**；`core_calc` 45 / `data` 172 passed + 3 skipped 未改动；`check-spec.ps1` 对 `v1.0-ux-craft` 校验通过（验收标准 53 项、任务 5/33、waves 6 组，0 错误 0 警告）。
- 自动化验证（2026-12-31，v1.0 体验收口立项）：本轮只新增评审与 spec 三件套（`docs/ux-review-v1.0.md`、`.kiro/specs/v1.0-ux-craft`），**未改任何代码**，故三侧测试基线不变（`core_calc` 45 / `data` 172 / `app` 57）；`check-spec.ps1` 对 `v1.0-ux-craft` 校验通过（验收标准 53 项、任务 0/33、waves 6 组，0 错误 0 警告）。

- 自动化验证（2026-12-30，v0.9.1 健康度深化）：`app` **55 条**、`data` **164 条**（3 条实盘相关默认跳过）测试全绿；`flutter analyze`（app）与 `dart analyze lib test`（data）0 问题；`audit_pnl.dart` 对本地库只读副本实跑输出见 `docs/07` 第 18.4 节；未重打安装包（下次发版一并重打）。
- 自动化验证（2026-12-30，v0.9 投资组合看板）：`app` 49 条、`data` 142 条（3 条实盘相关默认跳过）测试全绿；`flutter analyze`（app）与 `dart analyze lib test`（data）0 问题；本地库副本只读走查首屏与 `docs/12` 脱敏示例盘点逐项一致（总市值 ¥1,000,000.00 / 成本 ¥1,100,000.00 / 浮亏 −10.00% / 今日 −0.80% / 60 只 / 等效等权 24 / 健康度「2 预警 · 2 留意 · 2 良好」）；`tools\build_windows.ps1 -Mode release` 重建成功；安装包重打 `dist\GridTrade-Setup-0.1.0.exe`（13.1 MB）。
- 组合看板（v0.9）：默认首页；七段为口径条 / 8 张 KPI / 健康度体检 / 资产分布 / 组合走势与回撤 / 今日变化与关注 / 持仓明细（搜索 + 计数筛选 + 排序 + 行详情）；决策台与盘后简报顶部有组合快照条；口径「持仓总市值（场内）」不含现金与场外资产；详见 `docs/07` 第 17 节。
- 自动同步（v0.8）：应用启动后每 15 秒只做一次元数据 stat 比对，两个来源有变化才解析入库；有新流水自动 `invalidateLedgerAndCalc()` + 增量重算；`app_meta` 存 `trade_autosync.settings` / `trade_autosync.state`（不改表结构）；数据管理页顶部可开关、改路径、改忽略代码、点「立即检查并同步」；详见 `docs/07` 第 16 节。
- 安装包：`dist\GridTrade-Setup-0.1.0.exe`（Inno Setup 6，13,771,968 B，简体中文；安装到当前用户 `%LOCALAPPDATA%\Programs\GridTrade`，可选桌面快捷方式；静默试装/卸载验证通过）。构建：`pwsh -File tools\package_windows.ps1`（需要 Inno Setup 6：`winget install --id JRSoftware.InnoSetup -e --scope user`）。
- 行情同步（2026-12-22）：腾讯（3 镜像域名）优先、东财备用；日历与标的均增量尾段（10 天重叠），30 分钟内重复点击跳过；除权除息由 qfq 尾段比对触发该标的窗口全量替换与重算；只下载/计算 2019-05 起窗口（约 1,855 个交易日）；详见 `docs/09` 第 7 节（含 7.5、7.6）、`docs/06` 第 6 节。
- 本地数据库已启用 **SQLCipher 加密**（4.21.0）：启动时由当前用户 DPAPI 保护的密钥（同目录 `grid_trade.sqlite.key`）解密；明文旧库首次启动自动加密迁移；release 产物使用 `sqlcipher.dll` 而非 `sqlite3.dll`。详见 `docs/07` 第 9.3 节。

## 文档导航

| 文档 | 内容 |
|---|---|
| `docs/00-项目现状盘点与规范化记录.md` | 本次规范化的盘点结论、发现的文档不一致、遗留待决策项 |
| `docs/01-PBIX解析与算法说明.md` | 旧 PBIX 指标口径与网格算法解析 |
| `docs/02-需求基线.md` | 需求基线 v1.0（R-01…R-55，已定稿） |
| `docs/03-技术方案.md` | 技术方案 v1.0（与现状的偏差见 `docs/00`） |
| `docs/04`–`docs/09` | M1 数据层、M2 内核、M3 管线、M4 界面、追踪标的、数据获取与添加标的说明 |
| `docs/10-产品愿景与功能规划畅想.md` | 长期定位与功能规划畅想（头脑风暴记录，非承诺） |
| `docs/11-功能价值评估与优先级建议.md` | 对 docs/10 设想的功能价值评估与优先级建议 |
| `docs/12-产品规划v2-投资组合看板与网格闭环.md` | 产品规划 v2：先看清组合再决定动不动；v0.9 投资组合看板详细设计与实施路线（取代 docs/10、docs/11 的路线顺序） |
| `docs/decision-log.md` | 决策记录与待拍板事项（DEC-xxx：建议、当前决定、状态、以后要改时改哪里） |
| `docs/ux-review.md` / `ux-review-v0.4.md` / `ux-review-v1.0.md` | 界面体验评审记录（v1.0 体验收口依据） |
| `docs/README.md` | 文档索引与文档规范 |
| `.kiro/steering/` | 项目规范：`product.md` / `tech.md` / `structure.md` / `documentation.md` |
| `.kiro/specs/` | Spec 三件套：`v0.1-daily-advice`（已交付）、`v0.2-review-backtest`（已交付）、`v0.3-multiplatform`（规划 0/6）、`v0.4-post-close-brief`（已交付 19/19）、`v0.5-onboarding-ux`（已交付 19/19）、`v0.6-ux-comprehension`（已交付 17/17）、`v0.6-import-mapping`（已交付 14/14）、`v0.7-ledger-capture`（已交付 12/12）、`v0.7-brand-identity`（已交付 8/8）、`v0.8-trade-autosync`（已交付 13/13）、`v0.9-portfolio-cockpit`（已交付 14/14）、`v0.9.1-health-deepening`（已交付 10/10）、`v1.0-ux-craft`（已交付 33/33，Wave 1–6 全完成，复测 SEQ 已登记）、`v1.1-valuation-autolink`（已立项 0/23）、`v0.9.2-classification-targets`（已立项 0/12）、`v0.10-cash-position`（已立项 0/9）、`v0.10-return-attribution`（已立项 0/11）、`v0.10-decision-discipline`（已立项 0/9）、`v0.10-history-backfill`（已立项 0/9） |
| `CHANGELOG.md` | 按版本记录变更（M0 → 当前） |
| `CONTRIBUTING.md` | 开发流程、提交规范、验收门槛、文档同步清单 |
| `AGENTS.md` | 面向 AI 助手的项目摘要（进度与构建约束） |

## 目录结构

```text
app/                  Flutter 应用（windows / macos / android / ios 壳 + lib/ + test/）
packages/
  core_models/        领域枚举与 CalcParams（纯 Dart）
  core_calc/          计算内核：账本 / 指标 / 阈值 / 决策（纯 Dart，零 Flutter 依赖）
  data/               本地数据层：Drift 表、导入、迁移、东财适配、管线与查询服务
tools/                build_windows.ps1、package_windows.ps1、installer/（Inno Setup）、PBIX 资产导出脚本、migration_data/（导出产物不入库）
dist/                 Windows 安装包产物（GridTrade-Setup-<版本>.exe，不入库）
docs/                 项目文档（00–12、ux-review、decision-log 等）
.kiro/                项目规范（steering）与 Spec（specs）
_analysis/            PBIX 解析草稿区（不入库）
```

## 环境

- Flutter 3.50.3（本地 SDK 目录）、Dart 3.14.3、Visual Studio 2026 Insiders（Desktop C++）
- 镜像环境变量（用户级）：`PUB_HOSTED_URL=https://pub.flutter-io.cn`、`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`
- 只读资料目录：「家庭财务」源目录（默认探测 `%OneDrive%\Documents\家庭财务`，可用环境变量 `GRID_TRADE_FINANCE_DIR` 指定；严禁写入，需要时先复制）

## 常用命令

```powershell
# 取依赖
cd app; flutter pub get
cd packages\core_calc; dart pub get
cd packages\data; dart pub get

# 静态检查 / 测试（在各自目录）
flutter analyze ; flutter test      # app
dart analyze ; dart test            # packages/core_calc、packages/data

# 改 Drift 表定义后重新生成
cd packages\data; dart run build_runner build

# Windows 构建（release / debug 运行）
pwsh -File tools\build_windows.ps1                  # release
pwsh -File tools\build_windows.ps1 -Mode debug -Run # debug 并运行
pwsh -File tools\package_windows.ps1                 # release + 生成 dist\GridTrade-Setup-<版本>.exe（Inno Setup 6）
# 等价手动方式：
subst X: <仓库所在目录>
cd X:\app; flutter run -d windows
```

构建产物：`app\build\windows\x64\runner\Release\grid_trade_app.exe`；安装包：`dist\GridTrade-Setup-<版本>.exe`。数据库默认路径 `%LOCALAPPDATA%\grid_trade\grid_trade.sqlite`，可用环境变量 `GRID_TRADE_DB` 指向其他库。

## 使用流程

- **首次**：安装并打开软件 → 新库自动进入三步向导（① 导入交易流水 `家庭资产数据.xlsx` → ② 同步行情并计算 → ③ 进入应用；可跳过，之后到「数据管理」补做）→（v1.1 起）估值与指数关联都自动为主：每日同步自动抓取蛋卷指数估值（PE/PB 历史分位 + 股息率分位，按 `V_auto` 合成低估比例），指数关联在数据管理「自动关联指数」在线评估（基金跟踪标的 / 行业映射 / 东财行业板块 / 名称 / 相关性，仅高置信自动写入，手工绑定加锁）；未覆盖或需手工兜底时在数据管理估值卡「高级：手工估值与自定义接口」折叠区补录（PE/PB 百分位 / ROE / 景气度仍按原公式合成）。PBIX 历史迁移在「高级 / 可选：旧数据迁移」。
- **日常盘后**：数据管理 →「同步行情并计算」→ 决策台看结果；需要留存时到「建议版本」生成草稿（与上期对比新增/变化/移除）并按需采纳。
- **添加标的**：决策台「添加标的」输入代码/名称/拼音在线搜索，点击即加入追踪（当前持仓自动纳入且锁定）。

## 已知限制与下一步

- 发布包为 Inno Setup 安装程序（未做 MSIX/代码签名/商店分发）；`app` 版本已对齐 `0.1.0+1`，`packages/*` 仍保留 `0.1.0-m3` 标签（`kCalcVersionTag` 未改）。
- 密钥管理：Windows 已用 DPAPI（密文存同目录 `grid_trade.sqlite.key`）；macOS Keychain 与其它平台受限文件兜底已实现但未实机验证；密钥文件丢失或换 Windows 用户后加密库无法打开，需用 `.gtbackup` 恢复。
- 复盘看板目前仅单标的汇总与折线；PBIX 第 2–14 页等价分析与回测在 v0.2。
- 全量重算约 70–100 秒，增量约 3 秒。
- 投资组合已有独立页且是默认首页（v0.9，`docs/12` 总纲 / `docs/07` 第 17 节）；v0.9.1 已补口径自检、指数关联批量补齐与「估值分位」健康项（`docs/07` 第 18 节）；仍缺：现金与场外资产（只算场内）、行业赛道标签（v0.9.2 待拍板）、历史清仓标的行情回补；v1.1 起指数关联与估值可自动抓取（蛋卷公开接口 + 基金 F10 / 东财行业），未覆盖指数仍可在「高级：手工估值与自定义接口」补录。
- 下一步：`v1.1-valuation-autolink` 已实施（2027-01-02 23/23）；路线图剩余 5 个 spec 三件套已立项（`v0.9.2-classification-targets` 0/12、`v0.10-cash-position` 0/9、`v0.10-return-attribution` 0/11、`v0.10-decision-discipline` 0/9、`v0.10-history-backfill` 0/9），待按 `docs/decision-log.md` DEC-030～DEC-035 拍板与排期后实施；其后按需 `v0.3-multiplatform`。决策记录见 `docs/decision-log.md`。`v0.7-brand-identity` 已于 2026-12-31 8/8 收尾（3.2 安装后人工验收由用户确认通过）。

## 许可

- **作者编写的代码与文档**：[MIT](LICENSE) © 2026 lornshrimp。软件按「现状」提供，不附带任何担保。
- **第三方组件与数据来源**：微软 VC++ 运行库（`tools/vcrt-x64/*.dll`）、Inno Setup 简体中文语言文件（`tools/installer/ChineseSimplified.isl`）、Flutter 模板默认图标，以及 SQLCipher / OpenSSL 等运行时依赖，**不属于 MIT 覆盖范围**，各自按其原始许可使用——详见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。
- **使用边界**：本项目不提供投资顾问服务，不对外提供选股、买卖点或投资咨询，**不构成任何投资建议**；据此进行真实交易的决策与风险自负。
