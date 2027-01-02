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

---

## 自动执行记录 2027-01-02 22:05（工作包 3/3）

- 任务：v0.9.2 **2.2** 新增 `TaxonomyDialog`（赛道与目标弹窗）（Wave 2，主任务）。
- 改动文件：
  - `app/lib/src/widgets/taxonomy_dialog.dart`（新）：`showTaxonomyDialog(context, controller, {List<HoldingRow>? holdings}) → Future<String?>`（返回 toast 文案，宿主 `showTopToast`，同 `showCashDialog`）；`TaxonomyDialog`（`Key('taxonomy-dialog')`）：
    - 标签表：名称 / 目标%（留空=未设）/ 容差 pp（留空=用默认 `_loaded.tolerancePp`，占位「默认 5.0」）/ 实际% / 删除（`taxonomy-tag-delete-$i`）；「新增标签」`taxonomy-add-tag`；重命名 id 不变；新行保存时按 `taxonomySlugify` 生成 id 并去重。
    - 「从已绑定指数生成候选」`taxonomy-suggest`：纯函数 `suggestTaxonomyFromIndexes` 只合并进草稿（新增标签行 + 只补空归属），提示条 `taxonomy-suggest-note`，**不写库**直到保存。
    - 持仓归类表：搜索 `taxonomy-search`（代码/名称）；每行勾选 `taxonomy-pick-$code` + 下拉 `taxonomy-assign-$code`（未分类 + 各标签）；批量 `taxonomy-bulk-tag` + `taxonomy-bulk-apply`（有勾选→只改勾选行；无勾选→改当前筛选出的全部可见行）。
    - 底部 `taxonomy-total`：「目标合计 X% · 余量 Y%」，合计 > 100.01 时「目标合计 X% · 超出 Z 个百分点」且 `cs.error`、保存禁用；`taxonomy-save` / `taxonomy-cancel`；全局错误框 `taxonomy-errors`（保存错误 + 未归属到行的错误）；行内错误 `taxonomy-tag-error-$i`（按 `validate()` 文案前缀归属；未编辑的新空名不亮红但保存禁用）。单一校验事实源 = `TaxonomySettings.validate()`。
    - 保存：`controller.saveTaxonomy(draft)` → 成功 `pop(msg)`；`ArgumentError` 行内显示并保留输入；取消/关闭不写库；`_saving` 防重入。
  - `app/test/taxonomy_dialog_test.dart`（新，11 条）：空配置首开 + 新增保存写库/toast/不触发任务；重命名不改 id + 目标 120/abc/-5 报错禁保存 + 合计 60+50 超限错误色禁保存、60+40 恢复；重名与空名；容差 0 报错与清空保存为 null；归类与搜索 + 逐行下拉保存与设回未分类；批量两条作用域规则；候选只合并不落库且已有归属不被覆盖；取消不改库无 toast；保存失败保留弹窗与输入；无持仓文案；800×600 窄窗 `takeException()==null` 且保存按钮可点。
  - `docs/handoff/DECISIONS.md`：新增 D-10（候选按钮恒显示 vs 需求 1.4 措辞冲突，按 B 建议执行，待用户复核）。
- 设计偏差（不改需求/范围）：`showTaxonomyDialog` 用 `{holdings}` 而非 `view`；弹窗 `maxWidth 820 / maxHeight 0.9×屏高`、窄屏阈值 860（同 `cash_dialog`）；批量设为 = 勾选 + 下拉 + 「应用到选中 / 当前列表」；删除标签不加二次确认（草稿可取消还原）。
- 验证：`flutter analyze`（app 全量）→ **No issues found!**；`flutter test test/taxonomy_dialog_test.dart` → **11 passed**；`flutter test` 全量 → **210 passed**（199 + 11）；`packages/data` 未改（319 passed / 3 skipped 基线）。
- 安全闸门（测试时，QA 复核）：**通过**——仅新增 2 文件、未改既有文件；无 `SnackBar(`；无 SQL/网络/新依赖/schema 改动；密钥/绝对路径/机器名 grep 无命中；夹具 `AppDatabase.memory()` + 合成代码（600001/510001/510002）与名称。
- QA 复核：**PASS，可勾选 2.2**；1 条 P2 口径 D-3 → 已登记 D-10 按建议 B 执行；P3 观察（dialog 内对 holdings 排序兜底）暂未改，宿主 `holdings()` 已按市值降序。
- 态势：`v0.9.2-classification-targets` **7/12**（Wave 1 1.1–1.5 + Wave 2 2.1、2.2）；下一步 **2.3**（环形图「按赛道」维度 + `Key('taxonomy-edit')` 打开弹窗，依赖 2.2 已就绪）。
- 待办：D-09 / D-10 待用户复核；design §4.1 签名（`Future<String>`）与尺寸数值待 3.2 文档同步（需用户授权）；需求 1.4 措辞回写（D-10 选项 B）；`v0.10-cash-position` 剩 3.2；3.1/3.2。

---

## 自动执行记录 2027-01-02 22:24（工作包 4/4，软上限收尾）

