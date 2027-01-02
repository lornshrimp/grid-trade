# v0.10 现金与仓位比例（cash-position）— 设计（design）

> 状态：**设计完成，待实施**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–4，共 16 条验收标准）；任务见 `tasks.md`（3 个 Wave，9 项任务）。
> 设计基线（2027-01-02）：`PortfolioSnapshot` / `PortfolioQueries` 在 `packages/data/lib/src/portfolio/portfolio_queries.dart`；组合页在 `app/lib/src/pages/portfolio_page.dart`；`AppController` 在 `app/lib/src/app_controller.dart`；`app_meta` 读写模式沿用 `portfolio.health_rules`、`ui.holdings_columns`、`portfolio.taxonomy`（v0.9.2）。
> 脱敏：示例金额、名称均为合成值。

## 1. 设计原则与关键取舍

1. **快照而非流水**：只保存「截至某日的余额明细」，不建现金流水、不做加减维护；一次录入、随时覆盖。自用场景下，用户不定期盘点一次现金即可，避免把应用做成记账软件。
2. **不改 schema**：现金用一个 `app_meta['portfolio.cash']` JSON 文档存储（版本 1），与 `v1.1` 的 3→4 迁移互不冲突，也不引入新表/迁移。
3. **独立口径，不污染既有数字**：`marketValue` 仍是场内持仓市值；现金只派生 `totalAssets / positionRatio / cashRatio` 三个只在组合页出现的展示值；TWR、浮盈、健康度、决策、回测完全不变。
4. **不主动读外部文件**：`家庭资产数据.xlsx` 是只读来源且按约定只关注交易流水工作表；现金由用户手工录入，不增加文件占用、格式耦合与隐私面。
5. **可解释与降级**：坏 JSON 不崩、不覆盖；`asOf` 过期只提示不阻断；无现金时页面和测试逐项保持现状。
6. **不新增依赖**：JSON 用 `dart:convert`，日期用现有 `normalizeDateText`/ISO 日期工具与注入时钟。

## 2. 数据模型与存储（`app_meta['portfolio.cash']`）

### 2.1 JSON Schema（版本 1）

```json
{
  "version": 1,
  "asOf": "2026-12-31",
  "items": [
    {"id": "cash-1a2b3c4d", "label": "活期存款", "kind": "bank", "amount": 50000.0, "note": ""},
    {"id": "cash-5e6f7a8b", "label": "货币基金", "kind": "moneyFund", "amount": 30000.0, "note": "T+0 可取"}
  ],
  "note": "年末盘点",
  "updatedAt": "2027-01-02T09:30:00.000"
}
```

- `kind` 枚举：`bank`（银行存款/活期）、`moneyFund`（货币基金/理财）、`cash`（现金）、`other`（其他）。
- `id`：由 `fnv1a64Hex(label + 序号/时间)` 或递增短 id 生成，稳定且非空即可；界面只用于删除/编辑行定位。
- 空设置：`CashSettings.empty`（`items: const []`，`asOf: null` 或空串，`hasCash=false`）；`clear()` 删除 `app_meta` 的键。

### 2.2 模型与纯函数（`packages/data/lib/src/portfolio/cash.dart`）

```dart
enum CashKind { bank, moneyFund, cash, other }

class CashItem {
  const CashItem({required this.id, required this.label, required this.kind, required this.amount, this.note});
  final String id;
  final String label;
  final CashKind kind;
  final double amount;
  final String? note;
  Map<String, dynamic> toJson();
  factory CashItem.fromJson(Map<String, dynamic> json);
}

class CashSettings {
  const CashSettings({
    this.version = 1,
    this.asOf,
    this.items = const [],
    this.note,
    this.updatedAt,
  });
  final int version;
  final String? asOf; // YYYY-MM-DD
  final List<CashItem> items;
  final String? note;
  final String? updatedAt;

  static const String metaKey = 'portfolio.cash';
  static const CashSettings empty = CashSettings();

  bool get hasCash => items.isNotEmpty;
  double get totalAmount => items.fold(0.0, (s, e) => s + e.amount);
  bool isStale(String? latestPositionDate) => asOf != null && latestPositionDate != null && asOf!.compareTo(latestPositionDate) < 0;

  /// 中文错误列表；today 由调用方传入（本地日期 YYYY-MM-DD），便于测试。
  List<String> validate({required String today});
  /// 规范化：trim label/note、丢弃 note 空串、按传入顺序保留。
  CashSettings normalized();
  Map<String, dynamic> toJson();
  factory CashSettings.fromJson(Map<String, dynamic> json);
  static CashSettings? tryDecode(String? raw); // 坏 JSON / 顶层非 Map 返回 null，不抛
}
```

