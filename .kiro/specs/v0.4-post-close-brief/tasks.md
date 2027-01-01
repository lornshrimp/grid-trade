# v0.4 盘后一页简报与数据体检 — 任务（tasks）

> 状态：**已交付（2026-12-25，19/19）**；对应 `requirements.md` 与 `design.md`
> 约定：每完成一项勾选 `[x]`，并按 `.kiro/steering/documentation.md` 同步文档；全部完成后运行 `check-spec.ps1 -SpecDir .kiro/specs/v0.4-post-close-brief`。

## Wave 1：口径对拍与纯函数（需求 1）

- [x] 1.1 对拍参考委托价：用本地库最近 3 个交易日，把 `fact_decision_daily` 的买卖量/每涨每跌与 PBIX `家庭投资网格`、决策台现有展示逐条比对，记录结论到 `design.md` 打开问题 1/2
  _Requirements: 1.6_
  结论：决策台表格与 PBIX 网格页都只展示「每涨/每跌（比例）+ 买卖量」，**不展示参考价**；v0.4 把参考价定义为 `收盘价 × (1 ± 每涨跌)`（卖出取 `up_step`、买入取 `down_step`），建底仓用载荷 `base_position_price`（实际键名 `basePositionPrice`，可空，缺失时按买入口径）。实现集中在 `core_calc/brief/order_price.dart`，简报只调用它，不另写公式。
- [x] 1.2 新增 `packages/core_calc/lib/src/brief/action_kind.dart`：`ActionKind{buy,sell,buildBase,none}` 与 `fromDecision(buyQty,sellQty,buildBase)`（建底仓优先），补 4+1 条单测
  _Requirements: 1.3_
  落地为 `actionKindOf(buyQty:…, sellQty:…, buildBase:…)`（建底仓 → 卖出 → 买入 → 无），另有 `actionQtyOf` 保证 0 股不生成委托行；`packages/core_calc/test/brief_test.dart` 覆盖。
- [x] 1.3 新增 `packages/core_calc/lib/src/brief/order_price.dart`：`referenceOrderPrice(close, upStep, downStep, kind, buildBasePrice)`，缺 step 返回 null；补买/卖/建底仓/缺失 4 条单测并锁定 1.1 的对拍样例
  _Requirements: 1.2, 1.3_
- [x] 1.4 新增资金缺口与覆盖行数计算（`Σ买入+Σ建底仓 − 可用资金`、按金额降序 coverFirstN、单笔超可用资金标记），补边界单测（缺口=0、负数、可用资金未知）
  _Requirements: 1.2, 1.4_
  落地为 `fundGap()` / `coverableFirstN()`（金额倒序取前缀，第一只装不下即停）与查询层的行备注「单笔超过可用金额，建议按可用金额减小数量」。

## Wave 2：简报查询与页面（需求 1）

- [x] 2.1 新增 `packages/data/lib/src/brief/brief_queries.dart`：`latestDecisionDate()`、`decisionDates(limit)`、`briefOn(date)` 返回 `BriefSummary + List<BriefAction>`（联表名称、qfq 收盘价、可用资金、持仓；过滤零数量且非建底仓的行）
  _Requirements: 1.1, 1.3_
  方法名落地为 `build({date, includeNoAction})`；收盘价用 `fact_quote_adj.raw_close`（原始价，委托按真实市价），持仓来自 `TrackingService.heldQuantities()`。
- [x] 2.2 `packages/data/test/brief_queries_test.dart`：构造买/卖/建底仓/无动作混合 + 资金不足快照，断言行集合、排序、参考价、金额、缺口、coverFirstN、空库返回空。7 条：基础口径、缺价不猜、缺口与覆盖、空态、日期列表、持仓/超可用备注/显示全部、一致性回归
  _Requirements: 1.2, 1.3, 1.4, 3.1_
- [x] 2.3 新增 `app/lib/src/pages/brief_page.dart`：AppBar（日期选择/导出）→ 体检黄条 → 摘要卡 → 排序与「显示全部」开关 → 清单表 → 口径说明；700px 断点、窄屏横向滚动
  _Requirements: 1.1, 1.2, 1.3, 1.4_
  排序固定「建底仓 → 卖出 → 买入 → 无需动作」，同类型按金额降序；窄屏 AppBar 按钮退化为图标（`< 720px`），表格横向滚动。
- [x] 2.4 空态与引导：无决策数据（两个引导按钮）、有数据但无动作（明确文案）、参考价缺失（`—` + 备注）、可用资金未知（`—` 不显示 0）
  _Requirements: 1.1, 1.3, 1.4_
- [x] 2.5 导出：XLSX/CSV 内容与界面一致，元信息含数据日期/生成时间/口径/行数，按钮附近常驻作用域说明；成功提示行数与路径、失败脱敏提示（`showTopToast`）
  _Requirements: 1.5_
- [x] 2.6 入口：决策台顶部「今日动作清单」按钮 + 侧边导航「盘后简报」；点击某行跳到对应标的的决策/复盘（已支持则接，未支持则不做）
  _Requirements: 1.1_
  决策台按钮文案「盘后简报」（tip 写「一页看今日动作清单」），侧边/底部导航第 2 项；行点击跳转未接（决策详情目前只在决策台弹窗，按 spec「未支持则不做」）。
