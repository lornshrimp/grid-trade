# v1.2 设计闭环（design-closure）— 设计（design）

> 状态：**全部完成（V0→V4 文档 + Wave 4 热修 + 复验 1 通过）**，2027-01-02。对应需求见同目录 `requirements.md`（需求 1–7）；任务拆分见 `tasks.md`（5 个 Wave，7 项任务：文档 4 个 Wave + Wave 4 热修 4.1–4.4，全部完成）。
> 依据：`docs/design/competitor-ui-research.md`（V0）、`docs/design/2027-01-02-direction.md`（V1 + §7）、`docs/design/v1.2-design-system.md`（V2 + §8）、`docs/design/SCREEN_SPEC.md`（逐屏规格）、`docs/design/review-v1.2.md`（V4）、`docs/design/prototypes/*`（V3 降级静态稿）。
> 硬约束：`app/lib` 内 UI 用 `import 'package:material_ui/material_ui.dart';`；禁 `SnackBar(`；**不新增第三方依赖**；**不改 `packages/`**；**不改任何 `Key(...)` 名称**；不再执行 `flutter clean`；中文路径下 Flutter 命令先 `subst X:` 或 `pwsh -File tools/build_windows.ps1`。

## 1. 总体思路

本 spec 是**纯文档 + 少量热修**的闭环 spec：把专家团流程里「V0 必做」和「V4 必评」两步补上，并把评审出的 3 条 P1 在 v1.2 范围内修掉。**不重开 `v1.2-visual-system` 的 31 条 AC**，只在其上追加两份文档与三条热修。

```
V0 competitor-ui-research.md ──► V1 方向卡 §7（回填）
                                      │
V2 v1.2-design-system.md §8 ◄─────────┤
                                      ▼
V3 prototypes/*.html|png（降级）+ SCREEN_SPEC.md
                                      ▼
V4 review-v1.2.md（UI-01…07） ──► Wave 4 热修（UI-01/02/04）──► 复验 1 转绿
                                      │
                                      └► v1.3 承接（UI-06 暗色 / UI-03 / UI-07 / 窄屏走查）
```

## 2. 交付物清单

| 路径 | 阶段 | 状态 |
| --- | --- | --- |
| `docs/design/competitor-ui-research.md` | V0 | 已落盘 |
| `docs/design/2027-01-02-direction.md` §7 | V1 回填 | 已追加 |
| `docs/design/v1.2-design-system.md` §8 | V2 回填 | 已追加 |
| `docs/design/prototypes/portfolio-{main,empty,loading,error}.{html,png}` | V3 降级 | 已产出（1440×900） |
| `docs/design/SCREEN_SPEC.md` | V3 规格 | 已落盘（11 节） |
| `docs/design/review-v1.2.md` | V4 | 已落盘（4 P1 / 3 P2） |
| `docs/handoff/DECISIONS.md`、`docs/handoff/2027-01-02-design-closure.md` | 交接 | 已落盘 |
| `app/lib/src/trade_colors.dart`（或 `brief_page.dart`）色值 | 热修 UI-01 | **已完成**（`upOnSoft #A34A18` / `downOnSoft #276B44`；`brief_page._kindChip` 改用） |
| 8 处 `circular(10)` → token | 热修 UI-02 | **已完成**（6 处 `V2Radius.md` + 2 处 `V2Radius.pill`；`ErrorPanel` padding `V2Space.md`） |
| `widgets/loading/track_loading.dart` + 骨架 shimmer 的 `disableAnimations` | 热修 UI-04 | **已完成**（`TrackSpinner` 静态圆环 / `TrackProgress` 静态条；`track_loading_test.dart` 4 测） |

## 3. V3 降级路径（为何这样处理）

