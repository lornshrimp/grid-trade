# v1.2 设计闭环（design-closure）— 任务（tasks）

> 状态：**全部完成（4/7 文档 + Wave 4 热修 4.1–4.4）**，2027-01-02。复验 1 通过：`flutter analyze` 0 · `flutter test` 158 全绿。
> 前置：`v1.2-visual-system` 18/18（不重开）、`v1.1-valuation-autolink` 23/23。
> 执行约定：中文路径下 Flutter 命令先 `subst X:` 到仓库或用 `pwsh -File tools/build_windows.ps1`；`app/lib` 内 UI 用 `import 'package:material_ui/material_ui.dart';`；禁止 `SnackBar(`；**不新增第三方依赖**；**不改 `packages/`**；**不改任何 `Key(...)` 名称**；不再执行 `flutter clean`。
> 验收引用：每项任务末尾 `_Requirements: N.M_` 指向 `requirements.md` 的验收标准；Wave 4 每项完成后跑 `flutter analyze` 与 `flutter test` 再勾选。
> 降级提醒：V3 为本环境 Ardot 不可用时的**降级静态稿**，不是正式设计稿；连接器恢复后回 Ardot 补画并重跑 V4。

## Wave 0：V0 竞品研究（需求 1、2）

- [x] 0.1 创建 `docs/design/competitor-ui-research.md`
  _Requirements: 1.1, 1.2, 1.3_
  - 8 节：元信息与方法边界 → 竞品清单（5 直接 + 3 隐性替代，每行「是否实测=否」+ 公开来源）→ 逐家 9 维度解剖（推断处 `[assumption]`）→ 长板/短板表（每家 4+4）+ 共识长板 + 独特亮点 → 超越点表（吸收 / 怎么验证 / 是否差异化）+ 人无我有 / 人有我优 / 不追的点 → 定位反证三问 → 借鉴清单 L-01…L-10 / A-01…A-08 / S-01…S-06 → 待确认未实测（`[assumption]` + 验证方式）→ 闭环核对全 `[x]`。
  - 约束：不编造截图 / 评分 / 用户数字。

- [x] 0.2 回填方向卡 §7
  _Requirements: 2.1, 2.2_
  - `docs/design/2027-01-02-direction.md` 追加 §7：元信息补全（竞品研究路径 / 一句话定位 / 核心任务前 3 / 情绪目标 / 引擎检索记录「未使用 ui-ux-pro-max」）、长板→怎么吸收表、要避开的坑 6 条、定位三问结论、一致性自检、下一步。
  - 结论「方向不变」明写。

## Wave 1：V3 降级静态稿（需求 3）

- [x] 1.1 写 4 份 HTML（`docs/design/prototypes/portfolio-{main,empty,loading,error}.html`）
  _Requirements: 3.1, 3.2, 3.3_
  - 全部 1440×900；CSS 变量只用 `v1.2-design-system.md` 的 token 色值；主路径含侧栏 / 页头 / 结论条 / 4 主数字 / 下一步 / 子导航 / 体检 / 明细 / 状态条；加载骨架 6 段与真实同构 + `prefers-reduced-motion`；错误态为 ErrorPanel 三问 + 重试 + 去数据页。

- [x] 1.2 渲染 PNG 并像素校验
  _Requirements: 3.4_
  - Edge headless `--headless=new --screenshot=... --window-size=1440,900 --force-device-scale-factor=1`；PIL 校验尺寸与主色（主色 `#F6F7F9`/`#FFFFFF`/`#EDEFF3`/`#4475A7`）；删除 `_probe.*` 临时文件。

- [x] 1.3 降级标注
  _Requirements: 3.5_
  - 方向卡 §7、设计系统 §8、`SCREEN_SPEC.md` §0 顶部、`review-v1.2.md` 文首、本 tasks、交接报告与提交信息均显著写入「Ardot 连接器不可用，本图为降级静态稿；连接器恢复后应回到 Ardot 补画正式设计稿」。