### 2.3 校验规则（`validate(today: ...)`）

| 规则 | 错误文案 |
|---|---|
| `items.isEmpty` | 不报错（空 = 清空设置） |
| `asOf` 非 `YYYY-MM-DD` 或非法日历日（如 2026-02-30） | `现金数据日期格式应为 YYYY-MM-DD` |
| `asOf > today` | `现金数据日期不能晚于今天` |
| `label.trim()` 为空 | `第 N 条现金明细的名称不能为空` |
| `label.trim()` 长度 >24 | `第 N 条现金明细的名称超过 24 字` |
| 名称重复（不区分大小写） | `现金明细名称重复：xxx` |
| `kind` 反序列化失败 | 读取时回退 `other`（不让整份配置失败）；界面只提供 4 个合法选项 |
| `amount` 非有限 / <0 / >1e12 | `第 N 条现金明细的金额必须是不小于 0 的数字` |
| `items.length > 50` | `现金明细最多 50 条` |
| `note` 长度 >120 | `第 N 条现金明细的备注超过 120 字` |

`today` 由界面/服务用本地时钟 `DateTime.now()` 格式化为 `YYYY-MM-DD`；`CashService` 构造函数支持注入 `DateTime Function() clock` 供测试。

### 2.4 `CashService`（`packages/data/lib/src/portfolio/cash.dart`，`data.dart` 导出）

```dart
class CashService {
  CashService(this.db, {DateTime Function()? clock});
  Future<CashSettings> load();               // 缺失/坏 JSON -> CashSettings.empty（不覆盖原值）
  Future<CashSettings> save(CashSettings s); // normalized -> validate(today) -> 单事务 upsert app_meta；空 items 走 clear
  Future<void> clear();                      // delete app_meta where key = 'portfolio.cash'
  Future<String?> loadError();               // 可选：最近一次 load 是否遇到损坏 JSON（供界面仅日志/提示，不阻断）
}
```

- 存储用 `app_meta` 的 `INSERT OR REPLACE`（沿用 `UiSettings` / `ParamSetService` 的写法）。
- 校验失败抛 `ArgumentError(中文消息)`；不写库。
- `save()` 写入 `updatedAt`（当前本地时间 ISO8601）与 `version=1`；返回落库后的设置。

## 3. 组合查询集成（`PortfolioQueries` / `PortfolioSnapshot`）

### 3.1 `PortfolioSnapshot` 扩展（全部可选、默认为 `null`）

```dart
class PortfolioSnapshot {
  // ...既有字段不变
  final double? cashBalance;   // 未配置现金 = null；配置后 = CashSettings.totalAmount
  final double? totalAssets;   // marketValue + cashBalance
  final double? positionRatio; // marketValue / totalAssets（totalAssets > 0）
  final double? cashRatio;     // cashBalance / totalAssets（totalAssets > 0）
  final String? cashAsOf;

  bool get hasCash => cashBalance != null;
}
```

- `_PortfolioBase` / `_emptySnapshot()` 构造时默认全 `null`，既有测试与 `PortfolioSnapshot.copyWith`（如有）保持兼容。
- `_loadBase(date)` 读取 `CashService(db).load()`：
  - `items.isEmpty` → 字段保持 `null`；
  - 否则 `cashBalance = totalAmount`，`totalAssets = marketValue + cashBalance`，当 `totalAssets > 0` 时 `positionRatio = marketValue / totalAssets`、`cashRatio = cashBalance / totalAssets`，否则两者 `null`；`cashAsOf = settings.asOf`。
  - 注意：`marketValue`、`investCost`、`todayPnl` 等既有字段计算路径完全不变；现金只做加法与除法。
