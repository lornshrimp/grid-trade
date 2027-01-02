// 主题构造（v1.2 visual-system）：全应用唯一 ThemeData 来源。
//
// 浅色为唯一已启用主题（暗色本轮不启用，参数按 Brightness 预留，DEC-040）。
// 显式构造 ColorScheme（不从种子色推导）：surfaceContainer* 五档压到 surface / bg / surfaceAlt 三个面，
// 这样散落在页面里对 cs.surfaceContainerHighest 的调用无需逐一改就能得到新外观。

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 应用主题。`brightness` 目前只支持 light（dark 预留，表已备好，见 docs/design/v1.2-design-system.md §2.3）。
ThemeData appTheme({Brightness brightness = Brightness.light}) {
  final cs = brightness == Brightness.dark ? _darkScheme() : _lightScheme();
  final base = ThemeData(colorScheme: cs, useMaterial3: true, visualDensity: VisualDensity.compact);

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
      color: V2Colors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(V2Radius.md),
        side: const BorderSide(color: V2Colors.border),
      ),
    ),
    dividerTheme: const DividerThemeData(color: V2Colors.border, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: V2Colors.primary,
        foregroundColor: V2Colors.onPrimary,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(V2Radius.sm)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: V2Colors.text,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        side: const BorderSide(color: V2Colors.borderStrong),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(V2Radius.sm)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: V2Colors.primary,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(V2Radius.sm)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: V2Colors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(V2Radius.sm),
        borderSide: const BorderSide(color: V2Colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(V2Radius.sm),
        borderSide: const BorderSide(color: V2Colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(V2Radius.sm),
        borderSide: const BorderSide(color: V2Colors.primary, width: 2),
      ),
      labelStyle: const TextStyle(fontSize: V2Type.caption, color: V2Colors.textSecondary),
      hintStyle: const TextStyle(fontSize: V2Type.caption, color: V2Colors.textSecondary),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: V2Colors.text,
      unselectedLabelColor: V2Colors.textSecondary,
      labelStyle: const TextStyle(fontSize: V2Type.body, fontWeight: FontWeight.w600),
      unselectedLabelStyle: const TextStyle(fontSize: V2Type.body, fontWeight: FontWeight.w400),
      indicatorColor: V2Colors.primary,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: V2Colors.border,
    ),
    // 表头：12/600 弱化色（v1.2 3.3），数据行仍用 bodySmall / bodyMedium。
    dataTableTheme: DataTableThemeData(
      headingTextStyle: TextStyle(
        fontSize: V2Type.caption,
        fontWeight: FontWeight.w600,
        color: V2Colors.textSecondary,
      ),
      headingRowColor: const WidgetStatePropertyAll<Color>(V2Colors.surfaceAlt),
      dataRowColor: const WidgetStatePropertyAll<Color>(V2Colors.surface),
      dividerThickness: 1,
      columnSpacing: 18,
      horizontalMargin: 12,
    ),
    // 一组按钮里只允许一个主按钮（颜色不单独承载信息）：实心主色只给 FilledButton。
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: V2Colors.surface,
        foregroundColor: V2Colors.text,
        elevation: 0,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        textStyle: const TextStyle(fontSize: V2Type.caption, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(V2Radius.sm),
          side: const BorderSide(color: V2Colors.borderStrong),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: V2Colors.n900, borderRadius: BorderRadius.circular(V2Radius.sm)),
      textStyle: const TextStyle(fontSize: V2Type.label, color: V2Colors.n0),
    ),
    visualDensity: VisualDensity.compact,
    focusColor: V2Colors.primary.withValues(alpha: 0.16),
  );
}

ColorScheme _lightScheme() => const ColorScheme.light(
      primary: V2Colors.primary,
      onPrimary: V2Colors.onPrimary,
      primaryContainer: Color(0xFFDCE7F2),
      onPrimaryContainer: Color(0xFF17324D),
      secondary: V2Colors.textSecondary,
      onSecondary: V2Colors.n0,
      surface: V2Colors.surface,
      onSurface: V2Colors.text,
      onSurfaceVariant: V2Colors.textSecondary,
      outline: V2Colors.border,
      outlineVariant: V2Colors.borderStrong,
      error: V2Colors.warn,
      onError: V2Colors.n0,
      surfaceContainerLowest: V2Colors.surface,
      surfaceContainerLow: V2Colors.bg,
      surfaceContainer: V2Colors.surfaceAlt,
      surfaceContainerHigh: V2Colors.surfaceAlt,
      surfaceContainerHighest: V2Colors.surfaceAlt,
    );

/// 暗色预留（本轮不启用）：表按 docs/design/v1.2-design-system.md §2.3 预置。
ColorScheme _darkScheme() => const ColorScheme.dark(
      primary: Color(0xFF5AA2D6),
      onPrimary: Color(0xFF0B1A26),
      surface: Color(0xFF1A1F27),
      onSurface: Color(0xFFE6EAF0),
      onSurfaceVariant: Color(0xFF9AA6B4),
      outline: Color(0xFF2A323D),
      outlineVariant: Color(0xFF2A323D),
      error: Color(0xFFF2645A),
      onError: Color(0xFF1A0E0D),
      surfaceContainerLowest: Color(0xFF12151B),
      surfaceContainerLow: Color(0xFF12151B),
      surfaceContainer: Color(0xFF1A1F27),
      surfaceContainerHigh: Color(0xFF1A1F27),
      surfaceContainerHighest: Color(0xFF222935),
    );
