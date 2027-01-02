# 交接决策台账（DECISIONS）

> 用途：`kiro-handoff-orchestration` 的「决策台账」——把本轮需要用户拍板的事项先给**专业建议**，**建议即默认**（用户未提不同意见即生效）。
> 口径：与 `docs/decision-log.md` 的 `DEC-xxx` 一一对应（这里用 `D-xx` 编号，字段：问题 / 选项 / 建议 / 业务后果 / 状态 / 用户反馈 / 最终结论 / 落地位置）。
> 状态取值：`默认采用`（未收到反对，按建议执行）/ `用户改选` / `待确认`。
> 本轮范围：`v1.2-design-closure`（V0 竞品研究 + 方向卡回填 + V3 降级静态稿 + SCREEN_SPEC + V4 评审 + 落地文档与 spec）。
> **后续**：2027-01-02 用户指令「先做 Wave 4.1–4.3 热修，做完再重跑 V4」→ D-06 状态转「用户拍板·已执行」，V4 复验 1 通过。

## 台账总表

| 编号 | 关联 DEC | 问题（一句话） | 建议（=默认） | 状态 | 用户反馈 |
| --- | --- | --- | --- | --- | --- |
| D-01 | DEC-043 | Ardot 连接器不可用时，V3 怎么交 | 走强制降级：4 组 HTML+PNG 静态稿 + `SCREEN_SPEC.md`，显著标注「降级静态稿」，恢复后回 Ardot 补画并重跑 V4 | 默认采用 | 未见反对（本会话未收到不同意见） |
| D-02 | DEC-044 | 逐屏规格放哪、是否与设计系统合并 | 新增 `docs/design/SCREEN_SPEC.md`（模板 11 节 + 状态矩阵 + 实测对比度表），设计系统不合并 | 默认采用 | 未见反对 |
| D-03 | DEC-045 | 承接 V0→V4 闭环与热修：新建 spec 还是重开 `v1.2-visual-system` | 新建 `.kiro/specs/v1.2-design-closure/`（7 项任务）；`v1.2-visual-system` 31 AC / 18 任务不动 | 默认采用 | 未见反对 |
| D-04 | DEC-046 | V4 评审出的 3 条 P1 是否本轮顺手改代码 | 本轮只交文档与 spec；UI-01/02/04 登记为 Wave 4 待做并给改法与验证；UI-06（暗色）转 v1.3 | 默认采用 | 未见反对 |
| D-05 | —（本轮内，无独立 DEC） | 方向卡定位三问里「取代」一问的诚实风险怎么写 | 写「通过（有前置）」，并明写竞品的实时盘口与交易闭环我们没有、且 `product.md` 主动放弃；不粉饰 | 默认采用 | 未见反对 |
| D-06 | DEC-046 | 是否现在执行 Wave 4 热修（UI-01/02/04）并重跑 V4 | 是：改 `app/lib` + 测试 + 复验表转绿 | **用户拍板·已执行**（2027-01-02） | 用户原话「先做 Wave 4.1–4.3 热修，做完再重跑 V4」 |
| D-07 | DEC-048 | `UI-06` 暗色 + `UI-03/07` P2 + 窄屏走查：是否立 `v1.3` spec | 另立 `v1.3-dark-and-polish`（4 Wave / 12 任务），不重开已完成的 v1.2 两个 spec | **用户拍板·已执行**（2027-01-02；12/12 任务已勾，`5b46ab1`；见 `docs/handoff/2027-01-02-v1.3-dark.md`） | 用户原话「可以，按 D-07 把 v1.3 立成新的 spec 三件套」 |

---

## D-01 Ardot 连接器不可用时，V3 怎么交

- **问题**：`ui-ux-design-system` 硬规则要求 V3 设计图，但本环境 Ardot 连接器不可用（无法读/建画布）；是等连接器恢复还是降级交付。
- **选项**：
  - A（建议）：按 `references/ardot-design-workflow.md` §4 **强制降级**——用 token 写 4 组 HTML、Edge headless 1440×900 渲染 PNG、另附 `SCREEN_SPEC.md`，交付**显著标注**「Ardot 连接器不可用，本图为降级静态稿；连接器恢复后应回到 Ardot 补画正式设计稿」。
  - B：等连接器恢复再出 V3——本轮交付不完整、V4 无从评。
  - C：用 ASCII 线框代替——流程明令禁止，且不可评审。