- `snapshot({asOf})`（`light: true`）同样走 `_loadBase`，因此自动包含现金字段（只多一次 `app_meta` SELECT，可忽略）；`snapshotBar` 不展示现金（不改 widget 布局）。
- `isStale` 由界面用 `snapshot.cashAsOf` 与 `latestPositionDate`（页面已有 `view.snapshot.asOf` 或 `view.changes.asOf`）比较，或由 `PortfolioView` 暴露 `cashStale`（纯便捷 getter，等价于 `cashAsOf < asOf`）。
- `_emptySnapshot()`（无持仓日）返回无现金字段的默认值；有现金但无持仓时页面空态仍正常。

### 3.2 口径边界（写进代码注释与文档）

- 现金不进入：`_history`（TWR/回撤/`skippedDays`）、`_health`（所有检查项与计数）、`_changes`（今日盈亏/关注）、`fact_*` 任何表、`CalcPipeline`、`DecisionEngine`、回测、`AttributionQueries`（v0.10-return-attribution）。
- 现金只出现在：`PortfolioSnapshot` 的 5 个可选字段、组合页口径条/更多指标两张卡、`CashDialog`。
- `PortfolioQueries.load()` 返回的 `PortfolioView` 结构无需新增字段（`snapshot` 已带现金），减少界面改动面。

## 4. 界面设计

### 4.1 `CashDialog`（`app/lib/src/widgets/cash_dialog.dart`，新增）

- 入口：组合页口径条右侧「录入现金与仓位」/有现金时「编辑现金与仓位」（`Key('cash-edit')`）。
- 结构：`AlertDialog` / `Dialog` + `ConstrainedBox(maxWidth: 720, maxHeight: 720)`，内部滚动；窄屏 <560 单列。
  - 头部：说明「现金余额是你手工录入的快照，只用于计算含现金总资产与仓位比例；不参与收益、回测和决策，也不会自动随交易变化。」
  - 日期行：`TextField`（`Key('cash-asof')`，label「数据截至（YYYY-MM-DD）」），默认今天；右侧「今天」快捷按钮。
  - 明细列表：每行 `Row`：名称 `TextField`（宽 140，`Key('cash-label-$i')`）+ 类型 `DropdownButton<CashKind>`（宽 130，`Key('cash-kind-$i')`）+ 金额 `TextField`（宽 130，数字键盘，`Key('cash-amount-$i')`）+ 备注 `TextField`（`Flexible`，`Key('cash-note-$i')`）+ 删除图标（`Key('cash-remove-$i')`）；窄屏用 `Wrap` 分两行且每项有界宽。
  - 操作行：「加一条」（`Key('cash-add-item')`，新增空行，id 临时生成）、「清空现金设置」（`Key('cash-clear')`，仅当已有配置/有行时可点，弹二次确认）；合计「现金合计 ¥X」实时重算。
  - 错误区：`validate(today: today)` 的错误列表实时显示；有错误时保存按钮禁用。
  - 底部：取消、保存（`Key('cash-save')`）。
- 状态：`_asOfController`、`_rows`（每行 controllers + kind + 稳定 id）、`_errors`；打开时从 `AppController.loadCashSettings()` 预填（新建且无配置时默认今天 + 一条空行）；保存组装 `CashSettings` → `await controller.saveCashSettings(settings)`；成功后 `Navigator.pop(true)`；异常 `setState` 显示在错误区。

### 4.2 `AppController` 新接口

```dart
Future<CashSettings> loadCashSettings();               // 调 CashService(db).load()
Future<void> saveCashSettings(CashSettings settings);  // CashService(db).save；成功后 revision++、notifyListeners()、showTopToast('已保存现金余额 ¥X（截至 asOf）' 或 '已清除现金设置')
```

