# v0.9.2 分类与目标（classification-targets）— 设计（design）

> 状态：**设计完成，待实施**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–5，共 22 条验收标准）；任务拆分见 `tasks.md`（3 个 Wave，12 项任务）。
> 设计基线（2027-01-02 代码现状）：`schemaVersion = 3`（`v1.1-valuation-autolink` 计划升 4，但本 spec 不依赖也不改 schema）；组合查询在 `packages/data/lib/src/portfolio/portfolio_queries.dart`；环形图在 `app/lib/src/widgets/allocation_donut.dart`；组合页在 `app/lib/src/pages/portfolio_page.dart`；`UiSettings` / `app_meta` 模式已成熟（`ui.holdings_columns`、`portfolio.health_rules`）。
> 脱敏：示例代码、名称、金额均为合成值。

## 1. 设计原则与关键取舍

1. **不改表结构**：分类标签数量少（自用一般 <20 个）、归属是 `code → tagId` 映射、目标是一组标量；放 `app_meta['portfolio.taxonomy']` JSON 即可，避免为轻量配置做 Drift migration，也彻底避开与 `v1.1-valuation-autolink`（schemaVersion 3→4）的迁移号冲突（两条线先后实施都零冲突）。
2. **一只标的一个主赛道**：多标签会让「按赛道分布」的占比合计 >100%、目标偏离无法互斥解释；自用场景下主赛道足够，想看指数暴露继续用既有「按指数」维度。
3. **目标是百分比而非金额**：分母固定为组合页「持仓总市值（场内）」，与 KPI 口径一致；现金/场外资产留给 `v0.10-cash-position`，本 spec 不混入。
4. **规则透明、不打分、不下指令**：三档由「偏离百分点 vs 容差」直接决定；文案只写超配/低配与当前无持仓，不出现买卖建议。
5. **默认零侵入**：没有任何标签/目标时，组合页所有区块与健康度计数与现状逐项一致（现有测试断言不动）。
6. **单一事实源**：校验、归属统计、偏离分档全部放 `packages/data/lib/src/portfolio/taxonomy.dart` 纯 Dart（不依赖 Flutter）；界面只调用模型与服务，不重算业务口径。
7. **不新增依赖**：JSON 用 `dart:convert`；不加状态管理/图表/第三方分类库。

## 2. 数据模型（`app_meta['portfolio.taxonomy']`，版本 1）

### 2.1 JSON Schema

```json
{
  "version": 1,
  "tolerancePp": 5.0,
  "tags": [
    {"id": "tag-wide", "name": "宽基", "targetPct": 40.0, "tolerancePp": null},
    {"id": "tag-med", "name": "医药", "targetPct": 20.0},
    {"id": "tag-consumer", "name": "消费", "targetPct": null}
  ],
  "assignments": {
    "510300": "tag-wide",
    "600000": "tag-wide",
    "512010": "tag-med"
  }
}
```

- `version`：当前固定 `1`；读取时缺省按 `1` 处理。
- `tolerancePp`：设置级默认容差（百分点），默认 `5.0`，合法 `[0.5, 50]`。
- `tags[]`：`id`（稳定键）、`name`（1–20 字，非空、不区分大小写唯一）、`targetPct`（`double?`，`[0,100]`，`null` = 未设目标）、`tolerancePp`（`double?`，`null` = 用设置级默认）。
- `assignments`：`code` 统一 `trim().toUpperCase()` → `tagId`；不保存空值/未分类映射。

### 2.2 模型与纯函数（`packages/data/lib/src/portfolio/taxonomy.dart`）