- **建议（默认）**：A。理由：V0 / V1 / V2 已有，缺的只是「看得见的图」；静态稿能定死结构、层级、文案、状态，恢复后回补正式稿不返工。
- **业务后果**：交付里出现 4 张 PNG，但它们**不是最终视觉稿**；下一轮 Ardot 恢复后要补画并重跑 V4。不影响口径、不影响代码。
- **状态**：默认采用。
- **用户反馈**：未见反对。
- **最终结论**：A，已执行（`docs/design/prototypes/*`、`docs/design/SCREEN_SPEC.md`）。
- **落地位置**：`docs/design/competitor-ui-research.md`、`docs/design/prototypes/`、`docs/design/SCREEN_SPEC.md` §0；`docs/design/2027-01-02-direction.md` §7；`docs/design/v1.2-design-system.md` §8；`.kiro/specs/v1.2-design-closure/requirements.md` 需求 3。

## D-02 逐屏规格放哪、是否与设计系统合并

- **问题**：`v1.2-design-system.md` 已有 token / 组件 / 线框，但缺「状态矩阵 / 文案 / 可测验收 / 对比度实测」。
- **选项**：
  - A（建议）：新增 `docs/design/SCREEN_SPEC.md`（按 `screen-design-spec-template.md` 11 节），设计系统保留为设计系统，不合并。
  - B：塞进设计系统——单文件过长、职责混。
  - C：只更新 `docs/ux-guidelines.md`——那是通则，不是逐屏规格。
- **建议（默认）**：A。理由：模板规定「每个关键页面一份」，组合页是唯一首屏主面板，先做它；后续页照此补。
- **业务后果**：多一个文件；但「程序员不问人就能做、测试照着能验」有了直接依据。
- **状态**：默认采用。
- **用户反馈**：未见反对。
- **最终结论**：A，已执行（`docs/design/SCREEN_SPEC.md`，组合页 v1.2-r1）。
- **落地位置**：`docs/design/SCREEN_SPEC.md` 全文；`docs/design/v1.2-design-system.md` 文首指引；`docs/README.md` 索引新行。

## D-03 承接 V0→V4 闭环与热修的 spec 形态

- **问题**：用户要求「创建或更新相应 SPEC 三件套」——是更新已 18/18 的 `v1.2-visual-system`，还是新建。
- **选项**：
  - A（建议）：新建 `.kiro/specs/v1.2-design-closure/`（需求 1–7、23 条 AC；任务 7 项：Wave 0–3 文档 4/4 完成、Wave 4 热修 3/3 未做），`v1.2-visual-system` 保持 31 AC / 18 任务原样。
  - B：在 `v1.2-visual-system` 上追加需求 9–12——会把 18/18 变成未完成，`check_spec.py` 的「全部任务已勾选」结论丢失，且历史交付被改。
  - C：不建 spec 只更新文档——不满足用户要求。
- **建议（默认）**：A。理由：V0/V4 是「流程闭环 + 评审热修」，与「外观重设计」是两件事；分开后两边都可用 `check_spec.py` 校验通过。
- **业务后果**：spec 目录从 20 个变 21 个；`v1.2-visual-system` 的 31 AC / 18 任务仍需被 `v1.3` 尊重（不重开）。
- **状态**：默认采用。
- **用户反馈**：未见反对。
- **最终结论**：A，已执行；`check_spec.py --spec v1.2-design-closure` 校验通过（23 条验收标准 / 15 个任务 / 已完成 11 / 未完成 4）。
- **落地位置**：`.kiro/specs/v1.2-design-closure/{requirements,design,tasks}.md`；`docs/decision-log.md` DEC-045。

## D-04 V4 评审出的 3 条 P1 是否本轮一并改代码

