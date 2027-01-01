// 就近反馈提示：在窗口顶部居中短暂显示一条消息（UX-13）。
// 原来的反馈只出现在窗口最底部的全局状态条，距按钮/操作点太远，长页面里尤其容易被漏看。

import 'package:material_ui/material_ui.dart';

/// 在 root overlay 顶部显示一条 2.6 秒后自动消失的提示。
///
/// - 不抢占焦点、不遮挡底部状态条；
/// - [isError] 为 true 时用错误色，便于区分成功/失败；
/// - 找不到 Overlay（例如纯测试环境）时静默返回，调用方无需判断。
void showTopToast(BuildContext context, String text, {bool isError = false}) {
  if (text.trim().isEmpty) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final cs = Theme.of(context).colorScheme;
  final bg = isError ? cs.errorContainer : cs.inverseSurface;
  final fg = isError ? cs.onErrorContainer : cs.onInverseSurface;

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
      top: 18,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: Center(
          child: Material(
            color: bg,
            elevation: 6,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                      style: TextStyle(fontSize: 12.5, color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  Future<void>.delayed(const Duration(milliseconds: 2600)).then((_) => remove());
}
