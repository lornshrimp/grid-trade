// v1.2 visual-system 需求 6.2 / 6.3 的源码级守卫：
//
// - 全站提示只能走 `showTopToast`，`app/lib` 内不得出现 `SnackBar(`；
// - 进度指示器只准出现在 `widgets/loading/track_loading.dart` 一处口径，页面里散落的
//   `CircularProgressIndicator` / `LinearProgressIndicator` 字面量一律视为回退；
// - `top_toast.dart` 的圆角不超过 8（当前 8）、顶部偏移 56（不被 AppBar 遮住）。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<File> _libDartFiles() {
  final root = Directory('lib');
  return root
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
}

void main() {
  test('app/lib 内不再出现 SnackBar(', () {
    final offenders = <String>[];
    for (final f in _libDartFiles()) {
      final src = f.readAsStringSync();
      if (src.contains('SnackBar(')) offenders.add(f.path);
    }
    expect(offenders, isEmpty, reason: '统一使用 showTopToast：$offenders');
  });

  test('进度指示器只在 track_loading.dart 一处出现', () {
    final offenders = <String>[];
    for (final f in _libDartFiles()) {
      if (f.path.replaceAll(r'\', '/').endsWith('widgets/loading/track_loading.dart')) {
        continue;
      }
      final src = f.readAsStringSync();
      if (src.contains('CircularProgressIndicator') || src.contains('LinearProgressIndicator')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty, reason: '统一走 TrackSpinner / TrackProgress / TrackLoading：$offenders');
  });

  test('top_toast 顶部 56、圆角 ≤ 8', () {
    final src = File('lib/src/widgets/top_toast.dart').readAsStringSync();
    expect(src.contains('top: 56'), isTrue);
    final m = RegExp(r'BorderRadius\.circular\((\d+)\)').firstMatch(src);
    expect(m, isNotNull);
    final r = int.parse(m!.group(1)!);
    expect(r, lessThanOrEqualTo(8));
  });
}
