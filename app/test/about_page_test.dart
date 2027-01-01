// v0.7 4.1 / 7.3：关于页四块内容齐全，数据目录跟随运行期 dbPath、拿不到时退回兜底文案。
//
// 这里只断言「页面上有没有这些信息」，不点「打开文件夹」（会用 Process 真去开资源管理器）。

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_info.dart';
import 'package:grid_trade_app/src/pages/about_page.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(home: child);

void main() {
  testWidgets('四块内容齐全（身份 / 数据 / 边界 / 依赖）', (tester) async {
    final dbPath = r'C:\Users\tester\AppData\Local\grid_trade\grid_trade.sqlite';
    await tester.pumpWidget(_host(AboutPage(dbPath: dbPath)));
    await tester.pump();

    // 身份块
    expect(find.text('身份'), findsOneWidget);
    expect(find.text(kAppName), findsOneWidget);
    expect(find.text(kAppTagline), findsOneWidget);
    expect(find.text(kVersionLine), findsOneWidget);
    expect(find.textContaining(kBuildDate), findsOneWidget);
    expect(find.byType(Image), findsOneWidget); // 图标：资产在就用图，不在走 errorBuilder

    // 数据块：真实目录 = dbPath 的父目录，而不是 %LOCALAPPDATA% 兜底
    expect(find.text('数据'), findsOneWidget);
    expect(find.text(r'C:\Users\tester\AppData\Local\grid_trade'), findsOneWidget);
    expect(find.text('数据目录（真实路径）'), findsOneWidget);
    expect(find.text('打开文件夹'), findsOneWidget);

    // 边界块
    expect(find.text('边界'), findsOneWidget);
    expect(find.textContaining('不构成投资建议'), findsOneWidget);
    expect(find.textContaining('不接'), findsNothing); // 措辞已改成「接券商…不在范围内」
    expect(find.textContaining('接券商'), findsOneWidget);

    // 依赖块
    expect(find.text('依赖（排查环境用）'), findsOneWidget);
    expect(find.text(kDriftVersion), findsOneWidget);
    expect(find.text(kSqlite3Version), findsOneWidget);
    expect(find.text(kCryptographyVersion), findsOneWidget);
  });

  testWidgets('没有 dbPath 时退回 kDataDirHint', (tester) async {
    await tester.pumpWidget(_host(const AboutPage()));
    await tester.pump();
    expect(find.text(kDataDirHint), findsOneWidget);
    expect(find.text('数据目录（未确定实际路径时的默认位置）'), findsOneWidget);
  });

  testWidgets('不出现「反馈 / 二维码 / 致谢」这类自用场景用不到的东西', (tester) async {
    await tester.pumpWidget(_host(const AboutPage()));
    await tester.pump();
    expect(find.textContaining('反馈'), findsNothing);
    expect(find.textContaining('二维码'), findsNothing);
    expect(find.textContaining('致谢'), findsNothing);
  });
}