```dart
class TaxonomyTag {
  const TaxonomyTag({required this.id, required this.name, this.targetPct, this.tolerancePp});
  final String id;
  final String name;
  final double? targetPct;
  final double? tolerancePp;
  double toleranceWith(List<double>... ) // 实际见下：effectiveTolerance(settings.tolerancePp)
  Map<String, dynamic> toJson();
  factory TaxonomyTag.fromJson(Map<String, dynamic> json);
}

class TaxonomySettings {
  const TaxonomySettings({this.version = 1, this.tolerancePp = 5.0, this.tags = const [], this.assignments = const {}});
  final int version;
  final double tolerancePp;
  final List<TaxonomyTag> tags;
  final Map<String, String> assignments; // upper-case code -> tagId

  static const String metaKey = 'portfolio.taxonomy';
  static const double defaultTolerancePp = 5.0;

  /// 去除空白后的规范化副本（不改 id、不改 target）。
  TaxonomySettings normalized();
  /// 校验并返回中文错误列表；空列表 = 合法。
  List<String> validate();
  /// 当前有效目标集合（targetPct != null）。
  bool get hasTargets;
  double get targetTotalPct;
  /// 读取时丢弃指向未知 tag 的归属，并返回清理后的副本 + 丢弃数量。
  ({TaxonomySettings settings, int droppedAssignments}) sanitized();
  Map<String, dynamic> toJson();
  factory TaxonomySettings.fromJson(Map<String, dynamic> json);
  static TaxonomySettings? tryDecode(String? raw); // 损坏返回 null，由调用方决定回落
}

enum TargetDeviationLevel { good, watch, alert, missing }

class TagAllocation {
  const TagAllocation({
    required this.tagId,          // 未分类为 '__unclassified__'
    required this.name,
    required this.count,
    required this.marketValue,
    required this.weight,         // 0..1
    required this.targetPct,      // double?（未分类为 null）
    required this.tolerancePp,    // 有效容差（百分点）
    required this.deviationPp,    // 实际占比百分点 − 目标；无目标为 null
    required this.level,
  });
  ...
}

/// 纯函数：按归属聚合当前持仓（holdings 来自 PortfolioQueries._loadBase）。
List<TagAllocation> buildTagAllocations(
  List<HoldingRow> holdings, {
  required double totalMarketValue,
  required TaxonomySettings settings,
});

/// 纯函数：偏离分档。目标为 null → missing；实际 0 且有目标 → alert。
TargetDeviationLevel classifyTargetDeviation({
  required double? targetPct,
  required double actualWeight,
  required double tolerancePp,
});

/// 纯函数：健康项整体等级 = 所有有目标标签里最差的一档。
TargetDeviationLevel worstTargetLevel(List<TagAllocation> tags);

/// 纯函数：从已绑定指数名生成候选（不联网）。
TaxonomySettings suggestTaxonomyFromIndexes(
  List<HoldingRow> holdings,
  TaxonomySettings current, {
  required String Function(String name) slugify,
});
```

### 2.3 校验规则（`validate()`）

| 规则 | 错误文案示例 |
|---|---|
| `name.trim()` 为空 | `第 N 个标签的名称不能为空` |
| `name.trim()` 长度 >20 | `标签「xxx」名称超过 20 字` |
| 名称大小写不敏感重复 | `标签名称重复：消费` |
| `id` 为空、重复或含非法字符 | `标签 id 非法或重复` |
| `targetPct` 非有限 / <0 / >100 | `标签「宽基」的目标占比必须在 0–100 之间` |
| 非空目标合计 >100.01 | `目标占比合计 105.0%，不能超过 100%` |
| `tolerancePp` 非空且 <0.5 或 >50 | `标签「宽基」的容差必须在 0.5–50 个百分点之间` |
| 设置级 `tolerancePp` 非法 | `默认容差必须在 0.5–50 个百分点之间` |
| `assignments` 指向未知 tag | 不算保存错误，读取/保存前由 `sanitized()` 自动清理并计数 |

`validate()` 只做纯内存校验；`TaxonomyService.save()` 先 `normalized().sanitized().settings` 再 `validate()`，有错抛 `ArgumentError`（或现有 `StateError` 风格）中文消息，不写 `app_meta`。

### 2.4 分档口径

- `actualPct = weight * 100`，`Δ = actualPct − targetPct`。
- `|Δ| ≤ tol` → `good`；`tol < |Δ| ≤ 2·tol` → `watch`；`|Δ| > 2·tol` → `alert`。
- `targetPct == null` → `missing`（不参与健康项）。
- `targetPct != null && weight == 0` → `alert`（实际 0%，文案补「当前无持仓」）。
- 展示：`超配 +x.x 个百分点` / `低配 −x.x 个百分点`（保留 1 位小数），容差显示 `±tol pp`。

