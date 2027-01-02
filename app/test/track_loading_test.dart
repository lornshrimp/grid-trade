// v1.2 design-closure Wave 4.3（UI-04）：减少动效接线。
//
// 系统开启「减少动画」（MediaQuery.disableAnimations = true）时：
// - TrackSpinner 输出静态圆环（不再有 CircularProgressIndicator 的旋转动画）；
// - TrackProgress 输出静态进度条（不确定进度用 20% 填充，不流动）。
// 正常模式下行为与改造前一致。

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/widgets/loading/track_loading.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('正常模式：TrackSpinner 仍是转动的 CircularProgressIndicator', (tester) async {
    await tester.pumpWidget(_host(const TrackSpinner(size: TrackSpinnerSize.inline)));
    final spinner = tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));
    expect(spinner.value, isNull, reason: '不确定进度 → 旋转动画');
  });

  testWidgets('减少动效：TrackSpinner 变静态圆环，不再有动画 widget（需求 6.3）', (tester) async {
    await tester.pumpWidget(_host(const TrackSpinner(size: TrackSpinnerSize.inline), reduce: true));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final box = tester.getSize(find.byType(TrackSpinner));
    expect(box, const Size(14, 14), reason: '尺寸与旋转指示器同源');
  });

  testWidgets('正常模式：不确定 TrackProgress 的 value 为 null（流动动画）', (tester) async {
    await tester.pumpWidget(_host(const TrackProgress()));
    final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(bar.value, isNull);
  });

  testWidgets('减少动效：不确定 TrackProgress 变静态条（value 0.2），有值时仍按比例', (tester) async {
    await tester.pumpWidget(_host(const TrackProgress(), reduce: true));
    final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(bar.value, 0.2);

    await tester.pumpWidget(_host(const TrackProgress(value: 0.6), reduce: true));
    final valued = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(valued.value, 0.6);
  });
}
