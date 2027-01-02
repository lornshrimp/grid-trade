// v1.2 visual-system 3.3：表格皮肤与按钮/输入框在主题层统一（data_page 只做主题级对齐）。
//
// 这里锁定「表头弱化小字 + 表头浅底 + 行白底」以及「一组里实心主色只给 FilledButton」两条约定，
// 避免后续页面再各自写死样式。

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/theme/app_theme.dart';
import 'package:grid_trade_app/src/theme/tokens.dart';

void main() {
  final theme = appTheme();

  test('表头：12/600 弱化色 + surfaceAlt 底；数据行白底', () {
    final dt = theme.dataTableTheme;
    expect(dt.headingTextStyle?.fontSize, V2Type.caption);
    expect(dt.headingTextStyle?.fontWeight, FontWeight.w600);
    expect(dt.headingTextStyle?.color, V2Colors.textSecondary);
    expect(dt.headingRowColor?.resolve(<WidgetState>{}) , V2Colors.surfaceAlt);
    expect(dt.dataRowColor?.resolve(<WidgetState>{}), V2Colors.surface);
  });

  test('一组按钮只有一个主按钮：FilledButton 是唯一实心主色', () {
    final filled = theme.filledButtonTheme.style!;
    expect(filled.backgroundColor?.resolve(<WidgetState>{}), V2Colors.primary);
    final outlined = theme.outlinedButtonTheme.style!;
    expect(outlined.backgroundColor, isNull, reason: 'OutlinedButton 不得实心主色');
    final elevated = theme.elevatedButtonTheme.style!;
    expect(elevated.backgroundColor?.resolve(<WidgetState>{}), V2Colors.surface);
  });

  test('输入框：白底 + 1px 边框，聚焦态 2px primary', () {
    final it = theme.inputDecorationTheme;
    expect(it.filled, isTrue);
    expect(it.fillColor, V2Colors.surface);
    final focused = it.focusedBorder! as OutlineInputBorder;
    expect(focused.borderSide.width, 2);
    expect(focused.borderSide.color, V2Colors.primary);
  });
}
