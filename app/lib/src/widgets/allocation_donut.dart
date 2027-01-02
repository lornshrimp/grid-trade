// 资产分布环形图（v1.0 任务 3.4）：CustomPainter 自绘，不引第三方库。
//
// - 四个维度：按类型 / 按指数 / 按盈亏 / 按账户（数据全部来自 PortfolioAllocation 与 accountAllocation）。
// - v0.9.2 任务 2.3：配置了赛道标签（`allocation.hasTaxonomy`）时新增第五个维度「按赛道」
//   （`AllocationDimension.byTag`），切片来自 `AllocationChart.tagSlices`（由页面按
//   `buildTagAllocations` 结果构造，0 值切片已过滤）；无标签时不显示该维度。
// - 扇区最多 8 片，其余合成「其余 N 只」一片；中心显示当前维度与总额；环下方有图例行（名称 / 市值 / 占比）。
// - 点击或悬停扇区高亮，并通过 [onSelect] / [onSelectRest] 与页面行联动。
// - 颜色从主题 primary 经 HSLColor 派生色阶（不使用涨跌色）；不写色值字面量。

import 'dart:math' as math;

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';

/// 环形图维度。
enum AllocationDimension {
  byType('按类型'),
  byIndex('按指数'),
  byPnl('按盈亏'),
  byAccount('按账户'),
  byTag('按赛道');

  const AllocationDimension(this.label);
  final String label;
}

/// 环形图的一片。
class AllocationSlice {
  const AllocationSlice({
    required this.key,
    required this.label,
    required this.value,
    required this.weight,
    this.count = 1,
    this.isRest = false,
  });

  final String key;
  final String label;
  final double value;
  final double weight;
  final int count;
  final bool isRest;
}

/// 最多显示的独立扇区数（超过时第 8 片为「其余」）。
const int kDonutMaxSlices = 8;

/// 把任意维度的全量切片压成环形图用的扇区列表（≤ [kDonutMaxSlices]，末片可为「其余」）。
List<AllocationSlice> buildDonutSlices(List<AllocationSlice> all, {int maxSlices = kDonutMaxSlices}) {
  final positive = [for (final s in all) if (s.value > 0) s];
  if (positive.length <= maxSlices) return positive;
  final head = positive.take(maxSlices - 1).toList();
  final rest = positive.skip(maxSlices - 1).toList();
  final restValue = rest.fold<double>(0, (a, s) => a + s.value);
  final restCount = rest.fold<int>(0, (a, s) => a + (s.isRest ? s.count : s.count < 1 ? 1 : s.count));
  final restWeight = rest.fold<double>(0, (a, s) => a + s.weight);
  return [
    ...head,
    AllocationSlice(
      key: '__rest__',
      label: '其余 $restCount 只',
      value: restValue,
      weight: restWeight,
      count: restCount,
      isRest: true,
    ),
  ];
}

class AllocationChart extends StatefulWidget {
  const AllocationChart({
    super.key,
    required this.allocation,
    required this.accounts,
    this.tagSlices = const [],
    this.showTagDimension = false,
    this.onSelect,
    this.onSelectRest,
  });

  final PortfolioAllocation allocation;
  final List<AccountSlice> accounts;

  /// 「按赛道」维度的切片（0 值切片由页面过滤，`key` 为 `tag:<tagId>`）。
  final List<AllocationSlice> tagSlices;

  /// 是否显示「按赛道」维度（= `allocation.hasTaxonomy`，无标签时不显示）。
  final bool showTagDimension;
  final ValueChanged<AllocationSlice>? onSelect;
  final VoidCallback? onSelectRest;

  @override
  State<AllocationChart> createState() => _AllocationChartState();
}

class _AllocationChartState extends State<AllocationChart> {
  AllocationDimension _dim = AllocationDimension.byType;
  int? _active;

