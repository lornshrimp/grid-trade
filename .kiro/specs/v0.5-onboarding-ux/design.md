# v0.5 上手体验（onboarding-ux）— 设计（design）

> 状态：**已交付（2026-12-26）**；对应 `requirements.md` 与 `tasks.md`

## 1. 问题与判断

第二轮 UX 评审（`docs/ux-review-v0.4.md`）的核心结论：**应用本身能力够，但入口假设全绑在作者本机**——
首启预填作者文件名、导入绑死工作表名「交易流水」与列名、决策台首屏 5 个动作 + 4 张带内部口径的统计卡、
`PBIX` 字样外泄。对新用户而言，第 0 步就断了。

设计中确认的关键事实（决定了方案可行性）：**应用支持「零流水起步」**——
`calc_pipeline` 的「是否参与决策 = 是否在追踪范围」（`packages/data/lib/src/calc/calc_pipeline.dart:571`），
只要添加标的 + 同步 + 计算就会写每日决策行，且 `computeInvestAmounts` 恒给出投资金额，
因此 3 只 ETF 也能产出「每涨/每跌 + 买卖量」。

## 2. 三个决策（用户已确认）

| 决策 | 结论 | 落地 |
| --- | --- | --- |
| 是否内置示例数据 / 试试看 | **做** | `AppController.loadDemoWatchlist()` + 首启「一键体验」+ 数据管理同款按钮 |
| 导入策略 | **先模板、后列映射** | 本次交付：别名识别 + 模板生成 + 可行动报错；列映射向导留 v0.6（UX2-02 后续） |
| 自用还是产品 | 最终给别人用，**先自己愿用** | 本次先把「任何机器打开都能出结果」打通；品牌化/帮助体系留 v0.6/v0.7 |

## 3. 关键取舍：示例数据不造假

`loadDemoWatchlist` 不写入任何伪造行情/持仓，而是：

```
搜索 510300 / 510500 / 159915（EastMoneyProvider.searchSymbols）
  → 写 dim_instruments（upsertFromSuggestion）
  → tracked_instruments 加入追踪
  → 复用既有后台任务 syncAndCalc（交易日历 + 前复权行情 + L4–L6 计算）
```

理由：
- 假数据会让人误以为「这软件的数据是编的」，第一次真实同步就出现口径落差；
- 真实行情下，新手第一次看到的数字可直接用于判断，Aha 时刻更实；
- 复用 `syncAndCalc` 后台 isolate，界面不假死，进度条天然可用。

成本：3 只 ETF 首次同步约 1–2 分钟，需在文案中明示（按钮与 busy 标签都写了时长）。

## 4. 模块落点

| 层 | 文件 | 内容 |
| --- | --- | --- |
| data | `src/importers/excel_importers.dart` | `findTradesSheet()`（已知表名 → 「日期+编码列」自动识别）、13 组列名别名 + `_norm()`（去 BOM/空格/全角括号、小写）、`parseTrades` 重写为别名解析 + 可行动报错 |
| data | `src/importers/trade_template.dart` | `TradeTemplate.write(dir)` 生成 `交易流水模板.xlsx`（3 行示例：买入正 / 卖出负 / 分红 qty=0） |
| data | `lib/data.dart` | 导出 `trade_template.dart` |
| app | `src/app_controller.dart` | `loadDemoWatchlist()`、`writeTradeTemplate()`、`exportTradeTemplate()`；`resetParams`/`saveParams` 文案去内部术语 |
| app | `src/pages/onboarding_page.dart` | 三入口重构（`_Stage.choose/excel/sync/done`）+ `file_selector` 选择文件 + 模板下载 |
| app | `src/pages/dashboard_page.dart` | `_freshnessBanner()`（复用 `HealthQueries.check()`）、统计卡 4→2、AppBar 低频项收入「更多」、空态三路径 |
| app | `src/pages/data_page.dart` | ① 区升级为「选择文件 / 下载模板 / 一键体验」+ 路径高级入口；迁移区去 PBIX |
| app | `src/pages/params_page.dart`、`suggestions_page.dart` | 去 PBIX 与 L2–L6 / recalc_queue 术语 |
| app | `pubspec.yaml` | 新增 `file_selector: ^1.1.0` |

## 5. 决策台新鲜度横幅

数据源复用 v0.4 的 `HealthQueries.check()`（6 项只读 SQL，实测 < 200ms），横幅只取三态结论 + `quote_missing` 一句话：

- `worst == error` → 红：`⛔ 数据有问题，结果可能不可用` + 首要问题 + 「立即同步并计算 / 看体检详情」
- `worst == warn` → 黄：`数据不是最新的（N 项待处理）` + 首要问题 + 同款按钮
- 全部通过 → 绿：`✓ 数据可用` + 「N 只追踪标的均已更新到 YYYY-MM-DD，下表决策基于 YYYY-MM-DD 收盘数据」

不复用 `widgets/health_card.dart`（那是「六项明细」的完整卡片），横幅是「一句话 + 一个动作」。

## 6. 风险与已知限制

1. **构建路径**：中文路径直接 `flutter build` 会触发 MSBuild 编码失败，`tools/build_windows.ps1` 用 `subst X:` 规避；新增插件后首次 `flutter pub get` 必须在 subst 盘上跑，否则 `.plugin_symlinks` 创建失败（本次已踩）。
2. **列映射未做**：别名能覆盖常见券商导出，但极端表结构（多行表头、合并单元格、一表多账户分页）仍需 v0.6 的映射向导。
3. **一键体验依赖网络**：行情接口不可用时整条路径失败，文案已给替代路径（导入 / 手动添加标的）。
4. **示例标的不含估值/指数映射**：决策可出，但「低估比例」类字段按缺失口径处理——与 PBIX BLANK 语义一致，测评中已确认这不是 bug。
5. **真人任务式测试仍未做**：本次以代码路径 + widget 测试 + 本机实跑验证，第 8 节局限说明继续有效。

## 7. 打开问题

1. 品牌化（应用名 / 图标 / 首屏视觉）何时做——建议 v0.6 与帮助体系一起，避免两次返工。
2. 列映射向导（UX2-02 后续）是否值得做——建议先看真实用户拿来的表有多脏再决定。
3. 帮助体系形态：内置「为什么这么建议」的解释页 vs 逐字段 tooltip——建议先做前者（一次讲清方法论），后者按需补。
