// 视觉 token（v1.2 visual-system，方案 A「安静桌面」）：颜色 / 间距 / 圆角 / 字号。
//
// 三层：primitive（只在这里出现字面色值）→ semantic（UI 与主题只准用这一层）→ 组件主题（见 app_theme.dart）。
// 对比度均按 WCAG 2.x 相对亮度计算，前景/背景 ≥ 4.5:1；纯 Dart 计算函数 [contrastRatio] 供测试复算。
// 不引入 ThemeExtension（DEC-012 / DEC-042）：本文件是常量，主题在 app_theme.dart 一处构造。

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 色值常量与语义 token。
abstract final class V2Colors {
  // ── primitive ─────────────────────────────────────────────────────────────
  static const Color n50 = Color(0xFFF6F7F9);
  static const Color n0 = Color(0xFFFFFFFF);
  static const Color n100 = Color(0xFFEDEFF3);
  static const Color n200 = Color(0xFFD7E0EA);
  static const Color n300 = Color(0xFFC6D0DB);
  static const Color n500 = Color(0xFF5B6570);
  static const Color n900 = Color(0xFF16181D);

  static const Color blue600 = Color(0xFF4475A7);
  static const Color blue700 = Color(0xFF2F5883);
  static const Color rust600 = Color(0xFFB4541F);
  static const Color moss600 = Color(0xFF2E7D4F);
  static const Color plum600 = Color(0xFF9C2B4E);
  static const Color amber700 = Color(0xFF8A5A00);
  static const Color pine600 = Color(0xFF1F6B45);

  // ── semantic：面 ─────────────────────────────────────────────────────────
  static const Color bg = n50;
  static const Color surface = n0;
  static const Color surfaceAlt = n100;
  static const Color border = n200;
  static const Color borderStrong = n300;

  // ── semantic：文字 ───────────────────────────────────────────────────────
  static const Color text = n900;
  static const Color textSecondary = n500;
  static const Color onPrimary = n0;

  // ── semantic：交互 ───────────────────────────────────────────────────────
  static const Color primary = blue600;
  static const Color primaryPressed = blue700;

  // ── semantic：涨跌（随「涨跌配色」切换；这里只放 cn 方案默认值）────────────
  static const Color up = rust600;
  static const Color down = moss600;
  static const Color flat = n500;

  // ── semantic：状态（不随涨跌配色切换）────────────────────────────────────
  static const Color warn = plum600;
  static const Color watch = amber700;
  static const Color good = pine600;
  static const Color info = Color(0xFF1565C0);
  /// 信息类浅底（建底仓、提示条），比 `upSoft` 更冷，避免与「涨」混淆。
  static const Color blue50 = Color(0xFFE3F2FD);

  /// 图表分类色：主色之外的第 4 序列（MA84 等），中性紫，与 `warn`/`up` 明确区分。
  static const Color chartSeries4 = Color(0xFF6A1B9A);

  static const Color upSoft = Color(0xFFFBEEE6);
  static const Color downSoft = Color(0xFFE9F3EC);
  static const Color warnSoft = Color(0xFFF7E8E6);
  static const Color watchSoft = Color(0xFFFBF1DE);
  static const Color goodSoft = Color(0xFFE8F3EC);
}

/// 暗色语义 token（v1.3，design §2.1）：与 [V2Colors] 同名键一一对应，只放暗色值；浅色常量不动。
/// 对比度见 docs/design/DARK_MODE.md（全部文字 / 控件对 ≥4.5，soft 底用 [surfaceAlt]）。
abstract final class V2DarkColors {
  // ── 语义：面 ─────────────────────────────────────────────────────────────
  static const Color bg = Color(0xFF12151B);
  static const Color surface = Color(0xFF1A1F27);
  static const Color surfaceAlt = Color(0xFF222935);
  static const Color border = Color(0xFF2A323D);
  static const Color borderStrong = Color(0xFF3A4450);

  // ── 语义：文字 ───────────────────────────────────────────────────────────
  static const Color text = Color(0xFFE6EAF0);
  static const Color textSecondary = Color(0xFF9AA6B4);
  static const Color onPrimary = Color(0xFF0B1A26);

  // ── 语义：交互 ───────────────────────────────────────────────────────────
  static const Color primary = Color(0xFF5AA2D6);

  // ── 语义：涨跌（cn 默认值；intl 由 TradeColors 对调）────────────────────
  static const Color up = Color(0xFFF2645A);
  static const Color down = Color(0xFF43B37C);
  static const Color upOnSoft = Color(0xFFF7B39A);
  static const Color downOnSoft = Color(0xFF8FE0B4);
  static const Color flat = textSecondary;

  // ── 语义：状态（soft 底统一用 surfaceAlt）────────────────────────────────
  static const Color warn = Color(0xFFF08A9E);
  static const Color watch = Color(0xFFE0B44A);
  static const Color good = Color(0xFF6FD39A);
  static const Color info = Color(0xFF7FB3F0);
  /// 暗色信息浅底（实测 info on it = 5.39、text on it = 9.76，≥4.5）。
  static const Color blue50 = Color(0xFF1E3A52);

  // ── 语义：容器（ColorScheme 用）──────────────────────────────────────────
  static const Color errorContainer = Color(0xFF4A2530);
  static const Color onErrorContainer = Color(0xFFFFDAD6);
  static const Color secondaryContainer = Color(0xFF2A3C4E);
  static const Color onSecondaryContainer = Color(0xFFD6E4F2);
}

/// 间距基线 4/8：只允许 6 档（现状 10 档）。
abstract final class V2Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// 圆角只允许 3 档（现状 10 档）。
abstract final class V2Radius {
  static const double sm = 4; // 小控件
  static const double md = 8; // 卡、弹窗、面板
  static const double pill = 999; // 胶囊
}

/// 字号只允许 6 档（现状 12+ 档、硬编码 30 处）。
abstract final class V2Type {
  static const double display = 30; // displayLarge
  static const double h1 = 20; // headlineSmall
  static const double h2 = 15; // titleMedium
  static const double body = 14; // bodyMedium
  static const double caption = 12; // bodySmall
  static const double label = 11; // labelSmall
}

/// 拉丁 / 中文字体族（系统自带，零下载）。
const List<String> kV2FontFallback = <String>['Segoe UI', 'Microsoft YaHei UI'];

/// 相对亮度（WCAG 2.x）。
double relativeLuminance(Color c) {
  double ch(int v) {
    final s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch((c.r * 255).round()) +
      0.7152 * ch((c.g * 255).round()) +
      0.0722 * ch((c.b * 255).round());
}

/// 对比度（1..21）。
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// 色相角（0..360），用于断言「涨」与「预警」色相分离。
double hueOf(Color c) {
  final r = c.r, g = c.g, b = c.b;
  final mx = math.max(r, math.max(g, b));
  final mn = math.min(r, math.min(g, b));
  final d = mx - mn;
  if (d == 0) return 0;
  double h;
  if (mx == r) {
    h = ((g - b) / d) % 6;
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  h *= 60;
  return h < 0 ? h + 360 : h;
}

/// 两个颜色的最小色相角距（0..180）。
double hueDistance(Color a, Color b) {
  final d = (hueOf(a) - hueOf(b)).abs() % 360;
  return d > 180 ? 360 - d : d;
}