- **问题**：评审发现 **UI-01**（买卖 chip 4.37 / 4.44 < 4.5）、**UI-02**（`circular(10)` 残余 8 处）、**UI-04**（减少动效未接线），都在 v1.2 范围内可热修——要不要本轮顺手改掉。
- **选项**：
  - A（建议）：本轮只交文档与 spec；三条登记为 `v1.2-design-closure` Wave 4 待做，并给具体改法（UI-01 加 `upOnSoft #A34A18` / `downOnSoft #276B44` 或改白底；UI-02 → `V2Radius.md`/`pill`；UI-04 读 `MediaQuery.disableAnimations`）与验证断言；UI-06（暗色）转 v1.3。
  - B：本轮改三条并复验转绿——更快通过，但超出用户本轮请求，且要改 `app/lib` 与测试。
  - C：只登记不安排——失去追溯。
- **建议（默认）**：A。理由：用户本轮原话是「竞品分析 + 更新界面设计方案 + 创建或更新相应 SPEC 三件套」，没有要求改代码；且前三轮惯例是「改代码要单独一批 + 跑 analyze/test + 提交」——归到下一批更干净。
- **业务后果**：`review-v1.2.md` §4 初查结论保持「不通过」，复验 1 行为「计划」；**当前代码仍有 3 条 P1 未闭环，UI-01 是 v1.2 验收口径 1（≥4.5:1）在实现层首次被击穿**。
- **状态**：默认采用。
- **用户反馈**：未见反对。
- **最终结论**：A；Wave 4 四项（4.1–4.4）留待下一步执行，做完后回填复验表。
- **落地位置**：`docs/design/review-v1.2.md` §3 / §4；`.kiro/specs/v1.2-design-closure/tasks.md` Wave 4；`docs/decision-log.md` DEC-046。

## D-05 定位反证三问的「取代」一问的诚实风险

- **问题**：V0 §5 的「取代检查」——用户从竞品换过来的代价由谁承担；是否要在文档里写出「我们没有实时盘口与交易闭环」这个明显短板。
- **选项**：
  - A（建议）：写「**通过（有前置）**」，并明写风险与依据：数据导入 / 行情同步 / 计算的代价都在我们这边；**诚实风险**是竞品的实时行情与交易闭环我们没有，且这是 `product.md` 主动放弃（自用准则 + 业务边界）。
  - B：只写「通过」，不提风险。
- **建议（默认）**：A。理由：竞品研究若只挑好听的写，下一轮就失去可信度；且 `product.md` 准则 6「口径优先于体验、体验优先于外观」与 V0 的诚实声明一脉相承。
- **业务后果**：无代码影响；用户若日后想要「实时行情」，需先改 `product.md` 的边界（属范围变更）。
- **状态**：默认采用。
- **用户反馈**：未见反对。
- **最终结论**：A，已写入 V0 §5 与方向卡 §7.4。
- **落地位置**：`docs/design/competitor-ui-research.md` §5；`docs/design/2027-01-02-direction.md` §7.4。

---

## D-06 是否现在执行 Wave 4 热修并重跑 V4（用户拍板）

- **问题**：V4 初查「不通过」（P1×4）；是否现在做 `v1.2-design-closure` Wave 4.1–4.3（UI-01 对比度 / UI-02 圆角 / UI-04 减少动效）并重跑评审。
- **选项**：
  - A（建议）：现在做；改色 + 圆角 + `disableAnimations` 三处，补测后回填 `review-v1.2.md` §4 复验 1。
  - B：先不做，等 v1.3 一并处理——P1 会挂在「不通过」状态上，阻断「设计闭环」收口。
