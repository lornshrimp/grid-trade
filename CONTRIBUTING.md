# 开发约定（CONTRIBUTING）

本项目为单人维护的本地应用，但按规范驱动方式协作：需求 → 设计 → 任务 → 实现 → 验收 → 文档同步，每一步都留有可核对的记录。

## 1. 工作流

1. 新需求或改口径：先在 `.kiro/specs/<spec>/requirements.md` 写清验收标准（`N.M`），在 `design.md` 写方案，在 `tasks.md` 拆任务并给每条任务标 `_Requirements: N.M_`。
2. 实现：小步提交，一个提交只做一件事。
3. 验收：跑完整检查（见第 3 节），实数据验证结果写进 `docs/` 对应说明。
4. 收尾：勾选 `tasks.md` → 更新 `CHANGELOG.md` → 按 `.kiro/steering/documentation.md` 的同步清单更新文档 → 更新 `AGENTS.md` 进度摘要（如涉及阶段性结论）。

## 2. 提交规范

- 直接在 `main` 上线性提交（当前未启用远端协作；如需实验性大改动可开 `feature/<主题>` 分支后合并）。
- 提交信息：Conventional Commits，`<type>(<scope>): <中文摘要>`。
  - `type`：`feat` / `fix` / `docs` / `refactor` / `test` / `chore`
  - `scope`：`calc` / `data` / `m4` / `tracking` / `onboarding` / `docs` 等模块名
  - 例：`fix(calc): 缺失估值/对应指数/参考比例时按 PBIX BLANK 语义继续计算`
- 一个提交对应一个可验证的变更；生成物（`app/build/`、`_analysis/` 草稿、数据库文件）不入库。
- **红线：推送到 GitHub 的任何内容必须先脱敏。** 禁止推送真实交易流水、持仓、金额、收益率、成交编号、账户/券商/个人姓名、本机绝对路径、机器名、数据库与备份文件、`*.xlsx`、`*.pbix`、密钥、`tools/migration_data/*.csv`；文档、测试与示例统一使用合成示例值。推送前必须检查 `git diff --cached` 并运行敏感信息扫描；如旧历史含敏感内容，须先重写历史并清理远端对象再推送。

## 3. 提交前检查（缺一不可）

```powershell
cd app; flutter analyze ; flutter test
cd packages\core_models; dart analyze ; dart test
cd packages\core_calc; dart analyze ; dart test
cd packages\data; dart analyze ; dart test
pwsh -File tools\build_windows.ps1        # 涉及 app / 依赖 / 平台代码时必须
```

- 门槛：`analyze` 0 问题；全部测试通过（`data` 的 2 条实盘测试默认跳过，可选 `LIVE_MARKET=1` 验证）；Windows release 构建成功。
- 改了 `packages/data/lib/src/tables/tables.dart`：必须 `dart run build_runner build`，提升 `schemaVersion` 并在 `onUpgrade` 写迁移。
- 改了计算口径：必须同时核对 `compat` 对拍（`_analysis/parity/` 存在时）与 `v2` 决策结果，说明差异归因。

## 4. 代码约定（摘要）

- 依赖方向：`core_models ← core_calc ← data ← app`；`core_calc` 纯 Dart，禁止 Flutter / Drift / 网络。
- 导入 Material 用 `package:material_ui/material_ui.dart`；枚举成员不要叫 `index`；`setState` 内不要用箭头函数返回 Future。
- 口径只在 `core_calc` 实现一份，界面与查询层不得重算公式。
- 数据库路径统一走 `openAppDatabase`；新增服务从 `packages/data/lib/data.dart` 导出。
- 详细硬约束见 `.kiro/steering/tech.md`、`.kiro/steering/structure.md`。

## 5. 数据与隐私

- 「家庭财务」源目录（`%OneDrive%\Documents\家庭财务` 或 `GRID_TRADE_FINANCE_DIR`）只读，严禁写入、移动、删除；需要处理时先复制到项目目录（`_analysis/`）。
- 不把脱敏示例数据库文件（`*.sqlite*`）、备份文件、密钥、账号信息提交到 git；`tools/migration_data/*.csv`（PBIX 导出的品种维度与事件维度，即便不含流水与金额也属个人数据）**不入库**（已 `.gitignore`），需要时用 `tools/export_pbix_assets.py` 从自己的 PBIX 重新导出。
- 日志与错误信息不输出金额、股数、账号；新功能默认零上云、无遥测。
- 新增第三方二进制、vendored 源码、字体/图标或数据源时，同步更新 `THIRD_PARTY_NOTICES.md`（MIT 只覆盖作者编写的代码与文档）。

## 6. 文档同步

改了什么，就按 `.kiro/steering/documentation.md` 的「文档同步清单」更新对应文档：计算口径 → `docs/05` + spec design；表结构 → `docs/04`/`docs/06`；界面 → `docs/07`/`docs/09`；技术栈/命令 → `.kiro/steering/tech.md` + `README.md`；每次提交都写 `CHANGELOG.md`。

## 7. Spec 健康检查

```powershell
pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro\specs\v0.1-daily-advice
```

要求：无错误、无警告（验收标准全部被任务引用、任务全部出现在 waves 图、无重复/空章节）。