// 轻量折线图（无第三方图表依赖）：用于复盘看板的市值/成本/价格/收益率曲线。
// 支持十字光标 + 悬停数值提示（鼠标悬停 / 拖动），以及买卖点、K 线形态等点位标记。

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// 序列所属纵轴：量级差异大的序列（如市值 vs 浮动盈亏）分到右轴，避免小序列被压扁。
enum ChartAxis { left, right }

class ChartSeries {
  ChartSeries(
    this.name,
    this.values,
    this.color, {
    this.dashed = false,
    this.axis = ChartAxis.left,
    this.showPoints = false,
  });

  final String name;

  /// 与 labels 等长；null 表示该点无数据（断线）。
  final List<double?> values;
  final Color color;

  /// 虚线表示：即使色觉不同，也能靠线型区分序列。
  final bool dashed;
  final ChartAxis axis;

  /// 强制绘制数据点；不设置时点数 ≤ 45 的稀疏序列会自动画点。
  final bool showPoints;
}

/// 点位标记类型：买点 / 卖点 / K 线形态。
enum ChartMarkKind { buy, sell, pattern }

/// 图表标记：横坐标取 [index]（labels 下标），纵坐标取 [value]（该点所在 y 值）。
class ChartMarker {
  const ChartMarker({
    required this.index,
    required this.value,
    required this.kind,
    this.label = '',
    this.color,
  });

  final int index;
  final double value;
  final ChartMarkKind kind;
  final String label;
  final Color? color;
}