- **建议与理由**：A。三条都在 v1.2 范围内、改动面小（1 个 token 类 + 7 个文件半径/间距 + 1 个加载组件 + 2 个测试），做完 V4 即可「通过（剩 P2 与暗色范围外）」。
- **业务后果**：`trade_colors.dart` 新增 `upOnSoft/downOnSoft`（`#A34A18` / `#276B44`）；8 处圆角从 10 改为 8/999；`track_loading.dart` 在系统「减少动画」下变静态。**不改变任何 `Key`、口径、计算与数据库**。
- **状态**：**用户拍板·已执行**（2027-01-02）。
- **用户反馈**：「先做 Wave 4.1–4.3 热修，做完再重跑 V4」。
- **最终结论**：已实施并复验通过（`review-v1.2.md` §4 复验 1「通过」，P0=0 / P1=0；`flutter analyze` 0、`flutter test` 158 全绿）；`v1.2-design-closure` 15/15 任务全部勾选（`check_spec.py` 校验通过）。
- **落地位置**：`app/lib/src/trade_colors.dart`、`app/lib/src/pages/brief_page.dart`、`app/lib/src/ui_error.dart`、`dashboard_page.dart`、`portfolio_page.dart`、`review_page.dart`、`widgets/freshness_bar.dart`、`widgets/index_link_batch_dialog.dart`、`widgets/loading/track_loading.dart`；测试 `app/test/trade_colors_test.dart`（+2）、`app/test/track_loading_test.dart`（新增 4 测）；`docs/design/review-v1.2.md` §3 / §4；`docs/design/SCREEN_SPEC.md` §9 / §10 / §11；`docs/decision-log.md` DEC-047；`.kiro/specs/v1.2-design-closure/tasks.md` Wave 4。

---

## 仍待用户拍板（未关闭）

| 编号 | 待定事项 | 建议 | 何时需要 |
| --- | --- | --- | --- |
| D-08 | Ardot 连接器恢复后：补画正式稿的 6 屏范围（组合已做降级版，其余 5 页要不要同步） | 恢复后 6 页全补，并重跑 V4（保留本次「降级稿版复验 1」记录） | 连接器可用时 |

---

## D-07 立 `v1.3-dark-and-polish` spec 承接 UI-06 / UI-03 / UI-07 + 窄屏走查（用户拍板）

- **问题**：`v1.2-design-closure` 已 15/15；V4 复验 1 通过但留下 `UI-06`（暗色未接线，转 v1.3）与两个 P2（`UI-03` 筛选 chip 高度、`UI-07` `ErrorPanel` `liveRegion`），且窄屏 / 真实显示器走查未做——是并入 v1.2 尾声还是另立 `v1.3` spec。
- **选项**：
  - A（建议）：另立 `.kiro/specs/v1.3-dark-and-polish/`（4 Wave / 12 任务），**不重开**已完成的 `v1.2-visual-system` 与 `v1.2-design-closure`。
  - B：并进 `v1.2-design-closure` 追加需求——会把 15/15 变成未完成，`check_spec.py` 的「全部任务已勾选」结论丢失。
  - C：只做暗色不做 P2——`UI-03/07` 继续挂着。
- **建议与理由**：A。暗色不是「接一行」：24 处 `V2Colors.*`、22 处 `StatusColors.*` 是常量、暗色下实测 2.26–2.88（≪4.5），需要独立的 token / 主题 / 守卫三层工作；单独成 spec 才可追溯与可验收。
- **业务后果**：新增 `.kiro/specs/v1.3-dark-and-polish/{requirements,design,tasks}.md`（23 条 AC / 12 任务 / 4 Wave / 带 `Task Dependency Graph`）；`v1.2-*` 两个 spec 不动；`docs/decision-log.md` 记 DEC-048；`review-v1.2.md` §3 的 `UI-06 / UI-03 / UI-07` 将在 v1.3 实施后回填状态。
- **状态**：**用户拍板·已立 spec（待实施）**（2027-01-02）。
- **用户反馈**：「可以，按 D-07 把 v1.3 立成新的 spec 三件套」。
- **最终结论**：A，已建 `.kiro/specs/v1.3-dark-and-polish/` 三件套；`check_spec.py --spec v1.3-dark-and-polish` 校验通过（23 条验收标准 / 12 个任务：已完成 0 / 未完成 12）。**本轮只立 spec，未改 `app/lib` 代码**（Wave 1–4 待用户下一句）。
- **落地位置**：`.kiro/specs/v1.3-dark-and-polish/{requirements,design,tasks}.md`；`docs/decision-log.md` DEC-048；`README.md` 里程碑表；`AGENTS.md` / `CHANGELOG.md` / `.kiro/steering/structure.md`。

