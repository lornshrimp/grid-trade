// 涨跌语义色与状态色（v1.0 UX3-01 / UX3-18，DEC-008）。
//
// 三套语义色各管各的，不再互相借用：
// - 涨跌色（[TradeColors]）：只随「红涨绿跌 / 绿涨红跌」方案变化，用于盈亏、收益率、今日涨跌、走势、买卖动作；
// - 状态色（[StatusColors]）：体检良好 / 留意 / 预警、数据新鲜度、错误横幅——与涨跌方向无关，不随方案变化；
// - 动作色：危险操作（删除 / 恢复覆盖）直接用主题 cs.error，不表达涨跌。
//
// 颜色不单独承载信息：涨跌数值一律带 +/- 号，状态一律带图标与文字（见 docs/ux-guidelines.md）。

import 'package:material_ui/material_ui.dart';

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

  static TradeColors resolve(TradeColorScheme scheme, ColorScheme cs) => switch (scheme) {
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
}
