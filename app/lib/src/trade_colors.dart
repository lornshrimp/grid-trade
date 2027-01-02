// 涨跌语义色与状态色（v1.0 UX3-01 / UX3-18，DEC-008）。
//
// 三套语义色各管各的，不再互相借用：
// - 涨跌色（[TradeColors]）：只随「红涨绿跌 / 绿涨红跌」方案变化，用于盈亏、收益率、今日涨跌、走势、买卖动作；
// - 状态色（[StatusColors]）：体检良好 / 留意 / 预警、数据新鲜度、错误横幅——与涨跌方向无关，不随方案变化；
// - 动作色：危险操作（删除 / 恢复覆盖）直接用主题 cs.error，不表达涨跌。
//
// 颜色不单独承载信息：涨跌数值一律带 +/- 号，状态一律带图标与文字（见 docs/ux-guidelines.md）。

import 'package:material_ui/material_ui.dart';

import 'theme/tokens.dart';

/// 涨跌配色方案。
enum TradeColorScheme {
  /// 红涨绿跌（A 股习惯，默认）。
  cn('红涨绿跌'),

  /// 绿涨红跌（海外习惯）。
  intl('绿涨红跌');

  const TradeColorScheme(this.label);
  final String label;
}

/// 一整套涨跌色：由 [TradeColorScheme] + 当前主题解析而来（扁平色取主题 onSurfaceVariant）。
class TradeColors {
  const TradeColors({
    required this.scheme,
    required this.up,
    required this.down,
    required this.upBg,
    required this.downBg,
    required this.upOnSoft,
    required this.downOnSoft,
    required this.flat,
  });

  final TradeColorScheme scheme;
  final Color up;
  final Color down;
  final Color upBg;
  final Color downBg;

  /// 浅底上的前景色（v1.2 design-closure Wave 4.1 / UI-01）：`up`/`down` 本体在 `upBg`/`downBg` 上
  /// 只有 4.37 / 4.44，未过 4.5；chip 一类「浅底 + 语义字」的前景改用这两个压暗色（5.20 / 5.65）。
  final Color upOnSoft;
  final Color downOnSoft;

  /// 0 或缺失值的中性色。
  final Color flat;

  // v1.2（DEC-040）：赭石 / 苔绿——与「预警」的绛紫红（#9C2B4E）色相分离。
  static const Color _red = Color(0xFFB4541F);
  static const Color _green = Color(0xFF2E7D4F);
  static const Color _redBg = Color(0xFFFBEEE6);
  static const Color _greenBg = Color(0xFFE9F3EC);

  // v1.2 热修（DEC-047 / UI-01）：同色相压暗，只在浅底上做前景；本体 _red/_green 不动。
  static const Color _redOnSoft = Color(0xFFA34A18);
  static const Color _greenOnSoft = Color(0xFF276B44);

  // v1.3（DEC-048）：暗色组取 V2DarkColors；soft 底取暗色 surfaceAlt（up on it = 4.70、down = 5.55）。
  static const Color _darkRedBg = V2DarkColors.surfaceAlt;
  static const Color _darkGreenBg = V2DarkColors.surfaceAlt;

  static TradeColors resolve(TradeColorScheme scheme, ColorScheme cs) {
    if (cs.brightness == Brightness.dark) {
      return switch (scheme) {
        TradeColorScheme.cn => TradeColors(
            scheme: scheme,
            up: V2DarkColors.up,
            down: V2DarkColors.down,
            upBg: _darkRedBg,
            downBg: _darkGreenBg,
            upOnSoft: V2DarkColors.upOnSoft,
            downOnSoft: V2DarkColors.downOnSoft,
            flat: cs.onSurfaceVariant),
        TradeColorScheme.intl => TradeColors(
            scheme: scheme,
            up: V2DarkColors.down,
            down: V2DarkColors.up,
            upBg: _darkGreenBg,
            downBg: _darkRedBg,
            upOnSoft: V2DarkColors.downOnSoft,
            downOnSoft: V2DarkColors.upOnSoft,
            flat: cs.onSurfaceVariant),
      };
    }
    return switch (scheme) {
      TradeColorScheme.cn => TradeColors(
          scheme: scheme,
          up: _red,
          down: _green,
          upBg: _redBg,
          downBg: _greenBg,
          upOnSoft: _redOnSoft,
          downOnSoft: _greenOnSoft,
          flat: cs.onSurfaceVariant),
      TradeColorScheme.intl => TradeColors(
          scheme: scheme,
          up: _green,
          down: _red,
          upBg: _greenBg,
          downBg: _redBg,
          upOnSoft: _greenOnSoft,
          downOnSoft: _redOnSoft,
          flat: cs.onSurfaceVariant),
    };
  }

