# Changelog

本项目变更记录，格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本按里程碑标注（`0.1.0-mN`），日期为北京时间。

## [Unreleased]

### Changed
- **v1.1 估值自动化与指数自动关联（2027-01-02，spec `v1.1-valuation-autolink` 23/23，见 `docs/07` 第 27 节、`docs/05` 第 11 节、DEC-036～DEC-039）**：`schemaVersion` 3→4（仅加列，旧行不变）、不新增第三方依赖、`U` 与阈值公式零改动。
  - **指数自动关联**：基金 F10 跟踪标的（`f10_benchmark`，high）、个股行业映射（`industry_map`，high）、东财 `BK` 行业板块（`industry_bk`，high）、本地名称匹配（`name_match`，high 需过 30 日 ≥5 条行情闸口）、相关性兜底（`correlation`，`r≥0.75` 且领先第二名 ≥0.05 才 medium，否则 low）。批量弹窗在线评估（进度 `i/N` + 取消零写库、来源中文 Chip + `reason`、默认只勾 high、`automatic: true` 保存不碰参考比例、写来源不加锁）；手工保存写 `manual` + `index_link_locked=true`；`IndexLinkDialog` 显示来源与锁定并支持「解除锁定并恢复自动关联」；新添加但未绑定的非指数 / 非 `BK` 标的后台 `evaluateFor` 一次，仅 high 自动落库、其余静默写脱敏日志。
  - **自动估值（蛋卷）**：`DanjuanApi` 拉列表 + `pe_history` / `pb_history?day=all`（300ms 限速、20s 超时、5xx/429 重试），`AutoValuationService` 按本地指数匹配目标（直接命中和 `valuation.proxy_map` 代理）→ 周频逐点 `rollingPercentileRank`（无未来函数，10 年 / ≥3 年 / ≥120 样本）+ `computeAutoLowRate`（非金融 0.45/0.35/0.20、PB 主导 0.15/0.65/0.20，缺项分子分母同剔归一；`div_pct` 首版写 null）写 `fact_valuations(source='danjuan')`、代理共享只存一份、`overwriteManual=false` 跳过非 danjuan 行、当日节流 `valuation.last_auto_sync_date`、`written>0` 时 `invalidateCalc`。
  - **口径开关**：`resolveValuationLowRate`（`compat` / `legacy` 恒旧口径 `lowRate ?? computeUndervalueRatio`，`v2 + auto_v2` 有效分位优先 `V_auto` 否则回退旧值）收口 `CalcPipeline` / `backtest_service` / `portfolio_queries` 三处；`app_meta['valuation.algo_version']` 开关，`AppController.setValuationAlgoVersion` 切换 → 仅失效 L4–L6 并重算；数据管理估值卡自动摘要（当前口径 / 覆盖 X/Y / 代理 Z 只 / 未覆盖代码 / 最近日期）+「立即同步估值」`Key('valuation-sync-now')` + 算法下拉 `Key('valuation-algo-selector')`；原手工录入与自定义 HTTP 接口收进默认折叠的 `Key('valuation-manual-advanced')`「高级：手工估值与自定义接口」。
  - **同步编排**：`syncAndCalc` 计算阶段前 `_syncAutoValuationIfNeeded`（仅 `auto_v2`、当日节流、`full` 时 force）；单指数失败继续其余，整体异常 catch + 脱敏日志 + 非阻断提示「自动估值未完全更新，已沿用已有估值与价格位置继续计算」，绝不阻断行情同步与 L2–L6 计算。
  - **对比脚本**：`packages/data/tool/compare_valuation_algos.dart` 只读对比 `legacy` / `auto_v2`（临时副本、只输出统计值与公开指数代码）。
  - **数据**：`dim_instruments` 增 `index_link_source` / `index_link_locked`，`fact_valuations` 增 `pe_pct` / `pb_pct` / `div_pct`；`EastMoneyProvider` 支持 `BK`（`90.BKxxxx`）与 `f127` 行业名、`fetchIndustryBoards`；`FallbackMarketDataProvider` 对 `BK` 固定走东财。
  - **测试**：`core_calc` 新增 `valuation_auto_test` → **59 passed**；`data` 新增 `valuation_autolink_test` / `valuation_pipeline_test` → **231 passed / 3 skipped**；`app` 新增 `valuation_autolink_ui_test`、更新 `data_page_validation_test` / `widget_test` / `backtest_tables_test` / `portfolio_queries_test` → **142 passed**；三侧 analyze 0 issue。
- **v1.0.3「决策 → 采纳 → 历史网格」闭环（2027-01-01，见 `docs/07` §26.8、DEC-025 / DEC-026）**：不改表结构（`schemaVersion` 仍 3）、不新增依赖、不改计算口径。
  - **决策 → 明细新增「采纳当前网格」**（`Key('decision-adopt-grid')`）：看完建议、照着调好之后直接在决策页标记已采纳 —— 确认弹窗选备注、生效日取当前所选交易日（所选日非最新时红字提醒）；同一天重复采纳原地更新同一版本（不新增），同日旧草稿一并清理；结果 toast 给出与上一版相比的新增/变化/移除/不变与「N 只与它一致、不再标『需调整』」。
  - **「建议版本」改名「历史网格」**（`GridHistoryPage`，删除 `suggestions_page.dart`）：去掉生成草稿卡片与采纳按钮，只作历史查看（版本列表 / 明细 / 与上期差异筛选 / 导出 / 空态引导回决策页采纳）；默认选最新版本；旧草稿标「草稿（未采纳）」并注明不参与「需调整」对比。「更多」页入口改为「历史网格」（`Key('more-grid-history')`）。`AppController.generateSuggestion / adoptSuggestion` 删除，改为 `adoptCurrentGrid(date:, note:)`。
  - **「需调整」= 与最近一个已采纳 / 迁移历史网格对比**：新增 `packages/data/lib/src/calc/grid_history.dart`（`loadGridHistory / gridAsOf`，`CalcPipeline` 改调它）；`SuggestionService.adoptedAsOf(date)` 取生效日不晚于当期的最近一个 adopted / migrated 版本；`adoptDecision` 事务后立刻用同一份历史网格 + `DecisionEngine.adjustFlag` 重算 `date >= 生效日` 的 `adjust_flag`（并改写 `payload_json.adjustFlag`）——与下次重算同口径，采纳当日一致的标的马上不再标「需调整」。决策页提示改为「对比基准：历史网格 vN（生效日 X）……」，详情弹窗「数字明细」新增「对比基准」（与 vN 一致 / 每涨 a→b、买入量 x→y / 尚未采纳任何历史网格），两枚标签加 `Tooltip`。
  - **测试**：`data` 新增 `adopt_decision_test` 3 例（**202 passed / 3 skipped**）；`app` 新增 1 例并更新 `navigation_test` 键名（**129 passed**）；`data` `dart analyze lib test` 与 `app` `flutter analyze` 均 0 issue。

### Fixed
- **v1.0.6 忽略的证券代码 = 导入交易流水时整行忽略、库里不留它的流水（2027-01-01，见 `docs/07` §26.11、DEC-029）**：不改表结构（`schemaVersion` 仍 3）、不新增依赖、不改计算口径、不重算其余账户。
  - **所有交易流水入口在入库前按忽略清单整行过滤**：`ImportService.importTrades` 新增 `excludedCodes` 参数（不传时读「自动同步交易流水」设置里的那份唯一清单），命中行不写 `fact_trades`、不建 `dim_accounts`，新增 `ImportSummary.excludedByIgnore` 与批次说明「命中忽略代码 N 行，整行不导入」；`TradeAutoSyncService.sync` 的 Excel 分支原来漏了过滤（只有交割单解析器传了 `excludedCodes`），现在 Excel 与交割单都传入，`excludedRows` 与摘要「剔除忽略代码 N 行」把 Excel 命中行也计入，`dupSkipped` 不再把被忽略行算成重复；`importTradesExcel` / `importTradesWithMapping` 消息补「命中忽略代码 N 行，整行未导入」。
  - **清理库里已入库的被忽略代码**：`IgnoredCodesService` 新增 `IgnoredPurgeResult` 与 `purge({only})`，单事务删除该代码的 `fact_trades`、`dim_accounts`、对应账户的 `fact_position_daily` / `fact_account_daily`、`fact_indicator_daily` / `fact_threshold_daily` / `fact_decision_daily`、`fact_quote_raw` / `fact_quote_adj` / `fact_adj_factors` / `fact_corporate_actions`、`recalc_queue` 中点名该代码的任务；保留 `dim_instruments`（品种目录）、`tracked_instruments`（手动添加）与历史建议版本。组合页持仓、市值与成本、复盘看板、决策台随之不再含它。
  - **触发时机**：保存设置时忽略清单新增代码 → `TrackingService.applyIgnoredChange` 改返回 `({needRecalc, purged})` 并在内部调 `purge(only: 新增)`（含手动追踪的代码清 L4–L6 水位并需重算）；每次打开软件 / 换库时 `AppController._purgeIgnoredOnStartup` 按整份清单清一次残留（`lastIgnoredPurge` 记录、`revision++` + `notifyListeners()`）；`saveAutoSyncSettings` 写入 `lastIgnoredPurge`。
  - **手工记账 / 手动添加边界**：`ImportService.addManualTrade` / `updateManualTrade` 拒绝忽略清单里的代码（提示先到「数据管理 → 同步交易流水 → 路径与忽略代码」移出忽略清单）；手动添加追踪仍优先——照常取行情，但它的交易流水仍不导入。
  - **界面文案**：数据管理页忽略代码输入框标签改「忽略的证券代码（逗号分隔；导入交易流水时整行忽略、不入库，如 940018 场外货币基金）」，说明段落与保存 toast（追加 `purged.summary`）同步。
  - **测试**：`data` 新增 `ignored_codes_test.dart` 4 例 + `trade_auto_sync_test.dart` 1 例 + `calc_scope_test.dart` 改写忽略用例 → **209 passed / 3 skipped**；`app` 新增 3 例（保存忽略清单清理残留与摘要、启动维护自动清理并 `revision++`、数据管理页保存后提示清除摘要）→ **134 passed**；两侧 analyze 0 issue；真实库只读副本实测 `purge()` 只清掉命中代码的流水 / 账户 / 账本行，其余流水一条不少。
- **v1.0.5 复盘看板遵守忽略清单（2027-01-01，见 `docs/07` §26.10、DEC-028）**：不改表结构（`schemaVersion` 仍 3）、不改账本 L2/L3 与组合页持仓、不重算。
  - **被忽略的证券不再出现在复盘**：真实库里被忽略的 940018 仍是一条真实持仓（6 笔流水、约 3,315 份），但忽略清单只让它「不取行情 / 不算指标与决策」，复盘查询原来读全表 `dim_accounts`，导致账户下拉出现只持有它的「示例券商」、表格出现 940018。`ReviewQueries` 新增 `hiddenCodes()`（忽略清单 − 手动添加进追踪的代码，手动添加优先）与 `_addHiddenFilter`，接入 `reviewInstruments`、`accountsOf([code])`、`positionReview`、`sellIncrementReview`、`efficiencyReview`、`positionSeries`、`sellSeries`、`processRows`、`marketReview`；只有被忽略代码的账户从下拉消失，共用账户保留但只隐藏那只标的的行。
  - **保存忽略清单立即生效**：`AppController.saveAutoSyncSettings` 在忽略清单变化时（`applyIgnoredChange` 之后）`revision++` + `notifyListeners()`，挂在 `IndexedStack` 里的复盘页 / 决策台自动重取；已选账户不在新选项内时回落「全部账户」。
  - **测试**：`data` 新增 `review_queries_test` 1 例（**204 passed / 3 skipped**）；`app` 新增 `review_page_test` 1 例（**131 passed**）；两侧 analyze 0 issue。
- **v1.0.4 复盘看板账户语义与「全部」选项（2027-01-01，见 `docs/07` §26.9、DEC-027）**：不改表结构（`schemaVersion` 仍 3）、不新增依赖、不改计算口径、历史库无需重算。
  - **账户 = 投资人 × 券商（去掉标的代码）**：`packages/data/lib/src/review/review_queries.dart` 新增 `ReviewAccount`、`reviewAccountLabel`、`reviewAccountKey`、`parseReviewAccountKey`；`accountsOf([code])` 改 `SELECT DISTINCT holder, channel FROM dim_accounts [WHERE code = ?]`，选项值改为账户 key、标签不再带标的代码；私有 `_addAccountFilter` 按 `p.account_id IN (SELECT id FROM dim_accounts WHERE holder = ? AND channel = ?)` 过滤（该账户下所有标的），覆盖 `positionReview / sellIncrementReview / efficiencyReview（新增 account 参数）/ positionSeries / sellSeries`；`processRows` 删除无用的 `accountId` 参数；持仓收益表「账户」列与导出改用 `reviewAccountLabel`，与组合页「按账户」分布口径一致。
  - **标的 / 账户下拉可切回「全部」**：`app/lib/src/pages/review_page.dart` 两个 `DropdownButton` 显式加首项「全部标的」「全部账户」（`Key('review-code-filter')` / `Key('review-account-filter')`），选回首项即清空筛选；`_account` 取代 `_accountId`（存账户 key）；账户列表不再随标的联动，切换标的保留已选账户；已选账户不在选项内时自动回落全部。
  - **测试**：`data` 新增 `review_queries_test` 1 例（**203 passed / 3 skipped**）；`app` 新增 `review_page_test` 1 例（**130 passed**）；两侧 analyze 0 issue。
- **v1.0.2（人工试用 5 条修复）：数据体检两处误报、决策明细补建底仓三档表、标签不再叠、启动自动同步扩到日历+行情+计算、回测页可返回且配色统一（2027-01-01，见 `docs/07` §26.7、DEC-021～DEC-024）**：不改表结构（`schemaVersion` 仍为 3）、不新增依赖、不改计算口径。
  - **数据体检两处误报（DEC-021）**：①「近 7 天有同步失败」改为只看「未恢复」的失败 —— 同一 `(kind, target)` 之后有成功记录即视为已恢复；行情类（`quote` / `qfq_refresh`）失败且该代码已不在同步范围（追踪标的 ∪ 绑定指数，如被列入「忽略的证券代码」的 940018）也不再计入；未恢复的仍报 warn。②「交易日历需补齐到今天」不再拿 `日历最新 < 今天` 判（`dim_calendar` 只存交易日，周末与节假日停在上一个交易日是正常状态）；新增 `lastSettledBoundary(now)`（最近一个已收盘工作日的 15:30，周六日回退周五），只有在该时点之后还没成功同步过交易日历才提示「X 收盘后还没校验过交易日历」，同步过即通过（休市日同步回来日历不变也算校验过）。
  - **决策 → 明细新增「建底仓三档（低 / 中 / 高）」表（DEC-022）**：主表下方新增卡片（`Key('base-position-table')`），列 = 代码 / 名称 / 低档价·量 / 中档价·量 / 高档价·量 / 建底仓金额合计，只列「建底仓 = 是」的标的，搜索与筛选共享、行可点开详情弹窗；弹窗「数字明细」改为三档逐行「价 × 量 ≈ 金额」+ 合计；导出 xlsx 表头补齐三档价量与建底仓金额。数据原本已在决策载荷（`downBasePositionPrice` / `basePositionPrice` / `upBasePositionPrice` 与 `downBuildQty` / `buildBaseQty` / `upBuildQty`），本次只补展示。
  - **「需调整」「建底仓」标签不再上下摞叠被裁切**：原来的两个 Material `Chip` 在 `Wrap` 里列宽一窄就折行、被行高上限 44 裁掉，改为自绘单行小胶囊横向并排（无标签时显示「—」）。
  - **启动自动同步扩为整条管线（DEC-023）**：`AppController.runStartupAutoSync()`（由启动后 3 秒的 `_autoSyncTick` 调）—— 流水指纹变了走 `syncAndCalc()`（流水 → 日历 → 行情 → 计算）；指纹没变但体检里「缺行情 / 交易日历未校验 / 计算结果落后」任一不过也自动跑一次；同一已收盘工作日最多自动尝试一次（`app_meta['auto_sync.market_attempt_at']`），失败留给手动重试。
  - **回测页补返回入口与主题配色（DEC-024）**：`BacktestPage` 包进 `Scaffold` + `AppBar('回测')` —— 左上角系统返回箭头 + 右上角「返回主界面」按钮（`Key('backtest-back')`）都能退回主界面；`_kpi()` 与空态图标去掉硬编码灰色与固定字号，改读主题。
  - **决策 → 明细不再出现被忽略的持仓（2027-01-01 追加）**：被列入「忽略的证券代码」、不取行情的持仓（如 940018）虽仍是真实持仓，但不在 `TrackingService.trackedCodes()` 的追踪范围里；`DashboardPage._load` 之前直接拿 `tracking.list()`（其中保留了 `isExcluded` 行用于展示标记）当「追踪列表」，导致它被算进「追踪中但当前交易日暂无决策的标的」、日期选择器的「决策 84/85 · 部分更新」与追踪只数，还会让「完整交易日」判定永远不成立。改为 `list().where((t) => !t.isExcluded)` 后再算追踪范围，决策表 / 日期覆盖数 / 暂无决策清单 / 追踪只数口径一致。`app` 新增 1 例（被忽略的持仓不出现在决策明细与暂无决策清单里），**128 passed**。
  - **测试**：`data` 新增 9 例（失败恢复 / 不在范围豁免 / 范围内仍报 / 非行情类不豁免；周末与盘中通过 / 收盘后未校验报 warn / 节假日收盘后同步过通过 / 边界），**199 passed / 3 skipped**；`app` 新增 5 例（`decision_detail_page_test` 3 例：三档表、标签同排、弹窗三档；`backtest_page_test` 回测页返回入口 1 例；`trade_autosync_test` 启动自动同步 1 例），**127 passed**；两侧 analyze 0 issue。真实库副本实测：旧副本启动即自动跑「正在同步行情并计算…」，已含忽略清单的库数据体检 6 项全绿并给出「✓ 数据可用」，决策明细标签并排、三档表 13 行数值与合计正确，回测页可返回、底色与主界面一致。
