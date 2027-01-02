// 加载三态的统一外观（v1.2 visual-system 需求 6.3）。
//
// 全站进度指示只走这一处口径：尺寸、描边、颜色同源，不再各页各写
// `SizedBox(14/16/12, ...)` 与 `strokeWidth: 2/3` 的字面量。
//
// - [TrackSpinner]：旋转指示器，三档尺寸（block / inline / micro）；
// - [TrackProgress]：线性进度条，一条 3px 轨道，有值时按比例填充；
// - [TrackLoading]：整块区域加载态（居中 spinner，可选提示文案）。
//
// 颜色统一取 `colorScheme.primary`，轨道取 `surfaceContainerHighest`。

import 'package:material_ui/material_ui.dart';

/// 旋转指示器的三档尺寸。
enum TrackSpinnerSize {
  /// 区块级（页面/卡片整块加载）：28px、描边 3。
  block(size: 28, stroke: 3),

  /// 行内/按钮内（跟随文字）：14px、描边 2。
  inline(size: 14, stroke: 2),

  /// 微尺寸（状态条、芯片内）：12px、描边 2。
  micro(size: 12, stroke: 2);

  const TrackSpinnerSize({required this.size, required this.stroke});

  final double size;
  final double stroke;
}

class TrackSpinner extends StatelessWidget {
  const TrackSpinner({
    super.key,
    this.size = TrackSpinnerSize.inline,
    this.color,
  });

  final TrackSpinnerSize size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: size.size,
      height: size.size,
      child: CircularProgressIndicator(
        strokeWidth: size.stroke,
        color: color ?? cs.primary,
      ),
    );
  }
}

/// 线性进度条：高 3px、两端圆角、轨道 `surfaceContainerHighest`、填充 `primary`。
class TrackProgress extends StatelessWidget {
  const TrackProgress({super.key, this.value, this.color});

  /// 0..1；为 null 时表示不确定进度的循环动画。
  final double? value;

  /// 填充色；null 时取 `colorScheme.primary`（资产分布条按分类传色）。
  final Color? color;

  static const double height = 3;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LinearProgressIndicator(
      value: value?.clamp(0.0, 1.0),
      minHeight: height,
      borderRadius: BorderRadius.circular(height / 2),
      color: color ?? cs.primary,
      backgroundColor: cs.surfaceContainerHighest,
    );
  }
}

/// 整块区域加载态：居中 spinner + 可选一行提示文案。
class TrackLoading extends StatelessWidget {
  const TrackLoading({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TrackSpinner(size: TrackSpinnerSize.block),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              style: tt.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
