// 错误口径模板（v1.0 Wave 5，需求 8.3 / 8.4）。
//
// 断言两件事：
//   1) 四类已知错误各给固定话术，兜底不吐异常类名；
//   2) `ErrorPanel` 正文里没有英文异常类名 / 栈 / 路径，技术细节只在「复制诊断信息」里。

import 'dart:io';

import 'package:data/data.dart' show DatabaseKeyException;
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/ui_error.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  test('文件被占用（errno 32）→ 关掉 Excel 后再试', () {
    final e = FileSystemException('Cannot open file', '示例路径', const OSError('另一个程序正在使用此文件', 32));
    final ui = mapError(e);
    expect(ui.what, contains('占用'));
    expect(ui.hint, contains('Excel'));
    expect(ui.details, isNotNull);
  });

  test('本地密钥不匹配 → 说清是什么情况，不让人以为数据丢了', () {
    final ui = mapError(const DatabaseKeyException('SQLCipher 未启用'));
    expect(ui.what, contains('数据库'));
    expect(ui.hint, contains('数据没有丢'));
  });

  test('格式类与网络类各走自己的话术', () {
    final fmt = mapError(StateError('交易流水表第 3 行 数量 不是数字（格式）'));
    expect(fmt.hint, contains('模板'));
    final net = mapError(Exception('SocketException: 行情接口连接超时'));
    expect(net.what, contains('行情'));
  });

  test('兜底：正文不出现英文异常类名与栈', () {
    final ui = mapError(StateError('boom'));
    expect(ui.what, '操作没有完成');
    expect(ui.what.contains('StateError'), isFalse);
    expect(ui.hint.contains('Stack'), isFalse);
    expect(ui.details, isNotNull);
  });

  testWidgets('ErrorPanel：结论 + 怎么办 + 重试 + 复制诊断信息（不直出异常）', (tester) async {
    var retried = 0;
    await tester.pumpWidget(_host(
      ErrorPanel(
        error: StateError('IOExceptionDetail'),
        retry: () => retried++,
      ),
    ));
    expect(find.byKey(const Key('error-panel')), findsOneWidget);
    expect(find.text('操作没有完成'), findsOneWidget);
    expect(find.textContaining('IOExceptionDetail'), findsNothing, reason: '异常细节不进正文');
    expect(find.byKey(const Key('error-copy-details')), findsOneWidget);

    await tester.tap(find.text('重试'));
    expect(retried, 1);
  });

  testWidgets('UI-07：ErrorPanel 外层是 liveRegion（读屏主动播报）；compact 分支同）', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(ErrorPanel(error: StateError('x'))));
    final node = tester.getSemantics(find.byKey(const Key('error-panel')));
    expect(node.flagsCollection.isLiveRegion, isTrue);
    // compact 分支：无 Key 的外框，但语义树里仍有 liveRegion 节点。
    await tester.pumpWidget(_host(ErrorPanel(error: StateError('x'), compact: true)));
    expect(find.bySemanticsLabel(RegExp('操作没有完成')), findsWidgets);
    final live = find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true);
    expect(live, findsOneWidget);
    handle.dispose();
  });
}
