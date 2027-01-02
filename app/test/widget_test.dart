import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/main.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/app_info.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('AppShell 宽屏渲染 6 个导航（v1.0 Wave 5 收敛）；组合首页空态；决策页两个 Tab；数据管理主流程', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = AppController(AppDatabase.memory());
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    for (final label in ['组合', '决策', '复盘', '数据', '参数', '更多']) {
      expect(
        find.descendant(of: find.byType(NavigationRail), matching: find.text(label)),
        findsOneWidget,
        reason: '一级导航 $label 应唯一出现在侧栏里',
      );
    }
    // 旧的低频入口已收进「更多」页，侧栏不再直接出现
    for (final gone in ['建议版本', '回测', '帮助', '盘后简报', '决策台']) {
      expect(
        find.descendant(of: find.byType(NavigationRail), matching: find.text(gone)),
        findsNothing,
        reason: '$gone 不应再作为一级导航出现',
      );
    }
    expect(find.text('追踪标的'), findsNothing, reason: '不再有独立的追踪标的导航页');

    // 默认首页 = 投资组合：空态给出去处（v0.9）
    expect(find.text('投资组合'), findsWidgets);
    expect(find.text('这里会显示你的持仓总市值、成本与分布'), findsOneWidget);
    await tester.tap(find.text('去数据管理'));
    await _settle(tester);
    expect(find.text('① 导入交易记录（可选：有交易记录时可贴合真实仓位）'), findsOneWidget);

    // 决策页：默认「今天做什么」Tab；切到「明细」才有决策表与「添加标的」
    await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text('决策')));
    await _settle(tester);
    expect(find.text('今天做什么'), findsOneWidget);
    expect(find.text('明细'), findsOneWidget);
    await tester.tap(find.text('明细'));
    await _settle(tester);
    expect(find.text('还没有决策数据'), findsOneWidget);
    expect(find.textContaining('只需导入交易流水'), findsNothing);
    expect(find.textContaining('不需要任何文件就能出决策'), findsOneWidget);
    await tester.tap(find.text('添加标的').first);
    await _settle(tester);
    expect(find.text('输入代码 / 名称 / 拼音，如 600519、茅台、gzmt'), findsOneWidget);
    expect(find.textContaining('仅列出沪深场内股票与场内基金'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await _settle(tester);
    expect(find.text('输入代码 / 名称 / 拼音，如 600519、茅台、gzmt'), findsNothing);

    // 数据管理：导入降级为可选（文件选择 / 模板 / 一键体验），旧迁移折叠
    await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text('数据')));
    await _settle(tester);
    expect(find.text('① 导入交易记录（可选：有交易记录时可贴合真实仓位）'), findsOneWidget);
    expect(find.text('选择 Excel 文件…'), findsOneWidget);
    expect(find.text('下载模板'), findsOneWidget);
    expect(find.text('一键体验（3 只常见 ETF）'), findsOneWidget);
    expect(find.text('② 同步行情并计算'), findsOneWidget);
    expect(find.text('同步行情并计算（推荐）'), findsOneWidget);
    expect(find.text('③ 股指估值（自动同步为主 · 手工兜底）'), findsOneWidget);
    expect(find.text('自动估值（蛋卷公开指数估值：PE/PB 历史分位 + 股息率分位）'), findsOneWidget);
    expect(find.text('高级：手工估值与自定义接口'), findsOneWidget);
    expect(find.text('高级：在线估值同步（HTTP JSON 接口）'), findsNothing, reason: '手工与 HTTP 收进高级折叠区，默认不展开');
    expect(find.text('维护与配置（按需）：对应指数 · 备份与恢复'), findsOneWidget);
    expect(find.text('高级 / 可选：旧数据迁移'), findsOneWidget);
    expect(find.text('执行旧版历史数据迁移'), findsNothing, reason: '旧迁移默认折叠，不作为前置步骤');

    // 参数页（v0.6：默认简单模式，5 项白名单 + 简单/高级切换）
    await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text('参数')));
    await _settle(tester);
    expect(find.text('保存'), findsOneWidget);
    expect(find.text('简单'), findsOneWidget);
    expect(find.text('高级'), findsOneWidget);
    expect(find.text('底仓比例'), findsOneWidget);
    expect(find.text('加仓收益率阈值'), findsOneWidget);
    expect(find.text('MA7 窗口'), findsNothing, reason: '简单模式只显示白名单 5 项');
    // 切到高级模式：全量参数可见
    await tester.tap(find.text('高级'));
    await _settle(tester);
    expect(find.text('短期均线'), findsOneWidget);
  });

  testWidgets('AppShell 窄屏使用底部导航', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = AppController(AppDatabase.memory());
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('首次使用向导：三条上手路径，跳过向导后写入完成标记并进入主界面', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    final controller = AppController(db);
    await tester.pumpWidget(GridTradeApp(controller: controller, onboardingOverride: true));
    await _settle(tester);

    expect(find.text('欢迎使用 $kAppName'), findsOneWidget);
    expect(find.text('第 1 步：先选一条开始的路'), findsOneWidget);
    expect(find.text('一键体验'), findsOneWidget);
    expect(find.text('载入体验标的'), findsOneWidget);
    expect(find.text('我有交易记录（Excel）'), findsOneWidget);
    expect(find.text('选择 Excel 文件…'), findsOneWidget);
    expect(find.text('下载模板'), findsOneWidget);
    expect(find.text('先随便看看'), findsOneWidget);
    expect(find.text('跳过向导，稍后设置'), findsOneWidget);

    await tester.tap(find.text('跳过向导，稍后设置'));
    await _settle(tester);
    expect(find.byType(NavigationRail), findsOneWidget);
    final meta = await db.customSelect("SELECT value FROM app_meta WHERE key = 'onboarding_completed'").getSingle();
    expect(meta.data['value'], '1');
  });

  testWidgets('对应指数 / 参考比例维护弹窗：列出追踪标的并保存绑定后重算', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    await db.customStatement(
      'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, ref_ratio) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      ['510300', '沪深300ETF', '基金', '场内', '000300', '沪深300', 0.5],
    );
    await db.customStatement(
      'INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES (?, ?, ?, ?)',
      ['000300', '沪深300', '沪深300', '指数'],
    );
    await db.customStatement(
      'INSERT INTO fact_quote_raw (code, date, open, close, fetched_at) VALUES (?, ?, ?, ?, ?)',
      ['000300', '2026-12-21', 4000, 4000, 't'],
    );
    await db.customStatement(
      'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
      ['000300', '2026-12-21', 4000, 4000, 4000, 4000, 4000, 4000, 1],
    );
    await db.customStatement(
      'INSERT INTO tracked_instruments (code, created_at) VALUES (?, ?)',
      ['510300', '2026-12-21T00:00:00Z'],
    );
    final controller = AppController(db);
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);
    // 默认首页是组合，指数关联在决策页「明细」Tab 的「更多」里
    await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text('决策')));
    await _settle(tester);
    await tester.tap(find.text('明细'));
    await _settle(tester);

    // 指数关联已从首屏 AppBar 收进「更多」菜单（新手不知道点哪个）
    expect(find.text('指数关联'), findsNothing);
    await tester.tap(find.byTooltip('更多'));
    await _settle(tester);
    await tester.tap(find.text('维护对应指数 / 参考比例'));
    await _settle(tester);
    expect(find.text('对应指数 / 参考比例'), findsOneWidget);
    expect(find.text('510300'), findsWidgets);
    expect(find.textContaining('000300'), findsWidgets);
    expect(find.text('0.5000'), findsOneWidget);

    await tester.tap(find.text('设置').first);
    await _settle(tester);
    expect(find.textContaining('设置 510300 沪深300ETF 的指数关联'), findsOneWidget);

    final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    // 3 个输入框：指数代码 / 指数名称 / 参考比例（仅改参考比例 → 不做网络同步）
    await tester.enterText(fields.at(2), '0.8');
    await tester.tap(find.text('保存并重算'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    final row = (await db.select(db.dimInstruments).get()).single;
    expect(row.indexCode, '000300');
    expect(row.indexName, '沪深300');
    expect(row.refRatio, 0.8);
    // 关闭弹窗
    await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.byTooltip('关闭')).first);
    await _settle(tester);
  });
}