- 任务：v0.9.2 **2.3 + 2.4 + 2.5**（同 spec 同波次 Wave 2 打包：环形图「按赛道」维度 + 持仓表赛道列/筛选 + 健康度 `targets` 建议动作）。
- 改动文件：
  - `app/lib/src/widgets/allocation_donut.dart`：`AllocationDimension.byTag('按赛道')`；`AllocationChart(tagSlices, showTagDimension)`；维度按钮列表 `dims` 仅在 `showTagDimension` 时含 `byTag`，`_dim` 失效回落 `byType`；`buildDonutSlices` 共用（≤8 + 其余）；中心与 Semantics 用 `dim.label`。
  - `app/lib/src/pages/portfolio_page.dart`：`_HoldingFilter.tag`（`''` 全部 / tagId / `kUnclassifiedTagId`）与 pnl/type/unlinked AND 叠加；`_kCols` 在 `type` 后加 `tag` 列（`hideable: true`）并加入 `kHideableHoldingColumns`（`ui.holdings_columns` 持久化，默认可见）；`filter-tag` 下拉（仅 `hasTaxonomy` 时出现：全部赛道 / 各非未分类标签 / 未分类）；`_tagSlices(a)`（`marketValue > 0` 过滤、key `tag:<id>`）与 `_isAllUnclassified(a)` → 全未归类空态 `tag-chart-empty`；`_onDonutSelect` 处理 `tag:` 前缀设置赛道筛选并滚动到持仓明细；资产分布 section `trailing` 常驻 `Key('taxonomy-edit')`「赛道与目标」按钮 → `_openTaxonomyDialog()`（`showTaxonomyDialog(..., holdings: _view?.holdings)` 返回文案后 `showTopToast`）；`PortfolioTarget.taxonomy → _openTaxonomyDialog()`；`case 'tag'` 单元格 `h.tagName ?? '未分类'`。
  - `app/lib/src/widgets/holding_detail_drawer.dart`：概览「涉及账户」后新增只读 `KeyedSubtree(key: Key('drawer-tag'))`「赛道」行。
  - `app/test/taxonomy_portfolio_test.dart`（新，7 条）：无标签基线（无 `donut-dim-byTag`/`filter-tag`/`col-toggle-tag`，`taxonomy-edit` 打开弹窗）；有标签（byTag 维度、`donut-legend-tag:tag-wide`、点图例筛选）；全未归类（`tag-chart-empty`、表头「赛道」、单元格「未分类」、叠加风格）；赛道列隐藏并持久化（`ui.holdings_columns` 含 `tag`）；健康度 `targets` 建议点开弹窗；抽屉 `drawer-tag` 只读；800×600 窄窗无溢出。
- 验证：`flutter analyze`（app 全量）→ **No issues found!**；`flutter test test/taxonomy_portfolio_test.dart` → **7 passed**；`flutter test` 全量 → **217 passed**（210 + 7）；`portfolio_page_test` / `allocation_donut_test` / `holding_drawer_test` / `holdings_table_test` 回归全过；`packages/data` 未改（319 passed / 3 skipped 基线）。
- 安全闸门（测试时，QA 复核）：**通过**——仅 3 个既有 lib 文件 + 1 新测试；无 `SnackBar(`；无 SQL/网络/新依赖/schema 改动；无标签时既有界面不出现任何新控件；夹具 `AppDatabase.memory()` + 合成代码（600001/510001/601001）与合成名称金额；`UiSettings` 内存读写；密钥/绝对路径/机器名 grep 无命中。
- QA 复核：**PASS，2.3 / 2.4 / 2.5 三者均可勾选**（无 P0/P1）。P3 观察（不阻断，建议并入 3.1 收尾）：a. `taxonomy_portfolio_test:226` 标题含「保存后弹窗关闭/toast/健康项即时刷新」但只断言到打开弹窗 + 取消不改库（建议补断言或改名）；b. 删除标签后 `_filter.tag` 残留指向已删 tagId（下拉显示「全部赛道」但表格 0 行），建议 `_load()` 后校验清理；c. 空仓 + 有标签时 `tag-chart-empty` 文案仍为「未分类占 100%」；d. `:183` `rows.length <= 3` 断言对「未分类 AND 盈利」无鉴别力；e. 需求 3.1「首屏与现状完全一致」——资产分布副标题在无标签时也改了，建议仅在有标签时改文案或确认可接受。
- 态势：`v0.9.2-classification-targets` **10/12**（Wave 1 1.1–1.5 + Wave 2 2.1–2.5 全部完成）；下一步 **3.1**（全量回归验证 + 吸收上述 P3），随后 **3.2**（文档与台账收尾）。
- 待办：D-09 / D-10 待用户复核；design §4.1 签名（`Future<String>`）与弹窗尺寸数值待 3.2 文档同步（需用户授权）；需求 1.4 措辞回写（D-10 选项 B）；上述 5 条 P3 并入 3.1；`v0.10-cash-position` 剩 3.2。
- 本轮已到 50–55 分钟软上限，按协议停止新开工作包（3.1 留待下轮）。