## 3. 数据层服务与查询集成

### 3.1 `TaxonomyService`（同在 `taxonomy.dart` 或 `taxonomy_service.dart`，由 `data.dart` 导出）

| 方法 | 说明 |
|---|---|
| `Future<TaxonomySettings> load()` | 读 `app_meta` 键 `portfolio.taxonomy`；缺失/损坏回落默认设置（损坏时保留原值不覆盖）；返回 `sanitized()` 视图（不自动写回） |
| `Future<TaxonomySettings> save(TaxonomySettings s)` | 规范化 → 清理悬空归属 → 校验 → `INSERT OR REPLACE app_meta`；返回实际落库设置；单事务 |
| `Future<TaxonomySettings> assignMany(Map<String, String?> edits)` | `null/''` 表示清除；一次 load-modify-save，不合法的 tagId 抛中文错误 |
| `Future<({TaxonomySettings settings, int clearedOrphans})> removeOrphanAssignments(Set<String> heldCodes)` | 清理非当前持仓归属（保留当前持仓） |
| `Future<TaxonomySettings> suggestFromIndex()` | 取当前持仓的 `HoldingRow.indexName`，非空去重；按名称排序生成候选标签（`targetPct=null`），已存在同名标签复用；只为未归类且有指数的持仓补归属；不写库，返回给界面编辑 |

`slugify(name)`：优先 `pinyin`? 不引入依赖，采用确定性短哈希/序号：`tag-${fnv1a64Hex(name).substring(0, 8)}`（复用 `xlsx_reader.fnv1a64Hex`）——ASCII 稳定、重命名不改 id。

### 3.2 `PortfolioQueries` 集成

- `_PortfolioBase` 加载 `TaxonomySettings`（`TaxonomyService.load()`）。
- `HoldingRow` 新增可选字段 `tagId` / `tagName`：`assignments[code]` 命中有效标签时填入，否则 `null`；界面显示 `tagName ?? '未分类'`。注意保持构造参数可选，既有单测构造不破坏。
- `PortfolioAllocation` 新增：
  - `final List<TagAllocation> tags;`（按市值降序：有归属标签 + 「未分类」；未分类 `tagId='__unclassified__'`、`targetPct=null`；即使无标签时也可给单项未分类？——**降级规则**：`hasTaxonomy = settings.tags.isNotEmpty`；`hasTaxonomy == false` 时 `tags` 为空列表，保证默认行为不变）
  - `final bool hasTaxonomy;`
  - `final double targetTotalPct;`
  - `on` 标签聚合由 `buildTagAllocations(holdings, totalMarketValue: snapshot.marketValue, settings)` 产出一份真相；`allocation.types/indexes/accounts` 计算不动。
- `PortfolioHealth`：`_health(...)` 在 `settings.hasTargets && holdings.isNotEmpty` 时追加第 10 项 `PortfolioCheck`：
  - `id: 'targets'`、`label: '目标偏离'`、`level: worstTargetLevel(tags)`、`current`：`最差偏离 ±x.x pp（标签名）` 或 `最差 +x.x pp`、`threshold` / `detail` 列出每个有目标标签一行 `标签 实际 x.x% / 目标 y.y% / ±x.x pp`（纯文本，多行）；`source: '分类与目标（app_meta）'`、`target: PortfolioTarget.taxonomy`。
  - `PortfolioTarget` 枚举新增 `taxonomy`（界面收到后打开 `TaxonomyDialog`；`PortfolioCheck.target` 为 `null` 或 `PortfolioTarget.taxonomy`）。
  - `suggestions`：当 level 为 `alert` 或 `watch` 时追加 `PortfolioSuggestion(text: '目标偏离：X 类超配 / Y 类低配，去查看或调整目标', target: PortfolioTarget.taxonomy)`；其余检查/建议顺序保持，新项放末尾，避免既有 golden 断言错位（仅在配置了目标时出现）。
- `PortfolioSnapshot` 不改；`snapshot()`/`snapshotBar` 不加载 taxonomy（保持轻量）；`load()/allocation()/health()` 加载。
- 性能：一次 `app_meta` 查询 + 内存聚合（≤ 数百只持仓），<10ms；不增加 SQL 往返。

