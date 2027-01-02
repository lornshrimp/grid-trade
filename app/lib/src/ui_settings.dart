// 界面偏好（v1.0）：涨跌配色 / 字号 / 持仓表隐藏列，持久化在 app_meta（不改表结构）。
//
// - [UiSettings]：ChangeNotifier，读写 app_meta 的 `ui.trade_color` / `ui.text_scale` / `ui.holdings_columns`；
//   读坏值一律回落默认（默认红涨绿跌、1.0 倍字号、不隐藏列），不抛异常。
// - [UiScope]：在 `MaterialApp.builder` 注入，向下提供 [UiSettings] 与按当前主题解析好的 [TradeColors]；
//   页面用 `context.trade` 取涨跌色、`context.uiSettingsOrNull` 取偏好（无 UiScope 的测试环境回落默认值）。

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'trade_colors.dart';

class UiSettings extends ChangeNotifier {
  /// [read] / [write] 是读写 app_meta 的钩子（由 AppController 注入；测试可注入内存实现；null 表示不持久化）。
  UiSettings({this.read, this.write});

  static const String kTradeColorKey = 'ui.trade_color';
  static const String kTextScaleKey = 'ui.text_scale';
  static const String kHoldingsColumnsKey = 'ui.holdings_columns';
  /// v1.3（DEC-048）：外观偏好 `system` / `light` / `dark`，缺失 / 坏值回落 `system`（跟随系统）。
  static const String kThemeModeKey = 'ui.theme_mode';

  /// 字号三档（倍率）。
  static const List<double> kTextScales = <double>[1.0, 1.12, 1.26];

  final Future<String?> Function(String key)? read;
  final Future<void> Function(String key, String value)? write;

  TradeColorScheme _tradeColorScheme = TradeColorScheme.cn;
  double _textScale = 1.0;
  Set<String> _hiddenHoldingColumns = <String>{};
  ThemeMode _themeMode = ThemeMode.system;

  TradeColorScheme get tradeColorScheme => _tradeColorScheme;
  double get textScale => _textScale;
  Set<String> get hiddenHoldingColumns => Set<String>.unmodifiable(_hiddenHoldingColumns);
  ThemeMode get themeMode => _themeMode;

  /// 从 app_meta 读回偏好；任一键缺失 / 损坏只回落该项默认值。
  Future<void> load() async {
    final read = this.read;
    if (read == null) return;
    String? rawColor;
    String? rawScale;
    String? rawCols;
    String? rawTheme;
    try {
      rawColor = await read(kTradeColorKey);
      rawScale = await read(kTextScaleKey);
      rawCols = await read(kHoldingsColumnsKey);
      rawTheme = await read(kThemeModeKey);
    } catch (_) {
      return;
    }
    var changed = false;
    final scheme = parseTradeColorScheme(rawColor);
    if (scheme != _tradeColorScheme) {
      _tradeColorScheme = scheme;
      changed = true;
    }
    final scale = parseTextScale(rawScale);
    if ((scale - _textScale).abs() > 0.001) {
      _textScale = scale;
      changed = true;
    }
    final hidden = parseHiddenColumns(rawCols);
    if (hidden.length != _hiddenHoldingColumns.length || !hidden.containsAll(_hiddenHoldingColumns)) {
      _hiddenHoldingColumns = hidden;
      changed = true;
    }
    final mode = parseThemeMode(rawTheme);
    if (mode != _themeMode) {
      _themeMode = mode;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// 写外观偏好（`system` / `light` / `dark`）；值没变不写。
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    await _persist(kThemeModeKey, mode.name);
  }

  /// 外观三档的中文名（toast 用）。
  static String themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.system => '跟随系统',
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
      };

  Future<void> setTradeColorScheme(TradeColorScheme scheme) async {
    if (scheme == _tradeColorScheme) return;
    _tradeColorScheme = scheme;
    notifyListeners();
    await _persist(kTradeColorKey, scheme.name);
  }

  Future<void> setTextScale(double scale) async {
    final next = parseTextScale('$scale');
    if ((next - _textScale).abs() < 0.001) return;
    _textScale = next;
    notifyListeners();
    await _persist(kTextScaleKey, '$next');
  }

