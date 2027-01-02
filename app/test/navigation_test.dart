// 导航收敛与键盘可达性（v1.0 Wave 5，需求 4.1–4.5、9.2）。
//
// 这组用例守的是三件容易回退的事：
//   1) 一级导航只有 6 项（`NavPage.count`），不再回弹到 9 项；
//   2) `Ctrl+1..6` 真的能切页，`Ctrl+F` 真的能把焦点送进当前页搜索框；
//   3) 「决策」页两个 Tab 的语义：默认「今天做什么」，跨页请求能把人送到「明细」。

import 'package:data/data.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/main.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/nav.dart';
import 'package:grid_trade_app/src/shortcuts.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

int _selected(WidgetTester tester) =>
    tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex ?? -1;

Future<void> _pressCtrl(WidgetTester tester, LogicalKeyboardKey key) =>
    _pressCtrlWith(tester, LogicalKeyboardKey.controlLeft, key);

/// 用指定修饰键位按 Ctrl+[key]：真机上 Windows 可能只上报 generic `control`，
/// 或来自小键盘的 `numpadN`，两条路径都必须能切页（v1.x 快捷键缺陷回归）。
Future<void> _pressCtrlWith(
  WidgetTester tester,
  LogicalKeyboardKey ctrlKey,
  LogicalKeyboardKey key,
) async {
  await tester.sendKeyDownEvent(ctrlKey);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(ctrlKey);
  await _settle(tester);
}

void main() {
  setUp(SearchFocusRegistry.clear);

  testWidgets('Ctrl+1..6 依次切到 6 个一级页', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = AppController(AppDatabase.memory());
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);
    expect(NavPage.count, 6);
    expect(_selected(tester), NavPage.portfolio);

    const keys = <LogicalKeyboardKey>[
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
    ];
    for (var i = 0; i < keys.length; i++) {
      await _pressCtrl(tester, keys[i]);
      expect(_selected(tester), i, reason: 'Ctrl+${i + 1} 应切到第 ${i + 1} 页');
    }
  });

  testWidgets('F5 / Ctrl+F / Esc 已挂在同一套快捷键上（F5 不真的跑网络）', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = AppController(AppDatabase.memory());
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);

    final shortcuts = tester.widget<CallbackShortcuts>(find.byType(CallbackShortcuts));
    final triggers = shortcuts.bindings.keys.whereType<SingleActivator>().map((a) => a.trigger).toSet();
    expect(triggers.contains(LogicalKeyboardKey.f5), isTrue, reason: 'F5 = 同步行情并计算');
    expect(triggers.contains(LogicalKeyboardKey.escape), isTrue, reason: 'Esc = 关最上层弹窗/抽屉');

    // Ctrl 组合改走原始按键回调：generic `control`、右 Ctrl、小键盘数字、Ctrl+F 都要认。
    await _pressCtrlWith(tester, LogicalKeyboardKey.control, LogicalKeyboardKey.digit3);
    expect(_selected(tester), NavPage.review, reason: 'generic control + 3 应切到「复盘」');
    await _pressCtrlWith(tester, LogicalKeyboardKey.controlRight, LogicalKeyboardKey.numpad5);
    expect(_selected(tester), NavPage.params, reason: '右 Ctrl + 小键盘 5 应切到「参数」');
    await _pressCtrlWith(tester, LogicalKeyboardKey.control, LogicalKeyboardKey.keyF);
    expect(tester.takeException(), isNull, reason: 'Ctrl+F 无搜索框时静默无效');
  });

  testWidgets('Ctrl+F：当前页没有搜索框时静默无效（不抛错、不切页）', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = AppController(AppDatabase.memory());
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);

    await _pressCtrl(tester, LogicalKeyboardKey.keyF);
    expect(_selected(tester), NavPage.portfolio);

    // 空库的「明细」Tab 只有空态、还没有筛选行（搜索框随筛选行一起出现），
    // 此时 Ctrl+F 同样只当没按。
    await _pressCtrl(tester, LogicalKeyboardKey.digit2);
    await tester.tap(find.text('明细'));
    await _settle(tester);
    expect(find.byKey(const Key('decision-search')), findsNothing);
    await _pressCtrl(tester, LogicalKeyboardKey.keyF);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SearchFocusRegistry：登记后可聚焦，注销后不再响应', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: TextField(focusNode: node))),
    );
    SearchFocusRegistry.register(NavPage.decision, node);
    expect(SearchFocusRegistry.focus(NavPage.decision), isTrue);
    await tester.pump();
    expect(node.hasFocus, isTrue);

    SearchFocusRegistry.unregister(NavPage.decision, node);
    expect(SearchFocusRegistry.focus(NavPage.decision), isFalse);
  });

  testWidgets('决策页默认「今天做什么」；跨页请求可把自己送到「明细」', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = AppController(AppDatabase.memory());
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);

    await _pressCtrl(tester, LogicalKeyboardKey.digit2);
    final tabBar = tester.widget<TabBar>(find.byType(TabBar));
    expect(tabBar.controller?.index, DecisionTab.today, reason: '默认停在「今天做什么」');
    expect(find.text('今天做什么'), findsOneWidget);
    expect(find.text('明细'), findsOneWidget);

    // 组合页点「去决策台看这只」走的就是这条路：先写请求再切页。
    kDecisionTabRequest.value = DecisionTab.detail;
    await _settle(tester);
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller?.index, DecisionTab.detail);
    expect(kDecisionTabRequest.value, isNull, reason: '请求取一次即失效，下次进页不被带走');
  });

  testWidgets('「更多」页：四张卡片 + 设置区（字号 / 涨跌配色 / 数据目录）', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = AppController(AppDatabase.memory());
    await tester.pumpWidget(GridTradeApp(controller: controller));
    await _settle(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text('更多')));
    await _settle(tester);

    for (final k in ['more-grid-history', 'more-backtest', 'more-help', 'more-about']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: '$k 卡片应在「更多」页');
    }
    expect(find.byKey(const Key('text-scale-toggle')), findsOneWidget);
    expect(find.byKey(const Key('more-trade-color-toggle')), findsOneWidget);
    expect(find.byKey(const Key('theme-mode-toggle')), findsOneWidget); // v1.3 外观三档
    expect(find.byKey(const Key('more-open-datadir')), findsOneWidget);
  });
}