- **v1.0.1（体验修复）：手工记账不再等 2.5 分钟、快捷键走原始 KeyEvent、「记一笔」进首屏、「不取行情的标的」复用同一份忽略清单（2027-01-01，见 `docs/07` §26.6、DEC-018 / DEC-019 / DEC-020）**：不改表结构（`schemaVersion` 仍为 3）、不新增依赖、不改计算口径。
  - **局部重算（DEC-018）**：`packages/data` 新增 `CalcScope{accountIds, fromDate, fullDownstream}` 与 `CalcPipeline(scope:)` —— 只删受影响账户 `date >= fromDate` 的持仓/账户日级行与全代码的阈值/决策行，L2/L3 仍在内存按账户全量滚（保证 L5/L6 的 histories 完整）但只对范围内账户写库，范围内账户用「该日期之前最后一根水位」接上；`full` / 账本口径升级 / 行情基准替换自动退回全量。`ImportService` 新增 `accountsOfTrade` / `scopeForChange` / `scopeOfTrade`，新增 / 编辑 / 删除手工流水都改传 scope（新标的进入追踪、标的退出追踪时置 `fullDownstream`）。实测（库副本、同一脚本直跑 `data`）：增量空跑 3.0 s、**局部重算 4.2 s / 3.9 s**、全量 320.5 s —— 记账从「约 2 分 37 秒」降到「4 秒级」。
  - **快捷键（DEC-020）**：`Ctrl+数字`（主键盘 1..6 与小键盘 1..6）/ `Ctrl+F` 改走 `Focus(onKeyEvent:)` 的原始 `KeyEvent`，Ctrl 按住判定兼容 `controlLeft` / `controlRight` / 通用 `control`；`CallbackShortcuts` 只留 `F5` / `Esc` 并额外挂一份 `SingleActivator(control: true)` 兜底。真实窗口内的键盘注入在本机自动化环境不可达（鼠标可达），验收依据是 widget 测试（generic control + 小键盘键位 + `keyF`）。
  - **「记一笔」进首屏**：数据管理页在三级新鲜度条下方新增动作行（`Key("record-manual-top")`），点开即弹手工记账；原「交易流水」卡片标题行的同名按钮删除。
  - **不取行情的标的（DEC-019）**：撤回本轮初版的第二份清单（`app_meta.quote_excluded_codes` 与独立输入框），改为复用导入设置里那一份「忽略的证券代码」——追踪范围 =（持仓 ∪ 手动添加）−（忽略清单 − 手动添加），手动添加优先。940018 这类已经进过账本的场外货币基金按清单从追踪范围减掉：不拉行情、不算指标与决策，持仓与账本照旧；同步消息写明「已按『忽略的证券代码』跳过 N 只」，组合体检不再把它算成「缺行情」。保存设置时：新增忽略 → 立即删该代码的指标/阈值/决策行；移出忽略且本来在追踪里 → 清 L4–L6 水位并后台补算。`IgnoredCodesService`（新）读 `trade_autosync.settings`，`TrackingService` 增 `notQuotedCodes` / `applyIgnoredChange`。
  - **测试**：`data` 新增 `calc_scope_test`（3 例：局部与全量逐行等价、补记更早日期、忽略清单 = 不取行情且手动添加优先），`data` **190 passed / 3 skipped**、`app` **122 passed**、两侧 analyze 0 issue；`trade_autosync_test` 的输入框标签随文案更新。
- **成本口径：一律取交割单「发生金额」，禁用「成交单价 × 数量」（2026-12-31，见 `docs/decision-log.md` DEC-006、`docs/07` 第 20 节）**：用户要求买入成本 / 卖出净额按交割单的最终结算金额（发生金额，含手续费 / 印花税 / 过户费）反算 —— 买价高于成交价、卖出净额低于成交价。核对本地库买卖流水：**金额本身已是发生金额口径**（多数行或可精确对上 `数量×价格+三费`，或因源表费用列留空而只体现总额；仅少数清仓行金额恰等于 `数量×价格`，为尾差几分的行），所以账本 v2 一直用 `amount` 是对的。改动两处保留：① `ExcelImporters.amountAliases` 把「发生金额 / 清算金额 / 结算金额」排到「成交金额」之前（列优先级）；② 交割单解析去掉 `数量×价格` 兜底（`amount: rawAmt`，缺失时才由 `manualTradeAmount` 加三费推导）。原「Excel 行金额为空补金额」与「`_toFlow` 对 `amount=0` 补金额」两处**已撤回，见下条更正**。
- **更正：2 行 `amount=0` 的买入是 ETF 份额拆分新增份额，不是金额漏填（2026-12-31 晚，见 `docs/07` §20.4）**：`510999 消费ETF 2021-06-24 买 500 @5.000`、`512998 医药ETF 2021-06-25 买 200 @3.000` 实为两只 ETF 在 2021-06-25 的 **1:4 份额拆分**新增份额（基金公司公告 + `fact_quote_adj` 的 `adj_factor` 0.25→1.0 + 数量算术 300→1200 / 100→400 三路吻合），`amount = 0` 不是漏填；账本 `isShareCorporate` 本就按「只增数量、成本不变」处理，`510999` 0.5234、`512998` 0.2618 是对的（上一版 `v2-t0-2` 会把它们抬到约 0.7100 / 0.3200，属误修）。撤回：`_toFlow` 与 Excel 导入都不再给 `amount=0` 的行补金额；`kLedgerEngineVersion` 提到 `v2-t0-3` 触发旧库重建回正确值。同时修两处同族问题：① `suggestMapping(dataRows:)` 按数据行投票选「与方向符号一致（买负卖正）」的第一顺位金额列（本表「成交金额」与「发生金额」同额反号，硬取第一顺位会把股息 / 红利税符号弄反）；列映射向导同步传入数据行。② 买卖行金额符号以方向为准归一（源表 3 行买入记成正数：990045 ×2、990547 ×1，账本会静默跳过），导入边界逐行归一 + 全量重建时 `UPDATE fact_trades SET amount = -amount`（只碰 `qty≠0` 的买卖行）。本地库副本重算后 60/60 逐只对账 0 差异、示例组合总市值 / 总成本不变、对应标的均价回到正确值。
- **交易流水改为「打开软件时一次 + 手动刷新」，取消 15 秒轮询（2026-12-31，见 DEC-007）**：交割单一天只更新一次，定时轮询没有收益。删除 `AppController.kAutoSyncPollInterval` 与 `_autoSyncTimer`；`_restartAutoSyncTimers` 只在启动后 3 秒排一次检查（`enabled` 开关语义改为「打开软件时自动检查一次」），其余靠「立即检查并同步 / 组合页同步并计算」。文件被占用时的提示同步改为「关掉 Excel 后再点一次」，不再承诺「稍后自动重试」。数据管理页卡片标题、开关文案、说明段落与 `trade_auto_sync.dart` 头注释一并更新。
- 测试：`data` 新增 5 条（`trade_mapping_test`：金额列按数据行投票选列、同表两列反号取资金视角列、整表买正卖负自动翻转、符号笔误归一、份额拆分行不补金额；`calc_pipeline_test`：份额拆分行只增数量成本不变、符号笔误归一）；全量 `core_calc` **45 passed**、`data` **172 passed / 3 skipped**、`app` **57 passed**；三侧 analyze 0 issue。本地库副本全量重算（`tool/verify_ledger_qty.dart`）结果见 `docs/07` §20.5。
- **持仓数量偏差（账本 T+0 同日超卖）+ 组合页两处体验（2026-12-31，见 `docs/07` 第 19 节）**：用户反馈组合页市值不准、怀疑去重。排查结论：**去重无误**（源表与库内 `fact_trades` 逐只对账 0 差异），问题在 `core_calc` `LedgerEngine._computeV2` 处理 T+0 同日买卖——当日卖出超过昨日持仓时 `holdQty` 变负被夹 0，超卖部分被吞、随后买入全量计入，导致部分 T+0 品种（如 518999/510998/513998/165998/160998）账本持仓虚高。修复：卖出拆「按昨日均价结转 + 超卖部分按当日买入均价结转」，夹零挪到当日买入之后（卖出 ≤ 昨日持仓时与原实现数学等价）；`CalcPipeline` 增 `kLedgerEngineVersion='v2-t0-1'` + `app_meta['calc.ledger_engine_version']`，旧库版本不符自动清 L2/L3 全量重建（本地库约两分钟，无需手动全量重算）。本地库副本重算后 **60/60 持仓与 Σ流水逐只一致**，市值与成本回到示例盘点值。
- **组合页「同步并计算」不刷交易流水**：`AppController.syncAndCalc` 改为先按已存自动同步设置调 `TradeAutoSyncService.sync`（手动按钮不看「自动同步交易流水」开关，开关只管后台轮询；指纹未变跳过、有新增才入库并已失效 L2–L6），再跑「交易日历 → 行情 → 计算」；数据管理页说明文案与组合页 Tooltip 同步更新。新增 `@visibleForTesting debugJobOverride`。
- **资产分布「其余 X 只」可展开**：组合页资产分布可点行（`Key('allocation-rest-toggle')`，▸/▾）展开 `PortfolioAllocation.restSlices`，逐行显示「代码 名称 · 市值 · 占比」，再点收起。
- 测试：`core_calc` 新增 T+0 同日买卖 4 条（**45 passed**）；`app` 新增 syncAndCalc 刷流水 1 条、其余展开 1 条（**57 passed**）；`data` 脱敏示例快照随表更新（**164 passed / 3 skipped**）；三侧 analyze 0 issue。本地库副本对账/验证脚本 `tool/diag_trades.dart`、`diag_ledger_qty.dart`、`verify_ledger_qty.dart` 留在 `packages/data/tool/`（只读）。

### Added
- **路线图剩余 spec 三件套立项（2027-01-02，仅文档，未改代码；见 `docs/decision-log.md` DEC-030～DEC-035、`docs/12` 第 7 节）**：按 `docs/12` 实施路线补齐剩余 6 个 spec 的三件套并逐批提交；`check-spec.ps1` 全部 0 错误 0 警告，无 schemaVersion 改动、无测试基线改动（`core_calc` 45 / `data` 209 passed + 3 skipped / `app` 134）。
  - **`v1.1-valuation-autolink`**（估值自动化与指数自动关联，31 AC / 23 任务 / 4 Wave，0/23）：纳入原本未跟踪的三件套并把 `tasks.md` 每条任务的 `_Requirements:` 行移到任务行下一行（通过 check-spec 追溯校验）；ETF/基金官方档案自动绑定指数、自动估值数据与历史分位、估值口径统一与算法开关，计划 `schemaVersion` 3→4。
  - **`v0.9.2-classification-targets`**（分类与目标，22 AC / 12 任务 / 3 Wave，0/12）：不改 schema，分类与目标存 `app_meta['portfolio.taxonomy']` JSON v1；单一主赛道、目标占比合计 ≤100%、默认容差 5.0pp；组合页环形图按标签维度、持仓表标签列与筛选、健康第 10 项「目标偏离」（首配目标才出现，不给综合分）。
  - **`v0.10-cash-position`**（现金与仓位，16 AC / 9 任务 / 3 Wave，0/9）：`app_meta['portfolio.cash']` JSON v1 手工余额快照；现金只派生含现金总资产 / 仓位比例 / 现金比例，不进入 TWR、收益、归因、健康、决策、回测；组合页口径条常驻入口 + `CashDialog`。
  - **`v0.10-return-attribution`**（收益归因与月度报告，20 AC / 11 任务 / 3 Wave，0/11）：守恒贡献法归因 `contribution=ΔMV+Σamount`，拆 `realized / dividendNet / residual`；区间收益率复用 TWR；月报 = 同区间归因 + 操作明细 + 固定 Markdown + 5 sheet xlsx；新页 `AttributionPage` 入口在更多页。
  - **`v0.10-decision-discipline`**（决策执行复盘，18 AC / 9 任务 / 3 Wave，0/9）：决策动作 vs 成交的达标率 / 有执行率 / 数量执行率与计数、计划外交易，不合成纪律分；默认调整项范围、下一交易日执行窗口（可 1–3）、状态阈值 0.8–1.2 含端点；新页 `DisciplinePage`。
  - **`v0.10-history-backfill`**（历史行情回补，22 AC / 9 任务 / 3 Wave，0/9）：按历史持仓缺失判定候选（排除忽略清单）、按代码全窗口覆盖写 qfq（复用源兜底 / qfq 管线）、串行可取消失败隔离幂等、不自动计算；`PortfolioRules.historyStart` 默认改为自动解析；数据管理页维护区 `backfill-card`。
  - **台账同步**：`docs/decision-log.md` 增 DEC-030～DEC-035 及索引行；`docs/12` 第 7/8 节、`README.md`、`docs/README.md`、`AGENTS.md` 同步立项状态。
