# 交接报告 · v0.9.2 分类与目标 — Wave 1（任务 1.1–1.5）

- 日期：2027-01-02（定时自动开发 · kiro-ea37f2 · 每小时）
- 范围：`.kiro/specs/v0.9.2-classification-targets` Wave 1（数据层：分类模型、服务、聚合/偏离纯函数、组合查询集成、健康度集成）
- 结论：**通过**（5/12 任务完成；QA 验收通过、安全闸门通过）

## 1. 任务与改动

| 任务 | 结论 | 改动文件 |
| --- | --- | --- |
| 1.1 模型 / JSON / 校验 / 纯函数 | ✅ 已勾选 | `packages/data/lib/src/portfolio/taxonomy.dart`（新） |
| 1.2 `TaxonomyService` | ✅ 已勾选 | 同上；`packages/data/lib/data.dart` 导出 |
| 1.3 聚合与偏离纯函数 | ✅ 已勾选 | 同上（`buildTagAllocations` / `classifyTargetDeviation` / `worstTargetLevel`） |
| 1.4 `PortfolioQueries` 集成 | ✅ 已勾选 | `packages/data/lib/src/portfolio/portfolio_queries.dart` |
| 1.5 健康度集成 | ✅ 已勾选 | 同上（`_health` 追加 `targets` 项 + 建议） |
| 测试 | — | `packages/data/test/taxonomy_test.dart`（新，42 条）、`packages/data/test/portfolio_queries_test.dart`（追加 8 条） |
| 兼容 | — | `app/lib/src/pages/portfolio_page.dart` 加 1 行 `case PortfolioTarget.taxonomy: break;`（穷举 switch 占位，Wave 2.5 改为打开弹窗） |
| 裁决台账 | — | `docs/handoff/DECISIONS.md` 新增 D-09 |

### 数据模型（`app_meta['portfolio.taxonomy']`，version 1）
- `TaxonomySettings`：`version` / `tolerancePp`（默认 5.0，合法 0.5–50）/ `tags` / `assignments`（code 大写 → tagId）。
- `TaxonomyTag`：`id`（`tag-` + FNV-1a 前 8 位，稳定）、`name`（1–20 字、不区分大小写唯一）、`targetPct?`、`tolerancePp?`。
- `validate()` 中文错误列表：空名 / 超 20 字 / 重名 / id 非法或重复 / 目标越界 / 目标合计 > 100.01 / 容差越界 / 默认容差越界。
- `sanitized()` 丢弃指向未知标签的归属并返回丢弃数；读取不写回、不覆盖原值。
- 分档：`|Δ| ≤ 容差` 良好；`≤ 2×` 留意；`>` 预警；目标 > 0 且实际 0 → 预警（「当前无持仓」）；未设目标 → missing（不参与健康项）。
- 文案只陈述事实：`超配 +x.x 个百分点` / `低配 −x.x 个百分点` / `当前无持仓` / `未设目标`，不含买卖指令。

### 服务
- `TaxonomyService(db)`：`load / save / saveWithReport / assignMany / deleteTag / removeOrphanAssignments / suggestFromIndex / clear / loadError`。
- 保存 = `normalized()` → `sanitized()` → `validate()` → 单条 `INSERT … ON CONFLICT DO UPDATE`；校验失败抛中文 `ArgumentError` 且不写库；`assignMany` / `removeOrphanAssignments` / `deleteTag` 用 `db.transaction`。
- `suggestFromIndex()`：只读当前持仓的 `index_name`（与组合页同口径：最新持仓日、`holding_qty > 0`），同名标签复用、已有归属不覆盖、不写库。

### 查询与健康度
- `HoldingRow` 新增可选 `tagId / tagName`（仅命中有效标签时非 null）；权重重建循环已同步带字段。
- `PortfolioAllocation` 新增 `tags / hasTaxonomy / targetTotalPct`（带默认值，`_emptyAllocation` 的 const 构造与既有测试不受影响）。
- `PortfolioTarget` 新增 `taxonomy`；`_PortfolioBase` 新增 `taxonomy`；`_loadBase(withTaxonomy: true)` 默认加载，`snapshot()` 显式 `withTaxonomy: false` 保持轻量。
- `_health`：仅当 `hasTargets && holdings.isNotEmpty && 有目标标签` 时追加第 10 项 `targets`（key `targets`、title `目标偏离`、level 取最差、detail 每有目标标签一行、target `PortfolioTarget.taxonomy`），并在预警 / 留意时于建议末尾追加「查看目标偏离（X 超配 +n 个百分点 / Y 低配 −n 个百分点）」；无目标 / 空仓不加。
- 无 taxonomy 时：`hasTaxonomy=false`、`tags=[]`、健康度仍 9 项、`tagId/tagName` 全 null，既有断言不变。

## 2. 验证

- `packages/data`: `dart analyze lib test` → No issues found!；`dart test test/taxonomy_test.dart test/portfolio_queries_test.dart` → **+71 passed**（42 + 29，其中 8 条为本轮追加）；`dart test` 全量 → **318 passed / 3 skipped**。
- `app`: `flutter analyze` → 0 issues；`flutter test` → **192 passed**（含暗色与导航测试，未受 1 行占位影响）。
- `schemaVersion` 与 `pubspec*` 未改；`tables.dart` 未改；无新增依赖。
- QA 追溯矩阵：需求 1.1–1.4、2.1–2.5、3.1、3.4、3.5、5.1–5.3 均有用例覆盖；无 P0 / P1；1 条 P2（D-1）已由架构师裁决为「未分类项恒列」并按裁决修复。
- D-1 修复后复跑：`dart analyze lib test` 0 issue；`dart test test/taxonomy_test.dart test/portfolio_queries_test.dart` → **72 passed**（taxonomy 43 + queries 29；新增「全部持仓已归类：未分类项恒列」断言与全归类场景断言）。