- 不调用 `_run` / `_runJob`，不触发同步、导入、计算、参数失效、备份；不改变 `busy` 状态（与 `saveTaxonomy` 同模式）。
- 新接口通过 `AppDatabase? db` 访问（沿用控制器已有 db getter / `_db` 调用模式）；测试用内存库注入。

### 4.3 组合页集成（`app/lib/src/pages/portfolio_page.dart`）

- 口径条（`_caliberLine` 或现有 Alert/Container）：若 `snapshot.hasCash`，文案替换为需求 2.3 的含现金句子；右侧/尾部放 `TextButton.icon(icon: Icons.account_balance_wallet_outlined, label: Text(snapshot.hasCash ? '编辑现金与仓位' : '录入现金与仓位'), key: Key('cash-edit'))`，点击 `showCashDialog(context, controller)`。
- 更多指标展开区（`_moreKpiWrap` 或现有布局）：当 `snapshot.hasCash` 时追加两张 `_KpiCard`：
  - `title: '含现金总资产'`，`value: fmtMoney(snapshot.totalAssets!)`，`sub: '场内 ${fmtMoney(snapshot.marketValue)} + 手工现金 ${fmtMoney(snapshot.cashBalance!)}（截至 ${snapshot.cashAsOf}）'`；
  - `title: '仓位比例'`，`value: '${(snapshot.positionRatio! * 100).toStringAsFixed(1)}%'`，`sub: '持仓 ${...}% · 现金 ${...}%'`。
  - 若 `cashAsOf` 早于 `snapshot.asOf`（或 `view.changes.asOf`），副标题追加「现金数据截至 X，早于持仓日 Y」并用 `StatusColors.warn`。
- 四张主数字卡不变（`持仓总市值（场内）` / `今日盈亏` / `浮动盈亏` / `累计总收益`）；`PortfolioSnapshotBar` 不变。
- 保存/清空后 `controller.revision++` 会使 `PortfolioPage` 的旧刷新逻辑重取 `load()`（沿用现有 `_onController` 监听），无需额外事件总线。

## 5. 文件与改动清单

| 文件 | 改动 |
|---|---|
| `packages/data/lib/src/portfolio/cash.dart`（新） | `CashKind` / `CashItem` / `CashSettings` / `CashService`：JSON、校验、合计、`isStale`、load/save/clear |
| `packages/data/lib/src/portfolio/portfolio_queries.dart` | `PortfolioSnapshot` 新增 5 可选字段与 `hasCash`；`_loadBase` 读 `CashService` 并计算派生值；`_emptySnapshot` 保持 null；注释声明边界 |
| `packages/data/lib/data.dart` | 导出 `src/portfolio/cash.dart` |
| `app/lib/src/app_controller.dart` | `loadCashSettings` / `saveCashSettings`（toast、revision++，不跑 job） |
| `app/lib/src/widgets/cash_dialog.dart`（新） | `CashDialog` / `showCashDialog` |
| `app/lib/src/pages/portfolio_page.dart` | 口径条含现金文案 + `cash-edit` 入口 + 更多指标两卡 + 过期提示 |
| `packages/data/test/cash_test.dart`（新） | 模型/JSON/校验/服务/坏数据/时钟测试 |
| `packages/data/test/portfolio_queries_test.dart` | 追加无现金/有现金/零总资产/过期字段断言 |
| `app/test/cash_dialog_test.dart`（新） | 弹窗录入/校验/保存/清空/取消 |
| `app/test/portfolio_page_test.dart` 等 | 现金卡片、口径文案、过期提示、入口、基线不变 |
| 文档 | `docs/07`、`docs/12`、`docs/decision-log.md`、`README.md`、`CHANGELOG.md`、`AGENTS.md`、`docs/README.md` |

## 6. 测试计划

### 6.1 数据层（`packages/data/test/cash_test.dart`）