  Future<void> setHiddenHoldingColumns(Iterable<String> keys) async {
    final next = keys.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
    if (next.length == _hiddenHoldingColumns.length && next.containsAll(_hiddenHoldingColumns)) return;
    _hiddenHoldingColumns = next;
    notifyListeners();
    await _persist(kHoldingsColumnsKey, jsonEncode(next.toList()..sort()));
  }

  Future<void> _persist(String key, String value) async {
    final write = this.write;
    if (write == null) return;
    try {
      await write(key, value);
    } catch (_) {
      // 写偏好失败不打断界面（下次启动回落默认值）。
    }
  }

  /// 解析涨跌配色键：未知值 → [TradeColorScheme.cn]。
  static TradeColorScheme parseTradeColorScheme(String? raw) {
    for (final s in TradeColorScheme.values) {
      if (s.name == raw) return s;
    }
    return TradeColorScheme.cn;
  }

  /// 解析外观键：`light` / `dark` 映射对应值，其余（缺失 / 坏值）一律 [ThemeMode.system]。
  static ThemeMode parseThemeMode(String? raw) {
    switch ((raw ?? '').trim()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  /// 解析字号倍率：只接受三档之一，其余（缺失 / 数字坏值 / 超范围）→ 1.0。
  static double parseTextScale(String? raw) {
    final v = double.tryParse((raw ?? '').trim());
    if (v == null) return 1.0;
    for (final o in kTextScales) {
      if ((o - v).abs() < 0.005) return o;
    }
    return 1.0;
  }

  /// 解析隐藏列 JSON 数组：坏值 → 空集（全部显示）。
  static Set<String> parseHiddenColumns(String? raw) {
    if (raw == null || raw.trim().isEmpty) return <String>{};
    try {
      final d = jsonDecode(raw);
      if (d is List) {
        return <String>{
          for (final e in d)
            if (e is String && e.trim().isNotEmpty) e.trim(),
        };
      }
    } catch (_) {
      // 坏 JSON 回落空集。
    }
    return <String>{};
  }
}

/// 向下提供 [UiSettings] 与当前主题下的 [TradeColors]；设置变化时依赖它的子树重建。
class UiScope extends StatelessWidget {
  const UiScope({super.key, required this.settings, required this.child});

  final UiSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final colors = TradeColors.resolve(settings.tradeColorScheme, Theme.of(context).colorScheme);
        Widget out = _UiInherited(settings: settings, tradeColors: colors, child: child);
        final mq = MediaQuery.maybeOf(context);
        if (mq != null && (settings.textScale - 1.0).abs() > 0.001) {
          out = MediaQuery(data: mq.copyWith(textScaler: TextScaler.linear(settings.textScale)), child: out);
        }
        return out;
      },
    );
  }
}

class _UiInherited extends InheritedWidget {
  const _UiInherited({required this.settings, required this.tradeColors, required super.child});

  final UiSettings settings;
  final TradeColors tradeColors;

  static _UiInherited? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_UiInherited>();

  @override
  bool updateShouldNotify(_UiInherited oldWidget) =>
      oldWidget.settings != settings ||
      oldWidget.tradeColors.scheme != tradeColors.scheme ||
      oldWidget.tradeColors.flat != tradeColors.flat ||
      oldWidget.settings.themeMode != settings.themeMode;
}

extension UiContext on BuildContext {
  /// 当前界面偏好；没有 [UiScope]（纯组件测试）时返回 null（例如设置面板据此隐藏）。
  UiSettings? get uiSettingsOrNull => _UiInherited.maybeOf(this)?.settings;

  /// 当前界面偏好；没有 [UiScope] 时返回一个不可持久化的默认实例（只读场景用）。
  UiSettings get uiSettings => _UiInherited.maybeOf(this)?.settings ?? UiSettings();

  /// 当前涨跌色（默认红涨绿跌）。
  TradeColors get trade =>
      _UiInherited.maybeOf(this)?.tradeColors ?? TradeColors.resolve(TradeColorScheme.cn, Theme.of(this).colorScheme);
}
