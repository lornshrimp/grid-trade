import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/review_page.dart';

void main() {
  testWidgets('复盘看板：筛选栏与五个 Tab 渲染，空库给出提示', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReviewPage(controller: c))));
    await tester.pumpAndSettle();
    expect(find.text('全部标的'), findsOneWidget);
    expect(find.text('全部账户'), findsOneWidget);
    // v0.6：Tab 名改成「用户会问的问题」，并且每个 Tab 有一句「这页回答什么」
    expect(find.text('赚了多少'), findsOneWidget);
    expect(find.text('贵不贵'), findsOneWidget);
    expect(find.text('卖出赚了多少'), findsOneWidget);
    expect(find.text('钱用得高效吗'), findsOneWidget);
    expect(find.text('计算过程'), findsOneWidget);
    expect(find.textContaining('这页回答：我现在赚了多少'), findsOneWidget);
    expect(find.text('导出 XLSX'), findsOneWidget);
    expect(find.text('导出 CSV'), findsOneWidget);
    expect(find.textContaining('暂无'), findsWidgets);
    // 切到“贵不贵”Tab：未选标的时给出买卖点/形态标注的使用提示
    await tester.tap(find.text('贵不贵'));
    await tester.pumpAndSettle();
    expect(find.textContaining('这页回答：现在贵不贵'), findsOneWidget);
    expect(find.textContaining('选择单个标的可查看价格主图'), findsOneWidget);
  });

  testWidgets('复盘看板：账户不含标的代码；选了单账户 / 单标的后都能切回全部', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.customStatement("INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('510300', '沪深300ETF', '基金', '场内', 1, 1), ('510500', '中证500ETF', '基金', '场内', 1, 1)");
    // 同一投资人同一券商持有两只标的（账本两行）；另一个投资人也在同一券商
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '爸爸', '证券', '510300'), (2, '爸爸', '证券', '510500'), (3, '妈妈', '证券', '510500')");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (1, '2026-01-04', 1000, 3.8, 3800, 3600, 0, 0, 3.6), (2, '2026-01-04', 200, 5.0, 1000, 1100, 0, 0, 5.5), (3, '2026-01-04', 300, 5.0, 1500, 1650, 0, 0, 5.5)");
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReviewPage(controller: c))));
    await tester.pumpAndSettle();

    // 账户选项 = 投资人 × 券商，去重且不含标的代码
    final accountDd = find.byKey(const Key('review-account-filter'));
    expect(accountDd, findsOneWidget);
    await tester.tap(accountDd);
    await tester.pumpAndSettle();
    expect(find.text('爸爸 · 证券'), findsWidgets);
    expect(find.text('妈妈 · 证券'), findsWidgets);
    expect(find.textContaining('· 510'), findsNothing);
    await tester.tap(find.text('爸爸 · 证券').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('全部标的 · 爸爸 · 证券'), findsOneWidget);

    // 选了单账户后能切回「全部账户」
    await tester.tap(accountDd);
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部账户').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('全部标的 · 全部账户'), findsOneWidget);

    // 标的：选单只后能切回「全部标的」
    final codeDd = find.byKey(const Key('review-code-filter'));
    await tester.tap(codeDd);
    await tester.pumpAndSettle();
    await tester.tap(find.text('510300 沪深300ETF').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('510300 沪深300ETF · 全部账户'), findsOneWidget);
    await tester.tap(codeDd);
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部标的').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('全部标的 · 全部账户'), findsOneWidget);
  });

  testWidgets('复盘看板：加入忽略清单的证券从账户与标的下拉消失，保存设置后立即生效', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.customStatement("INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('510300', '沪深300ETF', '基金', '场内', 1, 1), ('940018', '示例货基A', '基金', '场外', 1, 0)");
    // 「示例券商」下只有被忽略的 940018 一只
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '爸爸', '证券', '510300'), (2, '爸爸', '示例券商', '940018')");
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty, open_avg_cost, invest_cost, balance, sell_cost, sell_profit, today_avg_price) VALUES (1, '2026-01-04', 1000, 3.8, 3800, 3600, 0, 0, 3.6), (2, '2026-01-04', 500, 1.0, 500, 510, 0, 0, 1.02)");
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReviewPage(controller: c))));
    await tester.pumpAndSettle();
    // 未忽略时：两个账户都在；选「爸爸 · 示例券商」能看到它唯一的持仓 940018
    await tester.tap(find.byKey(const Key('review-account-filter')));
    await tester.pumpAndSettle();
    expect(find.text('爸爸 · 示例券商'), findsWidgets);
    await tester.tap(find.text('爸爸 · 示例券商').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('940018'), findsWidgets);

    // 在设置里排除 940018 → 控制器 revision 变化 → 已打开的复盘页自动重取
    await c.saveAutoSyncSettings(const TradeAutoSyncSettings(excludedCodes: {'949999', '940018'}));
    await tester.pumpAndSettle();
    expect(find.text('爸爸 · 示例券商'), findsNothing);
    expect(find.textContaining('940018'), findsNothing);
    expect(find.text('爸爸 · 证券'), findsWidgets);
    // 已选账户不在新选项内 → 自动退回「全部账户」
    expect(find.textContaining('全部标的 · 全部账户'), findsOneWidget);
    // 标的选项：只剩未被忽略的 510300（打开下拉确认菜单项）
    await tester.tap(find.byKey(const Key('review-code-filter')));
    await tester.pumpAndSettle();
    expect(find.text('510300 沪深300ETF'), findsWidgets);
    expect(find.textContaining('940018'), findsNothing);
  });

  test('计算过程列名已中文化，且覆盖 processColumns 全部字段', () {
    // 表头与导出共用同一套标签，避免再出现 close / macdPct / pos2y 这类内部字段名
    expect(processColumnLabel('close'), '收盘价(前复权)');
    expect(processColumnLabel('macdPct'), 'MACD百分位');
    expect(processColumnLabel('pos2y'), '近2年位置');
    expect(processColumnLabel('computedLowRate'), '合成低估比例');
    for (final col in ReviewQueries.processColumns) {
      expect(kProcessColumnLabels.containsKey(col), isTrue, reason: '$col 缺少中文标签');
    }
    // 未登记的字段回退为原始名（不抛错、不空白）
    expect(processColumnLabel('unknownField'), 'unknownField');
  });
}