import 'package:flutter/gestures.dart';
import 'package:grid_trade_app/src/widgets/line_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpChart(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                LineChart(
                  labels: const ['2026-01-02', '2026-01-03', '2026-01-04'],
                  series: [
                    ChartSeries('收盘价', const [4.0, 4.2, 4.1], Colors.blue),
                    ChartSeries('MA7', const [null, 4.1, 4.15], Colors.orange, dashed: true),
                  ],
                  markers: const [
                    ChartMarker(index: 1, value: 4.2, kind: ChartMarkKind.buy, label: '买入 500 股 @ 4.200'),
                    ChartMarker(index: 2, value: 4.1, kind: ChartMarkKind.sell, label: '卖出 200 股 @ 4.100'),
                    ChartMarker(index: 2, value: 4.1, kind: ChartMarkKind.pattern, label: '形态：十字星'),
                  ],
                  height: 240,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 绘图区（LineChart 内部的 MouseRegion）矩形。
  Rect plotRect(WidgetTester tester) => tester.getRect(find.byType(MouseRegion).last);

  testWidgets('十字光标：鼠标悬停显示日期与各序列数值', (tester) async {
    await pumpChart(tester);
    expect(find.textContaining('日期 2026'), findsNothing);

    final plot = plotRect(tester);
    final y = plot.center.dy;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.addPointer(location: Offset(plot.center.dx, y)));
    await tester.sendEventToBinding(pointer.hover(Offset(plot.center.dx, y)));
    await tester.pump();
    // 最右侧 → 最后一个交易日
    await tester.sendEventToBinding(pointer.hover(Offset(plot.right - 10, y)));
    await tester.pump();

    expect(find.text('日期 2026-01-04'), findsOneWidget);
    expect(find.text('收盘价 4.100'), findsOneWidget);
    expect(find.text('MA7 4.150'), findsOneWidget);
    // 该日标记（卖点 + 形态）出现在提示里
    expect(find.text('卖出 200 股 @ 4.100'), findsOneWidget);
    expect(find.text('形态：十字星'), findsOneWidget);

    // 移出图表后提示消失
    await tester.sendEventToBinding(pointer.hover(Offset(plot.left - 30, plot.top - 30)));
    await tester.pump();
    expect(find.textContaining('日期 2026'), findsNothing);
  });

  testWidgets('十字光标：拖到中间位置显示买点标注与缺口序列的「—」', (tester) async {
    await pumpChart(tester);
    final plot = plotRect(tester);
    final y = plot.center.dy;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.addPointer(location: Offset(plot.center.dx, y)));
    await tester.pump();
    // 第一段（index 0）：MA7 无数据，显示“—”
    await tester.sendEventToBinding(pointer.hover(Offset(plot.left + 70, y)));
    await tester.pump();
    expect(find.text('日期 2026-01-02'), findsOneWidget);
    expect(find.text('MA7 —'), findsOneWidget);

    // 中间位置（index 1）：命中买点
    await tester.sendEventToBinding(pointer.hover(Offset(plot.center.dx, y)));
    await tester.pump();
    expect(find.text('买入 500 股 @ 4.200'), findsOneWidget);
  });

  testWidgets('双 y 轴：右轴序列在图例标注「右轴」，量级差异不影响绘制', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 700,
            child: LineChart(
              labels: const ['2026-01-02', '2026-01-03', '2026-01-04'],
              series: [
                ChartSeries('市值', const [120000, 121500, 119800], Colors.blue),
                ChartSeries('浮动盈亏', const [-300, 1200, -500], Colors.red, axis: ChartAxis.right),
              ],
              height: 200,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('市值'), findsOneWidget);
    expect(find.text('浮动盈亏（右轴）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('showCrosshair=false 时悬停不出提示', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              LineChart(
                labels: const ['2026-01-02', '2026-01-03'],
                series: [ChartSeries('收盘价', const [4.0, 4.2], Colors.blue)],
                showCrosshair: false,
                height: 200,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final plot = plotRect(tester);
    final y = plot.center.dy;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.addPointer(location: Offset(plot.center.dx, y)));
    await tester.sendEventToBinding(pointer.hover(Offset(plot.center.dx, y)));
    await tester.pump();
    await tester.sendEventToBinding(pointer.hover(Offset(plot.right - 10, y)));
    await tester.pump();
    expect(find.textContaining('日期 2026'), findsNothing);
  });
}
