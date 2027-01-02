---
inclusion: always
---

# 工程结构规范（Structure）

## 目录地图

```text
智能量化网格交易/
├─ .kiro/
│  ├─ steering/                 # 项目规范（product / tech / structure / documentation，always 生效）
│  └─ specs/                    # Spec 三件套（requirements / design / tasks）
│     ├─ v0.1-daily-advice/     # v0.1 盘后建议闭环（已交付 + 收尾待办）
│     ├─ v0.2-review-backtest/  # v0.2 复盘看板完善 + 回测
│     ├─ v0.3-multiplatform/    # v0.3 macOS / Android / iOS
│     ├─ v1.2-design-closure/   # v1.2 设计闭环（V0→V4 文档已交付；Wave 4 热修待做）
│     └─ v1.3-dark-and-polish/  # v1.3 暗色与收尾（12/12 已完成 2027-01-02：暗色接线 + UI-03/UI-07 + 文档台账；走查遗留）
├─ docs/                        # 项目文档（编号 NN-主题.md，索引见 docs/README.md）
│  ├─ design/                   # v1.2 设计：direction（方向卡）/ design-system（设计系统）/ competitor-ui-research（V0）/
│  │                            #   SCREEN_SPEC（逐屏规格）/ review-v1.2（V4 评审）/ prototypes（V3 降级静态稿 html+png）
│  ├─ handoff/                  # 交接：DECISIONS.md（D-xx）、YYYY-MM-DD-<task>.md 交接报告
│  ├─ 00-项目现状盘点与规范化记录.md
│  ├─ 01-PBIX解析与算法说明.md
│  ├─ 02-需求基线.md
│  ├─ 03-技术方案.md
│  └─ 04…09-里程碑与专题说明.md
├─ app/                         # Flutter 应用（windows / macos / android / ios 壳 + lib/ + test/）
│  └─ lib/
│     ├─ main.dart              # 入口 + AppShell + 状态条
│     └─ src/
│        ├─ app_controller.dart # ChangeNotifier：编排导入/同步/计算/建议/参数
│        ├─ format.dart         # 数字/金额/比例/日期格式
│        ├─ pages/              # portfolio / dashboard / review / data / params / more（6 页）
│        ├─ theme/              # v1.2 设计系统：tokens.dart（颜色/间距/圆角/字号）、app_theme.dart（唯一 appTheme()）
│        └─ widgets/            # empty_state / stat_pill / loading/track_loading（TrackSpinner/TrackProgress/TrackLoading）
│                               #  + add_tracked_dialog、line_chart、top_toast、freshness_bar 等
├─ packages/
│  ├─ core_models/lib/src/      # enums.dart、calc_params.dart（CalcParams 38 字段）
│  ├─ core_calc/lib/src/        # calendar / ledger / indicators / thresholds / decision / backtest / valuation_percentile / valuation_algo
│  └─ data/lib/src/
│     ├─ tables/tables.dart     # Drift 表定义（26 张）
│     ├─ database.dart          # openAppDatabase（PRAGMA、WAL、schemaVersion=4/迁移）
│     ├─ importers/             # xlsx_reader、csv_reader、excel_importers
│     ├─ import_service.dart / migration_service.dart
│     ├─ market/                # eastmoney_provider、market_models、market_sync（qfq 指纹对账）
│     ├─ valuation/             # danjuan_provider、auto_valuation_service、valuation_algo_settings
│     └─ calc/                  # calc_pipeline、suggestion_service、tracking_service、
│                               # instrument_catalog、calc_queries、link_providers、auto_index_link_service
├─ tools/                       # build_windows.ps1、export_pbix_assets.py、export_pbix_parity.py、migration_data/
├─ _analysis/                   # PBIX 解析草稿区（不入库，不删）
├─ AGENTS.md                    # 面向 AI 助手的项目摘要（与 .kiro 同步）
├─ README.md / CHANGELOG.md / CONTRIBUTING.md
└─ .gitignore
```

## 分层与职责