## Wave 2：界面规格与 V4 评审（需求 4、5）

- [x] 2.1 创建 `docs/design/SCREEN_SPEC.md`
  _Requirements: 4.1, 4.2, 4.3_
  - 11 节齐全；状态矩阵 11 行；对比度表为纯 Python WCAG 公式实测（含 UI-01 不达标两行标红）；Key / 尺寸对照源码。

- [x] 2.2 创建 `docs/design/review-v1.2.md`
  _Requirements: 5.1, 5.2, 5.3_
  - 范围表（含未评项）→ 逐类（§2 问题清单 §2–§9）→ 问题单 `UI-01…UI-07`（含证据 / 级别 / 改法 / 状态）→ 复验结论表（初查「不通过」）→ 范围外转 v1.3。

- [x] 2.3 更新设计系统与方向卡（V7）
  _Requirements: 5.1, 7.2_
  - `v1.2-design-system.md` 文首补 V0 / 屏幕规格 / 降级稿 / V4 路径，末尾加 §8（竞品对照 + V7 落盘 + V4 摘要 + 与验收口径关系）；方向卡 §7.6 补指向。

## Wave 3：台账与交接（需求 7）

- [x] 3.1 `docs/decision-log.md` 补 DEC-043 / 044 / 045 并同步索引表
  _Requirements: 7.2_

- [x] 3.2 `docs/README.md` 登记新文件；`AGENTS.md` / `CHANGELOG.md` / `.kiro/steering/structure.md` / `README.md` 同步
  _Requirements: 7.2_

- [x] 3.3 创建 `docs/handoff/DECISIONS.md` 与 `docs/handoff/2027-01-02-design-closure.md`
  _Requirements: 7.1_
  - 交接报告含：全景态势、安全审计四道闸门、产品蓝图对照（`docs/blueprint/PRODUCT_BLUEPRINT.md` 不存在 → `[assumption]` 以 `.kiro/steering/product.md` 为准）、验收与遗留。

## Wave 4：v1.2 热修（需求 6，**已完成**）

- [x] 4.1 修 UI-01：买卖 chip 对比度 ≥4.5（新增 `upOnSoft #A34A18` / `downOnSoft #276B44`，`trade_colors_test` 加断言）
  _Requirements: 6.1_
  - 方案 A（推荐）：`TradeColors` 加两常量并在 `_kindChip` 使用；`intl` 同步对调。
  - 验证：`contrastRatio(upOnSoft, upBg) >= 4.5`、`contrastRatio(downOnSoft, downBg) >= 4.5`；`flutter test` 全绿。

- [x] 4.2 修 UI-02：8 处 `circular(10)` → token，`ErrorPanel` padding 14 → 12
  _Requirements: 6.2_
  - 面板类 → `V2Radius.md`；胶囊类 → `V2Radius.pill`；不改 `Key` / 文案。
  - 验证：`grep -rn "circular(10)" app/lib` 为空；`flutter test` 全绿。

- [x] 4.3 修 UI-04：减少动效接线（`disableAnimations` → 静态骨架 / 静态指示器）+ 测试
  _Requirements: 6.3_
  - 验证：新增 widget 测试在 `MediaQueryData(disableAnimations: true)` 下无动画；`flutter analyze` 0。

- [x] 4.4 复验并回填 `review-v1.2.md` §4「复验 1」行（UI-01/02/04 → 已复验通过）
  _Requirements: 6.4_

## 交付顺序

- 建议提交：`docs(design): V0 竞品研究 + 方向卡竞品对照` → `docs(design): V3 降级静态稿（4 屏）+ SCREEN_SPEC + V4 评审 + 设计系统 V7` → `docs(spec): v1.2-design-closure 三件套 + 交接台账` →（Wave 4）`fix(ui): UI-01 对比度 + UI-02 圆角 + UI-04 减少动效`。
