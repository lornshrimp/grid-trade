# v0.10 现金与仓位比例（cash-position）— 需求（requirements）

> 定位：在组合页上补一个**自用**的「现金余额手工快照 + 含现金总资产 / 仓位比例」，回答「我现在几成仓、手里还有多少现金」，不改任何计算口径。状态：**已立项，待实施（三件套齐备，任务 0/9）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit`（14/14）、`v1.0-ux-craft`（33/33）。本 spec **不改表结构**（现金快照存 `app_meta['portfolio.cash']` JSON，不占 Drift schemaVersion，与 `v1.1-valuation-autolink` 的 3→4 迁移互不冲突）、不读 `家庭资产数据.xlsx`、不新增依赖。
> 定位依据：自用为最高准则（`.kiro/steering/product.md`）；`docs/12` 第 4.2 节把「现金 / 场外总资产（仓位比例）」列为 P2 待确认——本 spec 采用最小可行默认：**只手工录入现金/货币类余额快照，只用于仓位比例，不参与收益、回测、决策与健康分项**，记入 `docs/decision-log.md`。
> 脱敏约束：本文与同目录文档中的金额、名称、代码均为合成示例，不含真实流水、持仓金额、账号、姓名或本机绝对路径。

## 背景与问题

1. **组合页目前只有「场内持仓」口径**：`PortfolioSnapshot` 只统计 `fact_position_daily` 的持仓市值/成本/浮盈；页顶常驻提示「未纳入现金与场外资产」，因此答不出「现在几成仓」。
2. **现金数据没有来源**：应用只维护场内交易流水，不接银行/券商资金账户，也不应为了一个比例去读只读目录里约定「不相关表不管」的家庭资产 Excel；最可靠、成本最低的来源是**用户自己不定期录入一次余额快照**（活期、货币基金/理财、现金、其他）。
3. **口径边界必须先钉死**：现金快照不是现金流水账，不能拿来算收益率、TWR、归因，也不能混进健康度告警；一旦让现金进入收益分母，会在没有现金流明细时产生不可解释的假数。因此本 spec 只做「静态快照 → 仓位比例」，其余口径一律不动。
4. **基线不打扰**：未录入现金时，组合页首屏、口径条、四张主数字卡、健康度计数与所有既有测试必须与现状一致。

## 需求 1：现金余额手工快照（本地存储）

**用户故事**：我想不定期花半分钟把活期、理财/货币基金、手头现金这些余额记在软件里，带一个「截至哪天」，下次打开还能看到上次填的值和日期，不用再维护一张 Excel。

**验收标准**

1.1 数据层提供 `CashSettings`（`version`、`asOf`、`items`、`note?`、`updatedAt?`）与 `CashItem`（`id`、`label`、`kind`、`amount`、`note?`）模型：`kind` 取值 `bank`（银行存款/活期）、`moneyFund`（货币基金/理财）、`cash`（现金）、`other`（其他）；`amount` 为 ≥0 的有限数（万元以下到亿元以内均支持）；JSON 读写往返相等，保存在 `app_meta['portfolio.cash']`，`version` 当前为 1。

1.2 校验可独立调用并返回中文错误列表：`asOf` 必须是合法的 `YYYY-MM-DD` 日期且不得晚于当前本地日期（允许今天；测试通过注入时钟固定「今天」）；每条 `label` 去空白后 1–24 字且同一快照内不重名（不区分大小写）；`kind` 必须在枚举内；`amount` 非有限、负数或 >1e12 报错；明细条数 ≤50；`note` ≤120 字；全部合法返回空列表。

1.3 读写边界：`app_meta` 缺失、空串或损坏 JSON 时读取返回空设置（`items=[]`）且**不自动覆盖原值**；保存校验失败抛中文错误且不写库；把明细全部删空后保存等同于清空（删除 `portfolio.cash` 键）；提供显式 `clear()`；`totalAmount` 为所有 `items.amount` 之和；`isStale(latestPositionDate)` 在 `asOf` 早于最新持仓日时为 true（仅提示，不阻断计算与展示）。

1.4 不新增 Drift 表/列，不改 `schemaVersion`；数据随 SQLCipher 加密库与 `.gtbackup` 加密备份/恢复自然携带，无需额外导出导入逻辑；与 `v1.1-valuation-autolink` 的 schema 迁移先后执行均不冲突。

## 需求 2：含现金总资产与仓位比例口径

**用户故事**：录完现金后，我想在组合页一眼看到「含现金总资产」和「当前几成仓」，并且清楚这些数字只来自我的手填快照、口径是透明的。

**验收标准**

2.1 `PortfolioSnapshot` 新增可选字段：`cashBalance`（`double?`，未配置现金为 `null`）、`totalAssets`（`double?`）、`positionRatio`（`double?`，0–1）、`cashRatio`（`double?`，0–1）、`cashAsOf`（`String?`）；新增只读 `hasCash => cashBalance != null`。未配置现金时这些字段为 `null`/`false`，既有字段（`marketValue`、`investCost`、`todayPnl` 等）值与含义**完全不变**。

2.2 配置现金后：`totalAssets = marketValue + cashBalance`（误差 ≤0.01 元）；`positionRatio = marketValue ÷ totalAssets`、`cashRatio = cashBalance ÷ totalAssets`（总资产为 0 时二者为 null；两者之和为 1±1e-6）；`marketValue` 仍是「持仓总市值（场内）」，绝不把现金并进 `marketValue`，`investCost`、`todayPnl`、浮盈、收益率、累计收益、TWR、健康度 9/10 项、决策与回测均不使用现金快照。

2.3 口径声明：未配置现金时沿用现有文案「未纳入现金与场外资产，以下均为『场内持仓』口径」；配置现金后表述改为「场内持仓 + 手工录入现金（截至 {cashAsOf}，合计 ¥{cashBalance}）；未含其他场外资产；现金只用于计算仓位比例，不参与收益与决策」。绝不把 `totalAssets` 称为「家庭总资产」，也不显示「仓位」以外的现金收益类指标。

## 需求 3：组合页呈现与录入口

**用户故事**：入口别藏太深，我在组合页就能填/改/清现金，填完立刻看到总资产和仓位比例；没填时页面和以前一样。

**验收标准**

3.1 未配置现金时：组合页首屏的**信息项**（口径条、结论句、四张主数字卡、更多指标展开区、资产分布、走势、健康度、持仓明细）与现状一致，不出现「含现金总资产」「仓位比例」卡片；**版式与配色按 `v1.2-visual-system` 设计系统**（信息项一致，非逐像素一致，DEC-041）。口径条旁提供一个不抢眼的入口按钮「录入现金与仓位」（`Key('cash-edit')`），点击打开 `CashDialog`。

3.2 配置现金后：顶部口径条替换为 2.3 的含现金文案；「更多指标 ▾」展开区新增两张数字卡——「含现金总资产」（副标题「场内 ¥X + 手工现金 ¥Y（截至 Z）」）与「仓位比例」（值为 `xx.x%`，副标题「持仓 xx.x% · 现金 yy.y%」）；数字与 `PortfolioSnapshot` 完全一致；`PortfolioSnapshotBar`（决策台/简报顶部）布局与内容不变（不新增字段）。

3.3 当 `cashAsOf` 早于最新持仓日（`isStale` 为真）时，口径条或卡片副标题显示「现金数据截至 {cashAsOf}，早于持仓日 {latestPositionDate}」的提示（黄色/警示图标但不阻断），并仍按当前快照计算；用户更新日期或余额保存后提示消失。

3.4 新增 `CashDialog`（`Key('cash-dialog')`）：顶部「数据截至」日期输入（`Key('cash-asof')`，格式 `YYYY-MM-DD`，默认今天）；明细表每行 = 名称、类型下拉（4 个 `kind` 中文标签）、金额输入、备注（可选）、删除；「加一条」（`Key('cash-add-item')`）；底部实时显示「现金合计 ¥X」与错误列表；「清空现金设置」（`Key('cash-clear')`，二次确认后关闭并清空）；取消、保存（`Key('cash-save')`，有错误时禁用）。保存调用 `AppController.saveCashSettings(settings)`：成功写 `app_meta`、`revision++`、`notifyListeners()`、顶部 toast 显示「已保存现金余额 ¥X（截至 asOf）」或「已清除现金设置」；失败保留弹窗与输入并显示中文错误；取消不写入任何改动；保存不触发同步、计算或备份。

3.5 弹窗与页面在 1440×900 与 800×600 下不出现溢出/重叠；所有 `TextField` / `DropdownButton` 有界宽；无现金及有现金两种状态都有对应 widget 测试覆盖；清空后页面立即回到 3.1 的无现金基线。

## 需求 4：回归、持久化与文档

**用户故事**：这只是加了一层查看口径，不要影响账本、决策、回测与既有测试；坏数据不能把组合页搞崩。

**验收标准**

4.1 不改 Drift 表结构（`schemaVersion` 保持当前值）、不新增依赖、不改账本 L2–L6 / 指标 / 阈值 / 决策 / 回测 / TWR / 组合健康项口径；`PortfolioQueries.snapshot()` 轻量路径也能返回现金字段（只多读一次 `app_meta`），`PortfolioQueries.load()` 的既有字段与结构兼容。

4.2 现金 JSON 损坏、字段类型错误或旧版本缺省时，`load()` 回落空设置且组合页正常加载（不显示现金卡、不崩溃、不覆盖原值）；保存非法数据不写库；备份/恢复后现金快照保持一致（随 `app_meta` 往返）。

4.3 测试覆盖：`packages/data` 新增 `cash_test.dart`（JSON 往返/缺省/损坏、校验全部错误与边界、合计、`isStale`、clear、注入时钟的 asOf 未来日期）；`portfolio_queries_test.dart` 追加无现金/有现金/零总资产/过期提示字段断言；`app` 新增 `cash_dialog_test.dart` 并更新组合页测试；`data` 与 `app` 的 `analyze` 0 issue、测试全绿；记录测试计数到文档。

4.4 文档收尾：`docs/07-M4桌面界面说明.md` 新增本节说明（口径、界面、验证），`docs/12` 第 4.2 / 7 / 8 节更新状态，`docs/decision-log.md` 登记本 spec 的默认决定，`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；文档与测试夹具只用合成金额/名称，不出现真实账户、余额、本机路径或机器名。

## 非目标（Out of Scope）

- 不做现金收支流水账、不自动扣减/回写现金余额（买入/卖出/分红不会自动改现金快照）。
- 不读 `家庭资产数据.xlsx` 的「家庭资产」表、不接银行/券商资金接口、不做多币种与汇率。
- 不把现金计入 TWR、收益率、浮动盈亏、累计收益、收益归因或健康度评分；不因现金改变任何决策、阈值或回测结果。
- 不做现金目标比例/再平衡建议（属可能的后续项）；不改表结构、不新增依赖。