---

## D-09 v0.9.2 Wave 1 是否允许碰 app 一行 + 目标偏离建议是否追加到末尾（定时开发·按建议执行）

- **问题**：① `PortfolioTarget` 新增 `taxonomy` 成员后，`app/lib/src/pages/portfolio_page.dart` 的 `_handleTarget` 是无 default 的穷举 switch，不加一行则 app 编译不过；但 Wave 1 任务清单只列 data 文件。② 目标偏离建议是否走既有 `_suggestions` 的「按等级排序 + 最多 3 条」。
- **选项**：
  - ① A（建议）：Wave 1 同批加 `case PortfolioTarget.taxonomy: break;`（1 行，行为等价 `none`；Wave 2.5 改为打开弹窗）；B：Wave 1 不加枚举成员，把 `target` 断言延后到 Wave 2。
  - ② A（建议）：追加到建议末尾、不截断（无目标时不出现）；B：并入既有 rank 排序与 3 条上限。
- **团队建议与理由**：① A —— 否则 Wave 1 结束 `flutter analyze` / `flutter test` 即红，「三侧全绿」前提被破坏。② A —— 验收标准要求「查看目标偏离（X 类超配 / Y 类低配）」这句建议在预警 / 留意时必须可见；并入 3 条上限可能被其它建议挤掉。
- **业务后果**：配置目标后可出现 4 条建议（原有 3 条不变、新项在末尾）；`portfolio_page.dart` 仅 1 行占位。**不改任何 Key、口径与数据库**。
- **状态**：**已采纳（定时自动会话·按建议执行，待用户复核）**（2027-01-02）。
- **用户反馈**：无（无人值守，按「建议即默认」执行）。
- **最终结论**：按 A/A 实施；`D-08` 仍未关闭（Ardot 正式稿）。
- **落地位置**：`packages/data/lib/src/portfolio/portfolio_queries.dart`、`app/lib/src/pages/portfolio_page.dart`、`packages/data/test/portfolio_queries_test.dart`；交接报告 `docs/handoff/2027-01-02-classification-targets-w1.md`。

---

## D-10 v0.9.2 任务 2.2「从已绑定指数生成候选」按钮是否只在无标签时出现（定时开发·按建议执行）

- **问题**：需求 1.4 写「只有当当前没有任何标签时界面才提供『从已绑定指数生成候选』」；任务 4.3 写「同名合并、不重复添加」，隐含已有标签时仍可再次生成。QA 复核 D-3（P2）指出该冲突：当前 `TaxonomyDialog` 恒显示该按钮（有持仓即可用，新增的标签/归属只进草稿，保存后才落库）。
- **选项**：A：按需求 1.4 收窄——`tags.isNotEmpty` 时隐藏/禁用按钮；B（建议）：认定为 4.3 的合并语义覆盖 1.4 的措辞，按钮恒显示，需求 1.4 的「仅在无标签时」改为「无标签时特别提示，已配置后仍可补充」。
- **团队建议与理由**：B —— 若按 A，用户先建一个标签后想用指数候选补齐其余标签就必须先删光标签；合并候选本身不写库、可取消，无副作用；`suggestTaxonomyFromIndexes` 已实现「同名复用、不覆盖已有归属」。
- **业务后果**：按钮在已有标签时仍可用；无标签时另行提示「还没有标签：点新增或从指数生成」。**不改任何 Key、口径与数据库**。
- **状态**：**已采纳（定时自动会话·按建议执行，待用户复核）**（2027-01-02）；需求 1.4 措辞回写属 spec 文档改动，未在无人值守会话中修改，留待 3.2 文档收尾或用户授权。
- **用户反馈**：无（无人值守，按「建议即默认」执行）。
- **落地位置**：`app/lib/src/widgets/taxonomy_dialog.dart`（`Key('taxonomy-suggest')` 常显）、`app/test/taxonomy_dialog_test.dart` 用例 7；交接报告 `docs/handoff/2027-01-02-classification-targets-w1.md`。
