# v0.9.2 分类与目标（classification-targets）— 任务（tasks）

> 状态：**进行中（7/12，Wave 1 任务 1.1–1.5 + Wave 2 任务 2.1、2.2 已完成；剩 Wave 2 界面 2.3–2.5 与 Wave 3 回归/文档）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit` / `v0.9.1-health-deepening` / `v1.0-ux-craft` 已交付；不依赖 `v1.1-valuation-autolink` 的实施顺序（本 spec 不改表结构）。
> 执行约定：中文路径下 Flutter / 构建命令按 `.kiro/steering/tech.md` 走 `subst X:` 或 `tools/build_windows.ps1`；`app/lib` 内用 `import 'package:material_ui/material_ui.dart';`，禁止 `SnackBar(`（统一 `showTopToast`）；`Wrap` 内输入框/下拉必须有界宽；不新增第三方依赖；不改计算口径与 Drift schema。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.9.2-classification-targets`

## Wave 1：分类模型、服务与组合查询集成（需求 1、2、3 数据侧）

- [x] 1.1 新增 `packages/data/lib/src/portfolio/taxonomy.dart`：`TaxonomyTag`、`TaxonomySettings`、`TargetDeviationLevel`、`TagAllocation` 模型与 JSON 编解码、`normalized()`、`validate()`、`sanitized()`、`slugify`（复用 `fnv1a64Hex`）
  _Requirements: 1.1, 1.2, 2.1, 2.2_
  - 存 `app_meta['portfolio.taxonomy']` 版本 1；损坏 / 缺失读取回落默认且不覆盖原值；`suggestTaxonomyFromIndexes` 纯函数生成候选不写库。
  - 单测 `packages/data/test/taxonomy_test.dart` 覆盖 JSON 往返、缺省/坏值、全部校验错误与边界（合计 100.01 报错 / 99.99 通过、容差 0.5 与 50）、悬空归属清理、从已绑定指数生成候选。

- [x] 1.2 实现 `TaxonomyService`：`load` / `save`（单事务、校验失败抛中文 `ArgumentError` 不落库）/ `assignMany` / `removeOrphanAssignments` / `suggestFromIndex`，并由 `packages/data/lib/data.dart` 导出
  _Requirements: 1.2, 1.3, 1.4_
  - 单测覆盖：保存往返、非法输入不写库、单标签/批量设置与清除、删除标签清归属、保留非持仓归属与孤儿清理、同名合并不覆盖已有归属。

- [x] 1.3 实现纯函数 `buildTagAllocations`、`classifyTargetDeviation`、`worstTargetLevel`：按标签+未分类聚合市值与权重、目标偏离三档（`1×/2×` 容差，目标>0 实际 0 判预警）、最差等级聚合
  _Requirements: 2.3, 2.4, 2.5_
  - 单测覆盖空持仓、全未分类、有目标/无目标、边界等号、总和守恒 ±0.01、浮点容差；文案只输出超配/低配/无持仓，不含买卖指令。

- [x] 1.4 `PortfolioQueries` 集成：`HoldingRow` 加可选 `tagId`/`tagName`；`PortfolioAllocation` 加 `tags` / `hasTaxonomy` / `targetTotalPct`；`PortfolioTarget` 加 `taxonomy`；`_PortfolioBase` 加载 taxonomy 并填归属；`snapshot()` 保持轻量不加载
  _Requirements: 2.4, 3.1, 5.1_
  - `portfolio_queries_test.dart`：无 taxonomy 时 `hasTaxonomy=false`、`tags` 空、其余字段与现状一致；配置后按市值降序与权重、未分类项正确；空持仓/全未分类行为正确。

- [x] 1.5 健康度集成：`_health` 在 `hasTargets && holdings.isNotEmpty` 时追加 `targets` 检查项（level=最差、detail 每标签一行、source、`PortfolioTarget.taxonomy`）与超配/低配建议；无目标或空仓不加入 checks
  _Requirements: 2.3, 2.5, 3.4, 3.5_
  - 单测覆盖：无目标时健康 checks 数量/计数与现状一致；有目标时 level 取最差、建议文案与 target 正确；`PortfolioChanges`/快照条不受影响。

## Wave 2：弹窗、分布、持仓表与健康入口（需求 3、4 界面侧）

- [x] 2.1 `AppController` 增 `loadTaxonomy()` 与 `saveTaxonomy(TaxonomySettings)`：成功写 `app_meta`、`revision++`、`notifyListeners()`、顶部 toast「已保存 N 个标签、M 只已归类」；失败抛出中文错误不写库、不触发任何同步/重算
  _Requirements: 4.2, 4.4_
  - 控制器测试：保存后 revision 增、消息内容正确、未触发计算/同步钩子；异常路径保持原配置。

- [x] 2.2 新增 `app/lib/src/widgets/taxonomy_dialog.dart`（`TaxonomyDialog`，`Key('taxonomy-dialog')`）：标签表（名称/目标%/容差/实际%/删除）、新增标签、从已绑定指数生成候选（`Key('taxonomy-suggest')`）、持仓归类表（搜索、批量设为、逐行下拉）、底部目标合计与余量（超 100 变错误色并禁用保存 `Key('taxonomy-save')`）、实时校验错误行内展示、取消不写入
  _Requirements: 4.1, 4.2, 4.3, 4.4_
  - `app/test/taxonomy_dialog_test.dart`：新增/重命名/目标超限/重名/空名、清空目标=未设、保存成功与 toast、取消恢复、候选只合并不落库直到保存、窄窗 800×600 不溢出。

- [ ] 2.3 资产分布环形图新增「按赛道」维度：`AllocationDimension.byTag`、`AllocationChart` 接受 `tagSlices`/`showTagDimension`、`buildDonutSlices` 沿用 ≤8+其余；`PortfolioPage` 传切片、点击切片/图例设置赛道筛选并滚到持仓明细；无标签时不显示该维度；资产分布标题行加「赛道与目标」按钮（`Key('taxonomy-edit')`）打开弹窗
  _Requirements: 3.1, 3.2_
  - `app/test/portfolio_page_test.dart` 追加：无标签基线无第五维度、有标签后出现并点击过滤、未分类 100% 空态提示；环形图测试复用 `buildDonutSlices` 断言。

- [ ] 2.4 持仓明细表：列菜单新增「赛道」列（`col-toggle-tag`，有标签时默认可见、可隐藏并持久化到 `ui.holdings_columns`）、单元格显示标签名/未分类；筛选区加赛道下拉（`Key('filter-tag')`：全部赛道 / 各标签 / 未分类，与盈亏、类型、未绑指数 AND 叠加）；`HoldingDetailDrawer` 概览只读展示赛道
  _Requirements: 3.3, 3.5_
  - widget 测试：列显示/隐藏持久化、筛选叠加与表尾合计、清空恢复；无标签时不出现列/筛选；抽屉标签只读显示且无编辑入口。

- [ ] 2.5 健康度界面：渲染 `targets` 行的多行 detail 与状态色；`PortfolioTarget.taxonomy` 的建议动作点击后打开 `TaxonomyDialog`（或定位到资产分布并打开）；更新健康度/组合页 widget 测试覆盖入口与窄窗
  _Requirements: 3.4, 4.1_
  - 断言点击建议后弹窗出现、保存目标后健康项等级即时刷新；800×600 无溢出。

## Wave 3：回归验证与文档收尾

- [ ] 3.1 全量回归验证：`packages/data` `dart analyze lib test` + `dart test`、`app` `flutter analyze` + `flutter test` 全绿；确认 `schemaVersion` 与 `pubspec*` 未改；`TaxonomySettings.toJson` 随 `app_meta` 备份/恢复往返一致
  _Requirements: 5.1, 5.2, 5.3_
  - 回归断言：无标签时组合页首屏数字、分布维度、健康度计数与既有测试一致；坏 JSON 下组合页正常加载；测试计数与新增用例记录到 `docs/07`。

- [ ] 3.2 文档与台账收尾：`docs/07-M4桌面界面说明.md` 新增 v0.9.2 节（界面/口径/验证）、`docs/12` 第 4.2/7/8 节改状态、`docs/decision-log.md` 登记 DEC-030 及索引、`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 更新 spec 清单与进度；脱敏自查通过后提交
  _Requirements: 5.4_
  - 文档与测试夹具只用公开代码与合成值，不出现真实账户、金额、本机绝对路径或机器名。

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3", "1.4", "1.5"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4", "2.5"] },
    { "wave": 3, "tasks": ["3.1", "3.2"] }
  ]
}
```