### 3.3 空态与降级

- `settings.tags.isEmpty`：`PortfolioAllocation.hasTaxonomy=false`、`tags=[]`；健康度不加 `targets`；持仓表不显示赛道列/筛选。组合页与现状逐项一致。
- 配置损坏：`load()` 回落 `TaxonomySettings()`（`tags=[]`），不崩溃；不覆盖原值，用户点保存时重写。
- 有标签但全部持仓未归类：`按赛道` 维度显示「未分类 100%」；健康项仅当有 `targetPct` 时出现（此时若有目标、实际 0 → 预警）。

## 4. 界面设计（`app/`）

### 4.1 `TaxonomyDialog`（`app/lib/src/widgets/taxonomy_dialog.dart`，新增）

- 入口：组合页资产分布区块标题右侧按钮「赛道与目标」（`Key('taxonomy-edit')`）；健康项 `targets` 的建议动作（`PortfolioTarget.taxonomy`）也打开它；弹窗关闭后由 `AppController.revision++` 触发页面重取。
- 尺寸：`Dialog` + `ConstrainedBox(maxWidth: 760, maxHeight: 720)`，内部 `SingleChildScrollView`；窄屏（<560）自动单列。所有输入框/下拉都有 `SizedBox` 有界宽度（遵循 Flutter 3.50 布局约束）。
- 区域：
  1. 标题「赛道与目标」+ 说明「一只标的归一个主赛道；目标是占场内持仓总市值的百分比，合计不超过 100%。」
  2. 标签表：每行 = 名称 `TextField`(`Key('taxonomy-tag-name-$i')`) + 目标% `TextField`（可空，`Key('taxonomy-tag-target-$i')`）+ 容差 pp（可空，提示默认 5.0，`Key('taxonomy-tag-tol-$i')`）+ 实际占比只读（编辑时按当前持仓实时算）+ 删除 `IconButton`；底部「新增标签」（`Key('taxonomy-add-tag')`）；无标签时显示「从已绑定指数生成候选」（`Key('taxonomy-suggest')`）与手工新增提示。
  3. 持仓归类表：搜索框（代码/名称）+ 批量设为下拉 + 确认；行 = 代码 名称 | 市值 | 当前标签下拉（`Key('taxonomy-assign-$code')`，首项「未分类」）；只列当前持仓、按市值降序，行高紧凑可滚动（内层 `ListView` 固定高度 240）。
  4. 底部：`目标合计 X% · 余量 Y%`（`Key('taxonomy-total')`，超 100 变错误色）、取消、保存（`Key('taxonomy-save')`，有错误禁用）。
- 状态：`_tags` 可变草稿列表（每项 controller 或提交时读值）；`_assignments` 草稿 map；`_errors` 实时由 `TaxonomySettings.validate()` 计算；保存调用 `AppController.saveTaxonomy(settings)`。
- `AppController` 新增：`Future<TaxonomySettings> loadTaxonomy()`、`Future<void> saveTaxonomy(TaxonomySettings s)`（保存成功后 `revision++`、`notifyListeners()`、顶部 toast `showTopToast('已保存 N 个标签、M 只已归类')`；失败抛出中文错误由弹窗内联显示，不写库）。

### 4.2 组合页集成（`app/lib/src/pages/portfolio_page.dart` + `allocation_donut.dart`）

- `AllocationDimension` 新增 `byTag('按赛道')`；`AllocationChart` 增加入参 `List<AllocationSlice> tagSlices` 与 `bool showTagDimension`（`hasTaxonomy`），为 false 时 `SegmentedButton` 不列出该段；`_rawSlices` 直接返回传入的已聚合标签切片（不重算）；`_total` 同总市值。
- `PortfolioPage`：`_load` 已有 `PortfolioView`，从 `view.allocation.tags` 转 `AllocationSlice(label: name, marketValue, weight, ...)`；`onDonutSelect` 收到维度为 `byTag` 的切片时将 `_tagFilter` 设为 tagId（未分类用 `'__unclassified__'`）、`_pnl`/`_type` 不变，滚动到持仓明细；点击「其余」展开逻辑沿用。
- 资产分布标题行加「赛道与目标」按钮（有标签/无标签都显示，作为唯一编辑入口）。
- 健康度行渲染：`PortfolioCheck` 已有多行 detail 能力（若无则以 `\n` 渲染）；`PortfolioTarget.taxonomy` 走 `_handleTarget` 打开弹窗。

