---
inclusion: always
---

# 文档规范（Documentation）

## 文档体系

| 类型 | 位置 | 作用 | 更新时机 |
|---|---|---|---|
| 入口说明 | `README.md` | 定位、现状、文档索引、快速开始 | 里程碑/流程变化时 |
| 变更记录 | `CHANGELOG.md` | 按版本记录新增/修复/变更（Keep a Changelog 风格） | 每次功能或修复提交 |
| 开发约定 | `CONTRIBUTING.md` | 提交规范、验收门槛、文档同步清单 | 流程变化时 |
| 项目规范 | `.kiro/steering/*.md` | AI 与开发者共用的硬约束（产品/技术/结构/文档） | 技术栈、口径、结构变化时 |
| 需求与任务 | `.kiro/specs/<spec>/` | 可执行需求（验收标准）+ 设计 + 勾选任务 | 需求变更或任务完成时 |
| 解析与基线 | `docs/01`–`docs/03` | PBIX 算法解析、需求基线、技术方案 | 基线变更时（需注明版本） |
| 里程碑说明 | `docs/04`–`docs/09` | 每个里程碑/专题的实现说明与验证记录 | 追加新文档，不改写历史 |
| 现状与规范化 | `docs/00-…` | 盘点结论、遗留问题、待决策项 | 正规化/复盘时 |
| 索引 | `docs/README.md` | 文档清单与状态 | 新增文档时 |

## 写作约定

- 语言：中文；结论先行，能用表格/清单就不用长段落。
- 每个文档顶部给一行「定位 / 状态 / 日期」；历史里程碑文档不改正文，过时处写「以 XX 为准」。
- 文档内数字、路径、文件名必须与代码/文件系统一致；引用其他文档用相对路径 `docs/xx-….md`。
- 不写密钥、令牌、真实账号/金额明细等隐私数据。
- 代码围栏必须成对闭合；不留空标题或半截章节。

## 需求编号与追溯

- `docs/02-需求基线.md` 使用 `R-01 … R-55` 作为业务需求编号（基线来源，不重排）。
- `.kiro/specs/*/requirements.md` 使用「需求 N + 验收标准 N.M」；每条验收标准必须被至少一个 `tasks.md` 任务的 `_Requirements: N.M_` 引用。
- 任务完成后勾选 `- [x]`，并同步更新 `CHANGELOG.md` 与相关 `docs/` 说明。

## 文档同步清单（改完代码/口径后逐项核对）

| 改动 | 必须同步 |
|---|---|
| 新增/修改计算口径或内核公式 | `docs/05`（口径）、`.kiro/specs/v0.1-daily-advice/design.md`、`CHANGELOG.md`、对拍/单测 |
| 改表结构或数据流 | `docs/04`/`docs/06`、`structure.md` 目录地图（如新增模块）、`CHANGELOG.md` |
| 改界面页面或导航 | `docs/07`/`docs/09`、`README.md` 快速开始（如流程变化）、`CHANGELOG.md` |
| 改技术栈/依赖/构建命令 | `.kiro/steering/tech.md`、`docs/03` 偏差说明、`README.md` |
| 完成 Spec 任务 | `tasks.md` 勾选、`CHANGELOG.md`、必要时 `AGENTS.md` 进度摘要 |
| 新增文档 | `docs/README.md` 索引 + `README.md` 文档表 |

## AGENTS.md 的定位

`AGENTS.md` 是给不读取 `.kiro` 的 AI 工具用的摘要入口，保留既有进度记录与构建约束；新的通用规范以 `.kiro/steering/` 为准，二者冲突时以 `.kiro/steering/` 与代码现状为准，并回写修正 AGENTS.md。