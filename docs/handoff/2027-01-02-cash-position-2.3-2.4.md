# 交接报告：v0.10-cash-position 任务 2.3 + 2.4（组合页集成 + widget 测试）

> 定位 / 状态 / 日期：自动开发工作包交付记录 · **已完成（任务 2.3、2.4 勾选，spec 7/9）** · 2027-01-02。
> 执行方式：Kiro 定时开发 · 盘后网格 · 每小时（无人值守，W1 最小必要角色：规格核对 → 实现 → 独立测试验证 → PM 勾选）。
> 脱敏：本文与测试夹具只含合成名称 / 金额，不含真实账户、余额、本机路径或机器名。

## 1. 本轮工作包（第二个工作包；前一个为 2.2，见 `2027-01-02-cash-position-2.2.md`）

| 项 | 内容 |
| --- | --- |
| Spec | `.kiro/specs/v0.10-cash-position`（现金与仓位比例） |
| 任务 | **2.3** `PortfolioPage` 集成；**2.4** 更新 / 补充 widget 测试（同一 spec、Wave 2、彼此紧邻且 2.4 验证 2.3，打包为一个工作包） |
| 需求锚点 | AC 2.2 / 2.3 / 3.1 / 3.2 / 3.3 / 3.5 |
| 粒度 | 打包 2 个小任务（分别验收、分别勾选） |
| 结论 | **都勾选**（验收通过） |

### 1.1 改动文件

| 文件 | 改动 |
| --- | --- |
| `app/lib/src/widgets/portfolio_headline.dart` | 新增 `portfolioCaliberSuffix(PortfolioSnapshot)`：未配置现金返回原文案「未纳入现金与场外资产」；配置现金返回「场内持仓 + 手工录入现金（截至 X，合计 ¥Y）；未含其他场外资产；现金只用于计算仓位比例，不参与收益与决策」，并在 `cashAsOf` 早于持仓日时追加「现金数据截至 X，早于持仓日 Y（仅提示，仍按当前快照计算）」。`PortfolioHeadline` 增可选 `trailing`（为空时布局与旧版一致）；口径行改用该函数，含现金时最多 3 行。四张主数字卡、`PortfolioSnapshotBar` 不变。 |
| `app/lib/src/pages/portfolio_page.dart` | ① 结论条 `trailing` 加 `TextButton.icon(Key('cash-edit'))`，标签随 `snapshot.hasCash` 切换「录入现金与仓位 / 编辑现金与仓位」，点击 `_openCashDialog()`（`showCashDialog` 返回文案后 `showTopToast`，见 2.2 报告 §1.2）；② `_moreKpiWrap` 在 `s.hasCash` 时追加两张卡：`Key('cash-kpi-total-assets')`「含现金总资产」值 `fmtMoney(totalAssets)`、副标题「场内 ¥X + 手工现金 ¥Y（截至 Z）」，`Key('cash-kpi-position-ratio')`「仓位比例」值 `fmtPct(positionRatio, digits: 1)`、副标题「持仓 xx.x% · 现金 yy.y%」；过期时副标题追加「· 现金数据截至 X，早于持仓日 Y」；③ `_KpiCard` / `card()` 支持 `key`，副标题 `maxLines` 2→3；④ 新增 `_cashStale()`。四张主数字卡不变。 |
| `app/test/cash_portfolio_test.dart`（新） | 4 条 widget 测试：① 未配置现金基线（无两张卡、口径原文、入口「录入现金与仓位」、四主卡与健康计数不变；点 `cash-edit` 打开弹窗、取消关闭）；② 录入 33,000 保存全流程（口径换含现金文案且不出现「家庭总资产」、两张卡数字 100,000.00 / 67.0% / 持仓 67.0% · 现金 33.0%、入口切换「编辑现金与仓位」、持仓总市值仍 67,000、清空后回基线 + toast）；③ 过期提示（2026-12-20 早于持仓日 2026-12-25 → 口径行与两张卡副标题均提示；改回 2026-12-25 保存后消失）；④ 800×600 窄窗有现金状态不溢出、可展开更多指标并打开弹窗。 |
| `.kiro/specs/v0.10-cash-position/tasks.md` | 勾选 2.3、2.4；状态行「进行中（7/9）」 |

### 1.2 关键实现说明（与 design.md §4.3 的对照与偏差）

