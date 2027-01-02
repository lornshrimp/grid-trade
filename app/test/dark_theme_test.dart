// v1.3 暗色主题与收尾（dark-and-polish）：暗色 token 对比度、主题分支、外观偏好、chip 高度、守卫。
//
// 覆盖：需求 1.1 / 1.4（V2DarkColors 常量与对比度）、1.2 / 1.3（appTheme 暗色分支）、
// 2.2（UiSettings.themeMode 持久化与坏值回落）、2.4 / 2.3（跟随系统 / 首帧 brightness）、
// 3.3（TradeColors 暗色解析）、4.1（chipTheme 高度 ≥28）、6.1 / 6.2（源码守卫）。

import 'dart:io';

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/main.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/shortcuts.dart';
import 'package:grid_trade_app/src/theme/app_theme.dart';
import 'package:grid_trade_app/src/theme/tokens.dart';
import 'package:grid_trade_app/src/trade_colors.dart';
import 'package:grid_trade_app/src/ui_settings.dart';
import 'package:material_ui/material_ui.dart';

void _expectContrast(String name, Color fg, Color bg, {double min = 4.5}) {
  final r = contrastRatio(fg, bg);
  expect(r, greaterThanOrEqualTo(min), reason: '$name = ${r.toStringAsFixed(2)}（需 ≥ $min）');
}