  List<AllocationSlice> _rawSlices(AllocationDimension dim) {
    final a = widget.allocation;
    switch (dim) {
      case AllocationDimension.byType:
        return [
          for (final t in a.types)
            AllocationSlice(
              key: 'type:${t.label}',
              label: t.label,
              value: t.marketValue,
              weight: t.weight,
              count: t.count,
            ),
        ];
      case AllocationDimension.byIndex:
        return [
          for (final i in a.indexes)
            AllocationSlice(
              key: 'index:${i.indexName}',
              label: i.indexName,
              value: i.marketValue,
              weight: i.weight,
              count: i.count,
            ),
          if (a.unclassifiedCount > 0)
            AllocationSlice(
              key: 'index:__none__',
              label: '未绑定指数',
              value: a.unclassifiedValue,
              weight: a.total == 0 ? 0 : a.unclassifiedValue / a.total,
              count: a.unclassifiedCount,
            ),
        ];
      case AllocationDimension.byPnl:
        return [
          for (final b in a.buckets)
            AllocationSlice(
              key: 'bucket:${b.key}',
              label: b.label,
              value: b.marketValue,
              weight: b.weight,
              count: b.count,
            ),
        ];
      case AllocationDimension.byAccount:
        final accounts = widget.accounts.isNotEmpty ? widget.accounts : a.accounts;
        return [
          for (final acc in accounts)
            AllocationSlice(
              key: 'account:${acc.label}',
              label: acc.label,
              value: acc.marketValue,
              weight: acc.weight,
              count: acc.count,
            ),
        ];
      case AllocationDimension.byTag:
        return widget.tagSlices;
    }
  }

  double _total(AllocationDimension dim) {
    final a = widget.allocation;
    if (dim == AllocationDimension.byAccount) {
      final accounts = widget.accounts.isNotEmpty ? widget.accounts : a.accounts;
      return accounts.fold<double>(0, (s, x) => s + x.marketValue);
    }
    return a.total;
  }

