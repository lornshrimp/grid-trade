// 主题构造（v1.2 visual-system）：全应用唯一 ThemeData 来源。
//
// v1.2 只启用浅色（DEC-040）；v1.3 起暗色启用（DEC-048）：两套都按 brightness 从 ColorScheme 取色。
// 显式构造 ColorScheme（不从种子色推导）：surfaceContainer* 五档压到 surface / bg / surfaceAlt 三个面，
// 这样散落在页面里对 cs.surfaceContainerHighest 的调用无需逐一改就能得到新外观。

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 应用主题。浅色 / 暗色两套都从这里取：[brightness] 为暗色时全部子主题取 `cs.*`（来自 [V2DarkColors]），
/// 不再硬编码浅色 [V2Colors] 常量（v1.3，DEC-048）。
ThemeData appTheme({Brightness brightness = Brightness.light}) {
  final cs = brightness == Brightness.dark ? _darkScheme() : _lightScheme();
  final base = ThemeData(colorScheme: cs, useMaterial3: true, visualDensity: VisualDensity.compact);
  final dark = brightness == Brightness.dark;
  final tooltipBg = dark ? V2DarkColors.surfaceAlt : V2Colors.n900;
  final tooltipFg = dark ? V2DarkColors.text : V2Colors.n0;

  final textTheme = base.textTheme.copyWith(
    displayLarge: base.textTheme.displayLarge?.copyWith(
      fontSize: V2Type.display,
      fontWeight: FontWeight.w600,
      height: 1.2,
      color: cs.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontSize: V2Type.h1,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: cs.onSurface,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontSize: V2Type.h2,
      fontWeight: FontWeight.w600,
      height: 1.4,
      color: cs.onSurface,
    ),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(
      fontSize: V2Type.body,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: cs.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
    bodySmall: base.textTheme.bodySmall?.copyWith(
      fontSize: V2Type.caption,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: cs.onSurfaceVariant,
    ),
    labelSmall: base.textTheme.labelSmall?.copyWith(
      fontSize: V2Type.label,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      height: 1.2,
    ),
  ).apply(fontFamilyFallback: kV2FontFallback);

  return base.copyWith(
    scaffoldBackgroundColor: cs.surfaceContainerLow,
    textTheme: textTheme,
    cardTheme: CardThemeData(
      color: cs.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(V2Radius.md),
        side: BorderSide(color: cs.outline),
      ),
    ),
    dividerTheme: DividerThemeData(color: cs.outline, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(V2Radius.sm)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.onSurface,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        side: BorderSide(color: cs.outlineVariant),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(V2Radius.sm)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: cs.primary,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(V2Radius.sm)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(V2Radius.sm),
        borderSide: BorderSide(color: cs.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(V2Radius.sm),
        borderSide: BorderSide(color: cs.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(V2Radius.sm),
        borderSide: BorderSide(color: cs.primary, width: 2),
      ),
      labelStyle: TextStyle(fontSize: V2Type.caption, color: cs.onSurfaceVariant),
      hintStyle: TextStyle(fontSize: V2Type.caption, color: cs.onSurfaceVariant),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: cs.onSurface,
      unselectedLabelColor: cs.onSurfaceVariant,
      labelStyle: const TextStyle(fontSize: V2Type.body, fontWeight: FontWeight.w600),
      unselectedLabelStyle: const TextStyle(fontSize: V2Type.body, fontWeight: FontWeight.w400),
      indicatorColor: cs.primary,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: cs.outline,
    ),
    // 表头：12/600 弱化色（v1.2 3.3），数据行仍用 bodySmall / bodyMedium。
    dataTableTheme: DataTableThemeData(
      headingTextStyle: TextStyle(
        fontSize: V2Type.caption,
        fontWeight: FontWeight.w600,
        color: cs.onSurfaceVariant,
      ),
      headingRowColor: WidgetStatePropertyAll<Color>(cs.surfaceContainerHighest),
      dataRowColor: WidgetStatePropertyAll<Color>(cs.surface),
      dividerThickness: 1,
      columnSpacing: 18,
      horizontalMargin: 12,
    ),
    // 一组按钮里只允许一个主按钮（颜色不单独承载信息）：实心主色只给 FilledButton。
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        elevation: 0,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(V2Radius.sm),
          side: BorderSide(color: cs.outlineVariant),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: tooltipBg, borderRadius: BorderRadius.circular(V2Radius.sm)),
      textStyle: TextStyle(fontSize: V2Type.label, color: tooltipFg),
    ),
    // v1.3 UI-03（需求 4.1 / 4.2）：compact 密度下 chip 默认只有 22–24 高，主题统一抬高到 ≥28；
    // 两档明暗一致，不逐个改 child，不改 Wrap 的 spacing / runSpacing。
    chipTheme: base.chipTheme.copyWith(
      padding: const EdgeInsets.symmetric(horizontal: V2Space.sm, vertical: V2Space.sm), // 实测 27.4 → 需 ≥28
      labelStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
      side: BorderSide(color: cs.outline),
      backgroundColor: cs.surface,
      selectedColor: cs.primaryContainer,
      checkmarkColor: cs.primary,
    ),
    visualDensity: VisualDensity.compact,
    focusColor: cs.primary.withValues(alpha: dark ? 0.28 : 0.16),
  );
}