void main() {
  group('V2DarkColors（需求 1.1 / 1.4）', () {
    test('暗色语义常量与设计表一致', () {
      expect(V2DarkColors.bg, const Color(0xFF12151B));
      expect(V2DarkColors.surface, const Color(0xFF1A1F27));
      expect(V2DarkColors.surfaceAlt, const Color(0xFF222935));
      expect(V2DarkColors.border, const Color(0xFF2A323D));
      expect(V2DarkColors.borderStrong, const Color(0xFF3A4450));
      expect(V2DarkColors.text, const Color(0xFFE6EAF0));
      expect(V2DarkColors.textSecondary, const Color(0xFF9AA6B4));
      expect(V2DarkColors.primary, const Color(0xFF5AA2D6));
      expect(V2DarkColors.onPrimary, const Color(0xFF0B1A26));
      expect(V2DarkColors.up, const Color(0xFFF2645A));
      expect(V2DarkColors.down, const Color(0xFF43B37C));
      expect(V2DarkColors.upOnSoft, const Color(0xFFF7B39A));
      expect(V2DarkColors.downOnSoft, const Color(0xFF8FE0B4));
      expect(V2DarkColors.warn, const Color(0xFFF08A9E));
      expect(V2DarkColors.watch, const Color(0xFFE0B44A));
      expect(V2DarkColors.good, const Color(0xFF6FD39A));
      expect(V2DarkColors.info, const Color(0xFF7FB3F0));
    });

    test('暗色文字 / 控件对逐对 ≥4.5:1（≥10 对）', () {
      final pairs = <String, List<Color>>{
        'text / surface': [V2DarkColors.text, V2DarkColors.surface],
        'text / bg': [V2DarkColors.text, V2DarkColors.bg],
        'text / surfaceAlt': [V2DarkColors.text, V2DarkColors.surfaceAlt],
        'textSecondary / surface': [V2DarkColors.textSecondary, V2DarkColors.surface],
        'textSecondary / bg': [V2DarkColors.textSecondary, V2DarkColors.bg],
        'textSecondary / surfaceAlt': [V2DarkColors.textSecondary, V2DarkColors.surfaceAlt],
        'primary / surface': [V2DarkColors.primary, V2DarkColors.surface],
        'primary / bg': [V2DarkColors.primary, V2DarkColors.bg],
        'onPrimary / primary': [V2DarkColors.onPrimary, V2DarkColors.primary],
        'up / surface': [V2DarkColors.up, V2DarkColors.surface],
        'down / surface': [V2DarkColors.down, V2DarkColors.surface],
        'upOnSoft / surfaceAlt': [V2DarkColors.upOnSoft, V2DarkColors.surfaceAlt],
        'downOnSoft / surfaceAlt': [V2DarkColors.downOnSoft, V2DarkColors.surfaceAlt],
        'good / surface': [V2DarkColors.good, V2DarkColors.surface],
        'warn / surface': [V2DarkColors.warn, V2DarkColors.surface],
        'watch / surface': [V2DarkColors.watch, V2DarkColors.surface],
        'info / surface': [V2DarkColors.info, V2DarkColors.surface],
        'good / surfaceAlt': [V2DarkColors.good, V2DarkColors.surfaceAlt],
        'warn / surfaceAlt': [V2DarkColors.warn, V2DarkColors.surfaceAlt],
        'watch / surfaceAlt': [V2DarkColors.watch, V2DarkColors.surfaceAlt],
        'info / surfaceAlt': [V2DarkColors.info, V2DarkColors.surfaceAlt],
        'info / blue50': [V2DarkColors.info, V2DarkColors.blue50],
        'text / blue50': [V2DarkColors.text, V2DarkColors.blue50],
      };
      expect(pairs.length, greaterThanOrEqualTo(10));
      pairs.forEach((name, c) => _expectContrast(name, c[0], c[1]));
    });

    test('容器色上的文字 ≥4.5；弱边界（border / borderStrong）只作弱分隔不承载语义', () {
      _expectContrast('onErrorContainer / errorContainer',
          V2DarkColors.onErrorContainer, V2DarkColors.errorContainer);
      _expectContrast('onSecondaryContainer / secondaryContainer',
          V2DarkColors.onSecondaryContainer, V2DarkColors.secondaryContainer);
      _expectContrast('text / errorContainer', V2DarkColors.text, V2DarkColors.errorContainer);
      // 设计 §2.1：暗色下边框仅作弱分隔，不承担唯一语义（所以不要求 3:1），但必须比面略亮。
      expect(V2DarkColors.border, isNot(V2DarkColors.surface));
      expect(V2DarkColors.borderStrong, isNot(V2DarkColors.surface));
    });

    test('StatusColors.dark*：soft 底 = surfaceAlt / blue50，前景 ≥4.5', () {
      expect(StatusColors.darkGoodBg, V2DarkColors.surfaceAlt);
      expect(StatusColors.darkGoodFg, V2DarkColors.good);
      expect(StatusColors.darkWatchBg, V2DarkColors.surfaceAlt);
      expect(StatusColors.darkWatchFg, V2DarkColors.watch);
      expect(StatusColors.darkWarnBg, V2DarkColors.surfaceAlt);
      expect(StatusColors.darkWarnFg, V2DarkColors.warn);
      expect(StatusColors.darkInfoBg, V2DarkColors.blue50);
      expect(StatusColors.darkInfoFg, V2DarkColors.info);
      _expectContrast('darkGoodFg / darkGoodBg', StatusColors.darkGoodFg, StatusColors.darkGoodBg);
      _expectContrast('darkWatchFg / darkWatchBg', StatusColors.darkWatchFg, StatusColors.darkWatchBg);
      _expectContrast('darkWarnFg / darkWarnBg', StatusColors.darkWarnFg, StatusColors.darkWarnBg);
      _expectContrast('darkInfoFg / darkInfoBg', StatusColors.darkInfoFg, StatusColors.darkInfoBg);
    });
  });

  group('appTheme 暗色分支（需求 1.2 / 1.3）', () {
    final dark = appTheme(brightness: Brightness.dark);
    final light = appTheme();

    test('暗色色板与子主题全部取 cs.*（不再硬编码浅色）', () {
      expect(dark.colorScheme.brightness, Brightness.dark);
      expect(dark.colorScheme.surface, V2DarkColors.surface);
      expect(dark.colorScheme.onSurface, V2DarkColors.text);
      expect(dark.colorScheme.primary, V2DarkColors.primary);
      expect(dark.cardTheme.color, V2DarkColors.surface);
      expect(dark.scaffoldBackgroundColor, V2DarkColors.bg);
      expect(dark.dividerTheme.color, V2DarkColors.border);
      expect(dark.colorScheme.errorContainer, V2DarkColors.errorContainer);
      expect(dark.colorScheme.onErrorContainer, V2DarkColors.onErrorContainer);
      expect(dark.colorScheme.secondaryContainer, V2DarkColors.secondaryContainer);
      expect(dark.colorScheme.onSecondaryContainer, V2DarkColors.onSecondaryContainer);
      expect(dark.inputDecorationTheme.fillColor, V2DarkColors.surface);
      expect(dark.dataTableTheme.headingRowColor?.resolve(<WidgetState>{}), V2DarkColors.surfaceAlt);
    });

    test('浅色逐项不变（既有基线）', () {
      expect(light.colorScheme.brightness, Brightness.light);
      expect(light.cardTheme.color, V2Colors.surface);
      expect(light.dividerTheme.color, V2Colors.border);
      expect(light.filledButtonTheme.style?.backgroundColor?.resolve(<WidgetState>{}), V2Colors.primary);
      expect(light.dataTableTheme.headingRowColor?.resolve(<WidgetState>{}), V2Colors.surfaceAlt);
      expect(light.scaffoldBackgroundColor, V2Colors.bg);
    });

    test('暗色主题文字对比度：onSurface / onSurfaceVariant on surface ≥4.5', () {
      _expectContrast('onSurface / surface', dark.colorScheme.onSurface, dark.colorScheme.surface);
      _expectContrast('onSurfaceVariant / surface',
          dark.colorScheme.onSurfaceVariant, dark.colorScheme.surface);
    });

    test('chipTheme 两套明暗都生效（UI-03 基线，字号沿用 caption）', () {
      expect(light.chipTheme.labelStyle?.fontSize, V2Type.caption);
      expect(dark.chipTheme.labelStyle?.fontSize, V2Type.caption);
      expect(light.chipTheme.backgroundColor, isNotNull);
      expect(dark.chipTheme.backgroundColor, isNotNull);
    });
  });

  group('TradeColors 按 brightness 解析（需求 3.3）', () {
    final darkCs = appTheme(brightness: Brightness.dark).colorScheme;
    final lightCs = appTheme().colorScheme;

    test('暗色组：up / down / OnSoft 取暗色变体；intl 对调', () {
      final cn = TradeColors.resolve(TradeColorScheme.cn, darkCs);
      final intl = TradeColors.resolve(TradeColorScheme.intl, darkCs);
      expect(cn.up, V2DarkColors.up);
      expect(cn.down, V2DarkColors.down);
      expect(cn.upOnSoft, V2DarkColors.upOnSoft);
      expect(cn.downOnSoft, V2DarkColors.downOnSoft);
      expect(cn.upBg, V2DarkColors.surfaceAlt);
      expect(intl.up, cn.down);
      expect(intl.down, cn.up);
      expect(intl.upOnSoft, cn.downOnSoft);
      expect(intl.downOnSoft, cn.upOnSoft);
      _expectContrast('upOnSoft / upBg', cn.upOnSoft, cn.upBg);
      _expectContrast('downOnSoft / downBg', cn.downOnSoft, cn.downBg);
    });

    test('浅色组保持既有值（回归）', () {
      final cn = TradeColors.resolve(TradeColorScheme.cn, lightCs);
      expect(cn.up, const Color(0xFFB4541F));
      expect(cn.down, const Color(0xFF2E7D4F));
      expect(cn.upBg, const Color(0xFFFBEEE6));
      expect(cn.downBg, const Color(0xFFE9F3EC));
    });
  });

  group('UiSettings.themeMode（需求 2.2）', () {
    test('默认 system；坏值回落 system；light / dark 往返；值没变不重复写', () async {
      expect(UiSettings.parseThemeMode(null), ThemeMode.system);
      expect(UiSettings.parseThemeMode('neon'), ThemeMode.system);
      expect(UiSettings.parseThemeMode('dark'), ThemeMode.dark);
      expect(UiSettings.parseThemeMode('light'), ThemeMode.light);

      final data = <String, String>{};
      var writes = 0;
      final s = UiSettings(
        read: (k) async => data[k],
        write: (k, v) async {
          writes++;
          data[k] = v;
        },
      );
      await s.load();
      expect(s.themeMode, ThemeMode.system);

      await s.setThemeMode(ThemeMode.dark);
      expect(data[UiSettings.kThemeModeKey], 'dark');
      expect(writes, 1);
      await s.setThemeMode(ThemeMode.dark);
      expect(writes, 1, reason: '值没变不重复写');

      final s2 = UiSettings(read: (k) async => data[k], write: (k, v) async {});
      await s2.load();
      expect(s2.themeMode, ThemeMode.dark);

      final bad = UiSettings(read: (k) async => k == UiSettings.kThemeModeKey ? '???' : null);
      await bad.load();
      expect(bad.themeMode, ThemeMode.system);
    });
  });

  group('MaterialApp 接线（需求 2.1 / 2.3 / 2.4）', () {
    testWidgets('跟随系统：系统暗色时首帧即暗色；切到浅色 / 深色即时生效', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearPlatformBrightnessTestValue();
      });
      SearchFocusRegistry.clear();

      final controller = AppController(AppDatabase.memory());
      await tester.pumpWidget(GridTradeApp(controller: controller));
      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx).brightness, Brightness.dark, reason: '默认跟随系统，首帧（第一口 pump）即暗色');
      await _settle(tester);

      await controller.ui.setThemeMode(ThemeMode.light);
      // MaterialApp 用 AnimatedTheme 过渡（kThemeAnimationDuration = 200ms），推进一帧即可见新亮度。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final ctx2 = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx2).brightness, Brightness.light, reason: '切浅色后重建 MaterialApp，即时生效');

      await controller.ui.setThemeMode(ThemeMode.dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final ctx3 = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx3).brightness, Brightness.dark);

      // 释放控制器前先把树卸掉，避免定时器 / 监听在 teardown 后触发。
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('系统浅色 + 偏好 dark：加载偏好后的首帧为暗色（UiSettings.load 在首帧前完成）', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SearchFocusRegistry.clear();

      final controller = AppController(AppDatabase.memory());
      await controller.ui.setThemeMode(ThemeMode.dark);
      await tester.pumpWidget(GridTradeApp(controller: controller));
      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx).brightness, Brightness.dark);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('组合页筛选 chip 可点高度 ≥28（UI-03 / 需求 4.1 / 4.3）', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SearchFocusRegistry.clear();

      final controller = AppController(AppDatabase.memory());
      await tester.pumpWidget(GridTradeApp(controller: controller));
      await _settle(tester);
      // 空库的组合页可能不渲染筛选 chips；有数据时才断言高度。
      final chip = find.byKey(const Key('filter-unlinked'));
      if (chip.evaluate().isNotEmpty) {
        expect(tester.getSize(chip).height, greaterThanOrEqualTo(28));
      } else {
        // 空库不渲染筛选 chips → 用主题自身渲染一个 FilterChip 量高度（与组合页同一 chipTheme）。
        await tester.pumpWidget(MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: Center(
              child: FilterChip(
                key: const Key('probe-chip'),
                label: const Text('未关联'),
                selected: false,
                onSelected: (_) {},
              ),
            ),
          ),
        ));
        expect(tester.getSize(find.byKey(const Key('probe-chip'))).height, greaterThanOrEqualTo(28));
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('源码守卫（需求 6.2）', () {
    Iterable<File> dartFiles() =>
        Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));

    String norm(File f) => f.path.replaceAll(r'\', '/');

    test('V2Colors. 只能出现在 theme/ 与 trade_colors.dart，或 review_page 的图表分类色例外', () {
      // 例外：review_page.dart 的 ChartSeries('MA84', …, 浅色保留 V2Colors.chartSeries4 / 暗色另取)，
      // 见 design §6 #4 与 docs/design/DARK_MODE.md。
      const allow = <String>['lib/src/pages/review_page.dart'];
      final hits = <String>[];
      for (final f in dartFiles()) {
        final p = norm(f);
        if (p.contains('lib/src/theme/') || p.endsWith('trade_colors.dart')) continue;
        if (allow.any((a) => p.endsWith(a))) continue;
        if (f.readAsStringSync().contains('V2Colors.')) hits.add(p);
      }
      expect(hits, isEmpty, reason: 'V2Colors. 未随 brightness 分支的硬编码：$hits');
    });

    test('StatusColors. 只能出现在 trade_colors.dart 与 theme/ 下（页面一律 context.statusColors）', () {
      final hits = <String>[];
      for (final f in dartFiles()) {
        final p = norm(f);
        if (p.contains('lib/src/theme/') || p.endsWith('trade_colors.dart')) continue;
        if (f.readAsStringSync().contains('StatusColors.')) hits.add(p);
      }
      expect(hits, isEmpty, reason: '仍有直接引用 StatusColors.* 的页面 / 组件：$hits');
    });
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}
