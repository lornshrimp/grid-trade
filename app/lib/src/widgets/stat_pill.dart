// 状态徽标（v1.2 visual-system 需求 6.1）：soft 底 + 语义文字 + 图标，胶囊圆角，11px。
//
// 用于体检计数、状态标注等「少量状态信息」；颜色只从 [StatusColors] / 语义 token 取，
// 不随涨跌配色方案切换。

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../trade_colors.dart';

/// 语义档位（与体检良好 / 留意 / 预警 / 中性 对应）。
enum StatTone { good, watch, warn, info, neutral }

class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.label,
    this.tone = StatTone.neutral,
    this.icon,
  });

  final String label;
  final StatTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final (Color bg, Color fg) = switch (tone) {
      StatTone.good => (StatusColors.goodBg, StatusColors.goodFg),
      StatTone.watch => (StatusColors.watchBg, StatusColors.watchFg),
      StatTone.warn => (StatusColors.warnBg, StatusColors.warnFg),
      StatTone.info => (V2Colors.blue50, V2Colors.info),
      StatTone.neutral => (Theme.of(context).colorScheme.surfaceContainerHigh,
          Theme.of(context).colorScheme.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(label, style: tt.labelSmall?.copyWith(color: fg)),
        ],
      ),
    );
  }
}