  void _pick(int index, AllocationSlice s) {
    setState(() => _active = _active == index ? null : index);
    if (s.isRest) {
      widget.onSelectRest?.call();
    } else {
      widget.onSelect?.call(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    // 未配置标签时不提供「按赛道」维度；若当前停在 byTag 而后标签被清空，回落到按类型。
    final dims = <AllocationDimension>[
      for (final d in AllocationDimension.values)
        if (d != AllocationDimension.byTag || widget.showTagDimension) d,
    ];
    final dim = dims.contains(_dim) ? _dim : AllocationDimension.byType;
    final slices = buildDonutSlices(_rawSlices(dim));
    final total = _total(dim);
    final colors = _palette(cs, slices);
    final summary = slices
        .map((s) => '${s.label} ${fmtPct(s.weight, digits: 1)}')
        .join('，');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<AllocationDimension>(
              key: const Key('donut-dimension'),
              showSelectedIcon: false,
              segments: [
                for (final d in dims)
                  ButtonSegment<AllocationDimension>(
                    value: d,
                    label: Text(d.label, key: Key('donut-dim-${d.name}')),
                  ),
              ],
              selected: {dim},
              onSelectionChanged: (set) => setState(() {
                _dim = set.first;
                _active = null;
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (slices.isEmpty || total <= 0)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('当前维度没有可分的市值。', style: tt.bodySmall),
          )
        else
          Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _DonutCanvas(
                slices: slices,
                total: total,
                colors: colors,
                active: _active,
                centerTitle: '${dim.label} · 合计',
                centerValue: fmtMoney(total),
                onTapIndex: (i) => _pick(i, slices[i]),
                onHoverIndex: (i) => setState(() => _active = i),
                semanticsLabel: '资产分布环形图（${dim.label}）',
                semanticsValue: summary,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 280, maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < slices.length; i++)
                      _legendRow(context, slices[i], colors[i], i),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _legendRow(BuildContext context, AllocationSlice s, Color color, int index) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final active = _active == index;
    return Semantics(
      label: '${s.label} ${fmtMoney(s.value)} ${fmtPct(s.weight, digits: 1)}',
      child: InkWell(
        key: Key('donut-legend-${s.key}'),
        borderRadius: BorderRadius.circular(4),
        onTap: () => _pick(index, s),
        onHover: (over) => setState(() => _active = over ? index : (_active == index ? null : _active)),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? cs.surfaceContainerHighest : null,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              Expanded(child: Text(s.label, style: tt.bodySmall, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Text(
                '${fmtMoney(s.value)} · ${fmtPct(s.weight, digits: 1)}',
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Color> _palette(ColorScheme cs, List<AllocationSlice> slices) {
    if (slices.isEmpty) return const [];
    final base = HSLColor.fromColor(cs.primary);
    final count = slices.length;
    final out = <Color>[];
    for (var i = 0; i < count; i++) {
      if (slices[i].isRest) {
        out.add(cs.outline);
        continue;
      }
      final t = count <= 1 ? 0.0 : i / (count - 1);
      final h = (base.hue + t * 70) % 360;
      final l = (base.lightness + (t - 0.5) * 0.30).clamp(0.30, 0.72).toDouble();
      final sat = (base.saturation * (0.85 + 0.15 * t)).clamp(0.25, 0.90).toDouble();
      out.add(HSLColor.fromAHSL(1, h, sat, l).toColor());
    }
    return out;
  }
}

class _DonutCanvas extends StatelessWidget {
  const _DonutCanvas({
    required this.slices,
    required this.total,
    required this.colors,
    required this.active,
    required this.centerTitle,
    required this.centerValue,
    required this.onTapIndex,
    required this.onHoverIndex,
    required this.semanticsLabel,
    required this.semanticsValue,
  });

  final List<AllocationSlice> slices;
  final double total;
  final List<Color> colors;
  final int? active;
  final String centerTitle;
  final String centerValue;
  final ValueChanged<int> onTapIndex;
  final ValueChanged<int?> onHoverIndex;
  final String semanticsLabel;
  final String semanticsValue;

  static const double _size = 210;
  static const double _stroke = 30;

  static const double _inner = _size / 2 - _stroke - 4;
  static const double _outer = _size / 2;

  void _handleTap(Offset local) {
    final i = _hit(local);
    if (i != null) onTapIndex(i);
  }

  int? _hit(Offset local) {
    final c = const Offset(_size / 2, _size / 2);
    final d = local - c;
    final dist = d.distance;
    if (dist < _inner - 4 || dist > _outer + 4) return null;
    var angle = math.atan2(d.dy, d.dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;
    var acc = 0.0;
    for (var i = 0; i < slices.length; i++) {
      final sweep = 2 * math.pi * (slices[i].value / total);
      if (angle >= acc && angle < acc + sweep) return i;
      acc += sweep;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: semanticsLabel,
      value: semanticsValue,
      child: MouseRegion(
        onHover: (e) => onHoverIndex(_hit(e.localPosition)),
        onExit: (_) => onHoverIndex(null),
        child: GestureDetector(
          key: const Key('donut-canvas'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _handleTap(d.localPosition),
          child: SizedBox(
            width: _size,
            height: _size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(_size, _size),
                  painter: _DonutPainter(
                    slices: slices,
                    total: total,
                    colors: colors,
                    active: active,
                    dimmed: active != null,
                  ),
                ),
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(_stroke + 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(centerTitle, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            centerValue,
                            style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.total,
    required this.colors,
    required this.active,
    required this.dimmed,
  });

  final List<AllocationSlice> slices;
  final double total;
  final List<Color> colors;
  final int? active;
  final bool dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: size.width / 2 - _DonutCanvas._stroke / 2 - 2);
    var start = -math.pi / 2;
    const gap = 0.014;
    for (var i = 0; i < slices.length; i++) {
      final sweep = 2 * math.pi * (slices[i].value / total);
      final isActive = active == i;
      final alpha = active == null ? 0.95 : (isActive ? 1.0 : 0.30);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? _DonutCanvas._stroke + 8 : _DonutCanvas._stroke
        ..color = colors[i % colors.length].withValues(alpha: alpha)
        ..strokeCap = StrokeCap.butt;
      final drawSweep = math.max(sweep - gap, 0.004);
      canvas.drawArc(rect, start + gap / 2, drawSweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.active != active ||
      old.total != total ||
      old.slices.length != slices.length ||
      old.dimmed != dimmed ||
      old.colors.join(',') != colors.join(',');
}