### 4.3 持仓明细表集成

- `_Col` 增加可选列定义 `tag`（label「赛道」，可被列菜单隐藏，key `col-toggle-tag`）；列显示条件：`view.allocation.hasTaxonomy && _visibleColumns.contains('tag')`；单元格显示 `h.tagName ?? '未分类'`。
- `_HoldingFilter` 增加 `String? tagId`（`null`=全部，`'__unclassified__'`=未分类）；`_holdingsControls` 增加「赛道」`DropdownButton`（`Key('filter-tag')`，首项「全部赛道」+ 有标签 + 未分类，有界宽）；过滤逻辑为 AND 叠加。
- `HoldingDetailDrawer` 概览区加一行「赛道：xxx / 未分类」（只读；`holdingDetail` 返回的 `HoldingRow` 自带 `tagName` 即可）。

## 5. 文件与改动清单

| 文件 | 改动 |
|---|---|
| `packages/data/lib/src/portfolio/taxonomy.dart`（新） | 模型、JSON、校验、`sanitized`、`buildTagAllocations`、`classifyTargetDeviation`、`worstTargetLevel`、`suggestTaxonomyFromIndexes`、`TaxonomyService` |
| `packages/data/lib/src/portfolio/portfolio_queries.dart` | `HoldingRow.tagId/tagName`（可选）、`PortfolioAllocation.tags/hasTaxonomy/targetTotalPct`、`PortfolioTarget.taxonomy`、`_PortfolioBase` 加载 taxonomy、`_loadBase` 填归属、`_health` 追加 `targets` 项与建议 |
| `packages/data/lib/data.dart` | 导出 `src/portfolio/taxonomy.dart` |
| `app/lib/src/app_controller.dart` | `loadTaxonomy` / `saveTaxonomy`（写 app_meta + revision++ + toast） |
| `app/lib/src/widgets/taxonomy_dialog.dart`（新） | `TaxonomyDialog` |
| `app/lib/src/widgets/allocation_donut.dart` | `AllocationDimension.byTag`、`tagSlices` / `showTagDimension` 入参、点击回调 |
| `app/lib/src/widgets/holding_detail_drawer.dart` | 概览加「赛道」只读行 |
| `app/lib/src/pages/portfolio_page.dart` | 入口按钮、传 tag 切片、过滤/列/健康跳转/弹窗打开 |
| `packages/data/test/taxonomy_test.dart`（新） | 数据层单测（需求 1、2、5） |
| `packages/data/test/portfolio_queries_test.dart` | 追加按赛道分布 + 目标偏离健康项（有/无目标/边界） |
| `app/test/taxonomy_dialog_test.dart`（新） | 弹窗校验、保存、生成候选、取消 |
| `app/test/portfolio_page_test.dart` 等 | 按赛道维度、列/筛选、健康项/点击入口、无标签基线不变 |
| `docs/07`、`docs/12`、`docs/decision-log.md`、`README.md`、`CHANGELOG.md`、`AGENTS.md`、`docs/README.md` | 收尾同步（需求 5.4） |

## 6. 测试计划

### 6.1 数据层（`packages/data/test/taxonomy_test.dart`）