- **入口位置**：design 写「口径条（`_caliberLine` 或现有 Alert/Container）右侧」；现有口径行在 `PortfolioHeadline` 内，因此入口做成 `PortfolioHeadline.trailing` 挂在口径条右侧（仍在结论条块内），不改结论条其余布局。
- **过期提示的颜色**：design 写「黄色 / 警示图标但不阻断」；实现对口径行文字与卡片副标题追加纯文本提示，未新增图标或单独色值（遵循 v1.2 颜色 token 纪律、不动既有结论条结构）。若需醒目色块可在 3.2 文档收尾时由用户决定是否追加。
- 含现金时卡片副标题 `maxLines` 由 2 放宽到 3，避免过期提示被截断；卡片宽度（210）与既有 4 卡一致。
- 未改 `PortfolioSnapshotBar`、未改 `PortfolioSnapshot` / 数据层、未改 Drift / 依赖。

### 1.3 追溯矩阵

| 需求 | 用例（`app/test/cash_portfolio_test.dart`，除注明外） | 类型 | 结果 |
| --- | --- | --- | --- |
| AC 2.3 未配置现金沿用原文案 | ① | Widget | 通过 |
| AC 2.3 配置现金改含现金文案、不称「家庭总资产」 | ② | Widget | 通过 |
| AC 3.1 未配置现金时页面信息项一致、无两张卡、`cash-edit` 可打开弹窗 | ① | Widget | 通过 |
| AC 3.2 两张卡数值与 `PortfolioSnapshot` 一致、入口文案切换 | ② | Widget | 通过 |
| AC 3.3 过期提示出现 / 消失 | ③（及 2.2 报告中的 ②） | Widget | 通过 |
| AC 3.5 清空后回基线 | ②（及 `cash_dialog_test` ③） | Widget | 通过 |
| AC 3.5 1440×900 与 800×600 不溢出 | ② / ③ / ④ | Widget | 通过 |
| AC 3.1 既有组合页断言不变 | `portfolio_page_test` / `portfolio_headline_test` / `first_screen_test` | Widget | 通过 |

### 1.4 验证命令与结果（2027-01-02，经 `subst X:` 盘符映射运行）

- `flutter analyze lib/src/pages/portfolio_page.dart lib/src/widgets/portfolio_headline.dart test/cash_portfolio_test.dart` → **No issues found**。
- `flutter test test/cash_portfolio_test.dart` → **4 passed**；`test/portfolio_page_test.dart test/portfolio_headline_test.dart test/first_screen_test.dart` → **16 passed**（一起跑共 20 passed）。
- 全量 `flutter analyze` → **No issues found**；全量 `flutter test`（app）→ **175 passed**（171 + 新增 4）。
- 本轮未改 `packages/data` / Drift / `pubspec*`；未跑 Windows 构建。

### 1.5 安全审计四道闸门结论（本轮涉及：闸门二 · 开发中）

| 闸门 | 结论 | 依据 |
| --- | --- | --- |
| 一 · 设计时 | 已通过（规格阶段既有结论） | 仅本地 `app_meta`，无网络、无密钥 |
| 二 · 开发中 | **通过（自审）** | 无硬编码密钥、无日志输出；金额 / 名称合成；文案只含快照数值与日期 |
| 三 · 测试时 | 未独立执行 | 非安全类需求 |
| 四 · 发布前 | 未涉及 | 无构建产物 |

### 1.6 项目全景一行摘要

当前位置：`v0.10-cash-position` 7/9（Wave 1 完成 + Wave 2 全部完成）｜剩余：3.1 全量回归（data + app + 备份往返）、3.2 文档与台账收尾｜下一里程碑：v0.10 四 spec 实施｜下一步：3.1 全量回归与 `.gtbackup` 往返校验，随后 3.2 文档收尾。

### 1.7 需用户决策与待办

- 无新增需用户决策事项（过期提示是否需要醒目色块属可选优化，可在 3.2 一并记录）。
- 下一轮建议：3.1（`packages/data` `dart analyze lib test` + `dart test`、`flutter analyze` + `flutter test` 全量、确认 `schemaVersion` / Drift 表 / `pubspec*` 未改、`.gtbackup` 备份 / 恢复后现金快照一致），再做 3.2 文档与台账收尾。
