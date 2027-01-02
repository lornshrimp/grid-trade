// 就近反馈提示：在窗口顶部居中短暂显示一条消息（UX-13）。
// 原来的反馈只出现在窗口最底部的全局状态条，距按钮/操作点太远，长页面里尤其容易被漏看。
//
// v1.0 需求 7.5：支持可选动作按钮（如「记一笔」保存后 8 秒内「撤销」）。

import 'package:material_ui/material_ui.dart';

/// 在 root overlay 顶部显示一条提示。
///
/// - 不抢占焦点、不遮挡底部状态条；
/// - [isError] 为 true 时用错误色，便于区分成功/失败；
/// - [actionLabel] + [onAction]：带一个可点动作（如「撤销」），点击后收起提示并调用 [onAction]；
///   带动作时默认停留 [actionDuration]（8 秒），不带动作时 [duration] 默认 2.6 秒；
/// - 找不到 Overlay（例如纯测试环境）时静默返回，调用方无需判断。
void showTopToast(
  BuildContext context,
  String text, {
  bool isError = false,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(milliseconds: 2600),
  Duration actionDuration = const Duration(seconds: 8),
}) {
  if (text.trim().isEmpty) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final cs = Theme.of(context).colorScheme;
  final bg = isError ? cs.errorContainer : cs.inverseSurface;
  final fg = isError ? cs.onErrorContainer : cs.onInverseSurface;
  // v1.2：Toast 挂在 root overlay 上，页面销毁后 builder 可能被重建；
  // 提前把文字样式取好（不依赖已失活的 context），否则会抛「deactivated ancestor」。
  final textStyle = Theme.of(context).textTheme.bodySmall?.copyWith(color: fg);
  final hasAction = actionLabel != null && onAction != null;

  late OverlayEntry entry;
  var removed = false;
  void remove() {
    if (removed) return;
    removed = true;
    try {
      entry.remove();
    } catch (_) {
      // overlay 已随页面销毁，忽略。
    }
  }

  entry = OverlayEntry(
    builder: (_) => Positioned(
      top: 56,
      left: 24,
      right: 24,
      child: IgnorePointer(
        ignoring: !hasAction,
        child: Center(
          child: Material(
            color: bg,
            elevation: 6,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(isError ? Icons.error_outline : Icons.check_circle_outline, size: 16, color: fg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: textStyle,
                    ),
                  ),
                  if (hasAction) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      key: const Key('toast-action'),
                      style: TextButton.styleFrom(
                        foregroundColor: cs.inversePrimary,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        remove();
                        onAction();
                      },
                      child: Text(actionLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  Future<void>.delayed(hasAction ? actionDuration : duration).then((_) => remove());
}