1. JSON 往返：默认值、空标签、完整标签、坏 JSON（返回 null）、`version` 缺省、数值为 int 时按 num 读取。
2. `validate()`：空名、重名（大小写/空白）、超 20 字、target 越界/负数、target 合计 100.01（报错）与 99.99（通过）、容差越界、默认容差越界、合法组合。
3. `sanitized()`：丢弃未知 tagId、统计丢弃数量、保留非持仓代码归属、未知 code 合法。
4. `TaxonomyService`：缺失时 load 默认；损坏不崩溃不覆盖；save 往返；save 非法抛中文且不写库；`assignMany` 批量设置/清除；删除标签清归属；`removeOrphanAssignments` 保留当前持仓；`suggestFromIndex` 去重/不重复同名/不覆盖已有归属/不写库。
5. `buildTagAllocations`：单标签+未分类、全未分类、目标 0 实际 0（alert）、目标 10 实际 0（alert + 当前无持仓语义）、边界 `|Δ|=tol` / `2tol`（含浮点 1e-9 容差）、总和守恒 ±0.01、空持仓。
6. `worstTargetLevel`：全 good / 有 watch / 有 alert / 无目标 → missing。
7. `portfolio_queries_test`：未配置 taxonomy 时 `allocation.hasTaxonomy=false`、`tags` 为空、健康 checks 数量与现状一致；配置 2 个标签 + 1 个目标后 `allocation.tags` 排序/权重正确、健康出现 `targets` 且 level/建议正确；`PortfolioTarget.taxonomy` 在建议中正确。

### 6.2 界面（`app/test`）

1. 无标签：组合页无「按赛道」段、无「赛道」列/筛选、健康度不出现「目标偏离」；有「赛道与目标」入口。
2. 弹窗：新增标签/填目标实时合计、合计 >100 显示错误并禁用保存、重名行内错误、保存后 toast 与页面立即出现新维度/健康项、取消不生效、`suggest` 合并候选但不落库直到保存。
3. 分布：`按赛道` 切片颜色/点击过滤持仓表、未分类切片；环形图 ≤8 片 + 其余沿用既有测试工具函数。
4. 持仓表：赛道列显示、列菜单隐藏并持久化、赛道下拉筛选与盈亏/类型叠加、表尾合计、清空恢复。
5. 健康项：点击建议动作打开弹窗（`taxonomy-dialog`）、多行 detail 渲染不溢出（800×600 与 1440×900）。

### 6.3 验收命令

- `cd packages/data; dart analyze lib test; dart test`（既有 209 passed / 3 skipped 基线 + 新增用例；skip 数不变）
- `cd app; flutter analyze; flutter test`（既有 134 passed 基线 + 新增用例）
- `check-spec.ps1 -SpecDir .kiro/specs/v0.9.2-classification-targets`：0 错误 0 警告，22 项验收标准全部被任务引用。
- `schemaVersion` 与 `pubspec*` 不改。

## 7. 风险、边界与回滚

| 风险 | 处理 |
|---|---|
| `app_meta` JSON 损坏导致组合页无法加载 | `load()` try/catch 回落默认设置；不覆盖原值；测试覆盖 |
| 目标偏离改变默认健康计数，破坏既有测试/观感 | 只有 `hasTargets` 为真才追加 `targets`；无目标时完全无侵入 |
| 标签删除后仍残留归属 | 删除时同事务清归属；读取时 `sanitized()` 兜底丢弃悬空项 |
| 非持仓代码归属被误当持仓 | 只对当前 `holdings` 聚合；提供 `removeOrphanAssignments` 清理 |
| 5 个环形图维度在窄窗拥挤 | `SegmentedButton` 可横向滚动/换行（复用 Wave 3 自适应），窄窗测试 800×600 覆盖 |
| 与 v1.1 迁移冲突 | 本 spec 零 schema 变更；先后顺序均不影响 |

**回滚**：仅删改 `portfolio.taxonomy` JSON 内容即可恢复未分类；代码层删除新增文件与调用点、恢复 `PortfolioAllocation`/健康项条件判断即可，不涉及数据库迁移或历史数据。

## 8. 记录到决策日志的默认决定（DEC-030）

1. 分类与目标存 `app_meta['portfolio.taxonomy']` JSON，不新增表、不改 schemaVersion（避免与 `v1.1` 迁移号冲突）。
2. 一只标的一个主赛道（单标签），不做多标签权重与二级树。
3. 目标占比按占场内持仓总市值百分比，非空目标合计 ≤100%，差额视为未设目标余量。
4. 默认容差 5.0 个百分点，三档 `1×/2×` 容差；不设目标则不出现健康项，不给综合分。
5. 初始候选只从已绑定指数名本地生成，不接第三方行业接口、不自动保存。