- **为什么降级**：Ardot 连接器在本环境不可用（`mcp__ardot__*` 不可调），无法读/建画布。`references/ardot-design-workflow.md` §4 要求：**强制降级，不得编造链接/ID，不得用 ASCII 线框冒充**。
- **降级 5 步**（已执行）：
  1. 用 token 写单文件 HTML（CSS 变量 = `V2Colors`）；
  2. Edge headless 1440×900 渲染 4 张 PNG；
  3. 另附 `SCREEN_SPEC.md`（布局 / 组件 / 状态矩阵 / 文案 / token 映射 / 交互与响应式）；
  4. 交付**显著标注**「Ardot 连接器不可用，本图为降级静态稿；连接器恢复后应回到 Ardot 补画正式设计稿」；
  5. 恢复后：回 Ardot 补画正式稿 → 替换 `SCREEN_SPEC.md` §0 替代链接 → **重跑 V4**（保留本次初查为「降级稿版」记录）。
- **像素校验方式**：`PIL` 读 PNG 取 `(W,H)`、按行采样主色、定位 `#4475A7` 出现区间；已在 4 张上全部执行（主路径：页头 0–56、子导航下沿 ≈320、右边距 24、active marker y=53..90）。

## 4. 逐屏规格要点（详见 `SCREEN_SPEC.md`）

- 首屏顺序：页头 → 结论条 → 4 主数字 → 下一步 → 粘性子导航（≤370px）→ 体检 → 明细；**结论在前、数字在后**（V0 `S-02`）。
- 主按钮唯一：页头 `↻ 同步行情并计算`（空态 / 错误态各自 1 个主按钮）。
- 状态矩阵 11 行：默认 / 空·首次 / 空·无结果 / 空·清空 / 加载 / 成功 / 失败 / 部分失败 / 无权限 / 离线 / 极限数据；无权限 N/A（单机自用无登录）。
- 对比度实测表：除 UI-01（4.37 / 4.44）外全部 ≥4.5:1；边框 1.33:1 记 P2（已知取舍）。

## 5. Wave 4 热修设计（可执行）

### 5.1 UI-01 买卖 chip 对比度

- 现状：`app/lib/src/trade_colors.dart` `_red=#B4541F`、`_green=#2E7D4F`、`_redBg=#FBEEE6`、`_greenBg=#E9F3EC`；`brief_page.dart:412-426` 的 `_kindChip` 用 `(trade.upBg, trade.up)` / `(trade.downBg, trade.down)` 作底 / 字。
- 方案 A（**推荐**，改动最小、保留 soft 语言）：在 `TradeColors` 增 `upOnSoft` / `downOnSoft` 两个常量：`#A34A18`（on `#FBEEE6` = 5.20:1）、`#276B44`（on `#E9F3EC` = 5.65:1），`_kindChip` 取这两个作前景。`up/down` 本体与所有既有断言不动。
- 方案 B：chip 改白底 + `up/down` 原色（4.97 / 5.05），不加常量。
- 验证：`trade_colors_test.dart` 增 2 条 `contrastRatio(upOnSoft, upBg) >= 4.5` 与 `contrastRatio(downOnSoft, downBg) >= 4.5`；既有 6 条 hex 断言不变（方案 A 不改 `_red/_green`）。
- 注意：`intl` 方案只对调 `up/down` 与 `upBg/downBg`，`upOnSoft/downOnSoft` 也必须随之对调。

### 5.2 UI-02 圆角 10 清零

- 8 处 `BorderRadius.circular(10)`（`ui_error.dart:160`、`brief_page.dart:423`、`dashboard_page.dart:609,1218`、`portfolio_page.dart:1677`、`review_page.dart:142`、`freshness_bar.dart:96`、`index_link_batch_dialog.dart:650`）→ 胶囊类（chip / pill）用 `BorderRadius.circular(V2Radius.pill)`（999）；面板类（`ErrorPanel` 等）用 `BorderRadius.circular(V2Radius.md)`（8）。
- `ErrorPanel` `padding: const EdgeInsets.all(14)` → `EdgeInsets.all(V2Space.md)`（12）。
- 验证：`grep -rn "circular(10)" app/lib` 输出为空；`flutter test` 全绿（`ui_error_test.dart` 等断言不含具体半径的照过）。