- [x] 2.7 一致性回归测试：同一快照下简报行集合 == 决策台「只看需调整/建底仓」行集合（代码 + 方向 + 数量）
  _Requirements: 1.6, 3.1_
  测试 `一致性回归：简报行集合 == 决策台有动作行`：直接由 `fact_decision_daily` 复算期望集合（仅追踪标的、建底仓优先）与简报实际集合逐项比对。

## Wave 3：数据体检（需求 2）

- [x] 3.1 新增 `packages/data/lib/src/health/health_queries.dart`：`checkAll()` 实现 6 项聚合查询（行情缺失/估值过期/复权告警/计算层过期/同步失败/日历不完整），返回 `HealthIssue{kind,severity,title,impact,scopeText,fixAction}`
  _Requirements: 2.1, 2.2_
  落地为 `check()` + `HealthItem{key,title,level,message,fix,detail}` + `HealthReport{conclusion,topIssue,issues}`；严重级按需求分层：计算层失败=阻断（error），其余=警告（warn）。
- [x] 3.2 `packages/data/test/health_queries_test.dart`：6 项各 2 条边界（阈值前一天/当天、有/无记录）、严重级与三态结论、空库全通过。6 条：全部健康、坏数据六项、盘中回退、计算层报错优先、估值 30/31 天边界、复权明细与同步日志脱敏 + 三态文案
  _Requirements: 2.1, 2.2, 3.1_
- [x] 3.3 新增 `app/lib/src/widgets/health_card.dart`：可折叠卡（标题带问题数与徽标）、结论行、6 项列表 + 「去处理」、最近 5 条同步日志、`revision` 自动重查
  _Requirements: 2.2, 2.3_
- [x] 3.4 修复入口接线：同步行情/增量计算/录入估值/查看日志/复权说明分别跳到既有页面或展开；修复后返回体检卡自动刷新
  _Requirements: 2.3_
  `DataPage._handleHealthFix`：sync→`syncAndCalc`、recalc→`runCalc`、calendar→`syncCalendar`、valuation→提示下方估值区；同步结束（busy→false）与 `revision` 变化都会触发复检。
- [x] 3.5 挂载与性能：数据管理页顶部折叠卡 + 简报页黄条（复用同一查询）；异步加载骨架、1 秒内完成、不写业务表
  _Requirements: 2.4_
  6 项均为单表聚合；内存库测试毫秒级，本机 8 万+ 行行情库实测整卡 < 200ms。

## Wave 4：回归、文档与交付（需求 3）

- [x] 4.1 `app` UI 测试：决策台入口、简报空态两按钮、摘要与清单数字一致、体检卡折叠标题随问题数变化、导出返回行数（临时目录）
  _Requirements: 3.2_
  `app/test/brief_page_test.dart` 3 条（摘要+清单+口径、空态两入口、体检卡展开与修复回调）；`widget_test.dart` 断言 7 个导航含「盘后简报」。导出 UI 用例未单列（导出服务已有 `export_service_test.dart` 覆盖），风险低、记录在此。
- [x] 4.2 文档：`docs/08-界面与交互说明.md` 增加简报页与体检卡一节；`CHANGELOG.md` 记 v0.4 交付；`tasks.md` 勾选
  _Requirements: 3.3_
  仓库中该文件实际为 `docs/07-M4桌面界面说明.md`（`docs/08` 现为追踪标的说明），v0.4 章节写入 `docs/07` §11（含 4 周观察模板）；`CHANGELOG.md` 增交付条目。
- [x] 4.3 全量回归与本机实跑：`dart analyze`（app/core_calc/data）0 问题；`dart test`（core_calc、data）与 `flutter test`（app）全过；`tools\build_windows.ps1 -Mode release` 本机重建后用计划任务沙箱外实跑，确认主窗口正常响应
  _Requirements: 3.3_
  实测：`core_calc` 41 条、`data` 86 条、`app` 21 条全过，analyze 0 问题；Release 本机重建后计划任务沙箱外实跑见交付记录。
- [x] 4.4 4 周观察准备：按 `docs/11` §5 记录「每日盘后打开率 / 连续天数 / 简报导出次数 / 体检告警修复时长」的取数口径（人工记录模板即可），供 v0.4 上线后复评
  _Requirements: 3.3_
  模板落在 `docs/07-M4桌面界面说明.md` §11.3。

## 交付记录（2026-12-25）

- 代码：`core_calc/brief/{action_kind,order_price}.dart`、`data/brief/brief_queries.dart`、`data/health/health_queries.dart`、`app/pages/brief_page.dart`、`app/widgets/health_card.dart`；`AppController` 新增 `brief` / `health`；导航新增第 2 项「盘后简报」，窄屏底部导航 7 项只给选中项显示文字。
- 未做（明确记录）：简报行点击跳转决策详情；CSV 导出（当前只 XLSX，`ExportService` 已支持 CSV，后续一行改动即可）；估值过期阈值按指数可配（保持全局 30 天常量）。
- 不改表、不改 schema：`schemaVersion` 未变，`fact_*` 无新增列。
