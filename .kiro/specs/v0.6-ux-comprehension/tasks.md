# v0.6 看懂 · 能动手 · 说得一致（ux-comprehension）— 任务（tasks）

> 状态：**已完成（2026-12-27），17/17**
> 对应 `requirements.md` 与 `design.md`；来源 `docs/ux-review-v0.4.md` 未闭环 9 项
> 约束：只改展示与交互，不改任何计算口径、不新增表/字段；`app` 35 条 + `data` 91 条测试全绿

## Wave 1：语言层（需求 1、2）

- [x] 1.1 新增 `app/lib/src/terms.dart`：术语表（底仓 / 底仓比例 / 可用仓位 / 可用金额 / 每涨每跌 / 水位 / 参考比例 / 低估比例 / 增量收益率 / 止盈止损阈值），每条含界面名、一句话定义、口径、常见误解
  _Requirements: 1.1_
  落地：`Term{display,definition,formula,misuse}` + `kTerms`（11 条，含「投资金额」）+ `termOf()`；文件头声明「只解释，不改变任何计算」。
- [x] 1.2 新增 `app/lib/src/widgets/info_tip.dart`：`InfoTip(termId)` 渲染 `?` 图标 + 弹层，支持点击与悬停、键盘可聚焦、Esc 关闭，带 `Semantics`
  _Requirements: 1.2_
  落地：`InfoTip`（IconButton + tooltip 悬停 + `showTermDialog` 弹层，Esc/遮罩可关，图标可 Tab 聚焦）+ 表头用的 `LabelWithTip`。
- [x] 1.3 决策台表头与统计卡业务化：去掉 `价低于成本 × 0.335`、`底仓比例 0.67 时口径` 等公式文案，改为业务名 + `InfoTip`
  _Requirements: 1.3, 1.4_
  落地：表头「投资金额 / 可用金额 / 可用仓位 / 每涨 / 每跌」挂 `LabelWithTip`（headingRowHeight 40→46），统计卡「本期投资金额合计」挂 `investAmount` 解释；`_StatCard` 新增可选 `termId`。
- [x] 1.4 数据管理（水位表 / 指数关联 / 估值表单）与复盘页接入同一术语表；数值补单位（元 / % / 股）
  _Requirements: 1.3, 1.4_
  落地：水位表增「计算水位」小标题 + `waterline` 解释、「最后运行时间」直接显示本地时间、估值表「低估比例」挂 `undervalue`、指数关联区挂 `refRatio`；删掉文案里的 `（CKBL）`，改为「参考比例决定这只标的的估值有多贴近指数」。
- [x] 1.5 新增 `app/lib/src/pages/help_page.dart`：一句话定位 + 流程图（数据 → 指标 → 阈值 → 决策 → 动作）+ 5 条 FAQ + 术语表；导航接入（宽屏 rail / 窄屏 bottom bar），支持带上下文跳转
  _Requirements: 2.1, 2.2, 2.3_
  落地：帮助页 4 节（做什么 / 一张图 / 决策怎么来的 / 常见问题 5 条 / 术语表渲染自 `kTerms`）；`_destinations` 追加第 8 项「帮助」；决策台「更多」菜单加「帮助：决策是怎么来的」→ `kHelpFocus='decision'` 后跳到第 7 号索引，进入即高亮该节。

## Wave 2：敢动手（需求 3、4）

- [x] 2.1 参数页简单 / 高级分层：`kSimpleParamKeys`（≤5 项）白名单 + 模式切换（切换不丢值）+ 字段说明替换 camelCase + 代码名灰字可在高级模式隐藏
  _Requirements: 3.1, 3.2, 3.3_
  落地：新增 `app/lib/src/param_spec.dart`（`ParamSpec{key,label,isInt,hint}`、7 组全量、白名单 5 项：底仓比例 / 加仓收益率阈值 / 减仓收益率阈值 / 留出空间系数 / 单只最低投入）；参数页 `SegmentedButton` 切「简单 | 高级」，简单模式只渲染 5 项并给一段「这几项分别决定什么」；高级模式全量 + 「显示代码名」开关（默认关，打开才在 helperText 尾部显示 `key`）。
- [x] 2.2 简单模式保存走 patch 语义：只提交白名单字段，未展示字段保持原值；补测试锁死「切模式保存不重置高级字段」
  _Requirements: 3.4_
  落地：`_save()` 先 `paramSets.loadDefault()` 取基线，再用 `paramPatch(base, patch)`（`copyWith` patch 语义）保存；测试 `app/test/params_patch_test.dart` 三条：未展示字段逐字段不变、白名单 ≤5 且都在参数表、高级全量提交值原样写入。
- [x] 2.3 决策明细弹窗新增「结论卡」：按 4 条合成规则输出一句「为什么」，数字区改为默认收起的「详细数字」折叠区
  _Requirements: 4.1, 4.4_
  落地：规则抽成纯函数 `app/lib/src/decision_summary.dart`（建底仓 / 减仓 / 加仓 / 不动，全用已有字段拼文案，不推「第 N 档」）；弹窗顶部结论卡（图标 + 「今日结论」+ 一句为什么），28 行数字明细收进默认折叠的 `ExpansionTile`（「数字明细（阈值与中间值）」），价格统一 3 位小数。
