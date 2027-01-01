# v0.5 上手体验（onboarding-ux）— 任务（tasks）

> 状态：**已交付（2026-12-26，19/19）**；对应 `requirements.md` 与 `design.md`
> 依据：`docs/ux-review-v0.4.md` 的 UX2-01/02/03/04/06/07/09/12 等条目

## Wave 1：导入友好（需求 3）

- [x] 1.1 `excel_importers.dart` 增加表名/列名别名体系（13 组别名 + `_norm()` 归一：去 BOM、空格、全角括号，转小写）
  _Requirements: 3.1, 3.2_
- [x] 1.2 新增 `findTradesSheet()`：先认「交易流水/交易记录/成交记录/场内交易记录/交易明细」，再按「含日期列 + 编码列」自动识别；无匹配时列出文件内工作表名
  _Requirements: 3.1_
- [x] 1.3 `parseTrades()` 重写为别名解析；缺列报错改为「缺少必需列 X」并附当前表头
  _Requirements: 3.3_
- [x] 1.4 新增 `packages/data/lib/src/importers/trade_template.dart`：`TradeTemplate.write(dir)` 生成含 3 行示例的 `交易流水模板.xlsx`
  _Requirements: 3.4_
- [x] 1.5 `packages/data/test/importers_friendly_test.dart`：4 条（模板自解析 / 券商式表名列名可导入 / 缺列报错含「缺少必需列·编码」/ 不认识时列出工作表名），全过
  _Requirements: 3.1, 3.2, 3.3, 3.4_

## Wave 2：首启三入口与一键体验（需求 1、2）

- [x] 2.1 `app/pubspec.yaml` 增加 `file_selector`，首启与数据管理改用系统文件选择器（路径输入保留为高级）
  _Requirements: 1.2, 3.5_
- [x] 2.2 `onboarding_page.dart` 重构为 `choose / excel / sync / done` 四态：三张入口卡（一键体验 / 我有交易记录 / 先随便看看），去掉作者文件名预填
  _Requirements: 1.1, 1.2, 1.3_
- [x] 2.3 老用户（已有决策或已有流水）进向导直接落到 sync/done，不重走入口
  _Requirements: 1.4_
- [x] 2.4 `AppController.loadDemoWatchlist()`：搜索并添加 510300/510500/159915 → 追踪 → 复用 `syncAndCalc` 后台任务；失败给出替代路径提示
  _Requirements: 2.1, 2.2, 2.3_
- [x] 2.5 `AppController.writeTradeTemplate()` / `exportTradeTemplate()`：模板写入数据库同级 `exports` 目录并打开文件夹
  _Requirements: 3.4_

## Wave 3：决策台与文案（需求 4、5）

- [x] 3.1 决策台新增 `_freshnessBanner()`：三态（可用 / N 项待处理 / 结果可能不可用）+「立即同步并计算」「看体检详情」，数据来自 `HealthQueries.check()`
  _Requirements: 4.1_
- [x] 3.2 首屏统计卡 4 → 2（今天要动 / 本期投资金额合计），移除「价低于成本 × 0.335」「底仓比例 0.67 时口径」
  _Requirements: 4.2_
- [x] 3.3 AppBar 收敛：保留添加标的 / 盘后简报 / 导出，「同步行情并计算 / 维护对应指数 / 刷新」收进「更多」菜单
  _Requirements: 4.3_
- [x] 3.4 决策台空态改为三条上手路径；数据管理 ① 区升级为「选择文件 / 下载模板 / 一键体验」
  _Requirements: 4.4, 1.3_
- [x] 3.5 去 PBIX 与内部表名：参数页（恢复默认值、说明、`_info`）、建议版本空态、数据管理迁移区、`saveParams`/`resetParams`/`migrate` 提示语
  _Requirements: 5.1, 5.2, 5.3_

## Wave 4：验证与交付（需求 6）

- [x] 4.1 更新受影响测试：`widget_test.dart`（首启三入口、数据管理新标题、指数关联改走「更多」菜单）、`params_backup_test.dart`（出厂默认参数文案）；`flutter analyze` 0 issue
  _Requirements: 6.5, 6.7_
- [x] 4.2 测试全绿：`packages/data` 90 passed / 7 skipped；`app` 21 passed
  _Requirements: 6.7_
- [x] 4.3 Release 构建（`tools/build_windows.ps1 -Mode release`，经 subst X:）并在本机沙箱外实跑：进程 Responding=True、窗口句柄有效
  _Requirements: 6.7_
- [x] 4.4 文档同步：`CHANGELOG.md`、`docs/README.md`、`docs/07-*` 视需要、本 spec 三件套
  _Requirements: 6.7_
