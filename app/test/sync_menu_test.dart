// v1.0 需求 2.1 / 2.2：SyncMenuButton 四档菜单 + AppController.syncTradesOnly（只检查交易流水）。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';
import 'package:grid_trade_app/src/widgets/sync_menu_button.dart';
import 'package:material_ui/material_ui.dart';

const _header =
    '发生日期\t证券代码\t证券名称\t业务名称\t成交数量\t成交价格\t成交金额\t手续费\t印花税\t过户费\t发生金额\t股东代码\t席位代码\t委托编号\t成交编号\t本次股票余额\t其他费\t买卖标志\t备注';

Uint8List _stmt() {
  final lines = [
    _header,
    '20261223\t="990045"\t示例电器\t证券买入\t200\t10.000\t2000.000\t5.000\t0\t0.020\t-2005.020\tA1\tB1\t3\t99000000002\t200\t0\t买入\t',
  ];
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(lines.join('\r\n'))]);
}

/// 临时交割单目录 + 已指向它的内存库控制器（自动同步开关关闭，只靠手动）。
({AppController c, Directory tmp}) _setup({bool withStatement = true}) {
  final tmp = Directory.systemTemp.createTempSync('grid_trade_syncmenu_');
  addTearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });
  final dir = '${tmp.path}${Platform.pathSeparator}交割单';
  Directory(dir).createSync();
  if (withStatement) File('$dir${Platform.pathSeparator}20261223 交割单.xls').writeAsBytesSync(_stmt());
  final db = AppDatabase.memory();
  addTearDown(db.close);
  final c = AppController(db);
  return (c: c, tmp: tmp);
}

/// 等控制器里的异步任务跑完再断言。
/// 任务里含真实文件 I/O（指纹 stat），widget 测试的假时钟不会推进 dart:io 的 future，
/// 所以用 runAsync 让真实事件循环转几圈，再 pump 一帧。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  test('syncTradesOnly：只检查交易流水，有新流水才触发增量计算（不跑 syncAndCalc）；再点一次无新增不重算', () async {
    final s = _setup();
    final c = s.c;
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: false, excelPath: '', brokerDir: '${s.tmp.path}${Platform.pathSeparator}交割单'));
    final jobs = <String>[];
    c.debugJobOverride = (kind, full) async {
      jobs.add(kind);
      return 'job:$kind';
    };

    await c.syncTradesOnly();
    expect(c.messageIsError, isFalse, reason: '消息：${c.message}');
    expect(jobs, ['calc'], reason: '只检查交易流水后只跑增量计算，不跑行情同步');
    expect(c.message, contains('已自动同步交易流水：新增 1 笔'));
    expect(c.message, contains('job:calc'));

    jobs.clear();
    await c.syncTradesOnly();
    expect(jobs, isEmpty, reason: '指纹没变 → 无新增流水 → 不重算');
    expect(c.message, '已检查，无新增流水（来源未变化）');
  });

  testWidgets('SyncMenuButton：主按钮 = 同步行情并计算；菜单四档带耗时，点「只刷新本页」不触发布任务', (tester) async {
    final s = _setup(withStatement: false);
    final c = s.c;
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: false, excelPath: '', brokerDir: '${s.tmp.path}${Platform.pathSeparator}交割单'));
    final jobs = <String>[];
    c.debugJobOverride = (kind, full) async {
      jobs.add(kind);
      return 'job:$kind';
    };
    c.debugAutoSyncOverride = (force) async => const TradeAutoSyncResult(ran: true, summary: '已检查，无新增流水');
    c.opsTiming = {
      'syncAndCalc': {'total': 41},
      'tradesOnly': {'total': 4},
      'full': {'total': 120},
    };
    var refreshed = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        appBar: AppBar(actions: [
          SyncMenuButton(controller: c, scope: '投资组合', onRefreshPage: () => refreshed++),
        ]),
      ),
    ));

    // 主按钮存在且文案是「同步行情并计算」
    expect(find.widgetWithText(FilledButton, '同步行情并计算'), findsOneWidget);

    // 打开菜单：四档都在，且耗时来自 ops.timing
    await tester.tap(find.byTooltip('更多同步方式'));
    await tester.pumpAndSettle();
    expect(find.textContaining('只刷新「投资组合」页面（约 1 秒'), findsOneWidget);
    expect(find.text('只检查交易流水（不碰行情，约 4 秒）'), findsOneWidget);
    expect(find.text('同步行情并计算（约 41 秒）'), findsOneWidget);
    expect(find.text('全量重算（清空账本与决策后重建，约 120 秒）'), findsOneWidget);

    // 「只刷新本页」：只调回调，不跑任何后台任务
    await tester.tap(find.textContaining('只刷新「投资组合」页面'));
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(jobs, isEmpty);

    // 主按钮：syncAndCalc（空目录无流水 → 只跑 job:syncAndCalc）
    await tester.tap(find.byKey(const Key('sync-main')));
    await _settle(tester);
    expect(jobs, ['syncAndCalc']);
    expect(c.message, 'job:syncAndCalc');
  });

  testWidgets('SyncMenuButton：「只检查交易流水」菜单项走 syncTradesOnly；「全量重算」需二次确认', (tester) async {
    final s = _setup(withStatement: false);
    final c = s.c;
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: false, excelPath: '', brokerDir: '${s.tmp.path}${Platform.pathSeparator}交割单'));
    final jobs = <String>[];
    c.debugAutoSyncOverride = (force) async => const TradeAutoSyncResult(ran: true, summary: '已检查，无新增流水');
    c.debugJobOverride = (kind, full) async {
      jobs.add(full ? '$kind:full' : kind);
      return 'job:$kind';
    };

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        appBar: AppBar(actions: [SyncMenuButton(controller: c, scope: '数据管理')]),
      ),
    ));

    // 没有 onRefreshPage 时菜单只有三项
    await tester.tap(find.byTooltip('更多同步方式'));
    await tester.pumpAndSettle();
    expect(find.textContaining('只刷新「数据管理」页面'), findsNothing);
    await tester.tap(find.textContaining('只检查交易流水'));
    await _settle(tester);
    expect(jobs, isEmpty, reason: '无新增流水 → 不重算');
    expect(c.messageIsError, isFalse);

    // 全量重算：先弹确认框，取消不执行
    await tester.tap(find.byTooltip('更多同步方式'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('全量重算'));
    await tester.pumpAndSettle();
    expect(find.text('全量重算？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(jobs, isEmpty);

    // 确认后执行 syncAndCalc(full: true)
    await tester.tap(find.byTooltip('更多同步方式'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('全量重算'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始全量重算'));
    await _settle(tester);
    expect(jobs, ['syncAndCalc:full']);
  });

  testWidgets('data 管理页：旧的「立即检查并同步」已替换为 SyncMenuButton', (tester) async {
    final s = _setup(withStatement: false);
    final c = s.c;
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: false, excelPath: '', brokerDir: '${s.tmp.path}${Platform.pathSeparator}交割单'));
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await tester.pumpAndSettle();
    expect(find.text('立即检查并同步'), findsNothing);
    expect(find.byType(SyncMenuButton), findsWidgets);
  });
}