## 3. 安全审计闸门

| 闸门 | 结论 | 说明 |
| --- | --- | --- |
| 设计时（架构师） | **通过** | 本地 `app_meta` 单一 JSON；无密钥、无网络、无鉴权面；写库全参数化；坏 JSON 回落不覆盖；性能 <10ms（一次点查 + 内存聚合） |
| 开发中（工程师自审） | **通过** | 无硬编码密钥 / 令牌；日志不输出金额与分类明细；测试只用合成代码与金额 |
| 测试时（QA） | **通过** | 密钥模式 grep 无命中、无 http/dio/Uri/Socket、无新增依赖、SQL 全 `?` 参数化、无指令性文案、无本机路径 / 机器名 |

## 4. 项目全景与里程碑态势（一行）

当前位置：`v0.9.2-classification-targets` **5/12**（Wave 1 完成）；剩余：Wave 2 界面 5 项（2.1–2.5）+ Wave 3 回归与文档 2 项（3.1–3.2）；下一里程碑：`v0.9.2` 全部完成（无平台上线目标，自用）；下一步：`v0.9.2` 任务 **2.1**（`AppController.loadTaxonomy / saveTaxonomy`）。

## 5. 待办 / 需用户决策

- D-09（已按建议执行，待用户复核）：① Wave 1 碰 app 一行（枚举占位）；② 目标偏离建议追加到末尾、不截断。
- D-1（P2，已关闭）：架构师裁决「未分类项恒列」（需求 2.4「总是列出」）→ 已改 `buildTagAllocations`（`hasTaxonomy && holdings 非空` 时恒含 `__unclassified__` 项，全归类时 count 0 / weight 0 / level missing、排末尾、不参与偏离与建议）+ 2 条断言；QA 回归中。
- Wave 2 契约（架构师）：`hasTaxonomy` 表示「配置了标签」，`tags` 表示「有可展示聚合」——空仓时 `hasTaxonomy=true && tags.isEmpty` 合法；2.3 环形图「按赛道」段显示条件取 `hasTaxonomy && tags.isNotEmpty`（「未分类 100%」空态只针对有持仓且全未归类）；2.4 持仓表「赛道」列与筛选取 `hasTaxonomy`；环形图切片按 `marketValue > 0` 过滤去 0 值图例噪音；持仓表「未分类」筛选项恒列出。
- 另：`v0.10-cash-position` 仍剩 3.2 文档与台账收尾（8/9）。
- 文档同步（`docs/07`、`docs/12`、`docs/decision-log.md` DEC-030、`README`、`CHANGELOG`、`AGENTS`）属 3.2，本轮未动（Wave 1 范围内不含）。

## 6. 回 Kiro 继续

- 项目路径：`D:/软件开发/智能量化网格交易`
- 下一步：`.kiro/specs/v0.9.2-classification-targets/tasks.md` → 任务 **2.1**
- 本报告：`docs/handoff/2027-01-02-classification-targets-w1.md`

---

## 自动执行记录 2027-01-02 21:52（工作包 2/2）

- 任务：v0.9.2 **2.1** `AppController` 增 `loadTaxonomy()` 与 `saveTaxonomy(TaxonomySettings)`（Wave 2，主任务）。
- 改动文件：
  - `app/lib/src/app_controller.dart`：`saveCashSettings` 后新增 `TaxonomyService get _taxonomy`、`loadTaxonomy()`、`saveTaxonomy(settings)`（`save` 成功 → `revision++` → `notifyListeners()` → 返回 `'已保存 ${tags.length} 个标签、${assignments.length} 只已归类'`；校验失败原样上抛 `ArgumentError`，不写库、不改状态；不调用 `_run/_runJob`，不触发同步/计算/备份）。
  - `app/test/taxonomy_controller_test.dart`（新，7 条）：未配置空设置、保存成功写 `app_meta`/revision/notify/文案、连续两次各 +1 且 jobs 恒空、三条校验失败路径保原配置、悬空归属清理后 M 只计有效归属、坏 JSON 回落不覆盖、空标签文案。
- 签名说明：design §4.1 写 `Future<void>`，实现为 `Future<String>`（与既有 `saveCashSettings` 同构、由弹窗宿主 `showTopToast` 展示），已由架构师 arch-w2 蓝图裁决并按既有先例落地；design §4.1 同步建议改 `Future<String>`，属文档滞后、需用户授权的文档同步，本轮未改（记入待办）。
- 验证：`app` `flutter test test/taxonomy_controller_test.dart` → **7 passed**；`flutter analyze` → **0 issues**；`flutter test` 全量 → **199 passed**（192 + 7）；`packages/data` 未改。
- 安全闸门（测试时，QA 复核）：**通过**——内存库 `AppDatabase.memory()`、夹具仅公开代码与合成金额、无密钥/本机路径/真实数据、无新增依赖、无 schema 改动、未触发任何 job 钩子。
- QA 复核：**PASS，可勾选**（无新缺陷 P0/P1/P2）。
- 态势：`v0.9.2-classification-targets` **6/12**（Wave 1 1.1–1.5 + Wave 2 2.1 已完成）；下一步 **2.2** `app/lib/src/widgets/taxonomy_dialog.dart`（`TaxonomyDialog`：标签表、从指数生成候选、持仓归类表、目标合计/余量、实时校验、`Key('taxonomy-save')`），依赖 2.1 已就绪。
- 待办：D-09 待用户复核；design §4.1 签名行同步（`Future<String>`）待用户授权；`v0.10-cash-position` 仍剩 3.2 文档收尾；3.2 文档与台账收尾。
