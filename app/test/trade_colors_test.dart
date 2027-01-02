// v1.0 需求 1 / 8.2 / 8.5：涨跌语义色、界面偏好持久化、反馈收口、数字格式规范。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/format.dart';
import 'package:grid_trade_app/src/pages/about_page.dart';
import 'package:grid_trade_app/src/theme/tokens.dart';
import 'package:grid_trade_app/src/trade_colors.dart';
import 'package:grid_trade_app/src/ui_settings.dart';
import 'package:material_ui/material_ui.dart';

/// 内存版 app_meta：验证 UiSettings 的读写与坏值回落，不碰真实数据库。
class _MemStore {
  final Map<String, String> data = <String, String>{};
  int writes = 0;

  Future<String?> read(String key) async => data[key];
  Future<void> write(String key, String value) async {
    writes++;
    data[key] = value;
  }
}

Widget _scopeHost(UiSettings settings, Widget home) => MaterialApp(
      builder: (context, child) => UiScope(settings: settings, child: child ?? const SizedBox.shrink()),
      home: home,
    );

void main() {
  const cs = ColorScheme.light();

  group('TradeColors（需求 1.1 / 1.2）', () {
    test('cn 红涨绿跌（默认）；intl 绿涨红跌；正负零空各归其色', () {
      final cn = TradeColors.resolve(TradeColorScheme.cn, cs);
      final intl = TradeColors.resolve(TradeColorScheme.intl, cs);
      expect(cn.up, const Color(0xFFB4541F));
      expect(cn.down, const Color(0xFF2E7D4F));
      expect(intl.up, cn.down);
      expect(intl.down, cn.up);
      expect(cn.upBg, const Color(0xFFFBEEE6));
      expect(cn.downBg, const Color(0xFFE9F3EC));

      expect(cn.forValue(1.5), cn.up, reason: '正收益用涨色');
      expect(cn.forValue(-1.5), cn.down, reason: '负收益用跌色');
      expect(cn.forValue(0), cn.flat, reason: '0 不用红/绿');
      expect(cn.forValue(null), cn.flat, reason: '缺失不用红/绿');
      expect(intl.forValue(1.5), intl.up);
      expect(intl.forValue(1.5), const Color(0xFF2E7D4F), reason: '绿涨红跌方案下正收益是绿');
    });

    test('状态色独立于涨跌方案：体检良好 / 留意 / 预警常量不随方案变化（需求 1.4）', () {
      expect(StatusColors.goodFg, const Color(0xFF1F6B45));
      expect(StatusColors.goodBg, const Color(0xFFE8F3EC));
      expect(StatusColors.watchFg, const Color(0xFF8A5A00));
      expect(StatusColors.watchBg, const Color(0xFFFBF1DE));
      expect(StatusColors.warnFg, const Color(0xFF9C2B4E));
      expect(StatusColors.warnBg, const Color(0xFFF7E8E6));
    });
  });

  group('UiSettings（需求 1.3）', () {
    test('app_meta 缺省 / 坏值一律回落默认：红涨绿跌、1.0 倍、不隐藏列', () async {
      final s = UiSettings(read: (k) async => null, write: (k, v) async {});
      await s.load();
      expect(s.tradeColorScheme, TradeColorScheme.cn);
      expect(s.textScale, 1.0);
      expect(s.hiddenHoldingColumns, isEmpty);

      final bad = UiSettings(
        read: (k) async => switch (k) {
          UiSettings.kTradeColorKey => 'neon',
          UiSettings.kTextScaleKey => '9.9',
          UiSettings.kHoldingsColumnsKey => '{not json',
          _ => null,
        },
        write: (k, v) async {},
      );
      await bad.load();
      expect(bad.tradeColorScheme, TradeColorScheme.cn);
      expect(bad.textScale, 1.0);
      expect(bad.hiddenHoldingColumns, isEmpty);
    });

    test('写入持久化到 ui.* 键并可回读；重复设置同一值不写', () async {
      final store = _MemStore();
      final s = UiSettings(read: store.read, write: store.write);
      await s.setTradeColorScheme(TradeColorScheme.intl);
      expect(store.data[UiSettings.kTradeColorKey], 'intl');
      expect(store.writes, 1);
      await s.setTradeColorScheme(TradeColorScheme.intl);
      expect(store.writes, 1, reason: '值没变不重复写');

      await s.setTextScale(1.12);
      expect(UiSettings.parseTextScale(store.data[UiSettings.kTextScaleKey]), 1.12);
      await s.setHiddenHoldingColumns(['type', 'lastTrade']);
      expect(UiSettings.parseHiddenColumns(store.data[UiSettings.kHoldingsColumnsKey]), {'type', 'lastTrade'});

      // 新实例回读
      final s2 = UiSettings(read: store.read, write: store.write);
      await s2.load();
      expect(s2.tradeColorScheme, TradeColorScheme.intl);
      expect(s2.textScale, 1.12);
      expect(s2.hiddenHoldingColumns, {'type', 'lastTrade'});
    });
  });

  testWidgets('UiScope：切换方案后正收益颜色立即跟着变；状态色不变（需求 1.3 / 1.6）', (tester) async {
    final s = UiSettings();
    await tester.pumpWidget(_scopeHost(
      s,
      Builder(
        builder: (context) => Column(
          children: [
            Text('正收益', key: const Key('pnl-up'), style: TextStyle(color: context.trade.forValue(1.0))),
            Text('负收益', key: const Key('pnl-down'), style: TextStyle(color: context.trade.forValue(-1.0))),
            Container(key: const Key('status-good'), color: StatusColors.goodBg),
            Container(key: const Key('status-warn'), color: StatusColors.warnBg),
          ],
        ),
      ),
    ));
    Color colorOf(String key) => tester.widget<Text>(find.byKey(Key(key))).style!.color!;
    Container boxOf(String key) => tester.widget<Container>(find.byKey(Key(key)));

    expect(colorOf('pnl-up'), const Color(0xFFB4541F), reason: '默认红涨（赭石）');
    expect(colorOf('pnl-down'), const Color(0xFF2E7D4F));
    final goodBefore = boxOf('status-good').color;
    final warnBefore = boxOf('status-warn').color;

    await s.setTradeColorScheme(TradeColorScheme.intl);
    await tester.pump();

    expect(colorOf('pnl-up'), const Color(0xFF2E7D4F), reason: '绿涨红跌后正收益变绿');
    expect(colorOf('pnl-down'), const Color(0xFFB4541F));
    expect(boxOf('status-good').color, goodBefore, reason: '状态色不随涨跌方案变');
    expect(boxOf('status-warn').color, warnBefore);
  });

  testWidgets('关于页「显示设置」：两档切换即时生效并给出 toast（需求 1.3）', (tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = _MemStore();
    final s = UiSettings(read: store.read, write: store.write);
    await tester.pumpWidget(_scopeHost(s, AboutPage(dbPath: r'C:\tmp\grid_trade.sqlite')));
    await tester.pump();

    expect(find.text('显示设置'), findsOneWidget);
    final toggle = find.byKey(const Key('trade-color-toggle'));
    await tester.ensureVisible(toggle);
    await tester.pump();
    expect(find.text('红涨绿跌'), findsOneWidget);
    expect(find.text('绿涨红跌'), findsOneWidget);

    await tester.tap(find.text('绿涨红跌'));
    await tester.pump();
    expect(s.tradeColorScheme, TradeColorScheme.intl);
    expect(store.data[UiSettings.kTradeColorKey], 'intl');
    expect(find.textContaining('涨跌配色已切换为「绿涨红跌」'), findsOneWidget);

    // 预览行颜色随方案变化：涨 = 苔绿（0xFF2E7D4F）
    final upText = tester.widget<Text>(find.text('涨 +2.35%'));
    expect(upText.style?.color, const Color(0xFF2E7D4F));

    // 让 toast 的 2.6 秒延时走完，避免测试结束时留 pending timer
    await tester.pump(const Duration(seconds: 3));
  });

  test('app/lib 下不再出现 SnackBar（反馈统一走 showTopToast，需求 8.2）', () {
    final hits = <String>[];
    final dir = Directory('lib');
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains('SnackBar(') || src.contains('showSnackBar(')) hits.add(f.path);
    }
    expect(hits, isEmpty, reason: '仍有 SnackBar：$hits');
  });

  test('涨跌 / 状态色字面量只允许出现在 trade_colors.dart（需求 1.2 兜底）', () {
    // v1.2：语义色字面量只允许出现在 trade_colors.dart / theme/tokens.dart（唯一事实源）。
    const guarded = ['0xFF1B5E20', '0xFF2E7D32', '0xFFC62828', '0xFFD32F2F', '0xFF8A5300', '0xFFFFF4E5', '0xFFB4541F', '0xFF2E7D4F', '0xFF9C2B4E', '0xFF1F6B45', '0xFF8A5A00'];
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('trade_colors.dart') || f.path.endsWith('tokens.dart')) continue;
      final src = f.readAsStringSync();
      for (final c in guarded) {
        if (src.contains(c)) hits.add('${f.path}: $c');
      }
    }
    expect(hits, isEmpty, reason: '硬编码了语义色字面量（应改用 TradeColors / StatusColors）：$hits');
  });

  test('v1.2：app/lib 页面与组件不再出现 fontSize 字面量（theme/ 除外）', () {
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      if (f.path.replaceAll(r'\', '/').contains('lib/src/theme/')) continue;
      if (f.path.endsWith('trade_colors.dart')) continue;
      final src = f.readAsStringSync();
      if (RegExp(r'fontSize:\s*\d').hasMatch(src)) hits.add(f.path);
    }
    expect(hits, isEmpty, reason: '仍有 fontSize 字面量（应改用 textTheme 档位）：$hits');
  });

  group('v1.2 设计系统断言（需求 2.1 / 2.3 / 2.4）', () {
    test('「涨」与「预警」不同色且色相分离 ≥ 20°', () {
      expect(V2Colors.up, isNot(V2Colors.warn));
      expect(hueDistance(V2Colors.up, V2Colors.warn), greaterThanOrEqualTo(20));
    });

    test('9 对前景/背景对比度 ≥ 4.5:1', () {
      final pairs = <String, List<Color>>{
        'text / surface': [V2Colors.text, V2Colors.surface],
        'textSecondary / surface': [V2Colors.textSecondary, V2Colors.surface],
        'textSecondary / bg': [V2Colors.textSecondary, V2Colors.bg],
        'primary / surface': [V2Colors.primary, V2Colors.surface],
        'onPrimary / primary': [V2Colors.onPrimary, V2Colors.primary],
        'up / surface': [V2Colors.up, V2Colors.surface],
        'down / surface': [V2Colors.down, V2Colors.surface],
        'warn / warnSoft': [V2Colors.warn, V2Colors.warnSoft],
        'good / goodSoft': [V2Colors.good, V2Colors.goodSoft],
        'watch / watchSoft': [V2Colors.watch, V2Colors.watchSoft],
      };
      final bad = <String>[];
      pairs.forEach((name, pair) {
        final r = contrastRatio(pair[0], pair[1]);
        if (r < 4.5) bad.add('$name = ${r.toStringAsFixed(2)}');
      });
      expect(bad, isEmpty, reason: '对比度不足：$bad');
    });
  });

  group('v1.2 design-closure Wave 4.1（UI-01）', () {
    // UI-01 实测：`up` on `upSoft` 4.37、`down` on `downSoft` 4.44，均 <4.5。
    // 修法：浅底上的前景改用 upOnSoft / downOnSoft；本体 up/down 不动。
    test('upOnSoft / downOnSoft 在各自浅底上 ≥ 4.5:1（cn 与 intl 两方案）', () {
      final cn = TradeColors.resolve(TradeColorScheme.cn, cs);
      expect(cn.upOnSoft, const Color(0xFFA34A18));
      expect(cn.downOnSoft, const Color(0xFF276B44));
      expect(contrastRatio(cn.upOnSoft, cn.upBg), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(cn.downOnSoft, cn.downBg), greaterThanOrEqualTo(4.5));

      final intl = TradeColors.resolve(TradeColorScheme.intl, cs);
      // 方案切换时前景与浅底必须成对调换，否则「绿底赭字」会叠出低对比组合。
      expect(intl.upOnSoft, cn.downOnSoft);
      expect(intl.downOnSoft, cn.upOnSoft);
      expect(contrastRatio(intl.upOnSoft, intl.upBg), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(intl.downOnSoft, intl.downBg), greaterThanOrEqualTo(4.5));
    });

    test('原色本体 + 原浅底仍然 <4.5（锁定 UI-01 的成因，防止有人改回 up/down 当 chip 字色）', () {
      final cn = TradeColors.resolve(TradeColorScheme.cn, cs);
      expect(contrastRatio(cn.up, cn.upBg), lessThan(4.5));
      expect(contrastRatio(cn.down, cn.downBg), lessThan(4.5));
    });
  });

  group('数字展示规范（需求 8.5）', () {
    test('金额 2 位；带符号金额正 + 负 - 零不带号', () {
      expect(fmtMoney(1234.5), '¥1,234.50');
      expect(fmtMoneySigned(1234.5), '+¥1,234.50');
      expect(fmtMoneySigned(-1234.5), '-¥1,234.50');
      expect(fmtMoneySigned(0), '¥0.00');
      expect(fmtMoneySigned(null), '—');
    });

    test('权重 1 位、收益率 2 位带符号、价格 3 位、数量整数', () {
      expect(fmtPct(0.1234, digits: 1), '12.3%');
      expect(fmtPct(0.0523, signed: true), '+5.23%');
      expect(fmtPct(-0.0523, signed: true), '-5.23%');
      expect(fmtPrice(4.500), '4.500');
      expect(fmtQty(12345.6), '12,346');
    });
  });
}