1. `CashSettings` JSON 往返（完整/缺省/unknown kind 回退 `other`/note 缺省）；坏 JSON → `tryDecode` 返回 null、`load` 返回 empty 且不写库。
2. `validate(today: '2027-01-02')`：合法（含今天、0 金额、50 条）；空名、超长名、重名（大小写）、非法日期（2026-02-30、2027/01/02）、未来日期（2027-01-03）、负金额、非有限、>1e12、51 条、note 超长；错误文案含序号。
3. `totalAmount`、`isStale`（早于/等于/晚于最新持仓日、null 情况）。
4. `CashService`：缺失 load 空；save 往返并写 updatedAt/version；非法 save 抛中文且原值不变；清空 items save 后 `app_meta` 无该键（或为空等同）；`clear()` 删除键；注入时钟测试未来日期。
5. `portfolio_queries_test`：无现金时 snapshot 新字段全 null、既有数字与现状一致；有现金（合成值，如持仓 900,000 + 现金 100,000）→ `totalAssets=1,000,000`、`positionRatio=0.9`、`cashRatio=0.1`；总资产 0 → 比率为 null；`cashAsOf` 正确传入；`PortfolioChanges`/`PortfolioHistory`/`PortfolioHealth` 数值不变。

### 6.2 界面（`app/test`）

1. `cash_dialog_test`：打开预填/新增一行/删除/改类型/实时合计；非法日期/负金额/重名错误显示且保存禁用；保存调用控制器并 toast、弹窗关闭；清空二次确认与 toast；取消不改配置；保存不触发 `_runJob`（注入假控制器/记录调用）。
2. `portfolio_page_test`：未配置现金时无两张卡、口径条原样、`cash-edit` 可打开弹窗；保存后出现两张卡且数字匹配；清空后恢复基线；过期提示显示与消失；800×600 与 1440×900 无溢出；`PortfolioSnapshotBar` 无新增字段/布局不变。

### 6.3 验收命令

- `cd packages/data; dart analyze lib test; dart test`（基线 209 passed / 3 skipped + 新增用例）
- `cd app; flutter analyze; flutter test`（基线 134 passed + 新增用例）
- `check-spec.ps1 -SpecDir .kiro/specs/v0.10-cash-position`：0 错误 0 警告，16 项验收标准全部被任务引用。
- 确认 `pubspec*`、Drift 表定义、`schemaVersion` 未改。

## 7. 风险与回滚

| 风险 | 处理 |
|---|---|
| 用户误以为现金自动随交易变化 | 弹窗说明 + 口径条明确「手工录入快照（截至 X）」；买/卖/分红不写现金 |
| 现金快照被用来算收益导致口径混乱 | 设计边界写明只用于 3 个派生展示值；TWR/健康/归因/决策代码不读 `cash`；单测断言既有字段不变 |
| 坏 JSON 或字段类型异常导致组合页崩溃 | `tryDecode` + `load` try/catch 回落 empty；不覆盖原值；组合页测试覆盖 |
| 日期过期导致「仓位比例」误导 | `isStale` 提示 + 文案显示截至日；仍按当前快照计算并明示 |
| 弹窗窄屏溢出 | 每项有界宽、`Wrap` 两行布局，800×600 widget 测试 |

**回滚**：删除 `app_meta['portfolio.cash']` 即回到未配置基线；代码层移除 `CashDialog`、组合页两张卡与 `PortfolioSnapshot` 可选字段即可，无 schema 变更与数据迁移。

## 8. 记录到决策日志的默认决定（DEC-031）

1. 现金采用**手工余额快照**（`app_meta['portfolio.cash']` JSON），不做流水账、不读 `家庭资产数据.xlsx`、不接银行/券商接口。
2. 现金只派生 `含现金总资产` / `仓位比例` / `现金比例`，不进入 TWR、收益、浮盈、归因、健康度、决策与回测。
3. 未配置现金时页面与测试逐项保持现状；入口常驻口径条，不新增导航页。
4. 数据日期可晚到今天为止；早于最新持仓日只提示不阻断；明细上限 50 条、名称 1–24 字不重名。