/// 浅色 ColorScheme（逐值沿用 v1.2；v1.3 补齐 error / secondary 容器色）。
ColorScheme _lightScheme() => const ColorScheme.light(
      primary: V2Colors.primary,
      onPrimary: V2Colors.onPrimary,
      primaryContainer: Color(0xFFDCE7F2),
      onPrimaryContainer: Color(0xFF17324D),
      secondary: V2Colors.textSecondary,
      onSecondary: V2Colors.n0,
      secondaryContainer: Color(0xFFC9D6E3),
      onSecondaryContainer: Color(0xFF2F5883),
      surface: V2Colors.surface,
      onSurface: V2Colors.text,
      onSurfaceVariant: V2Colors.textSecondary,
      outline: V2Colors.border,
      outlineVariant: V2Colors.borderStrong,
      error: V2Colors.warn,
      onError: V2Colors.n0,
      errorContainer: Color(0xFFF7E8E6),
      onErrorContainer: V2Colors.warn, // 既有浅色语义色（= #9C2B4E）
      surfaceContainerLowest: V2Colors.surface,
      surfaceContainerLow: V2Colors.bg,
      surfaceContainer: V2Colors.surfaceAlt,
      surfaceContainerHigh: V2Colors.surfaceAlt,
      surfaceContainerHighest: V2Colors.surfaceAlt,
    );

/// 暗色 ColorScheme（v1.3 启用）：全部取 [V2DarkColors]，不再用字面量。
ColorScheme _darkScheme() => const ColorScheme.dark(
      primary: V2DarkColors.primary,
      onPrimary: V2DarkColors.onPrimary,
      primaryContainer: V2DarkColors.blue50,
      onPrimaryContainer: V2DarkColors.text,
      secondary: V2DarkColors.textSecondary,
      onSecondary: V2DarkColors.bg,
      secondaryContainer: V2DarkColors.secondaryContainer,
      onSecondaryContainer: V2DarkColors.onSecondaryContainer,
      surface: V2DarkColors.surface,
      onSurface: V2DarkColors.text,
      onSurfaceVariant: V2DarkColors.textSecondary,
      outline: V2DarkColors.border,
      outlineVariant: V2DarkColors.borderStrong,
      error: V2DarkColors.up,
      onError: Color(0xFF1A0E0D),
      errorContainer: V2DarkColors.errorContainer,
      onErrorContainer: V2DarkColors.onErrorContainer,
      surfaceContainerLowest: V2DarkColors.surface,
      surfaceContainerLow: V2DarkColors.bg,
      surfaceContainer: V2DarkColors.surface,
      surfaceContainerHigh: V2DarkColors.surface,
      surfaceContainerHighest: V2DarkColors.surfaceAlt,
    );