| 层 | 位置 | 职责 | 不得做的事 |
|---|---|---|---|
| 模型 | `packages/core_models` | 枚举、参数模型（`CalcParams`、`CalcMode`） | 依赖 Flutter / IO |
| 计算内核 | `packages/core_calc` | 纯函数：日历/账本/指标/阈值/决策 | 依赖 Flutter / Drift / 网络 |
| 数据层 | `packages/data` | 表结构、迁移、导入导出、行情适配、管线物化、查询服务 | 依赖 Flutter；在 UI 里拼接业务口径 |
| 表现层 | `app/` | 页面、弹窗、状态编排 | 直接写 SQL 或重算指标公式 |
| 脚本 | `tools/` | 构建脚本、PBIX 资产导出与迁移 CSV | 依赖运行时 Python 环境（仅离线一次性脚本可用） |

## 命名约定

- Dart 文件 `snake_case.dart`；类 `UpperCamelCase`；表/列/服务遵循现有 Drift 命名（表名复数：`dim_instruments`、`fact_trades`、`suggestion_versions`、`calc_states`）。
- 文档：`docs/NN-主题.md`（两位序号递增，不重用废号）；Spec 目录 `v<版本>-<kebab-case>`。
- 提交：Conventional Commits，`<type>(<scope>): <中文摘要>`，type ∈ feat / fix / docs / refactor / test / chore，scope 常用 `calc` / `data` / `m4` / `tracking` / `onboarding` / `docs`。
- 中文命名仅用于文档与说明；代码标识符一律 ASCII（领域缩写沿用现状：`qfq`、`ckbl`、`basePR`、`U`）。

## Spec 与文档组织

- Spec 位于 `.kiro/specs/<spec-name>/`，三件套齐全：`requirements.md`（验收标准编号 `N.M`）、`design.md`、`tasks.md`（`- [ ] N.M` + `_Requirements: N.M_` + Task Dependency Graph waves JSON）。
- 里程碑过程记录保留在 `docs/04`–`docs/09`（历史事实，不改写；过时内容在文首标注「以 … 为准」）。
- 文档事实来源优先级：**代码现状 > `.kiro/steering` > `docs/02` 需求基线 / `docs/03` 技术方案 > 旧里程碑说明**；冲突时以代码为准并回写文档。
- 事件/变更记录统一写入 `CHANGELOG.md`；规范化的遗留问题与待决策项记录在 `docs/00-项目现状盘点与规范化记录.md`。
## v1.1 增补（2027-01-02）

- `app/lib/src/widgets/`：`index_link_batch_dialog.dart`（在线自动评估模式）、`index_link_dialog.dart`（解除锁定 / 来源标识）；`app/lib/src/pages/data_page.dart` 估值卡自动摘要 + `Key('valuation-manual-advanced')` 折叠区。
- `packages/data/lib/src/valuation/`：`danjuan_provider.dart`（蛋卷公开估值接口适配）、`auto_valuation_service.dart`（自动估值入库与节流）、`valuation_algo_settings.dart`（`app_meta` 估值键与代理映射）。
- `packages/data/lib/src/calc/`：`link_providers.dart`（F10 基金档案 / 行业 provider 与解析纯函数）、`auto_index_link_service.dart`（自动关联决策树与相关性兜底）。
- `packages/core_calc/lib/src/`：`valuation_percentile.dart`（滚动分位 / pbPrimary 判定）、`valuation_algo.dart`（`ValuationAlgo` / `resolveValuationLowRate`）。
- `packages/data/tool/compare_valuation_algos.dart`：只读新旧口径对比脚本。

## v1.2 增补（2027-01-03）

- 视觉体系在 `app/lib/src/theme/`：`tokens.dart`（`V2Colors` / `V2Space` / `V2Radius` / `V2Type` + `contrastRatio` / `hueOf` / `hueDistance`）、`app_theme.dart`（`appTheme({brightness})` 是全应用唯一 `ThemeData` 来源，浅色启用、暗色表预留）。
- `app/lib/src/widgets/`：`empty_state.dart`（统一空态）、`stat_pill.dart`（状态徽标）、`loading/track_loading.dart`（加载三态唯一出口；页面内不得再出现 `CircularProgressIndicator` / `LinearProgressIndicator`）。
- 规则：页面代码不写 `fontSize:` 字面量（走 `textTheme` 6 档）；提示只用 `showTopToast`（禁 `SnackBar(`）；不新增第三方依赖、不改 `packages/`、不改既有 `Key(` 名称。
- 守卫测试：`app/test/trade_colors_test.dart`（色值/对比度/色相/无 fontSize）、`loading_and_toast_source_test.dart`、`data_table_theme_test.dart`、`first_screen_test.dart`。