- **v1.0 收口：8 条复测补登 SEQ，`v1.0-ux-craft` 33/33（2027-01-01，第二轮桌面自动化重试，见 `docs/07` §26.3 / §26.5、`docs/ux-review-v1.0.md` 9.1 节）**：无代码改动，只做复测与文档。
  - **复测结果**（Release 包 + `_analysis\ux-manual\` 库副本，原库只读）：任务 1（启动约 3 秒首屏齐全）SEQ 7、任务 2（「去处理」1 次点击进入深亏清单）7、任务 3（「更多同步方式 → 只检查交易流水」2 次点击、0 秒收据、未触发计算）7、任务 4（行 → 详情抽屉，全程不换页，`Esc` 可关）7、任务 8（客户区 800×600：底部导航 + 主按钮可见 + 各段无溢出）6 —— 均通过。
  - **部分 / 未实测**：任务 7（`Tab` 焦点遍历、`F5` 分段进度、`Esc`、输入框 `Ctrl+A` 生效；`Ctrl+1..6` 与 `Ctrl+F` 在自动化按键下未触发、未定性，待真人键盘复核）SEQ 4；任务 5（「记一笔」新增 1 笔落库成功，随后 L2–L6 全量重建约 2 分 37 秒；「编辑 → 改回」二次实测因自动化通道失效未做）SEQ 4；任务 6 未实测（`freshness_test` 4 条覆盖，未评分）。
  - **复测发现（记入 `docs/07` §26.5，未修）**：① 手工记账保存后全量重建约 2.5 分钟（忙碌文案写「约 1 分钟」），任务 5「无二次重算等待」不达标；② `Ctrl+数字` / `Ctrl+F` 快捷键真实键盘可达性待复核；③ 数据管理页「记一笔」入口靠后（约 4 屏）；④ 行情同步偶发 1 只失败属数据源。
  - **文档**：`docs/07` §26.3 重写为复测表并新增 §26.5、`docs/ux-review-v1.0.md` 头部状态改「已落地（33/33）」+ 新增 9.1 节复测登记表、`README.md` / `AGENTS.md` / `docs/README.md` 同步为 33/33、`requirements.md` 头部改「已交付」、`tasks.md` 6.1 勾选并加第二轮实施注；`check-spec.ps1` 任务 33/33、0 错误 0 警告。
- **v1.0 Wave 6 完成：全量验证与文档收尾（2027-01-01，第一轮，`.kiro/specs/v1.0-ux-craft` 当时 32/33，任务 6.1 自动化部分 / 6.2，见 `docs/07` 第 26 节）**：无代码改动，只做验证与文档同步。
  - **三侧验证**：`packages/core_calc` analyze 0 issue / **45 passed**（含 L3 对拍 345,032 单元格 0 失败）；`packages/data` analyze 0 issue / **187 passed / 3 skipped**；`app` analyze 0 issue / **122 passed**。
  - **红线自查**：`schemaVersion` 仍为 3（`database.dart` 自开源发布以来无改动、无新增迁移）；`app/pubspec.yaml` / `pubspec.lock` / `packages/*/pubspec.yaml` 无改动（v1.0 全程未引入第三方依赖）。
  - **真实库副本试跑**（原库只读）：复制 `grid_trade.sqlite` 与其 `.key` 到 `_analysis\ux-manual\`（已 gitignore），`GRID_TRADE_DB` 指向副本运行 Release 包。实测启动约 3 秒即见三级新鲜度条（流水 / 行情 / 决策均为 12-31「已是最新」）+ 4 张主数字卡 + 下一步入口，状态条同时显示「正在同步行情并计算…下面先显示上一次的结果」，首屏不被阻塞；启动自动检查流水新增 6 笔、跳过重复 约 1.6 万笔、扫描交割单 4 个文件后增量重算，收据可关闭。
  - **未完成项**：当次桌面自动化输入通道不可用（绑定后窗口拿不到前台焦点，`INPUT_FOCUS_CHANGED`，点击与键盘一律被拒），`docs/ux-review-v1.0.md` 第 9 节的 8 条点击复测无法代跑，SEQ 登记留待用户本人补齐（目标：任务 1–3 ≥ 6 分、任务 5/7 ≥ 5 分）；同路径已由 `navigation_test` / `trade_autosync_test` / `manual_trade_edit_test` / `holding_drawer_test` / `text_scale_test` / `ui_error_test` 覆盖。
  - **文档**：`docs/07` 新增第 26 节（落地形态 + 验证数字 + 副本试跑）、`docs/ux-review-v1.0.md` 状态改「已落地（v1.0 收口，32/33）」并新增 4.1 节 18 项落地状态表、`README.md` / `AGENTS.md` / `docs/README.md` / 本文件同步；`check-spec.ps1` 任务 32/33、0 错误 0 警告。
- **v1.0 Wave 5 完成：导航 9→6、快捷键、字号三档、窄窗与错误口径（2027-01-01，`.kiro/specs/v1.0-ux-craft` 31/33，任务 5.1–5.8，见 `docs/07` 第 25 节、DEC-016/017）**：不改表结构、不新增依赖、不改计算口径。
  - **导航**：`NavPage` 收敛为 `portfolio 0 / decision 1 / review 2 / data 3 / params 4 / more 5`（`count = 6`），旧名 `dashboard/brief/suggestions/backtest/help` 直接删除。新增 `DecisionPage`（`TabBar`：今天做什么 = 原盘后简报 / 明细 = 原决策台；AppBar 只留 `SyncMenuButton` + TabBar），两个子页以 `embedded: true` 内嵌，逻辑零改动；新增 `MorePage`（建议版本 / 回测 / 帮助 / 关于 四卡 push 二级路由 + 设置区：字号 / 涨跌配色 / 数据目录）。跨页切 Tab 走一次性 `kDecisionTabRequest`。
  - **键盘**：`CallbackShortcuts` 挂在外壳 —— `Ctrl+1..6` 切页、`F5` 同步（busy 时忽略）、`Ctrl+F` 聚焦当前页搜索框（新增 `SearchFocusRegistry`，页面登记/注销自己的 `FocusNode`）、`Esc` 关最上层弹窗/抽屉。
  - **字号与窄窗**：设置入口补到「更多 → 设置」与关于页（`text-scale-toggle` / `text-scale-toggle-about`，三档 1.0/1.12/1.26）；4 张主数字卡补 `Semantics(标题，值，副标题)`；400×800 实测修掉「最近动作」卡表头横向溢出（字号 126% 时 186px → 0），明细行 <520 宽拆两行。
  - **同步卡片瘦身**：数据管理「同步交易流水」默认只剩一行状态（开关 + 自动检查说明 + `SyncMenuButton` + 上次检查结果/时间）与一行折叠入口（「路径与忽略代码」/「说明」/「帮助页 ›」），500 字口径说明与三个路径框收进折叠，首屏高度约 110px。
  - **错误口径**：新增 `ui_error.dart`（`UiError` / `mapError` / `ErrorPanel` / `CenteredErrorPanel`）：文件被占用（errno 32）/ 其它文件读写失败 / 内容对不上表结构 / 行情接口没有响应 / 本地密钥不匹配五类固定话术 + 「操作没有完成」兜底；正文不出现英文异常类名与栈，技术细节只进「复制诊断信息」；替换七处 `加载失败：$e` 直出。
  - **验证**：`app` `flutter analyze` 0 issue、`flutter test` **122 passed**（Wave 4 后 105；新增 `navigation_test` 6 / `text_scale_test` 6 / `ui_error_test` 5）；`data` 187 passed + 3 skipped、`core_calc` 45 未改动；`check-spec.ps1` 任务 31/33、0 错误 0 警告。
- **v1.0 Wave 4 完成：详情抽屉、今日成交直达流水、手工行编辑与撤销（2027-01-01，`.kiro/specs/v1.0-ux-craft` 23/33，任务 4.1–4.5，见 `docs/07` 第 24 节、DEC-015）**：不改表结构、不新增依赖、不改计算口径。
  - 4.1 `PortfolioQueries.holdingDetail(code)`：一次返回 `HoldingRow` + 最近 10 笔流水 + 近 60 个持仓日成本线（单位成本 + 当日原始收盘价）+ 今日网格区间（参考买入价 = 收盘 ×（1+每跌）、参考卖出价 = 收盘 ×（1+每涨）、建底仓基准价取决策载荷 `basePositionPrice`；缺决策 / 缺阈值 / 缺收盘价分别说明原因）；`TradeLedgerQueries.recent` 增可选 `code` / `date` 参数（不传行为不变）。
  - 4.2 新增 `app/lib/src/widgets/holding_detail_drawer.dart`：宽屏（≥720）右侧 420 抽屉 / 窄屏底部 sheet，`Esc` 关闭；五块 = 概览 / 最近 10 笔流水（在数据管理查看）/ 现价与成本线迷你图（缺行情只画成本线）/ 今日网格区间 / 动作（复制代码、去决策台看这只）；替换旧的 11 行 `AlertDialog`。
  - 4.3 组合页「今日成交」可点（有成交时显示「查看流水 ›」）→ 数据管理流水区并预置「日期 + 来源」过滤（`AppController` 一次性 `TradeListFocus`，不新增页号）；数据管理显示「筛选：日期 · 代码」chip，点 ✕ 清空。
  - 4.4 手工流水可编辑：`ImportService.updateManualTrade` 单事务原地更新（只允许手工来源，否则提示「改源文件后重新同步」）；`AppController.updateManualTrade` 失效 L2–L6 后增量重算；`ManualTradeDialog(initial:)` 编辑态（预填、存自身查重跳过）；流水表手工行「编辑 / 删除」，非手工行编辑禁用带提示。
  - 4.5 「记一笔」保存后顶部提示 `showTopToast` 带「撤销」（8 秒窗口，撤销即删除本批这条并重算，超时消失记录保留）。
  - 测试：`data` 新增 `holding_detail_test.dart` 5 条、`manual_trade_edit_test.dart` 4 条 → **187 passed / 3 skipped**；`app` 新增 `holding_drawer_test.dart` 4 条、`trade_focus_test.dart` 2 条、`manual_trade_edit_test.dart` 3 条 → **105 passed**；两侧 analyze 0 issue；`core_calc` 45 未改动；`check-spec.ps1` 23/33、0 错误 0 警告。
- **v1.0 Wave 3 完成：组合页首屏 + 环形图 + 持仓表能力（2027-01-01，`.kiro/specs/v1.0-ux-craft` 18/33，任务 3.1–3.7，见 `docs/07` 第 23 节、DEC-014）**：不改表结构、不新增依赖、不改计算口径。
  - 3.1 `portfolio_page.dart` 改 `CustomScrollView`（下拉刷新保留）：头部（FreshnessBar → 结论句 → 下一步 → 更多指标 / 口径自检）→ `SliverPersistentHeader(pinned)` 粘性子导航（体检 / 分布 / 走势 / 今日 / 明细，ChoiceChip 当前段高亮，点击 `ensureVisible` 回退子导航高度滚动）→ 正文五段 `SectionHeader`（新增 `app/lib/src/widgets/section_header.dart`，`GlobalKey` 定位）。
  - 3.2 新增 `app/lib/src/widgets/portfolio_headline.dart`：`portfolioHeadlineText` 四句式（正常 / 无持仓 / 计算中 / 行情未同步）；`PortfolioHeadline` 结论句 + 口径行 + 4 张主数字卡（持仓总市值（场内）/ 今日盈亏 / 浮动盈亏 / 累计总收益，总市值卡带「较上一交易日」比较，缺失不猜）；其余 4 项（投入成本 / 已实现 + 分红 / 累计净投入 / 等效等权只数）收进「更多指标 ▾」。
  - 3.3 `NextActionTile`（建议优先、决策清单类给「去决策清单」，无建议给「看体检 / 看分布」）；去重：「今日变化与关注」删去重复的今日盈亏大字与说明，只留今日成交 / 持仓变动 / 涨跌贡献 / 今日关注；极限状态（0 只 / 1 只 / 205 只 / 全缺行情）回归。
  - 3.4 新增 `app/lib/src/widgets/allocation_donut.dart`：`CustomPainter` 自绘环形（`AllocationDimension{byType,byIndex,byPnl,byAccount}`、`buildDonutSlices` ≤8 片 + 「其余」、`SegmentedButton` 四维切换、扇区 / 图例点击联动筛选并滚到明细、`Semantics` 标签、中心显示维度与总额、HSLColor 派生色阶不用涨跌色）。
  - 3.5–3.7 持仓表：六列（数量 / 市值 / 权重 / 浮动盈亏 / 收益率 / 今日）表头排序（升降切换、稳定排序、默认市值降序，删旧排序下拉）；「列」菜单可隐藏 类型 / 成本价 / 现价 / 账号数 / 最近成交 并持久化 `ui.holdings_columns`（坏值回落全显示）；组合筛选（盈亏预设 chip × 类型 chip × 未绑指数，可叠加）+ 表尾合计（市值 · 浮动盈亏 · 收益率）+ 行上限 30 → 200（「显示全部」）。
  - 测试：`app` 新增 `portfolio_headline_test.dart` 7 条、`allocation_donut_test.dart` 3 条、`holdings_table_test.dart` 5 条，更新 `portfolio_page_test.dart` 与 `index_link_batch_dialog_test.dart` 适配新首屏；`flutter analyze` 0 issue、`flutter test` **96 passed**；`data` 178 + 3 skipped、`core_calc` 45 未改动；`check-spec.ps1` 18/33、0 错误 0 警告。
- **v1.0 Wave 2 完成：数据新鲜度 + 统一同步入口 + 分段进度/取消 + 收据与最近动作（2027-01-01，`.kiro/specs/v1.0-ux-craft` 11/33，任务 2.1–2.6，见 `docs/07` 第 22 节）**：不改表结构、不新增依赖、不改计算口径。
  - 2.1 `packages/data/lib/src/portfolio/freshness.dart`（`FreshnessStatus{fresh,stale,missing}` / `FreshnessItem` / `Freshness` + `loadFreshness(db,{today})` + JSON 缓存编解码；`PortfolioQueries.freshness()`；`data.dart` 导出）。最新交易日 = `dim_calendar` 中 `<= today` 的最大交易日（忽略预排未来日期）；流水以「上一交易日」为基准（落后最新交易日 1 天不标黄），行情 / 决策按最新交易日计落后天数；流水批次取 `import_batches` 最近一次 `ok=1 AND kind='trades'`。测 `freshness_test.dart` 4 条，`data` **176 passed / 3 skipped**。
  - 2.2 `app/lib/src/widgets/freshness_bar.dart`（三格 + 状态色 `StatusColors` + 紧凑 `SyncMenuButton` + `Key('freshness-recheck')` 手动重检；首帧先用 `app_meta['ops.freshness_cache']`，再实时校验原地更新；`revision` 变化自动重检，无定时轮询）；`AppController` 新增 `freshness` / `loadCachedFreshness()` / `refreshFreshness()` / `opsTiming` / `loadOpsTiming()` / `timingLabel()`。接入投资组合页、决策台、数据管理页顶部。
  - 2.3 `app/lib/src/widgets/sync_menu_button.dart`（主按钮「同步行情并计算」+ 四档菜单：只刷新「{scope}」页面 / 只检查交易流水 / 同步行情并计算 / 全量重算二次确认；耗时取 `ops.timing` 实测，无历史给固定档位）+ `AppController.syncTradesOnly()`（有新流水才增量 `calc`；指纹未变返回「已检查，无新增流水（来源未变化）」，不再照抄上次摘要）+ `@visibleForTesting debugAutoSyncOverride`。替换四处旧入口：组合页 AppBar（删「刷新本页」与旧同步按钮）与说明条「同步」、决策台「更多」的 `sync`/`refresh` 两项、数据管理页「立即检查并同步」（删 `_autoSyncNow`）。
  - 2.4 分段进度：新增 `app/lib/src/job_receipt.dart`（`JobStage` / `StageElapsed` / `kSyncAndCalcStages` 四段权重 1:1:2:3 / `kTradesOnlyStages` / `kCalcStages`）；`JobProgress` 增可选 `stage`，`runSyncAndCalcJob` 按 `calendar` / `quotes`（每只带 `(i+1)/N`）/ `calc`（管线 0..1）回报，`trades` 段由控制器驱动；`AppController` 维护 `busyStages/busyStageIndex/busyStageDetail/busyStageDone/busyStageTotal/busyEtaSeconds/busyCancelable`，加权进度 + 「约剩 N 秒」（已用时间外推 / 上次实测倒扣）；`_run(stages, timingKey, receiptAction, cancellable, onCancel)` 结束写 `app_meta['ops.timing']`（`syncAndCalc` / `full` / `tradesOnly`，各段秒数 + total）；状态条挪为公开组件 `app/lib/src/widgets/status_bar.dart`（`AppStatusBar`：进度条 + 当前段 + 约剩 + 取消 + 段列表 `Key('busy-stage-<id>')`，完成段 ✓ / 当前段加粗带 `n/N`）。
  - 2.5 取消语义：新增 `packages/data/lib/src/job_cancel.dart`（`JobCancelled(message)`）；`CalcPipeline` 增 `isCancelled` 并把整次物化包进**单个事务**（取消抛 `JobCancelled` → 整体回滚，L2–L6 / `calc_states` / 口径版本与取消前逐行一致，无「提交后标 stale」窗口）；`runSyncAndCalcJob` 在日历前/后、行情后、计算前检查，`_syncTrackedMarket` 每只标的循环头检查（已写入行情保留）；后台 isolate 增控制端口握手（`BackgroundJobControl`，`done` 带 `metrics`、`cancelled` 带文案）；`AppController.cancelBusy()`（回测也接入统一取消，`cancelBacktest` 保留），取消提示非错误（`messageIsError=false`，收据标 `cancelled`）。
  - 2.6 收据与最近动作：`JobReceipt`（`summary` 如「流水 +3 笔 · 行情 60 只 · 决策到 2026-12-31 · 用时 41 秒」、`durationText`、JSON 编解码）；`AppController.recentJobs / lastReceipt / loadRecentJobs()`，任务结束写 `app_meta['ops.recent']`（最近 10 条）；`AppStatusBar` 消息行 `Key('receipt-toggle')` 展开 `receipt-detail`（汇总 + 分段耗时）；新组件 `app/lib/src/widgets/recent_jobs_card.dart` 放数据管理页体检卡下方（时间 / 动作 / 结果 / 用时 / 新增笔数）。
  - 测试：`data` 新增 `calc_cancel_test.dart` 2 条（取消回滚逐行一致、增量重跑不重复写；未取消正常提交）；`app` 新增 `job_progress_receipt_test.dart` 7 条（收据汇总/往返/坏数据、四段加权 + `ops.timing` + `ops.recent` 落盘、取消映射、流水段取消不进计算、全量 `full` key、状态条分段 + 收据展开、最近动作卡片）；`flutter analyze` 0 issue、`flutter test` **80 passed**；`dart test`（data）**178 passed / 3 skipped**；`check-spec.ps1` 11/33、0 错误 0 警告。
  - 测试：`app` 新增 `freshness_bar_test.dart` 2 条、`sync_menu_test.dart` 4 条，`trade_autosync_test` 1 处断言改为 `Key('sync-main')`；`flutter analyze` 0 issue、`flutter test` **73 passed**；`check-spec.ps1` 8/33、0 错误 0 警告。
- **v1.0 体验收口 Wave 1：涨跌语义色 + 显示设置 + 反馈与格式收口（2027-01-01，`.kiro/specs/v1.0-ux-craft` 5/33，见 `docs/07` 第 21 节）**：按 `design.md` §1、§10 落地任务 1.1–1.5。不改表结构（schemaVersion 仍 3）、不新增依赖、不改计算口径。
  - 语义色底座：新增 `app/lib/src/trade_colors.dart`（`TradeColorScheme{cn,intl}`：cn 红涨绿跌 `0xFFC62828`/`0xFF1B5E20`、intl 对调；`TradeColors.forValue` 对 null/0 返回 flat；`StatusColors` 状态色不随方案变）与 `app/lib/src/ui_settings.dart`（`UiSettings extends ChangeNotifier`，`read/write` 可注入，键 `ui.trade_color` / `ui.text_scale` / `ui.holdings_columns`，坏值回落默认；`UiScope` + `BuildContext.trade`，`MaterialApp.builder` 注入，无 `UiScope` 时回落 cn）。`AppController` 增 `ui` 字段。全站涨跌着色改走 `context.trade`：组合页（KPI / 盈亏分桶 / 走势线 / 今日变化 / 明细盈亏列 / 口径自检）、组合快照条、盘后简报动作 Chip、复盘看板浮动盈亏序列与买卖点（MA84 改中性紫 `0xFF6A1B9A`）、决策台体检横幅；`health_card.dart` 的 ok/warn 色统一为 `StatusColors`。
  - 显示设置：关于页新增「显示设置」块（`Key('trade-color-toggle')` 两档切换 + 即时 toast + 换色预览行）；「更多 → 设置」入口随 Wave 5 的 `more_page` 落地。
  - 反馈收口：`about_page.dart` 打开目录失败、`index_link_batch_dialog.dart` 批量保存成功由 `SnackBar` 改为 `showTopToast`；`app/lib` 下已无 `SnackBar(`。
  - 格式收口：`format.dart` 增 `fmtMoneySigned` 并注明展示规范；全部 `digits: 0` 的金额调用点改 2 位小数（`decision_summary` / `brief_page` / `dashboard_page`），`data_page` 数量列改 `fmtQty`。
  - 测试：`app` 新增 `test/trade_colors_test.dart` 10 条（色值 / 回落 / 持久化往返 / `UiScope` 换色 / 关于页切换 / `SnackBar` 扫描 / 色值字面量兜底 / `fmtMoneySigned` 与格式规则），既有 `brief_page_test`（金额断言改 `¥840.00`）与 `index_link_batch_dialog_test`（toast 时长）各改 1 处；`flutter analyze` 0 issue、`flutter test` **67 passed**；`core_calc` 45 / `data` 172+3 skip 未改动；`check-spec.ps1` 5/33、0 错误 0 警告。
- **v1.0 体验收口 spec 立项 + 第三轮体验评审（2027-01-01，规划；`.kiro/specs/v1.0-ux-craft`，0/33）**：用户要求「产品功能基本定型后用最好的用户体验标准做一次优化调查与设计，单独建一个 spec」。本轮**只写文档，未改任何代码**（三侧测试基线不变：`core_calc` 45 / `data` 172 / `app` 57）。
  - `docs/ux-review-v1.0.md`：以代码基线 `main @ a00a162` 逐页取证（`main.dart` / `nav.dart` / `portfolio_page.dart` 1315 行 / `dashboard_page.dart` / `data_page.dart` 1658 行 / `format.dart` / `app_controller.dart` / `portfolio_snapshot_bar.dart` + 全库统计 `Semantics|Shortcuts|FocusNode` 0 处、`SnackBar` 残留 2 处），含「日常一天旅程」表、**18 项问题**（P0 0 / P1 7 / P2 10 / P3 1，逐条带 `file:line`）、7 张 P1 优化卡、目标态导航与首屏线框、E-1…E-10 可度量验收、8 条复测任务、W1–W6 波次。最关键三条：① 涨跌配色反 A 股习惯（涨绿跌红）；② 四套刷新语义并存且都不说代价；③ 组合页首屏给 8 个数字而非一句结论。
  - `.kiro/specs/v1.0-ux-craft/{requirements,design,tasks}.md`：需求 1–10（涨跌语义与语义色分离 / 单一同步入口与分段可取消 / 三级数据新鲜度与动作历史 / 导航 9→6 / 组合页首屏 / 分布可视化与表格 / 详情抽屉与流水直达 / 文案与反馈 / 可达性与窄窗 / 质量与文档，共 53 条验收标准），设计含 `TradeColors` + `UiScope`、`FreshnessService` 的 SQL 依据、分段进度与取消的事务边界、首屏重排与去重矩阵、`CustomPainter` 环形图、抽屉与手工行编辑事务、导航映射与快捷键、错误模板与格式表、风险与测试计划；任务 33 个分 6 个 Wave。`check-spec.ps1` 校验通过（53 项验收、0/33、waves 6 组、0 错误 0 警告）。
  - `docs/decision-log.md`：新增 DEC-008…DEC-012（涨跌配色默认红涨绿跌且语义三分离 / 刷新入口收敛为 `SyncMenuButton` / 导航 9→6 与「更多」页 / 体验收口占用 `v1.0-ux-craft` 且排在 `v0.9.2` 之前 / 环形图自绘与 `textScaler` 字号），并补齐索引表缺的 DEC-004…DEC-007 行。同步登记 `docs/README.md`、`README.md`。
- **v0.7 轻品牌与关于页 8/8 收尾（2026-12-31，spec `v0.7-brand-identity`）**：用户试装本轮新安装包 `dist\GridTrade-Setup-0.1.0.exe` 后确认「图标、开始菜单名称、关于页」均无问题 → 3.2 安装后人工验收通过并勾选，v0.7 两个 spec（`v0.7-ledger-capture` 12/12、`v0.7-brand-identity` 8/8）全部收尾。此前自动部分已齐：图标（闭合九宫格 + 中心格亮）、`app_info.dart` 版本单一来源、关于页四块、五处名称一致、旧里程碑字面量归零、Release 重建 + 静默试装/卸载冒烟、`data` 164 passed / 3 skipped、`app` 55 passed、两侧 analyze 0 issue。本次只改文档与任务勾选，无代码改动。
- **v0.9.1 健康度深化 已交付（2026-12-30，spec `v0.9.1-health-deepening` 10/10）**：把 v0.9 留下的三个「数据说不清」的口子补上——累计总收益口径能不能对账、60 只持仓的对应指数能不能一次补齐、绑完指数后能不能直接看到贵不贵。不改表结构（schemaVersion 仍 3）、不新增依赖（决策见 `docs/decision-log.md` DEC-001/002/003；界面与验证见 `docs/07` 第 18 节）。
  - Wave 1 口径自检：`packages/data/lib/src/portfolio/pnl_audit.dart`（`PnlAudit` / `PnlAuditConclusion {consistent, differs, insufficient}`；`PortfolioQueries.pnlAudit()` 交叉核对 A 现金流恒等式（A1 累计总收益 = MV + Σamount；A2 已实现+分红 = 投入成本 + Σamount）与 B 账本路径（B1 Σ `sell_profit` 非零行 + B2 股息净额），差额与事实原因清单，**只呈现不自改数**）；只读脚本 `packages/data/tool/audit_pnl.dart`；组合页 KPI 去掉「待与 PBIX 对拍」，加「口径自检」按钮（`Key('pnl-audit-entry')`）与弹窗。本地库只读副本摘要：A1 ¥250,000.00 / A2 ¥300,000.00 / B1 ¥280,000.00/ B2 ¥20,000.00 / B ¥300,000.00 / diff ¥10,000.00 → differs。
  - Wave 2 指数关联批量补齐：`InstrumentCatalogService` 新增 `IndexLinkConfidence / IndexLinkSuggestion / IndexLinkBatchEdit / IndexLinkBatchResult`、纯本地匹配纯函数 `normalizeIndexName` / `suggestLinkFor`（high / medium / low / none + 中文依据，不发网络）、`suggestIndexLinks()`（持仓优先 → 需补优先 → 置信度 → 权重）、`batchUpdateIndexLinks(edits)`（单事务复用 `_applyLinkRow`，整批只清一次 L4–L6、`recalc_queue` 只入队一次，返回 `{changed, skipped, cleared, indexCodes, needsIndexSync}`；`updateIndexLink` 委托同一核心，单条行为不变）；界面 `IndexLinkBatchDialog`（只显示未绑定开关、持仓标记与权重、当前绑定摘要、候选下拉、置信度 Chip + 依据、参考比例 0–10 输入、全选高置信建议 / 清空勾选、保存并重算（计算 N 只））+ `AppController.batchIndexLinks(edits)`；入口：组合页「指数关联覆盖」检查行 / 建议在有未绑定持仓时进批量弹窗（否则回落单条 `IndexLinkDialog`）、数据管理页「维护与配置（按需）」→「批量补齐」。
  - Wave 3 估值分位健康项：`PortfolioRules` 追加 `valuationGood = 0.5` / `valuationWatch = 0.3`（`fromJson` 覆盖 + 新增 `toJson()`）；`_loadBase` 加载 `_PortfolioBase.valuations`（`fact_valuations` 每个 `index_name` 取最新 date，`undervalue_ratio` 空时按 `computeUndervalueRatio` 合成，名称不同经 `dim_indices.name → valuation_name` 兜底）；`_health` 新增第 8 行（共 9 项）`valuation`「估值分位」：按持仓市值加权 V，≥good 良好（低估）· ≥watch 留意（合理）· 否则预警（偏高），`valued == 0` → 待补数据（「已绑定 X 只，其中 0 只有估值记录」），`target = dataPage`；`_suggestions` 增 valuation 文案「估值加权 V=x.xx 偏高（Y/Z 只有估值），去核对或补录估值」。
  - 测试：`data` 新增 `pnl_audit_test.dart`（6）、`index_link_batch_test.dart`（11）、`portfolio_queries_test.dart` 追加「健康度·估值分位」5 条并把检查项计数由 8 改 9；`app` 新增 `index_link_batch_dialog_test.dart`（4）、`portfolio_page_test.dart` 新增估值分位渲染与建议动作跳转 1 条并更新概览计数（「2 预警 · 1 留意 · 4 良好 · 1 待补数据」）。全量：`data` **164 passed / 3 skipped**、`app` **55 passed**，两侧 analyze 0 issue。2026-12-31 补：Windows Release 重建 + 安装包重打（`dist\GridTrade-Setup-0.1.0.exe`，13,796,560 B，含 v0.9.1 全部改动；临时空库启动 Release exe 存活出窗；analyze/test 复跑全绿），供 `v0.7-brand-identity` 3.2 人工试装验收。2026-12-31 再补：对新安装包做静默试装/卸载冒烟（临时目录 `/CURRENTUSER /VERYSILENT` 退出码 0、29 文件 42.63 MB、exe `0.1.0+1`/`ProductName=盘后网格`、HKCU 卸载项与开始菜单 `盘后网格.lnk` 正确、从安装目录启动出窗存活 12 秒；卸载后注册表/快捷方式/目录全部清理，系统恢复原状；肉眼验收仍留人工）。同日再补（v0.7 需求 7.4 字面量归零）：`app/test/app_info_test.dart` 的旧里程碑字面量改为「旧文案」注释 + 相邻字符串拆写断言 `isNot('v0.1' ' 每日建议')`（语义不变），`app/lib` + `app/test` grep 旧文案命中 2 → **0**；`flutter analyze` 0 issue、`flutter test` 55 passed。
- **v0.9.1 健康度深化 spec 立项（2026-12-30，规划；`.kiro/specs/v0.9.1-health-deepening`，0/10）**：v0.9 后已无可自动推进的未完成任务（连续 3 轮定时任务空跑），按 `docs/12` 第 6/7 节把 v0.9.1 补齐为三件套（只写规划文档，不改业务代码；决策见 `docs/decision-log.md` DEC-001/002/003）。范围只做三块：① 累计总收益口径自检（`pnl_audit.dart`：现金流恒等式 vs 账本 `sell_profit` + 股息净额，差额与原因清单、只读审计脚本 `tool/audit_pnl.dart`、组合页「口径自检」弹窗并去掉「待对拍」标注）；② 指数关联批量补齐（`suggestIndexLinks()` 本地名称匹配 high/medium/low/none、`batchUpdateIndexLinks()` 单事务批量保存并只清一次 L4–L6、`IndexLinkBatchDialog` 全选高置信/保存并重算、组合页与数据管理页入口）；③ 估值分位健康项（健康度第 9 项 `valuation`，加权 `undervalue_ratio`，未绑定/无估值显示「待补数据」，阈值进 `PortfolioRules`）。不做：自定义赛道标签（留 v0.9.2）、现金/总资产（v0.10）。新增 `docs/decision-log.md` 决策记录文档并在 `docs/README.md`、`README.md` 登记。
- **v0.9 投资组合看板（2026-12-30，spec `v0.9-portfolio-cockpit` 14/14）**：默认第一屏从「单标的决策台」换成「我的组合」——打开软件就能看到自己有多少、赚了还是亏了、今天变了什么。不改表结构（schemaVersion 仍为 3）。
  - 数据层（`packages/data/lib/src/portfolio/portfolio_queries.dart`，约 1080 行，已从 `data.dart` 导出）：`PortfolioView` 一次取全，另有 `snapshot()` / `holdings()` / `allocation()` / `history()` / `health()` / `changes()` 分项方法；模型含 `PortfolioSnapshot` / `HoldingRow` / `PortfolioAllocation`（类型 / Top15 与其余 / 盈亏分桶 / 账户 / 指数归属）/ `PortfolioHistory`（2022-01-04 起资金流调整 TWR 指数、回撤、区间收益、近 20/60/250 日、`skippedDays`）/ `PortfolioHealth`（8 项检查 + 计数概览 + ≤3 条建议 + 行动信号汇总）/ `PortfolioChanges`（今日盈亏 / 涨跌贡献 / 成交 / 持仓变动 / 关注项）；`PortfolioLevel`（good/watch/alert/missing/info，**不打综合分**）、`PortfolioTarget`（跳转语义，数据层不认识页号）、`PortfolioRules`（阈值默认值 + `app_meta['portfolio.health_rules']` JSON 覆盖）。
  - 界面（`app/lib/src/pages/portfolio_page.dart`，约 1150 行）：顶部口径条（数据日期 / 上一持仓日 / 落后提示 / 「未纳入现金与场外资产」）→ 8 张 KPI 卡 → 健康度体检 → 资产分布 → 组合走势与回撤（60/120/250/全部）→ 今日变化与关注 → 持仓明细（搜索 + 全部/浮亏/深亏>20%/盈利 四个带计数筛选 + 市值/收益率/今日涨跌排序 + 行详情弹窗 + 前 30 折叠）。`src/widgets/portfolio_snapshot_bar.dart`：决策台与盘后简报顶部组合快照条（4 项 + 「看组合」）；`src/nav.dart`：`NavPage` 页号唯一来源；`main.dart`：9 项导航、「组合」置首并作默认首页、宽屏 rail 按高度在 all/selected 间切换防溢出。
  - 测试：`data/portfolio_queries_test.dart`（9 条，手算断言 snapshot / 集中度与 HHI / 类型排序 / 分桶 / 健康计数与阈值覆盖 / TWR 与最大回撤日期 / 断点跳过日 / 今日变化与关注 / 空库）；`app/portfolio_page_test.dart`（4 条：七段文案与数字 / 明细搜索筛选行详情 / 快照条点击 / 空库双空态），并更新 `widget_test.dart`、`brief_page_test.dart`。合计 `data` 142 passed / 3 skipped、`app` 49 passed；`dart analyze lib test` 与 `flutter analyze` 0 issue；release 构建通过、安装包重打（13.1 MB）。
  - 本地库副本只读走查：首屏与 `docs/12` 盘点逐项一致（总市值 ¥1,000,000.00 / 成本 ¥1,100,000.00 / 浮亏 −¥150,000.00（−10.00%）/ 今日 −¥8,000.00（−0.80%）/ 60 只（股票 24、基金 36）/ 等效等权 24 / 最大单一 10.0% · 前五 25.0%；健康度「2 预警 · 2 留意 · 2 良好」）；同场观察到 v0.8 自动同步在本地库副本上正常触发（新增、跳过与忽略代码剔除均符合预期）。本地库验证前后 mtime 未变。
- **产品规划 v2 + v0.9 投资组合看板 spec（2026-12-30，规划已落地）**：针对「软件里看不到总持仓、总成本、证券分布」的反馈，新增 `docs/12-产品规划v2-投资组合看板与网格闭环.md`（重新定位「先看清自己有什么，再决定要不要动」；五层能力地图与功能优先级；v0.9 组合看板详细设计：总览 KPI 口径、资产分布、健康度 8 项规则、2022 起资金流调整 TWR 走势与回撤、今日变化与关注、持仓明细；脱敏示例数据盘点 2026-12-28：60 只持仓、总市值 ¥1,000,000.00、成本 ¥1,100,000.00、浮亏 −¥150,000.00 / −10.00%；实施路线）与 `.kiro/specs/v0.9-portfolio-cockpit/{requirements,design,tasks}.md`（14/14 已交付）。
- **v0.8 交易流水自动同步（2026-12-30，spec `v0.8-trade-autosync`）**：交易不定期发生 → 应用持续监视 `家庭资产数据.xlsx`（只读其中的交易流水工作表，其它表一概不读）与 `交割单` 文件夹（券商不定期导出的常见券商式文本 .xls，多个文件可有重叠），文件有变化就自动把新流水并入本地库并增量重算；**证券代码 `949999`（闲置资金理财）整行剔除**；两个来源严格只读。
  - 数据层（`packages/data/lib/src/importers/`）：`broker_statement.dart`（`BrokerStatementParser.parseBytes`：GBK / UTF-8 解码（新增依赖 `fast_gbk ^1.0.0`）、`="…"` 文本公式解包、表头别名定位列、`yyyyMMdd` 日期（`normalizeDateText` 增分支）、方向优先取「业务名称」（股息行的「买卖标志」也写「卖出」不可取信）、数量/金额归一为入库口径（发生金额为资金视角原值，不重算）、忽略代码整行剔除并计数、合计行忽略、行级/文件级中文错误、`dedupKey` 含成交编号与文件内同内容序号）；`trade_auto_sync.dart`（`TradeAutoSyncSettings{enabled, excelPath, brokerDir, excludedCodes={'949999'}, holder, channel}`、`TradeAutoSyncState`、`TradeAutoSyncResult`、`TradeAutoSyncService`：`fingerprintFor` 仅 stat 元数据（Excel 存在+大小+mtime、交割单候选文件 名/大小/mtime 排序、忽略代码/默认账户），`sync({force})` 未变直接跳过 → Excel 先 → 交割单逐文件（读失败 retryable 下轮重试、坏文件只警告）→ 跨文件 dedupKey 去重 → 整批入库 → 存状态（`app_meta` 键 `trade_autosync.settings` / `trade_autosync.state`，**不改表结构**，schemaVersion 仍为 3）→ 有新增 `TrackingService.invalidateLedgerAndCalc()`；只增不删）。
  - 写入层：`ImportService.importTrades` 新增 `batchPrefix='tr'`、`semanticSkip`、`semanticSkipBatchPrefix`，`ImportSummary.semanticDuplicates`；`semanticSkip` 时事务内预取库内已有流水按 `date|code|tradeClass` 分桶，同日期 + 同代码 + 同方向 + 数量 ±0.001 + 金额差 < 1 元即一对一「消耗」并跳过（跨来源重复只留一条，先 Excel 后交割单或反过来都成立）。`ledger/trade_ledger.dart`：`TradeSource` 增 `broker`（前缀 `jt-`，标签「交割单」，`describe` → `交割单 日期`，`sourceCounts` 加分支）。
  - 控制器与界面（`app/lib/src/`）：`paths.dart` 增 `defaultFamilyAssetsExcelPath()` / `defaultBrokerStatementsDirPath()`（按家庭财务目录探测，不写死本机路径）；`AppController` 增 `autoSync` 服务与 `defaultAutoSyncSettings / loadAutoSyncSettings / saveAutoSyncSettings / autoSyncState / autoSyncTrades({force})`，落盘库每 15 秒轮询 + 启动 3 秒首查（内存库测试不启定时器；`busy` 让路；`_bind` 重启 / `dispose` 取消），有新增接着后台增量计算，重算失败不回滚流水并提示体检页重试；数据管理页顶部新增「自动同步交易流水」卡片（开关、Excel 路径、交割单文件夹、忽略代码、保存设置、立即检查并同步、上次检查时间与结果、说明文案），交易流水来源筛选新增「交割单 N」。
  - 测试：`data` 新增 `broker_statement_test`（9）、`trade_auto_sync_test`（8）；`app` 新增 `trade_autosync_test`（2）。合计 `data` 133 passed / 3 skipped、`app` 45 passed；`dart analyze lib test`（data）与 `flutter analyze`（app）0 issue。本地「家庭财务」目录只读冒烟（内存库，临时脚本跑完已删）：脱敏示例 Excel 与交割单全部识别，忽略代码整行剔除、跨文件去重后与 Excel 语义全部命中（交割单新增 0），`949999=0`，第二轮指纹未变 `unchanged=true`。
- **v0.6b 列映射向导（2026-12-30，spec `v0.6-import-mapping` 14/14）**：任意券商导出的 .xlsx **不改原文件**就能导入；写入仍只走 `ImportService.importTrades()`，表结构与计算口径未动。
  - 数据层：`trade_mapping.dart`（13 字段 `TradeField` + 必需标记、`DirectionSource` 方向列 / 数量带符号、`AmountConvention` 资金视角 / 交易视角、校验、`toJson/fromJson`、表头指纹 `fingerprintOf`、`suggestMapping` 别名预选）；`mapping_store.dart`（`app_meta` 键 `import.trade_mapping.<指纹>`，含 label 与 last_used_at，上限 5 套淘汰最旧，删除只删记忆）；`excel_importers.dart` 新增 `parseTradesMapped(bytes, mapping)`（表头行偏移、按方向补数量符号、交易视角买卖金额翻转而股息/红利税不翻、`数量×价格 ≈ |金额|` 一致性体检、跳过行 errors），`parseTrades()` 改为「自动识别 → 默认映射 → 同一行解析」薄封装，原错误文案与真实 Excel 去重键不变。
  - 界面：`app/lib/src/pages/import_mapping_page.dart` 三步向导（选工作表 + 表头行 + 预览表 → 13 字段下拉 + 方向来源 + 金额口径 + 口径样例卡 → 汇总与入库预览 + 「记住这套对应关系」+ 确认导入）；失败文案五类收口（非 xlsx / 空表 / 解析异常 / 表头行越界 / 体量过大），全中文。
  - 数据管理页：导入区新增「我的表列名不一样…（自定义对应）」、「管理已保存的对应关系（N）」列表 + 单条删除；自动识别失败时出现错误块并给「手动指定列对应」（不重选文件直接进向导）；命中已存映射时提示「已套用上次的列对应 … 修改列对应」；`AppController` 新增 `previewTradeImport` / `importTradesWithMapping` / `listSavedMappings` / `deleteSavedMapping`，`importTradesExcel` 先按指纹套用已存映射，导入结果与批次说明带「本次使用映射：文件 · 工作表 · 表头第 N 行」。
  - 测试：`trade_mapping_test`（9）、`mapping_store_test`（4）、`import_mapping_e2e_test`（1：资金视角 / 交易视角两份券商对账单经映射导入后 `fact_trades` 与 `fact_decision_daily` 逐行一致）。
- **v0.7 记录成交一笔 / 手工记账（2026-12-30，spec `v0.7-ledger-capture` 12/12）**：照着决策下单后在应用里直接记一笔，不用回 Excel；保存即重算，重复的 Excel 导入会被拦住。
  - 数据层：`ledger/trade_ledger.dart`（来源按批次前缀派生：手工录入 / Excel 导入 / 历史迁移；`TradeRowView{source, sourceLabel, deletable}`；`DuplicateTrade.describe`；`TradeLedgerQueries.recent/sourceCounts/latestOfCode`）；`ImportService.addManualTrade`（事务内补维度 + 插入 `fact_trades`（`dedup_key='manual-<utcMillis>-<seq>'`）+ 登记 `kind='manual'` 批次）、`findDuplicateTrades`（同日期+同代码+同方向、数量 ±0.001、金额差 < 1 元）、`deleteManualTrade`（只删手工批次与记录）、`importTrades` 反向查重（与已有手工记录比对，命中跳过并在结果/批次说明写「疑似与手工记录重复 N 行」）；符号纯函数 `manualTradeQty` / `manualTradeAmount`（买入数量正金额负、卖出数量负金额正、股息正、红利税负、送转 0）。
  - 界面：`widgets/manual_trade_dialog.dart`（日期默认最近交易日、代码在线搜索、方向、数量、成交价、金额可覆盖、三费、持有人/渠道沿用最近流水、备注；实时「你收到 / 你付出 / 不影响现金」；保存前语义查重、金额为 0、金额与数量×价格差异 > 5% 三次确认）；决策台决策明细新增「已按此单成交」（带入方向 / 数量 / 参考价 / 代码 / 名称）；数据管理新增「记一笔」与**交易流水区**（来源筛选 chips、来源列、手工行高亮 + 删除二次确认写明对复盘的影响并重算）；保存后若标的不在追踪范围会询问「加入追踪」。
  - 控制器：`AppController.addManualTrade`（写库 → 失效账本 → 增量重算 → 顶部提示；重算失败不回滚账本，`recorded` 仍为 true 并指引去「数据体检 → 增量计算」重试）、`deleteManualTrade`、`trackCode`、`defaultTradeDate`、`findDuplicateTrades`、`lastHolderChannel`、`isTracked`。
  - 测试：`data/manual_trade_test`（7）、`app/manual_trade_dialog_test`（1）；真实源 Excel 快照随源表更新为交易 示例流水 / 末日期 2026-12-29（`excel_import_test`、`migration_test`）。
- **定名「盘后网格」（2026-12-29）**：应用名由「智能量化网格交易」改为**「盘后网格」**，英文别名沿用仓库名 `Grid Trade`。
  - 为什么改：原名是功能描述句而不是名字，8 个字在任务栏 / 开始菜单 / 安装包列表都被挤；更关键的是「智能量化」在 A 股语境里几乎等于量化选股/荐股，与本项目「盘后算建议、不接券商、不构成投资建议」的边界声明互相打架。新名 4 字，说清节奏（盘后）+ 方法（网格），与九宫格图标和副标题「盘后算建议 · 复盘看结果」同调。
  - 改动点：`kAppName`（唯一来源）→ 窗口标题（`main.cpp`，C++ 读不到 Dart 常量，这是唯一的重复点）、`Runner.rc` 的 `ProductName` / `FileDescription`、`MaterialApp.title` 三处、首启欢迎语、关于页、`pubspec.yaml` 的 `description`、测试断言（`app_info_test` 锁新名、`widget_test` 改用 `kAppName` 拼装）。
  - 安装包侧把名称也收进单一来源：`tools/package_windows.ps1` 从 `app_info.dart` 读出 `kAppName` / `kAppTagline`，用 `/DAppName=`、`/DAppTagline=` 传给 ISCC，`grid_trade.iss` 内只剩手动编译兜底值——以后改名只改 Dart 常量 + `main.cpp` 两行。
  - 明确不动：`grid_trade_app.exe`、安装目录 `GridTrade`、`AppId`、产物名 `GridTrade-Setup-<v>.exe`（动了会让老版本升级装成第二份）；项目目录名与 GitHub 仓库名 `grid-trade` 也不动。
  - 文档同步：`README` / `AGENTS.md` 标题、`.kiro/steering/product.md` 首段、`v0.7-brand-identity` 的 requirements 1.1（决策反转记录）与 design 2.1、`docs/07` 首启欢迎语示例；三个 `packages/*/lib` 的 dartdoc 首行、`tools/gen_brand_assets.ps1` 头部注释。
- **v0.7 版本单一来源 + 关于页（2026-12-29，spec 6/8）**：把「改了代码忘改版本」这类错变成测试能拦住的错。
  - `app/lib/src/app_info.dart` 收敛为唯一来源：`kAppName`、`kAppTagline`、`kAppVersion`、`kAppBuild`、`kAppVersionLabel`、`kMilestoneLabel`（过期的 `v0.1 每日建议` → **`v0.7 轻品牌`**）、`kVersionLine`（`v0.1.0（v0.7 轻品牌）`）、`kBuildDate`、`kDataDirHint`，外加 drift / sqlite3 / cryptography 三个依赖快照常量。
  - 新增 `app/lib/src/pages/about_page.dart`：「身份 / 数据 / 边界 / 依赖」四块。数据块显示**运行期脱敏示例数据目录**（`dbPath` 的父目录，拿不到退回 `%LOCALAPPDATA%\grid_trade`）+「打开文件夹」（Windows `explorer.exe`，macOS `open`，其它 `xdg-open`，不存在先建）+「本机 SQLCipher 加密存储，不上传」；边界块写明「不构成投资建议，也不提供投资顾问服务」「不接券商」；依赖块带 `Platform.version` 便于排查环境。入口两处：**左侧导航栏底部 ⓘ 按钮**、**帮助页底部「关于本应用」**（本项目没有全局「更多」菜单，spec 里的「更多菜单」以这两处替代，已在 tasks.md 记录偏离）。
  - 4 处硬编码版本文案（`main.dart` 页脚、`data_page.dart`、`help_page.dart`、`onboarding_page.dart` 两处）全部改引用 `kVersionLine`，展示格式统一为「版本 + 里程碑」；首启欢迎页顶部改「图标 + 名称 + 副标题」；窗口标题 `main.cpp` 由英文改为**「智能量化网格交易」**（`\u` 转义写法，文件须保持 UTF-8 with BOM，否则 MSVC 按 GBK 解释触发 C2220 构建失败）。
  - 新增测试：`app/test/app_info_test.dart`（4 个）断言 `kAppVersion`/`kAppBuild` 与 `pubspec.yaml` 的 `version:` 一致、依赖快照与 `pubspec.lock` 一致、版本展示格式、名称副标题非占位；`app/test/about_page_test.dart`（3 个）断言四块齐全、无 `dbPath` 时退回兜底路径、不出现反馈/二维码/致谢。`flutter analyze` 0 issue、`flutter test` **39 passed**。
  - 安装包 `AppVerName` 改为「名称（副标题）」→ 程序列表显示「智能量化网格交易（盘后算建议 · 复盘看结果）」；副标题仍以 `app_info.dart` 为唯一来源——`tools/package_windows.ps1` 用正则读出 `kAppTagline` 后 `/DAppTagline=` 传给 ISCC，`grid_trade.iss` 里的值只是手动编译兜底。`AppId`/`DefaultDirName`/`OutputBaseFilename` 未动，安装包已重打（12.9 MB）。
- **v0.7 图标定稿（2026-12-29）**：换掉 Flutter 默认图标，改为方向 **A「闭合九宫格 + 中心格亮」**——外框闭合 + 内部 2×2 根线切成 9 格（「网格」），中心一格点亮（「网格里某一格有仓位」）；不含 K 线、¥、上升箭头，避免看着像荐股软件。**图标由代码绘制**（`tools/gen_brand_assets.ps1`，4096 超采样降采样，底色逐行计算 + 抖动消色带），线条宽度/格距/配色都是确定值，改一个数重跑即可复现。产物：`app/assets/brand/logo_1024.png`（51 KB）+ `app_icon.ico`（7 帧 56 KB，16/24/32/48/64 走 32bpp BMP DIB 带 AND 掩码，128/256 走 PNG）+ `README.md`（尺寸与用途、重生成命令）；已覆盖 `app/windows/runner/resources/app_icon.ico`（`Runner.rc` 未动，`SetupIconFile` 因此自动生效），`pubspec.yaml` 声明 `assets/brand/logo_1024.png`。
- **第三方声明与使用边界（2026-12-29）**：新增 `THIRD_PARTY_NOTICES.md`，明确 MIT 只覆盖作者编写的代码与文档，下列内容各自按其原始许可：① `tools/vcrt-x64/*.dll`（10 个 Microsoft VC++ Redistributable，按微软可再分发条款随包分发，不得改写/再许可）；② `tools/installer/ChineseSimplified.isl`（Inno Setup 官方 istrans 社区翻译）；③ `app_icon.ico` 仍是 Flutter SDK 模板默认图标（BSD-3-Clause，待在 v0.7 轻品牌替换）；④ 运行时依赖（Flutter/Dart BSD-3、SQLCipher BSD 风格 + OpenSSL 3 Apache-2.0、cryptography Apache-2.0 等）；⑤ 数据来源与使用边界（行情由本机直连公开接口、不转发不重分发；不提供投资顾问服务）。`README` 的「开源说明」与「许可」两段同步改为链接该文件，并补「不提供投资顾问服务、不对外提供选股/买卖点/投资咨询」的边界声明——license 管代码复制，声明管「在做什么业务」，后者才是 A 股语境下的真风险点。
- **开源准备（2026-12-29）**：MIT `LICENSE`（© 2026 lornshrimp）；`README` 顶部加「开源说明」（不接定制需求、不承诺回应 Issue/PR、不构成投资建议、行情来自公开接口仅供个人学习）、许可段落改为 MIT；`tools/migration_data/README.md` 说明该目录的 CSV 不入库及如何从自己的 PBIX 重新导出。

### Changed
- **开源清理（2026-12-29）**：把仓库里属于个人数据的痕迹去掉，为公开做准备。
  - `tools/migration_data/*.csv`（`dim_instruments` / `dim_group_coefs` / `family_events`，是从作者 PBIX 导出的真实品种清单与分组系数）**从仓库移除并入 `.gitignore`**（本地保留；`tools/migration_data/README.md` 说明用 `tools/export_pbix_assets.py` 重新导出）。
  - 个人路径去标识：`app/lib/src/paths.dart` 删除写死的 `D:\Users\<用户名>\...` 候选，改为 `GRID_TRADE_FINANCE_DIR` 环境变量 → `%OneDrive%\Documents\家庭财务` → `%USERPROFILE%\OneDrive\Documents\家庭财务`；`packages/data/test/*`、`packages/data/tool/smoke_*.dart`、`_analysis/inspect_xlsx_gz.py` 同样改为环境变量 / OneDrive 探测（不再写死用户名与本机项目路径）；`README`、`AGENTS.md`、`CONTRIBUTING.md`、`.kiro/steering/{product,tech}.md`、`docs/00/01/04` 里的个人绝对路径改为「家庭财务源目录（`%OneDrive%\Documents\家庭财务` 或 `GRID_TRADE_FINANCE_DIR`）」等通用表述。
  - `paths.dart` / `smoke_m3.dart` / `migration_test.dart` 的 `tools/migration_data` 向上查找改用 `Uri.resolve` 并去掉尾部反斜杠（原写法在盘符根 `X:\` 会拼出 `X:\\tools\...` 导致找不到目录）。
  - 脱敏示例数据测试的过期快照数字随源表更新：流水行数与边界行（数量=0 且金额≠0、除息/红利税等）随源表更新；`excel_import_test` 与 `migration_test` 同步（此前因写死的旧路径失效，这几条测试实际一直处于 skip 状态，本次恢复执行）。
  - 验证：`data` 95 passed / 3 skipped、`app` 35 passed，`dart analyze` 与 `flutter analyze` 0 issue。

### Changed
- **定位修订：自用成为最高准则（2026-12-27）**：用户确认「上架销售变现的可能性完全不存在」，据此把「自用」写成最高定位准则，优先于所有 spec 里的用户画像与历史表述。
  - `.kiro/steering/product.md` 新增「§定位准则（最高优先级：自用）」7 条：不作为商品（不上架/不销售/无授权收费与商业化路线）；判断标准缩为「我自己哪一天会用到」；通用性让位于顺手（允许为自己的券商导出写专用分支）；不为假想用户付长期成本；复杂度预算（隔月回来还认得出）；口径 > 体验 > 外观；历史文档「最终给别人用」表述作废。目标用户改为「唯一用户：作者本人」。业务边界新增永久不做项：应用商店上架、定价与授权、付费墙、官网/落地页、埋点增长、多租户服务端、i18n、安装向导物料、新手教程体系、跨券商通用兼容层。新增「自用定位带来的取舍」表。
  - 文档同步：`README` 头部改为「自用」并加定位说明与执行顺序（ledger → import-mapping → multiplatform 按需 → 轻品牌）；`docs/10` §1 与第六层商业化设想标记作废（保留为历史）；`docs/11` 商业化管理端 #22 由 Defer 改 **Kill**；`docs/ux-review-v0.4.md` 加定位修订段（「目标用户」降为评审视角，各项去向重排：「产品才真正变成可交付」表述作废）；`AGENTS.md` 需求决策新增第 0 条定位。
  - Spec 调整：`v0.7-ledger-capture` 升为最高优先（0/12）；`v0.6-import-mapping` 理由改为「我自己的券商导出不是模板格式」，范围收窄（映射记忆 20 → 5 套，不做跨券商通用兼容层，0/14）；`v0.7-brand-identity` 由「品牌化」收窄为「**轻品牌**」——不改名、只换图标 + 版本单一来源 + 关于页，砍掉安装向导图、README 宣传截图、发布者链接、多端图标尺寸（0/11 → **0/8**）；`v0.3-multiplatform` 改为**按需**（有 Mac 或需手机查看时才做）。

### Added
- **v0.6b / v0.7 立项（2026-12-27）**：按「先模板、后映射」「先账本、后品牌」的顺序补三个 Spec 三件套（requirements / design / tasks）——
  - `.kiro/specs/v0.6-import-mapping`（0/14）：列映射向导。任意券商 xlsx 不改文件即可导入：工作表选择 + 表头行偏移 + 13 字段下拉映射 + **方向来源与金额口径显式化**（数量恒为正按方向补符号、交易视角金额导入时翻转）+ `数量×价格 ≈ |金额|` 抽样体检 + 表头指纹记忆（`app_meta`，上限 20 套）。写入仍只走 `ImportService.importTrades()`，不动表结构、不碰计算。
  - `.kiro/specs/v0.7-ledger-capture`（0/12）：记录成交一笔。决策明细「已按此单成交」与数据管理「记一笔」共用同一个表单；金额符号按方向推导（界面只说「付出 / 收到」）；**语义查重**（日期+代码+方向+数量±0.001+金额<1 元）解决「手工记 + Excel 导同一笔会变两笔」；`import_batches.kind='manual'` 留审计；落库成功即触发失效重算，重算失败不回滚记账。
  - `.kiro/specs/v0.7-brand-identity`（0/11）：品牌化与关于页。名称待用户拍板（沿用「智能量化网格交易」/ 网格罗盘 / 网格驾驶舱 / GridTrade）；图标 1024 主图导出 ico 与各端尺寸；`app_info.dart` 收敛为品牌与版本唯一来源（现 `kMilestoneLabel` 仍是过期的 `v0.1 每日建议`）并加测试断言与 `pubspec.yaml` 一致；关于页补齐数据位置、免责声明、依赖与反馈模板；安装包只加发布者链接与向导图，`AppId`/安装路径/产物名不动。
- **v0.6 交付：看懂 · 能动手 · 说得一致（2026-12-27，spec 17/17）**：
  - 术语层落地：`app/lib/src/terms.dart`（11 条：底仓 / 底仓比例 / 可用仓位 / 可用金额 / 投资金额 / 每涨每跌 / 计算水位 / 参考比例 / 低估比例 / 增量收益率 / 止损止盈阈值，每条含一句话定义 + 口径 + 常见误解）+ `widgets/info_tip.dart`（`?` 图标：悬停看一句话、点击看完整定义，Esc/遮罩可关、可键盘聚焦）；决策台表头与统计卡改业务名并挂解释，数据管理（水位表、估值表、指数关联）接入同一份术语表，文案里的 `（CKBL）` 与公式串已清掉。
  - 帮助页（导航第 8 项）：一句话定位 + 「数据怎么变成建议」流程图 + 「决策是怎么来的」+ 5 条常见问题 + 术语表（与界面同源）；决策台「更多 → 帮助：决策是怎么来的」带上下文跳入并高亮该节。
  - 参数页分层：默认「简单」只显示 5 项（底仓比例 / 加仓收益率阈值 / 减仓收益率阈值 / 留出空间系数 / 单只最低投入），业务名 + 单位；「高级」保留全量 7 组，`camelCase` 代码名默认隐藏、可用开关打开；**保存走 patch 语义**，简单模式不会把未展示的高级参数重置为默认值（`app/test/params_patch_test.dart` 锁死）。
  - 决策明细加**结论卡**（规则抽成纯函数 `app/lib/src/decision_summary.dart`）：建底仓 / 减仓 / 加仓 / 不动四条各给一句「为什么」（含收益率、估值分位、股数与金额），28 行数字收进默认折叠的「数字明细」；新增「复制委托」（`代码 名称 方向 数量股 @参考价`）与「复制为 CSV」，参考价复用 `referenceOrderPrice()`（与盘后简报同口径，缺价显示 `—`），成功走顶部提示。
  - 反馈收口：决策台导出、建议版本导出、复盘导出、回测打开失败全部由 `SnackBar` 换成 `showTopToast`，同一次操作不再出现两处提示，成功提示不再贴长路径。
  - 时间与数字统一：新增 `fmtLocalTime`（UTC→本地 `yyyy-MM-dd HH:mm`）与 `fmtPrice`（3 位小数）；数据管理水位表/导入批次、建议版本生成时间三处 `(UTC)` 列头去掉，直接显示本地时间。
  - 复盘看板按用户问题重组：Tab 改「赚了多少 / 贵不贵 / 卖出赚了多少 / 钱用得高效吗 / 计算过程」，TabBar 下常驻「这页回答什么」，全部标的时第一页即有持仓成本/市值/浮盈双轴主图，首次进入给一次可关闭引导（记 `app_meta.review_intro_seen`，不再重复）。
  - 数据体检：新增「一键修复（N 项）」，固定顺序 补日历 → 同步并计算 → 重新计算（`HealthReport.repairOrder`，与枚举声明解耦），确认弹窗列出步骤与影响面，每步前重检、后复检，出现「需处理」立即停并说明；六项各补一行「影响面：这项不解决会导致哪些结论缺失」。判定逻辑与阈值未动。
  - 文案审计：`(UTC)` / `CKBL` / `价低于成本 ×` / `SnackBar(` 在 `app/lib` 与 `data/lib` 均为 0；另清掉用户可见的 `L4–L6` 两处（保存指数关联的忙碌文案、体检「计算层状态」→「计算结果状态」）。
  - 测试：`app` 35 条、`data` 91 条（7 条实盘/加密默认跳过）全绿；`flutter analyze`（app）与 `dart analyze lib`（data）0 问题；Windows Release 重建后计划任务沙箱外实跑 `Responding=True`（5 秒出窗，句柄 7867780）；安装包重打 `dist\GridTrade-Setup-0.1.0.exe` 13,356,420 B。
- **v0.6 立项：看懂 · 能动手 · 说得一致（2026-12-27）**：把第二轮 UX 评审（`docs/ux-review-v0.4.md`）剩下未闭环的 9 项切成一个小 spec `.kiro/specs/v0.6-ux-comprehension`（requirements / design / tasks，0/17）——术语层与 InfoTip（UX2-05）、帮助页与「一图看懂网格」（UX2-10）、参数简单/高级分层与 patch 语义（UX2-06）、决策结论卡 + 复制委托（UX2-08）、反馈统一到 topToast（UX2-11）、本地时间与数字格式收口（UX2-12/15）、复盘按用户问题重组（UX2-13）、体检一键修复与影响面（UX2-14）。明确**不做**：列映射向导（另立 `v0.6-import-mapping`，按「先模板后映射」）、记录成交一笔（v0.7，需账本增量与去重设计）、可访问性全量（并入 `v0.3-multiplatform`）、品牌化（v0.7）。约束：只改展示与交互，不动任何计算口径与数据表。
- **v0.5 交付：上手体验（首启三入口 / 一键体验 / 导入友好 / 决策台新鲜度）（2026-12-26，spec 19/19）**：
  - 首启向导重构为三条并行入口，**不再预填作者的文件名与路径**：「一键体验（推荐）」「我有交易记录（Excel）」「先随便看看」；已有数据的老用户直接落到同步/完成阶段。三入口都在应用内可继续补，示例标的不锁定。
  - 「一键体验」= 添加 3 只常见 ETF（510300 / 510500 / 159915）→ 真实行情同步 → 计算，1–2 分钟出当日决策；**不造假行情、不造假持仓**（示例标的只是普通追踪标的，可随时移除）。入口同时挂在首启与数据管理「① 导入交易记录」区。
  - 导入不再绑死作者工作表名与列名：`findTradesSheet()` 先认「交易流水/交易记录/成交记录/场内交易记录/交易明细」，再按「含日期列 + 编码列」自动识别（识别不到会列出文件内工作表名）；13 组列名别名 + 归一化（去 BOM / 空格 / 全角括号）；缺列错误改为「缺少必需列『编码』」并附当前表头。
  - 新增「下载模板」：生成 `交易流水模板.xlsx`（3 行示例：买入正 / 卖出负 / 分红数量 0）并打开所在文件夹；首启与数据管理的导入入口从「手写路径」升级为系统文件选择器（新增依赖 `file_selector`），路径输入保留为高级方式。
  - 决策台新增**数据新鲜度横幅**（复用 `HealthQueries.check()`）：`✓ 数据可用（行情已更新到 YYYY-MM-DD）` / `数据不是最新的（N 项待处理）` / `数据有问题，结果可能不可用`，各带「立即同步并计算」「看体检详情」。
  - 决策台首屏收敛：统计卡 4 → 2（今天要动 / 本期投资金额合计），移除「价低于成本 × 0.335」「底仓比例 0.67 时口径」等内部口径；AppBar 低频项（同步 / 对应指数 / 刷新）收进「更多」菜单；空态改为三条上手路径。
  - 去 Power BI 术语：参数页「恢复默认值」与说明、建议版本空态、数据管理「高级 / 可选：旧数据迁移」（按钮改「执行旧版历史数据迁移」）、`saveParams`/`resetParams`/`migrate` 提示语不再出现 `PBIX` 与 `L2–L6`/`recalc_queue`。
  - 测试：`packages/data` 90 条通过（含新增 `importers_friendly_test.dart` 4 条）、`app` 21 条全过、`flutter analyze` 0 问题；Windows Release 重建后在本机（非沙箱）计划任务实跑，进程 `Responding=True`、窗口句柄 14355296。
  - 立项：`.kiro/specs/v0.5-onboarding-ux/`（requirements / design / tasks 三件套，12/12），依据 `docs/ux-review-v0.4.md` 与用户三项决策（做示例数据 / 先模板后映射 / 最终给别人用但先自己愿用）。
- **v0.4 交付：盘后简报 / 明日动作清单 + 数据体检（2026-12-25，spec 19/19）**：
  - 新增「盘后简报」页（导航第 2 项，决策台右上角同入口）：决策日下拉 + 摘要四数（动作条数 / 可用金额 / 合计买入（建底仓另计）/ 资金缺口或「资金充足（剩余 X）」）+ 一句结论 + 动作清单表（代码 / 名称 / 动作 / 委托数量 / 参考委托价 / 委托金额 / 当前持仓 / 可用资金 / 备注+价格口径）+ 资金缺口横幅 + 口径脚注；「显示全部（含无需动作）」开关；无数据空态给「去数据管理（同步并计算）」与「查看数据体检」两个入口。
  - 参考委托价统一由 `core_calc/brief/order_price.dart` 计算（卖出=收盘价×(1+每涨)，买入=收盘价×(1−每跌)，建底仓优先决策载荷 `basePositionPrice`），价格缺失显示 `—` 并写明原因；单笔超可用金额只标注不改数量；资金缺口按「金额倒序取前缀」算可覆盖前 N 只。
  - 新增 `data/brief/brief_queries.dart`（`latestDecisionDate` / `decisionDates` / `build(includeNoAction)`），与决策台复用同一批 `fact_decision_daily` 行与同一追踪范围；新增一致性回归测试（简报行集合 == 决策台有动作行）。
  - 新增「数据体检」：`data/health/health_queries.dart` 6 项只读判定（行情缺失 / 估值过期 30 天 / 复权告警明细 / 计算层失败或落后 / 近 7 天同步失败 / 日历与行情不一致），三态结论（✓ 可用 / ⚠ 需处理 / ⛔ 可能不可用）、严重级徽标、修复入口（同步并计算 / 重新计算 / 补日历 / 去估值）、最近 5 条同步日志（脱敏）；挂在数据管理页顶部折叠卡，并在简报页以黄条提示，`revision` 变化或同步结束自动复检。
  - 简报导出 XLSX 与界面列一致，元信息写入口径与行数，成功/失败走顶部提示。
  - 测试：`core_calc` 41 条、`data` 86 条、`app` 21 条全过；`dart analyze`（app/core_calc/data）0 问题；文档新增 `docs/07` §11（含 4 周观察取数模板）。
- **v0.4 立项（2026-12-25）**：新增 `.kiro/specs/v0.4-post-close-brief/` 三件套——「盘后一页简报 / 明日动作清单」（摘要四数 + 动作清单 + 资金缺口 + 导出 + 与决策台口径一致性回归）与「数据体检」（行情缺失 / 估值过期 / 复权告警 / 计算层过期 / 同步失败 / 日历不完整 6 项，分阻断/警告/提示三级并给修复入口）；明确不新增表、不改决策公式、不做推送与自动下单。依据 `docs/11` §2.1/§2.3/§4/§5。
- **UX 第二轮：剩余 6 项 + UX-14 分轴全部修复（2026-12-25，见 `docs/ux-review.md` §1.1）**：
  - UX-12 在线估值同步向导化：接口配置拆成「① 地址 + 访问令牌（`obscureText` 可显隐、仅存本机 `app_meta`）」并新增「保存配置 / 测试连接」（`AppController.testValuationEndpoint`，测试结果就地显示），「② 区间 + 覆盖开关 + 同步」后输出逐指数结果表（指数 / 抓取 / 写入 / 跳过手工 / 状态 / 说明），失败原因不再只写 `sync_logs`；`syncValuations` 改为返回 `List<ValuationSyncResult>`，`ValuationSyncService.readToken()` 支持回填。
  - UX-07 复盘导出作用域可见：导出按钮加 `Tooltip`，工具栏下方常驻一行「导出范围＝当前 Tab『…』· 标的 · 账户 · 区间（与界面筛选一致；计算过程最多 500 行）」，随 Tab 与筛选实时变化。
  - UX-13 就近反馈：新增 `app/lib/src/widgets/top_toast.dart` 的 `showTopToast()`（root overlay 顶部居中、2.6 s 自动消失、成功/失败配色 + 图标），数据页与回测页所有 `_toast` 改走顶部提示（导入/同步/计算/备份恢复/删除/导出/校验失败），底部全局状态条保留为历史消息。
  - UX-04 回测字段级校验：日期（必填 + `YYYY-MM-DD` + 结束≥开始）、初始资金（数字且 > 0）、买卖费率（0–5%）逐字段红字（`_fieldDec` + `_formErrors`，改动即清除），非法值不提交；区间级错误（如交易日不足）显示在固定操作栏 `_runError`。
  - UX-05 指纹真实比对：`BacktestService` 抽出 `_buildRequest()` 并新增 `currentFingerprint()`，打开回测记录时重算当前指纹与 `dataFingerprint` 比较，显示「✓ 一致 / ⚠ 行情或参数已变化，可能过期 / 无法核对（原因）」，替换原静态「请重新运行」提示。
  - UX-16 建议版本空态文案改为「点上方『基于最新交易日生成』即可开始，无需先迁移 PBIX 历史数据」。
  - UX-14 分轴与可读性：`line_chart.dart` 新增 `ChartAxis`（`ChartSeries.axis`），左右轴各自取值范围与刻度（右轴自动留白 56px），图例改线型示意（实线/虚线，不只靠颜色）、右轴序列标注「（右轴）」、稀疏序列（≤45 点）自动打点；复盘「持仓成本 / 市值 / 浮盈」浮动盈亏改右轴并加轴说明。
  - 测试：`app` 18 条全过（新增双 y 轴图例、回测字段级校验 2 条；估值校验用例补顶部提示断言），`data` 72 条全过，`analyze`（app/core_calc/data）0 问题；Windows Release 重建（`app.so` 9,143,256 B / 20:46:50）后计划任务沙箱外实跑，进程 `Responding=True`、主窗口 `grid_trade_app` 出现。- **UX「先做」批次：6 组 P1 体验问题修复（2026-12-25，见 `docs/ux-review.md` §5）**：
  - UX-01 回测历史删除加二次确认：弹窗显示记录名称、区间、收益与成交笔数，取消不产生变化，删除后就地提示「已删除回测记录『名称』」。
  - UX-03 回测配置区重排：标的默认折叠（显示已选预览与前 6 只），新增「代码 / 名称搜索」与「全选 / 清空」；「开始回测」移入固定底部操作栏，60 只标的或任意窗口高度下首屏可见。
  - UX-15 回测页响应式：`LayoutBuilder` 断点 700px，宽屏保持左右分栏，窄屏改「配置 / 结果」分段切换（回测完成自动切到结果），400×800 下无溢出。
  - UX-06 决策台导出复用界面筛选：抽出 `_visibleDecisions` 同时供表格与导出使用，元信息写明「筛选条件（导出 N/M 行，与界面当前筛选一致）」，筛选为空时提示不发文件，成功提示带导出行数。
  - UX-09 「计算过程」列名中文化：新增 `kProcessColumnLabels`（表头与导出共用），未知字段回退原字段名；表头悬停显示字段名；振幅图标题由「单日振幅（vol1d）」改为「单日振幅（%）」。
  - UX-10 数据管理信息架构：主区改为 ①导入交易流水 ②同步行情并计算 ③股指估值（手工录入）；对应指数与备份恢复收进「维护与配置（按需）」折叠区，接口同步收进估值卡内「高级：接口同步」折叠，旧数据迁移仍独立折叠。
  - UX-11 估值表单字段级校验与就近反馈：日期严格 `YYYY-MM-DD`、比例类 0–1（如 0.35）、景气度 0–100；非法值阻止保存、字段下方红字给出原因并在卡内汇总，保存成功在卡内显示「✓ 估值已保存…」并刷新列表。
  - 测试：`app` 16 条全过（新增回测窄屏布局、估值非法输入不落库、估值保存成功、列名映射 4 条），`analyze`（app/core_calc/data）0 问题。
- **v0.2 验收补口：图表交互/标注与回测阶段进度取消（2026-12-25）**：
  - `app/lib/src/widgets/line_chart.dart` 重写为有状态组件：鼠标悬停/拖动的十字光标 + 悬停数值提示（Widget 层浮层，含日期、各序列数值、当日买卖点与形态说明）、`ChartMarker`（买点 ▲ / 卖点 ▼ / 形态 ○）点位标记，`showCrosshair=false` 可关闭。复盘看板与回测页所有折线图自动获得该交互。
  - `MarketSeriesData` 新增 `patterns` 与 `latestPatternIndex`（`marketSeriesFull` 解析 payload 的 `klinePatterns`）；新增 `ReviewQueries.tradeMarks(code, startDate, endDate)` 取 `fact_trades` 中 buy/sell 流水。复盘看板「价格与估值」主图标出买卖点（红买绿卖三角，纵坐标取当日收盘价，提示中显示实际成交价与股数）、K 线形态（空心圆），并在图上方给出“最新形态：…（日期）· 买卖点 N 个”提示与图例；未选标的时提示选择单个标的查看。
  - 回测阶段进度与取消：`core_calc` 新增 `BacktestStage`（加载数据/计算指标/逐日模拟/保存结果）与 `BacktestEngine.run(onStage:)`（指标预热按标的、逐日模拟按交易日回报，可中断）；`BacktestService.run(onStage:, isCancelled:)` 后台改为 `Isolate.spawn` + 端口回报进度，取消即 `Isolate.kill` 且不落任何 bt_* 结果；`AppController` 新增 `backtestRunning / cancelBacktest()`，回测页在“开始回测”下方显示阶段文案 + 进度条 + 「取消回测」，取消后提示“已取消回测，未保存任何结果”且不会打开旧记录。
  - 测试：新增 `app/test/line_chart_test.dart`（悬停提示、缺口序列「—」、标记命中、`showCrosshair=false` 3 条）与 `packages/data/test/backtest_service_test.dart` 阶段进度/取消/主 isolate 3 条、`review_queries_test.dart` 形态与买卖点 1 条；`app` 12、`data` 72（3 实盘跳过）、`core_calc` 27 全过，`analyze` 0 问题；Windows Release 重建（2026-12-25）后在沙箱外实跑，主窗口 `grid_trade_app` 正常响应。

### Fixed
- **Windows Release 启动报 0xC0000022（2026-12-24）**：根因是本机受限账户无法读取 `C:\Windows\System32` 下的 `MSVCP140.dll / VCRUNTIME140.dll / VCRUNTIME140_1.dll`（`LoadLibrary` 返回 5 / `STATUS_ACCESS_DENIED`），导致 exe 与 VS 自带 `cmake.exe` 均在加载阶段以 `0xC0000022` 退出。改为把 VC 运行库放进 `tools\vcrt-x64`，在 `app\windows\CMakeLists.txt` 安装阶段随 Release 复制到 exe 同目录（app-local，优先于 System32），安装包同步收录；`tools\build_windows.ps1` 在存在本机副本 `<本地工具目录>\cmake-vs\CMake\bin\cmake.exe` 时传入 `FLUTTER_CMAKE_PATH`，绕开被拦截的 VS CMake。已在 受限主机 重建并实跑：主窗口 `grid_trade_app` 出现、`sqlcipher.dll` 正常加载，安装包已重打包。

### Added
- **日志与错误信息脱敏（任务 2.4，2026-12-23）**：
  - 新增 `packages/data/lib/src/security/sensitive_redactor.dart`：`redactSensitiveText` 掩码金额/市值/余额/盈亏/价格/参考比例/持仓/股数/数量/份额/账号/卡号/手机号/身份证/姓名及英文 `secret/token/password/account` 等，保留 6 位股票代码与日期；`redactErrorMessage` 去除堆栈行、压成单行、脱敏并截断 240 字。
  - 接入 `sync_logs` 写入、`BackupException`、后台 isolate 进度/错误回传、交易/估值导入错误、启动错误页及所有页面错误展示（`format.dart` 的 `fmtError`）；新增 `sensitive_redactor_test.dart` 4 条测试（标签掩码、堆栈/截断、`sync_logs` 脱敏、指数同步错误脱敏）。
- **对应指数 / 参考比例维护界面（任务 2.5，2026-12-23）**：
  - `InstrumentCatalogService` 新增 `indexCandidates / instrumentLinks / updateIndexLink`：校验品种与参考比例 0–10、绑定新指数自动补 `dim_indices`（含估值名称映射）、变化时清 L4–L6 物化与水位（保留 L2/L3）；返回 `changed`、`indexChanged`、`needsIndexSync`（首次绑定或该指数无行情时触发一次 `syncAndCalc`）。
  - 修复指数行情缺口：`MarketSyncService._syncIndex` 写入 raw 后同步补 `fact_quote_adj`（qfq=raw、factor=1、hfq=raw），早退路径同样幂等补齐，避免旧库只有 raw 时指数分位为空。
  - 新增 `IndexLinkDialog`（追踪标的列表：代码/名称/类型/对应指数/参考比例/设置；编辑弹窗支持下拉或手输指数代码/名称、清除关联、保存并重算）；决策台 AppBar「指数关联」与数据管理页「③ 对应指数 / 参考比例」均可打开，关闭后自动刷新。新增 `index_link_test.dart` 4 条与 widget 测试 1 条。
- **v0.1 发布收尾：版本号、首次使用向导与 Windows 安装包（任务 3.1，2026-12-23）**：
  - `app/pubspec.yaml` 版本对齐 `0.1.0+1`，新增 `app/lib/src/app_info.dart`（`v0.1.0` / `v0.1 每日建议`）并将 `windows/runner/Runner.rc` 版本资源改为 `0.1.0+1`、中文产品描述；侧边导航底部与数据管理页显示版本号。
  - 新增 `OnboardingPage` 三步首次向导（导入交易流水 → 同步行情并计算 → 进入应用），支持跳过；`app_meta.onboarding_completed` 记录完成状态，已有决策数据的老库自动标记不误弹；`paths.dart` 统一默认「家庭财务」目录（支持 `GRID_TRADE_FINANCE_DIR`）。
  - 新增 `tools/installer/grid_trade.iss`、`tools/installer/ChineseSimplified.isl` 与 `tools/package_windows.ps1`（读取 pubspec 版本 → release 构建 → Inno Setup 6 编译，输出 `dist/GridTrade-Setup-<版本>.exe`）。本次构建 `grid_trade_app.exe` 文件版本 `0.1.0+1`（2026-12-23），安装包 `dist/GridTrade-Setup-0.1.0.exe`（约 11.9 MB），静默试装/卸载与 `sqlcipher.dll` 随包验证通过。
  - 测试：`app` 7 条全过（新增向导跳过、指数关联弹窗保存 2 条，`widget_test.dart` 改原始 SQL 种子消除 drift depend_on_referenced_packages info）；`flutter analyze` 0 问题；`data` 64 条通过 + 3 条实盘跳过；`core_calc` 22、`core_models` 1。
- **本地数据库加密（SQLCipher）**（2026-12-22，任务 2.2，见 `docs/07` 第 9.3 节）：
  - `sqlite3` 通过 build hooks `user_defines.sqlite3.source: sqlcipher` 切换为预编译 SQLCipher 原生库（4.21.0 community / SQLite 3.54.1）；`packages/data` 新增 `ffi ^2.1.4`。Windows release 产物改为 `sqlcipher.dll`（不再带 `sqlite3.dll` 与旧 `native_assets.json`）。
  - 新增 `packages/data/lib/src/security/db_crypto.dart`：32 字节随机密钥（64 位 hex raw key，`PRAGMA key = "x'...'"`）；启动用内存连接校验 `PRAGMA cipher_version` 非空，杜绝静默回落明文；`database.dart` 保证 `PRAGMA key` 为连接首条语句。
  - 密钥存储：Windows 通过 `dart:ffi` 调用 `crypt32.dll` DPAPI（`CryptProtectData` / `CryptUnprotectData`，固定 entropy）把密文写入同目录 `<db>.key`（294 字节，不含明文密钥）；macOS 用 `security` CLI 写 Keychain（未实机验证）；其它平台为权限受限文件兜底。
  - 明文旧库自动迁移：`loadOrCreateDatabaseKey` + `encryptPlaintextDatabase` 走 `sqlcipher_export` → `quick_check` / `sqlite_master` 校验 → 原子替换并清理旧明文/WAL/SHM，失败回滚并删除刚生成的密钥；无密钥但库已加密时拒绝生成新密钥。
  - `app/lib/main.dart` 新增 `DatabaseBootstrapApp` 启动引导（加载文案/错误重试），校验加密连接后进入主界面；`AppController` / `background_jobs.dart` 全链路传递 `dbKey`，后台 isolate、参数重算、备份、恢复及回滚重开均打开加密库。
  - `BackupService` 适配加密库：导出改为 `ATTACH ... KEY ''` + `sqlcipher_export` 生成明文一致性快照再加密打包；`restoreToFile(..., targetKey)` 恢复时按目标机密钥重新加密，支持跨机器/跨密钥恢复。
  - 测试：新增 `packages/data/test/db_crypto_test.dart`（5 条）与加密库跨密钥备份恢复用例；`app/test/background_job_test.dart`、`params_backup_test.dart` 改为加密库并传 `dbKey`。结果：`data` 56 通过 + 3 实盘跳过、`app` 5 通过、`analyze` 全 0；真实用户库原地加密迁移耗时约 5.6 秒，`quick_check=ok`，迁移前后表计数一致（`dim_instruments=120`、`fact_trades=16271`、`fact_quote_adj=145442`、`fact_decision_daily=145442`、`app_meta=170`），无临时文件残留。
- **参数变更自动失效并重算**（2026-12-22，任务 2.1，见 `docs/07` 第 9.1 节）：
  - `CalcParams` 增加值相等比较；`ParamSetService.saveDefaultAndInvalidate` 在同一事务内写入新默认参数（版本 +1）、清空 L4 指标 / L5 阈值 / L6 决策表与 L4–L6 水位、向 `recalc_queue` 入队 3 条（`reason='参数集变更'`）；参数未变化直接跳过（不重算）。
  - 新增后台任务 `paramsRecalc`（`runParamsRecalcJob`）按新参数自动增量重算 L4–L6（保留 L2/L3 账本），更新队列状态 `done/failed`；`AppController.saveParams / resetParams` 自动触发，状态条显示重算进度，参数页说明受影响范围与建议版本基准。
  - 新增测试：`packages/data/test/params_recalc_test.dart`（4 条）、`app/test/params_backup_test.dart` 内存库用例。
- **数据加密备份 / 恢复（`.gtbackup`）**（2026-12-22，任务 2.3，见 `docs/07` 第 9.2 节）：
  - 新增 `BackupService`（`packages/data/lib/src/backup/backup_service.dart`，依赖 `cryptography ^2.9.0`）：`VACUUM INTO` 一致性快照 → gzip 流压缩 → zip 打包 `manifest.json` + `database.sqlite.gz` → AES-256-GCM 加密（PBKDF2-HMAC-SHA256 210,000 次口令派生）；默认保存到数据库同目录 `backups/`，口令至少 6 位且不保存。
  - 恢复流程：后台 isolate 解密/解包/`quick_check` 校验到临时库 → 关闭主库 → 当前库改名 `.restore_old`、清理 WAL/SHM → 复制新库替换 → 重新打开并重新绑定 `AppController`（失败自动回滚旧库）；错误口令/篡改文件统一拒绝且不破坏当前库。
  - 数据管理页新增「数据备份与恢复（加密 .gtbackup）」卡片：口令输入、立即备份、备份列表（时间/大小/恢复）、覆盖恢复二次确认；新增 `backup` / `restorePrepare` 后台任务。
  - 新增测试：`packages/data/test/backup_service_test.dart`、`app/test/params_backup_test.dart` 文件库备份恢复用例。
- **行情同步与计算改为后台 Isolate 执行**（2026-12-22，见 `docs/07` 第 8 节）：
  - 新增 `app/lib/src/background_jobs.dart`：`syncAndCalc` / `syncMarket` / `syncCalendar` / `calc` 四类任务可在独立 isolate 中打开同一 SQLite 文件执行（WAL 并发），主 isolate 只接收进度消息并刷新状态条，导航、页面查询等界面操作保持可点击。
  - `AppController` 增加可选 `dbPath`（`main.dart` 传入）；文件库走后台 isolate，内存库（单元测试）仍在主 isolate 调用同一套共享任务实现；新增 `app/test/background_job_test.dart` 验证后台 isolate 打开同一数据库、回报进度且主连接仍可查询。
- 建立 Kiro 规范体系：`.kiro/steering/`（product / tech / structure / documentation）与 `.kiro/specs/`（`v0.1-daily-advice`、`v0.2-review-backtest`、`v0.3-multiplatform` 三件套）。
- 新增 `CONTRIBUTING.md`、`CHANGELOG.md`、`docs/README.md`、`docs/00-项目现状盘点与规范化记录.md`；重写 `README.md` 为入口文档。
- `.gitignore` 忽略整个 `_analysis/` 草稿区（新产物不再产生未跟踪噪音）。
- **行情同步稳健化与历史窗口**（2026-12-22，见 `docs/09` 第 7 节、`docs/06` 第 6 节）：
  - `http_retry.dart`（限速 + 指数退避重试）；`EastMoneyProvider` 全请求接入重试与 K 线缓存。
  - `TencentProvider` 腾讯行情备用源（3 镜像域名按整条序列固定域名 + WAF 501 冷却切换；后向分页；减法前复权因子）。
  - `FallbackMarketDataProvider` 整批两步探测选源并固定使用；运行期当前源重试耗尽仍失败时自动探测并切换备用源完成该请求（见 docs/09 第 7.5 节）；`app_meta['market_source']` 记住上次可用源。
  - `kQuoteHistoryStart = 2019-05-01` 历史窗口：首次只下载 2019-05 起全窗口，日常只回溯 10 天尾段追加；旧库全历史 qfq 下次同步自动裁剪；`CalcPipeline` 只计算窗口内交易日（约 1,855 天）。
  - **增量下载与除权除息重算**（2026-12-22，见 `docs/09` 第 7.6 节）：日历与标的都只拉尾段（10 天重叠）、同一最新交易日 30 分钟内重复点击直接跳过；除权除息仍通过 qfq 尾段比对发现 `fullRefreshed` → 该标的 qfq 窗口全量替换 + 清该标的物化 + recalc_queue 入队 + 重算；数据源改为腾讯优先、东财备用，限流时立即中断保留已成功数据待续传。
  - 新增基准/复权全量替换时清 L4–L6 水位后重算；qfq 全量校验允许窗口内 ≤1%（至少 5 天）源端历史缺口。
  - 新增 `tencent_test.dart`（6 条）、`market_resilience_test.dart`（8 条单测 + 1 实盘跳过）、`calc_pipeline_test.dart` 窗口用例。

### Fixed
- **腾讯前复权收盘后漏掉最新交易日**（2026-12-22 晚验收发现）：`TencentProvider._fetchSeries` 未显式指定 `end` 时，首屏请求把 `end` 参数留空（如 `sh510300,day,2026-12-10,,640,qfq`），不再传当天日期。实测 2026-12-22 收盘后 `002008`/`510300` 等 7 只标的用 `end=2026-12-22` 或 `12-23` 拉 qfq 仍只到 12-21，留空才稳定返回 12-22；翻页仍用显式 `cursorEnd`。修复后用户库「同步行情并计算」补齐 60/60 只 qfq 与 60 条当日决策。新增单测锁定首屏 `end` 留空参数格式。
- **行情同步误收盘中数据**（2026-12-22）：`MarketSyncService` 增加「完整交易日边界」——本地 15:30 前只同步到上一个完整交易日，晚于截止日的日历/行情/因子/物化行自动删除并回滚 L0/L2–L6 水位，当日盘中 bar 不再入库；15:30 后每个截止日首次同步会清除旧版可能写入的该日数据及物化行、回滚水位并按最终数据重拉（避免盘中价打到跳过标记，也避免把盘中价差误判为除权除息触发全量刷新）；qfq 回补的日期若已落在计算水位内，会把水位回滚到该日之前，让下一次增量把这一天补齐。新增「完整交易日边界」单测。
- **计算时界面无进度、假死**（2026-12-22）：`CalcPipeline` 新增 `onProgress(label, progress)` 回调，L4 指标逐标的、L2/L3 账本逐账户、写入按 1 万行分批、L5/L6 每 5 个交易日上报总体进度 0..1；`AppController` 回调刷新 `busyLabel`/`busyProgress` 并短暂让出事件循环；底部状态条按确定进度显示 `LinearProgressIndicator`。实库副本验证 L2/L3 写入阶段也能持续刷新。
- **决策台只显示 29 行、筛选点了没反应**（2026-12-22）：根因有两个——① 盘中同步时 2026-12-22 只有 30/60 只标的的 qfq 更新到当日，旧逻辑默认直接取最新日期；现默认选「最新完整交易日」（所有追踪标的都有决策，当前即最新完整交易日的 60/60），日期下拉显示「决策 N/追踪数」并标注「部分更新」，手选部分日期时在表格上方列出尚未更新的标的。② 库里没有任何已采纳/迁移的建议版本（无上期网格），`adjust_flag` 对所有有委托量的标的恒为 1（60/60），所以筛选结果为全集——筛选代码本身生效；现筛选按钮带数量、并在无上期网格时给出明确提示。
- **复盘看板品种下拉都显示「未投资」**（2026-12-22）：不再读 PBIX 迁移的 `dim_instruments.is_invested`（新流程下恒为 false），改按追踪来源：当前持仓不加后缀、手动添加显示「（手动追踪）」。
- **复盘看板市值/盈亏显示「—」**（2026-12-22）：根因是 L2/L3 账本在首次行情补齐前已算过且水位到达 2026-12-22，后续行情补齐/窗口裁剪后增量计算只写水位之后的行，导致大量账户 `balance` 为空（持仓正常但无市值）；`CalcPipeline` 新增账本自愈：发现「有行情 + 持仓>0 + balance 为空」或窗口前残留行时自动全量重建 L2/L3 并重算 L6；`AppController` 在行情基准/复权变化时改为 `invalidateLedgerAndCalc()`（清 L2–L6）。用户库副本验证：增量计算自动重建账本，最新日持仓账户的 `balance` 全部非空，与行情核对一致。
- **行情重复全量下载/等待久**（2026-12-22 傍晚）：日历改为增量尾段；标的只回溯 10 天、30 分钟内重复点击跳过；除权除息检测与整只重下/重算链路由单测锁定；数据源腾讯优先、限流立即中断可续传。
- **行情同步仍成功 4 / 失败 79（数据源：东方财富）**（2026-12-22 下午）：东财间歇性可用——指数探测通过后批量标的请求被重置，而旧逻辑探测一次后运行期不兜底；现默认探测增加真实标的尾段请求（两步），且运行期当前源失败会自动探测并切换腾讯完成该请求、整批粘住并持久化；用户库副本干跑 60/60 成功。
- **行情同步部分失败**（2026-12-22）：东财大请求连接被重置导致部分标的失败；现自动切换腾讯并完成绝大多数，数据窗口收敛到 2019-05 起（约 1,850 个交易日）。
- 测试改为动态不变量：交易与估值快照不再写死具体行数与截止日（`excel_import_test.dart`、`migration_test.dart`）。

### Added（文档）
- **v0.2 复盘看板与回测 Spec 细化**（2026-12-23）：重写 `.kiro/specs/v0.2-review-backtest/` 三件套为可开发规格——`requirements.md` 保留 17 条验收标准并补齐范围/非目标/口径/完成定义；`design.md` 给出 `ReviewQueries` 查询与数据映射、图表交互、`core_calc.backtest` 逐日事件驱动算法（预热、全 universe 横截面投资金额、建底仓/网格信号、次日开盘/当日收盘、锚定价、整手/现金/停牌/一字板约束、费用与统计、买入持有基准）、`bt_runs/bt_trades/bt_equity` schema v3 迁移、`BacktestService` 与界面、12 种 K 线形态规则、HTTP JSON 估值适配器、统一导出与测试/文档同步清单；`tasks.md` 拆为 4 个 wave 共 29 项任务并附需求覆盖映射（`check-spec.ps1` 0 错误 0 警告）。
- 产品愿景新增「商业化与 AI 原生运营管理端」设想与多角色讨论（2026-12-22，见 `docs/10` 第 4 节第六层、第 6 节）：服务端控制面采用 API-first / Headless Admin，通过 MCP / OpenAPI 接入 WorkBuddy、豆包工作等本地 AI 工作台；明确权限分级、审计、高风险审批与「Web 兜底不能省」等边界。`docs/11` 增补第 22 项评估（Defer，商业化启动前再设计），`docs/README.md` 同步更新为 22 项。

### Fixed（文档）
- 标注 `docs/03-技术方案.md` 中与实现不一致的选型（Riverpod / fl_chart / 数据库路径等），统一在 `docs/00` 列出偏差。
- 统一各文档对项目状态、测试数量、目录结构的表述。

## [0.1.0-m4] - 2026-12-21

### Added
- **在线添加标的**（faa79f6）：删除独立「追踪标的」页，导航恢复 5 页；决策台 AppBar「添加标的」弹窗按代码/名称/拼音搜索东财搜索建议（仅保留沪深北场内股票与场内 ETF/LOF）；`InstrumentCatalogService` 补全品种维度；`TrackingService.invalidateLedgerAndCalc()`；数据管理改为「① 导入交易流水 → ② 同步行情并计算 → ③ 手工录入股指估值」，PBIX 迁移与旧估值导入折叠为高级选项。
- **追踪标的**（9406d8a）：`tracked_instruments` 表（Drift schemaVersion 2）、`TrackingService`；追踪范围 = 当前持仓（自动、锁定）∪ 手动添加；计算/同步/建议按追踪范围过滤。
- **M4 桌面界面**（21058be）：决策台、复盘看板、数据管理、建议版本、参数配置五页；`AppController`；`CalcQueries`、`ParamSetService`；自绘 `LineChart`。

### Fixed
- **缺失数据 BLANK 语义**（4b60c1a）：无对应指数/估值/参考比例时按 PBIX DAX 空白运算继续计算；`InstrumentInfo.ckbl = refRatio ?? 0.0`；非股票 U 第二项改用自身 84日/1年比例；DIFDEA 分位修正；无流水追踪标的补 `InstrumentHistory.empty`；实数据决策表空值 41,435 → 0。
- **低估比例自动合成**（b722b2f）：按 `家庭投资数据.xlsx → 股指估值数据` F 列公式实现 `computeUndervalueRatio`，接入 Excel 导入、手工录入（只读自动）、管线兜底三处，全部估值行非空。

## [0.1.0-m3] - 2026-12-20

### Added
- `CalcPipeline`（36f5991）：按交易日历物化 L2 持仓日志 / L3 账户日级 / L4 指标 / L5 阈值 / L6 决策，六层水位 `calc_states`，增量与全量幂等。
- `SuggestionService`：草稿建议版本生成、与上期对比（added/changed/removed/none + 旧值）、采纳。
- `decision.dart` 品种级前缀缓存与 `InstrumentAdvice.baseTakeProfitDiff`。
- 管线处理脱敏示例数据口径差异：流水金额取反为交易视角、指数按名称关联、估值名称映射。

## [0.1.0-m2] - 2026-12-20

### Added
- `core_calc` 计算内核（da2886a）：`calendar` / `ledger` / `indicators` / `thresholds` / `decision`；`CalcMode.compat`（复刻 PBIX）与 `v2`（交易日窗口、clamp 修正、公司行为单独入账）双口径；`CalcParams` 38 字段。
- PBIX 账本全量对拍：L2 344,896 行、L3 345,032 行 0 差异；L4–L6 按 DAX 原文逐条转写并单测覆盖。

## [0.1.0-m1] - 2026-12-20

### Added
- `packages/data` 数据层（6c9a6d2）：Drift 25 表、`openAppDatabase`（预留 `PRAGMA key`、WAL）、自研 xlsx 读取器、`ExcelImporters`（交易 / 网格历史 diff / 估值）、`MigrationService` 与 `tools/migration_data/*.csv`、`EastMoneyProvider`（未复权/前复权日线、指数日线、交易日历）、`MarketSyncService`。
- qfq 指纹对账管线（d87f25f）：直接存东财前复权；指纹变化时事务内全量替换并失效 L1–L6，旁路 `qfq_alert`，同 code 串行锁。

## [0.1.0-m0] - 2026-12-20

### Added
- Flutter monorepo 脚手架（f7b9d84）：`app/`（windows/macos/android/ios 壳）+ `packages/core_models|core_calc|data`；`tools/build_windows.ps1`（ASCII 盘符别名构建）；`docs/01`–`docs/03`（PBIX 解析、需求基线 v1.0、技术方案 v1.0）；`AGENTS.md`（62829f5）。
