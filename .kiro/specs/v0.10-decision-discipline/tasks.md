# v0.10 决策-成交一致率与纪律复盘（decision-discipline）— 任务（tasks）

> 状态：**待实施（0/9）**，2027-01-02。
> 前置：`v0.9-portfolio-cockpit` / `v1.0-ux-craft` 已交付；不依赖 `v0.9.2-classification-targets`、`v0.10-cash-position`、`v0.10-return-attribution` 或 `v1.1-valuation-autolink` 的实施顺序（本 spec 不改表结构）。
> 执行约定：中文路径 Flutter 命令按 `.kiro/steering/tech.md` 走 `subst X:` 或 `tools/build_windows.ps1`；`app/lib` 用 `package:material_ui/material_ui.dart`，禁止 `SnackBar(`；颜色只用 `StatusColors` / `context.trade`，不新增色值字面量；`Wrap` 内控件有界宽；不新增依赖、不改表结构与计算口径。
> 进度核对：`pwsh -NoProfile -File <kiro-project-manager>/scripts/check-spec.ps1 -SpecDir .kiro/specs/v0.10-decision-discipline`

## Wave 1：规则模型与只读查询（数据层）

- [ ] 1.1 新增 `packages/data/lib/src/portfolio/discipline.dart`：`DisciplineStatus` / `DisciplineScope` / `DisciplineActionKind` / `DisciplineRules` / 报告模型，与 `DisciplineQueries` 骨架（参数与日期校验、`dim_calendar` 读取、区间决策行读取与 scope 过滤、动作拆分规则：买入侧 `buy` 优先于 `buildBase`、卖出侧独立；窗口 N=1–3 与 `pending` 判定）
  _Requirements: 1.1, 1.2, 2.1_
  - 单测 `packages/data/test/discipline_test.dart`：动作抽取优先级/双侧/无动作/`build_base_qty<=0`、scope 过滤、窗口跨周末/节假日与 `today` 注入、`windowEnd > today` → pending、无后续交易日 → pending、非交易日决策仍取后续。

- [ ] 1.2 实现成交匹配与状态判定：买卖方向成交读取（`buy/rightsIssue`、`sell`，`ABS(qty)`）、按决策日升序贪心消费（每笔成交至多消费一次）、`actualQty/oppositeQty/fillRatio`、状态边界（0/0.79/0.8/1.2/1.21、`opposite`）、计划外交易识别（区间内未被消费且无覆盖动作的买卖成交）与排序
  _Requirements: 1.3, 1.4, 1.5, 2.2_
  - 单测覆盖 N=2/3 重叠窗口不重复消费、pending 不消费、反向成交被消费后不进计划外、非买卖类别忽略、计划外排序与回看窗口规则。

- [ ] 1.3 完成汇总与查询 API：`DisciplineSummary` 指标公式（达标率/有执行率/数量执行率/0 分母 null）、`byCode` 聚合与排序、`report/month/availableMonths`、不可用原因与 warnings、非法 `windowDays` 抛 `ArgumentError`；`data.dart` 导出；补只读与性能冒烟断言
  _Requirements: 1.6, 2.2, 2.3, 2.4, 4.2_
  - 单测覆盖指标手算（含超额 min 截断）、`month` 与 `report` 一致、`availableMonths` 降序、无决策/无日历/无成交/非法日期、名称回退代码、运行前后表行数不变；记录合成 60 只 × 1 月夹具耗时。

## Wave 2：接口、入口与页面（界面层）

- [ ] 2.1 `AppController` 新增 `discipline` getter（`DisciplineQueries(db)`）；`MorePage` 新增 `Key('more-discipline')` 卡片「决策执行复盘」并 `Navigator.push` 到 `DisciplinePage`
  _Requirements: 3.1_
  - 不改一级导航与 `NavPage`；测试覆盖 getter 可用、更多页卡片存在与进入/返回。

- [ ] 2.2 新增 `app/lib/src/pages/discipline_page.dart`：带返回按钮的 `Scaffold`；顶部月份下拉（`disc-month`，默认最新可用月）、范围分段（`disc-scope-action` 默认 / `disc-scope-all`）、窗口下拉（`disc-window` 1/2/3 默认 1）、刷新（`disc-refresh`）；切换条件重查、请求序号防竞态、加载/错误（`fmtError`）/无月份/不可用空态
  _Requirements: 3.2_
  - 进入页面才查询；不触发任何写入/同步/计算；`availableMonths` 为空时显示「还没有决策数据」。

- [ ] 2.3 报告主体 UI：汇总数字卡（有效决策/达标率/有执行率/数量执行率/未执行/偏差/待执行/计划外，`null` 显示 `—`）与公式说明行（含「不合成综合纪律分」）；状态筛选 chip（全部/未达标/已执行/未执行/部分/超额/反向/待执行，`disc-status-*`）、动作明细表（决策日/窗口/代码名称/动作/建议/实际/执行率/状态，默认 50 行 + `disc-show-all` 展开）、按标的汇总表、计划外交易表（空显示「无计划外交易」）；状态色只用 `StatusColors`/`context.trade`，数量/金额/比率按 `fmtQty`/两位小数/一位小数
  _Requirements: 3.3, 3.4_
  - 文案中性，不出现新买卖建议；1440×900 与 800×600 无溢出；表格可横向滚动。

- [ ] 2.4 界面测试：新增 `app/test/discipline_page_test.dart` 并更新更多页测试，覆盖入口/返回、默认筛选、切换月份/范围/窗口触发查询与竞态保护、状态筛选（含「未达标」聚合）、展开全部、按标的汇总、计划外表/无计划外、空态/错误态、800×600/1440×900 无溢出；扫描无 `SnackBar(` 与新增色值字面量
  _Requirements: 3.2, 3.3, 3.4, 4.3_
  - 使用测试内存库/假控制器模式，夹具为合成决策、日历与成交。

## Wave 3：回归验证与文档收尾

- [ ] 3.1 全量回归：`packages/data` `dart analyze lib test` + `dart test`、`app` `flutter analyze` + `flutter test` 全绿；确认 Drift 表定义/`schemaVersion`/`pubspec*` 未改；只读断言与性能冒烟结果、测试计数写入 `docs/07`
  _Requirements: 4.1, 4.2_
  - 既有组合/决策/复盘/健康/数据管理测试不受影响；新增测试数记录在案。

- [ ] 3.2 文档与台账收尾：`docs/07-M4桌面界面说明.md` 新增本节（规则、状态分类、指标公式、界面、验证）、`docs/12` 第 4.2/7/8 节改状态、`docs/decision-log.md` 登记 DEC-033 及索引、`README.md` / `CHANGELOG.md` / `AGENTS.md` / `docs/README.md` 同步；脱敏扫描后提交
  _Requirements: 4.4_
  - 文档与测试夹具只用公开代码与合成值，不出现真实账户、金额、本机绝对路径或机器名。

## Task Dependency Graph

```json
{
  "waves": [
    { "wave": 1, "tasks": ["1.1", "1.2", "1.3"] },
    { "wave": 2, "tasks": ["2.1", "2.2", "2.3", "2.4"] },
    { "wave": 3, "tasks": ["3.1", "3.2"] }
  ]
}
```
