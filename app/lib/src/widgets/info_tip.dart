// 术语就地解释入口（v0.6 UX2-05）：一个 `?` 图标，悬停看一句话，点击看完整定义。
//
// 可达性：IconButton 自带焦点与键盘激活；弹层用 AlertDialog（Esc / 点击遮罩可关）；
// 图标带 Semantics 标签，读屏能读出「解释：<术语名>」。

import 'package:material_ui/material_ui.dart';

import '../terms.dart';

/// 就地解释图标：`?`（或自定义图标）。
class InfoTip extends StatelessWidget {
  const InfoTip({super.key, required this.termId, this.label, this.icon = Icons.help_outline, this.size = 15});

  /// 术语 id（见 `terms.dart` 的 `kTerms`）。
  final String termId;

  /// 覆盖显示名（例如表头里想写成「每跌 (?)」而不是「每跌 / 每涨」）。
  final String? label;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final term = termOf(termId);
    if (term == null) return const SizedBox.shrink();
    final name = label ?? term.display;
    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      tooltip: '${term.display}：${term.definition}',
      iconSize: size,
      icon: Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
      onPressed: () => showTermDialog(context, termId, label: name),
    );
  }
}

/// 展示某条术语的完整定义（一句话 / 口径 / 常见误解）。
Future<void> showTermDialog(BuildContext context, String termId, {String? label}) async {
  final term = termOf(termId);
  if (term == null) return;
  final tt = Theme.of(context).textTheme;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(label ?? term.display),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(term.definition, style: tt.bodyMedium),
            if (term.formula != null) ...[
              const SizedBox(height: 10),
              Text('怎么算', style: tt.labelLarge),
              const SizedBox(height: 2),
              Text(term.formula!, style: tt.bodySmall),
            ],
            if (term.misuse != null) ...[
              const SizedBox(height: 10),
              Text('常见误解', style: tt.labelLarge),
              const SizedBox(height: 2),
              Text(term.misuse!, style: tt.bodySmall),
            ],
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('知道了'))],
    ),
  );
}

/// 表头用：`文字 + ?`，用于 DataColumn / 统计卡标题。
class LabelWithTip extends StatelessWidget {
  const LabelWithTip({super.key, required this.text, required this.termId, this.label});

  final String text;
  final String termId;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text),
        const SizedBox(width: 2),
        InfoTip(termId: termId, label: label ?? text),
      ],
    );
  }
}