### 5.3 UI-04 减少动效

- `widgets/loading/track_loading.dart` 中 `CircularProgressIndicator` / `LinearProgressIndicator`：当 `MediaQuery.maybeDisableAnimationsOf(context) == true` 时，替换为静态占位（保留尺寸与语义，不旋转 / 不流动），或给 indeterminate 指示器传 `value: null` 以外的方式无法停动画时用静态 `Container` 占位。
- 静态稿 `portfolio-loading.html:54` 已写媒体查询；Flutter 侧对应 `MediaQuery.disableAnimations`。
- 验证：新增 widget 测试，`MediaQuery(data: MediaQueryData(disableAnimations: true), child: ...)` 下断言没有 `CircularProgressIndicator` 处于动画状态（按实际实现选择断言方式）。

## 6. 冲突处理

| # | 冲突 | 处理 |
| --- | --- | --- |
| 1 | `v1.2-visual-system` 已 18/18 全 `[x]`，是否重开 | **不重开**：新 spec `v1.2-design-closure` 承接；`v1.2-visual-system` 的 31 AC / 18 任务不动（保持 `check_spec.py` 通过） |
| 2 | `tokens.dart` 的 `up/down` 与 `upSoft/downSoft` 组合 <4.5 | 新增 `upOnSoft/downOnSoft`（方案 A）；`up/down` 本体不变；在 `review-v1.2.md` 记 UI-01 并做复验 |
| 3 | `docs/blueprint/PRODUCT_BLUEPRINT.md` 不存在 | 交接报告按 `[assumption]` 以 `.kiro/steering/product.md` 为准并写明；不新建蓝图文件 |
| 4 | 暗色主题（UI-06）是否本轮做 | **不做**：v1.2 范围明写「只做浅色」；记 P1 并转 v1.3，`SCREEN_SPEC` §10 该行保持 `[ ]` |
| 5 | 交付是「文档」还是「要改代码」 | 本轮 user 请求是「竞品分析 + 更新界面设计方案 + spec 三件套」→ 文档与 spec 交付；热修作为 Wave 4 任务登记，**不在本轮擅自改代码**（留待下一步） |
| 6 | 引擎 `ui-ux-pro-max` 未运行 | 方向已定、不重新选型；在方向卡 §7.1 明写「未使用引擎」及原因 |

## 7. 决策（`docs/decision-log.md`）

- **DEC-043**：V0 竞品研究落盘 + Ardot 不可用走降级静态稿路径（4 组 HTML+PNG + `SCREEN_SPEC.md`，显著标注）。
- **DEC-044**：界面规格落盘 `docs/design/SCREEN_SPEC.md`（模板 11 节 + 状态矩阵 + 实测对比度表）。
- **DEC-045**：新建 `v1.2-design-closure` spec 承接 V0→V4 闭环 + Wave 4 热修，不重开 `v1.2-visual-system`。
- （Wave 4 落地时再补）热修色值（`upOnSoft #A34A18` / `downOnSoft #276B44`）与圆角处理。

## 8. 验证计划

- 文档：`check_spec.py` 全 spec 0 error；`v1.2-design-closure` 任务数 / AC 计数正确；所有新文件不含本机绝对路径与真实资产数字（`git diff` 检查）。
- 静态：`flutter analyze` 0 issue。
- 测试：`flutter test` 全量（既有 155 + Wave 4 新增）；`packages/*` 零改动（`git status` 不含）。
- 渲染：4 张 PNG 存在且尺寸 1440×900；像素校验记录在 `docs/handoff/2027-01-02-design-closure.md`。
- 人走：真实显示器 6 页点检与窄屏视觉走查**本轮未做**（RDP 会话窗口不同步），登记为 v1.3。