  /// 按数值符号取色：null / 0 用中性色，避免「0 也红/绿」的误读。
  Color forValue(double? v) => v == null || v == 0 ? flat : (v > 0 ? up : down);

  /// 与 [forValue] 配套的浅底（涨跌方向的动作 chip、徽标）。
  Color bgForValue(double? v) =>
      v == null || v == 0 ? flat.withValues(alpha: 0.12) : (v > 0 ? upBg : downBg);
}

/// 状态色：体检结论、数据新鲜度、错误——与涨跌方向无关，**不**随 [TradeColorScheme] 切换。
abstract final class StatusColors {
  /// 良好 / 最新（松绿）。
  static const Color goodBg = Color(0xFFE8F3EC);
  static const Color goodFg = Color(0xFF1F6B45);

  /// 留意 / 落后（土黄）。
  static const Color watchBg = Color(0xFFFBF1DE);
  static const Color watchFg = Color(0xFF8A5A00);

  /// 预警 / 过期（绛紫红，与「涨」的赭石 #B4541F 色相分离）。
  static const Color warnBg = Color(0xFFF7E8E6);
  static const Color warnFg = Color(0xFF9C2B4E);

  /// 中性信息（蓝）。
  static const Color infoFg = Color(0xFF1565C0);
  static const Color infoBg = Color(0xFFE3F2FD);

  // ── 暗色变体（v1.3 / DEC-048）：页面只用 [StatusColors.of] 或 `context.statusColors`，不直接引用常量 ──
  static const Color darkGoodBg = V2DarkColors.surfaceAlt;
  static const Color darkGoodFg = V2DarkColors.good;
  static const Color darkWatchBg = V2DarkColors.surfaceAlt;
  static const Color darkWatchFg = V2DarkColors.watch;
  static const Color darkWarnBg = V2DarkColors.surfaceAlt;
  static const Color darkWarnFg = V2DarkColors.warn;
  static const Color darkInfoBg = V2DarkColors.blue50;
  static const Color darkInfoFg = V2DarkColors.info;

  static const StatusPalette _light = StatusPalette(
    goodBg: goodBg,
    goodFg: goodFg,
    watchBg: watchBg,
    watchFg: watchFg,
    warnBg: warnBg,
    warnFg: warnFg,
    infoBg: infoBg,
    infoFg: infoFg,
  );

  static const StatusPalette _dark = StatusPalette(
    goodBg: darkGoodBg,
    goodFg: darkGoodFg,
    watchBg: darkWatchBg,
    watchFg: darkWatchFg,
    warnBg: darkWarnBg,
    warnFg: darkWarnFg,
    infoBg: darkInfoBg,
    infoFg: darkInfoFg,
  );

  /// 按当前主题明暗取状态色：浅色 = 既有常量（逐字节一致），暗色 = dark* 变体。
  static StatusPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;
}

/// 一组明暗解析后的状态色（[StatusColors.of] 的返回值；经 `context.statusColors` 取）。
class StatusPalette {
  const StatusPalette({
    required this.goodBg,
    required this.goodFg,
    required this.watchBg,
    required this.watchFg,
    required this.warnBg,
    required this.warnFg,
    required this.infoBg,
    required this.infoFg,
  });

  final Color goodBg;
  final Color goodFg;
  final Color watchBg;
  final Color watchFg;
  final Color warnBg;
  final Color warnFg;
  final Color infoBg;
  final Color infoFg;
}

extension StatusContext on BuildContext {
  /// 当前主题下的状态色（浅色 = 既有常量，暗色 = dark* 变体）；页面 / 组件一律经此取，不再直接写 `StatusColors.*`。
  StatusPalette get statusColors => StatusColors.of(this);
}
