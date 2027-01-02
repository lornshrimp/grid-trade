// 统一空态（v1.2 visual-system 需求 6.1）：图标 32 + 标题 + 说明 + 至多一个主按钮。
//
// 现状三种写法并存（组合页 / 决策台 / 复盘页各自的 Center+Text），这里收成一处。
// 用图标 32、titleMedium、bodySmall，全部取主题，不写色值字面量。

import 'package:material_ui/material_ui.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;

  /// 至多一个主按钮（FilledButton）。
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 32, color: cs.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(title, style: tt.titleMedium, textAlign: TextAlign.center),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(message!, style: tt.bodySmall, textAlign: TextAlign.center),
              ],
              if (action != null) ...[
                const SizedBox(height: 16),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