- [x] 2.4 结论卡下加「下一步」：复制委托（代码 / 名称 / 方向 / 数量 / 参考价，参考价复用 `referenceOrderPrice()`）与复制为 CSV，成功走顶部提示，内容与界面一致
  _Requirements: 4.2, 4.3_
  落地：`summarizeDecision()` 同时产出 `orderLine`（`510300 沪深300ETF 买入 1,200股 @3.851`）与 `csv`（表头 + 一行）；参考价 = `referenceOrderPrice()`（卖出 收盘×(1+每涨)、买入/建底仓 收盘×(1−每跌)、建底仓用决策基准价，缺价显示「—」）；「复制委托」「复制为 CSV」两个按钮 + 行内复制图标，成功走 `showTopToast`；收益/估值数字与表格同源。

## Wave 3：说得一致（需求 5、6、7、8）

- [x] 3.1 反馈收口：决策台导出、建议版本导出等 `SnackBar` 全部替换为 `showTopToast`，同一次操作不出现两处提示
  _Requirements: 5.1, 5.2_
  落地：决策台导出（4 处）、建议版本导出（3 处）、复盘导出（2 处）、回测「打开记录失败」全部换成 `showTopToast`；成功提示不再贴长路径（文件已在资源管理器中定位），`grep SnackBar(` 在 `app/lib` 已为 0。
- [x] 3.2 时间与数字格式统一：`format.dart` 增加 `fmtLocalTime`（本地时间，去 `(UTC)`）/ `fmtPct` / `fmtQty` / `fmtPrice`，决策台 / 简报 / 复盘 / 导出四处同格式
  _Requirements: 6.1, 6.2, 6.3_
  落地：新增 `fmtLocalTime`（ISO→本地 `yyyy-MM-dd HH:mm`，空/非法降级不抛）与 `fmtPrice`（3 位小数 + 千分位）；三处 `(UTC)` 列头（数据管理水位表 / 导入批次、建议版本生成时间）改为本地时间显示；`app/test/format_terms_test.dart` 锁死格式与降级行为。
- [x] 3.3 复盘看板重构信息架构：5 个 Tab 改人话名 + 每页一句「这页回答什么」+ 默认「全部标的」也有主图 + 首次进入一次性引导（可关闭且不重复）
  _Requirements: 7.1, 7.2, 7.3_
  落地：Tab 改名「赚了多少 / 贵不贵 / 卖出赚了多少 / 钱用得高效吗 / 计算过程」（无一 `?`，导出 sheet 名合法）；TabBar 下常驻一句 `_tabIntro[_tabIndex]`；第一页「赚了多少」在全部标的时即有持仓成本/市值/浮盈双轴主图；首进入一次性引导条（写入 `app_meta.review_intro_seen`，关掉不再出现）。
- [x] 3.4 体检卡「一键修复」：按 补日历 → 同步并计算 → 重新计算 的固定顺序串行，每步重检、阻断即停并说明原因
  _Requirements: 8.1_
  落地：`HealthReport.repairSteps` + `repairOrder` 常量（顺序与枚举声明解耦）；体检卡「一键修复（N 项）」→ 确认弹窗写明步骤、影响面与「出错即停」，逐 step 前重检、后复检，出现 `hasError` 立即停止并提示；数据管理页提供可 await 的 `_applyHealthFix`。
- [x] 3.5 体检卡每项补「影响面」一行（这项没解决会导致哪些结论缺失），文案由现有判定字段派生，不改判定逻辑
  _Requirements: 8.2_
  落地：`_impact(HealthItem)` 按 6 个 key 派生「影响面：…」（如行情缺失 → 决策台显示「尚未更新」；估值过期 → 影响加仓力度与建底仓判断），判定逻辑与阈值未动。

## Wave 4：验证与收尾（需求 10）

- [x] 4.1 测试补齐：术语/InfoTip 渲染、参数 patch 语义、结论卡 4 条规则、复制内容、格式函数、体检一键修复顺序
  _Requirements: 10.1, 10.2, 10.3, 10.6_
  落地：新增 `app/test/decision_summary_test.dart`（4 条规则 + CSV/委托文本 + 缺价显示「—」）、`app/test/format_terms_test.dart`（`fmtLocalTime`/`fmtPrice`/术语表完整性）、`app/test/params_patch_test.dart`（3 条）；`packages/data/test/health_queries_test.dart` 增「一键修复步骤顺序」；`app/test/review_page_test.dart`、`widget_test.dart` 同步新文案。结果：`app` 35 passed、`data` 91 passed / 7 skipped。
- [x] 4.2 回归与文案审计：`flutter analyze` 0 issue、`app`/`data` 测试全绿、grep `(UTC)` / `CKBL` / `价低于成本 ×` / `SnackBar(` 只剩允许位置
  _Requirements: 10.4, 10.7_
  落地：`flutter analyze`（app）0 issue、`dart analyze lib`（data）0 issue；审计结果：`(UTC)` 0 处、`CKBL` 0 处、`价低于成本 ×` 0 处、`SnackBar(` 0 处；额外清掉用户可见的 `L4–L6` 两处（保存指数关联的忙碌文案、体检「计算层状态/只到…」改为「计算结果状态 / 只更新到…」）。
- [x] 4.3 Release 重建 + 本机沙箱外实跑 + 重打安装包；同步 `CHANGELOG.md`、`README.md`、`docs/07`
  _Requirements: 10.7_
  落地：`flutter build windows --release` 通过（`data/app.so` 2026-12-27 09:18）；计划任务沙箱外实跑 `Responding=True`、窗口句柄 7867780、5 秒出窗；`dist\GridTrade-Setup-0.1.0.exe` 13,356,420 B（2026-12-27 09:22）；CHANGELOG / README / docs/07 / docs/README 已同步。