class LineChart extends StatefulWidget {
  const LineChart({
    super.key,
    required this.labels,
    required this.series,
    this.height = 260,
    this.markers = const [],
    this.showCrosshair = true,
    this.tooltipLabel = '日期',
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final double height;
  final List<ChartMarker> markers;

  /// 是否启用十字光标与悬停数值提示。
  final bool showCrosshair;

  /// 提示框首行的名称（默认“日期”）。
  final String tooltipLabel;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  static const double _left = 64.0;

  /// 有右轴序列时给右侧刻度留白。
  double get _right => widget.series.any((s) => s.axis == ChartAxis.right) ? 56.0 : 8.0;

  int? _hover;

  int? _indexAt(double dx, double width) {
    final n = widget.labels.length;
    if (n == 0) return null;
    final plotW = width - _left - _right;
    if (plotW <= 10) return null;
    if (dx < _left || dx > width - _right) return null;
    if (n == 1) return 0;
    final t = ((dx - _left) / plotW).clamp(0.0, 1.0);
    return (t * (n - 1)).round().clamp(0, n - 1);
  }

  void _hoverTo(double dx, double width) {
    if (!widget.showCrosshair) return;
    final idx = _indexAt(dx, width);
    if (idx != _hover) setState(() => _hover = idx);
  }

  void _clearHover() {
    if (_hover != null) setState(() => _hover = null);
  }

  @override
  void didUpdateWidget(covariant LineChart old) {
    super.didUpdateWidget(old);
    if (old.labels.length != widget.labels.length && _hover != null) {
      setState(() => _hover = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final textStyle = tt.labelSmall ?? const TextStyle();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final s in widget.series)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 16,
                    height: 8,
                    child: CustomPaint(painter: _LegendSwatchPainter(s.color, s.dashed)),
                  ),
                  const SizedBox(width: 6),
                  Text(s.axis == ChartAxis.right ? '${s.name}（右轴）' : s.name, style: tt.bodySmall),
                ],
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: widget.height,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return MouseRegion(
                cursor: widget.showCrosshair ? SystemMouseCursors.precise : MouseCursor.defer,
                onHover: (e) => _hoverTo(e.localPosition.dx, width),
                onExit: (_) => _clearHover(),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _hoverTo(d.localPosition.dx, width),
                  onHorizontalDragStart: (d) => _hoverTo(d.localPosition.dx, width),
                  onHorizontalDragUpdate: (d) => _hoverTo(d.localPosition.dx, width),
                  onHorizontalDragEnd: (_) => _clearHover(),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _LineChartPainter(
                            labels: widget.labels,
                            series: widget.series,
                            markers: widget.markers,
                            hoverIndex: _hover,
                            rightMargin: _right,
                            gridColor: cs.outlineVariant.withValues(alpha: 0.5),
                            textColor: cs.onSurfaceVariant,
                            textStyle: textStyle,
                            crosshairColor: cs.onSurface.withValues(alpha: 0.45),
                            markerRingColor: cs.surface,
                          ),
                        ),
                      ),
                      if (_hover != null && _hover! < widget.labels.length)
                        _buildTooltip(context, width, _hover!, cs, tt),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// 悬停数值提示（Widget 层渲染，便于读屏与测试）。
  Widget _buildTooltip(BuildContext context, double width, int index, ColorScheme cs, TextTheme tt) {
    final plotW = width - _left - _right;
    final n = widget.labels.length;
    final anchorX = n <= 1 || plotW <= 10 ? _left + plotW / 2 : _left + plotW * index / (n - 1);
    final onRight = anchorX < width * 0.6;
    final fg = cs.onInverseSurface;
    final rows = <Widget>[
      Text('${widget.tooltipLabel} ${widget.labels[index]}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w600)),
      for (final s in widget.series)
        if (index < s.values.length)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 7, height: 7, color: s.color),
                const SizedBox(width: 4),
                Text(
                  '${s.name} ${s.values[index] == null ? '—' : _fmtValue(s.values[index]!)}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
                ),
              ],
            ),
          ),
      for (final m in widget.markers)
        if (m.index == index && m.label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  switch (m.kind) {
                    ChartMarkKind.buy => Icons.arrow_upward,
                    ChartMarkKind.sell => Icons.arrow_downward,
                    ChartMarkKind.pattern => Icons.circle_outlined,
                  },
                  size: 11,
                  color: m.color ?? fg,
                ),
                const SizedBox(width: 3),
                Text(m.label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg)),
              ],
            ),
          ),
    ];
    return Positioned(
      top: 10,
      left: onRight ? anchorX + 12 : null,
      right: onRight ? null : (width - anchorX + 12),
      child: IgnorePointer(
        child: Container(
          constraints: BoxConstraints(maxWidth: math.min(280, math.max(120, width - 24))),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: cs.inverseSurface.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: rows),
        ),
      ),
    );
  }

  String _fmtValue(double v) {
    final a = v.abs();
    if (a >= 1000) return v.toStringAsFixed(0);
    if (a >= 10) return v.toStringAsFixed(2);
    if (a >= 0.1) return v.toStringAsFixed(3);
    return v.toStringAsFixed(4);
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.labels,
    required this.series,
    required this.markers,
    required this.hoverIndex,
    required this.rightMargin,
    required this.gridColor,
    required this.textColor,
    required this.textStyle,
    required this.crosshairColor,
    required this.markerRingColor,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final List<ChartMarker> markers;
  final int? hoverIndex;
  final double rightMargin;
  final Color gridColor;
  final Color textColor;
  final TextStyle textStyle;
  final Color crosshairColor;
  final Color markerRingColor;

  static const double _left = 64.0, _top = 8.0, _bottom = 22.0;

  /// 计算某一纵轴的取值范围（含 6% 留白）；该轴没有数据时 [present] 为 false。
  ({double lo, double hi, bool present}) _rangeOf(ChartAxis axis) {
    double? minV, maxV;
    for (final s in series.where((s) => s.axis == axis)) {
      for (final v in s.values) {
        if (v == null || v.isNaN || v.isInfinite) continue;
        minV = minV == null ? v : math.min(minV, v);
        maxV = maxV == null ? v : math.max(maxV, v);
      }
    }
    if (minV == null || maxV == null) return (lo: 0, hi: 1, present: false);
    var lo = minV, hi = maxV;
    if (hi - lo < 1e-12) {
      hi += 1;
      lo -= 1;
    }
    final pad = (hi - lo) * 0.06;
    return (lo: lo - pad, hi: hi + pad, present: true);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = _left, top = _top, bottom = _bottom;
    final right = rightMargin;
    final plotW = size.width - left - right;
    final plotH = size.height - top - bottom;
    if (plotW <= 10 || plotH <= 10) return;

    final lRange = _rangeOf(ChartAxis.left);
    final rRange = _rangeOf(ChartAxis.right);
    // 主刻度轴：优先左轴；只有右轴序列时用右轴刻度。
    final mainRange = lRange.present ? lRange : rRange;
    if (!mainRange.present) return;

    double xOf(int i) => labels.length <= 1 ? left + plotW / 2 : left + plotW * i / (labels.length - 1);
    double yOf(double v, ChartAxis axis) {
      final r = axis == ChartAxis.right && rRange.present ? rRange : mainRange;
      return top + plotH - (v - r.lo) / (r.hi - r.lo) * plotH;
    }

    // 网格与 y 轴刻度（左轴为主刻度；有右轴序列时右侧同步标注右轴数值）
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var g = 0; g <= 4; g++) {
      final y = top + plotH * g / 4;
      canvas.drawLine(Offset(left, y), Offset(left + plotW, y), grid);
      final val = mainRange.hi - (mainRange.hi - mainRange.lo) * g / 4;
      if (lRange.present) {
        _text(canvas, _fmtAxis(val, mainRange.hi - mainRange.lo), Offset(left - 6, y), alignRight: true, centerY: true);
      }
      if (rRange.present) {
        final rv = rRange.hi - (rRange.hi - rRange.lo) * g / 4;
        _text(canvas, _fmtAxis(rv, rRange.hi - rRange.lo), Offset(left + plotW + 6, y), centerY: true);
      }
    }

    // x 轴刻度（首/中/尾）
    if (labels.isNotEmpty) {
      _text(canvas, labels.first, Offset(left, top + plotH + 4));
      if (labels.length > 2) _text(canvas, labels[labels.length ~/ 2], Offset(left + plotW / 2, top + plotH + 4), centerX: true);
      if (labels.length > 1) _text(canvas, labels.last, Offset(left + plotW, top + plotH + 4), alignRight: true);
    }

    // 折线（按各自纵轴映射）+ 稀疏序列自动打点，便于色觉差异下辨识
    final autoPoints = labels.length <= 45;
    for (final s in series) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true;
      final path = Path();
      var started = false;
      final points = <Offset>[];
      for (var i = 0; i < s.values.length && i < labels.length; i++) {
        final v = s.values[i];
        if (v == null || v.isNaN || v.isInfinite) {
          started = false;
          continue;
        }
        final p = Offset(xOf(i), yOf(v, s.axis));
        points.add(p);
        if (!started) {
          path.moveTo(p.dx, p.dy);
          started = true;
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      if (s.dashed) {
        _drawDashed(canvas, path, paint);
      } else {
        canvas.drawPath(path, paint);
      }
      if ((s.showPoints || autoPoints) && points.length <= 60) {
        final fill = Paint()..color = s.color;
        final ring = Paint()
          ..color = markerRingColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        for (final p in points) {
          canvas.drawCircle(p, 2.4, fill);
          canvas.drawCircle(p, 2.4, ring);
        }
      }
    }

    // 点位标记（买卖点 / K 线形态）
    for (final m in markers) {
      if (m.index < 0 || m.index >= labels.length) continue;
      if (m.value.isNaN || m.value.isInfinite) continue;
      final x = xOf(m.index);
      final y = yOf(m.value, ChartAxis.left);
      final color = m.color ?? textColor;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      switch (m.kind) {
        case ChartMarkKind.buy:
          // 买点：数据点下方朝上三角
          final path = Path()
            ..moveTo(x, y + 6)
            ..lineTo(x - 4.5, y + 13)
            ..lineTo(x + 4.5, y + 13)
            ..close();
          canvas.drawPath(path, paint);
        case ChartMarkKind.sell:
          // 卖点：数据点上方朝下三角
          final path = Path()
            ..moveTo(x, y - 6)
            ..lineTo(x - 4.5, y - 13)
            ..lineTo(x + 4.5, y - 13)
            ..close();
          canvas.drawPath(path, paint);
        case ChartMarkKind.pattern:
          // 形态：空心小圆
          canvas.drawCircle(
            Offset(x, y - 7),
            3,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );
      }
    }

    // 十字光标与悬停点高亮（数值提示框由 Widget 层渲染）
    final hi2 = hoverIndex;
    if (hi2 != null && hi2 >= 0 && hi2 < labels.length) {
      final x = xOf(hi2);
      final cross = Paint()
        ..color = crosshairColor
        ..strokeWidth = 1;
      canvas.drawLine(Offset(x, top), Offset(x, top + plotH), cross);

      for (final s in series) {
        if (hi2 >= s.values.length) continue;
        final v = s.values[hi2];
        if (v == null || v.isNaN || v.isInfinite) continue;
        canvas.drawCircle(Offset(x, yOf(v, s.axis)), 3, Paint()..color = s.color);
        canvas.drawCircle(
          Offset(x, yOf(v, s.axis)),
          3,
          Paint()
            ..color = markerRingColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
  }

  void _drawDashed(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        final seg = m.extractPath(d, math.min(d + 6, m.length));
        canvas.drawPath(seg, paint);
        d += 10;
      }
    }
  }

  String _fmtAxis(double v, double span) {
    if (span >= 1000) return v.toStringAsFixed(0);
    if (span >= 10) return v.toStringAsFixed(1);
    if (span >= 0.5) return v.toStringAsFixed(2);
    return v.toStringAsFixed(3);
  }

  void _text(Canvas canvas, String text, Offset anchor, {bool alignRight = false, bool centerX = false, bool centerY = false}) {
    final tp = TextPainter(text: TextSpan(text: text, style: textStyle.copyWith(color: textColor)), textDirection: ui.TextDirection.ltr)..layout();
    var dx = anchor.dx;
    if (alignRight) dx -= tp.width;
    if (centerX) dx -= tp.width / 2;
    var dy = anchor.dy;
    if (centerY) dy -= tp.height / 2;
    tp.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) =>
      old.labels != labels ||
      old.series != series ||
      old.markers != markers ||
      old.hoverIndex != hoverIndex ||
      old.rightMargin != rightMargin ||
      old.gridColor != gridColor ||
      old.textColor != textColor;
}

/// 图例线型示意：实线 / 虚线，让序列不只好靠颜色区分。
class _LegendSwatchPainter extends CustomPainter {
  _LegendSwatchPainter(this.color, this.dashed);
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..isAntiAlias = true;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), paint);
      x += 7;
    }
  }

  @override
  bool shouldRepaint(covariant _LegendSwatchPainter old) => old.color != color || old.dashed != dashed;
}
