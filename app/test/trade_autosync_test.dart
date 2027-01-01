import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';
import 'package:material_ui/material_ui.dart';

const _header = '发生日期\t证券代码\t证券名称\t业务名称\t成交数量\t成交价格\t成交金额\t手续费\t印花税\t过户费\t发生金额\t股东代码\t席位代码\t委托编号\t成交编号\t本次股票余额\t其他费\t买卖标志\t备注';

/// UTF-8（带 BOM）文本交割单：解析器同样支持；2 笔 949999（应剔除）+ 1 笔示例买入。
Uint8List _stmt() {
  final lines = [
    _header,
    '20261223\t949999\t示例货币基金\t基金资金拨入\t500.5\t1.000\t0\t0\t0\t0\t500.500\tA1\tB1\t1\t="0"\t0\t0\t其他\t',
    '20261223\t949999\t示例货币基金\t基金资金拨出\t-500\t1.000\t0\t0\t0\t0\t-500.000\tA1\tB1\t2\t="0"\t0\t0\t其他\t',
    '20261223\t="990045"\t示例电器\t证券买入\t200\t10.000\t2000.000\t5.000\t0\t0.020\t-2005.020\tA1\tB1\t3\t99000000002\t200\t0\t买入\t',
  ];
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(lines.join('\r\n'))]);
}

Finder _fieldByLabel(String label) => find.ancestor(of: find.text(label), matching: find.byType(TextField));

void main() {
  test('AppController.autoSyncTrades：交割单入库（剔除 949999）+ 自动重算；再次同步不重复入库', () async {
    final tmp = Directory.systemTemp.createTempSync('grid_trade_app_autosync_');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final dir = '${tmp.path}${Platform.pathSeparator}交割单';
    Directory(dir).createSync();
    File('$dir${Platform.pathSeparator}20261223 交割单.xls').writeAsBytesSync(_stmt());

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db); // 内存库：不启动定时器，不会留下 pending timer

    // 默认设置：启用、忽略 949999
    final def = c.defaultAutoSyncSettings();
    expect(def.enabled, isTrue);
    expect(def.excludedCodes, {'949999'});

    // 保存自定义设置（只指向临时交割单目录，无 Excel）
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: true, excelPath: '', brokerDir: dir));
    final back = await c.loadAutoSyncSettings();
    expect(back.brokerDir, dir);
    expect(back.excludeAsList(), ['949999']);

    // 立即检查并同步（force）
    final inserted = await c.autoSyncTrades(force: true);
    expect(inserted, isTrue);
    expect(c.messageIsError, isFalse, reason: '消息：${c.message}');
    expect(c.message, contains('已自动同步交易流水：新增 1 笔'));
    expect(c.message, contains('剔除忽略代码 2 行'));
    expect(c.message, contains('已增量重算'));

    final rows = await db.select(db.factTrades).get();
    expect(rows, hasLength(1));
    expect(rows.single.code, '990045');
    expect(rows.single.qty, 200);
    expect(rows.single.amount, closeTo(-2005.02, 1e-9));
    expect(tradeSourceOf(rows.single.importBatch), TradeSource.broker);

    final st = await c.autoSyncState();
    expect(st.lastInserted, 1);
    expect(st.lastRunAt, isNotNull);
    expect(st.lastResult, contains('已自动同步交易流水'));

    // 再点一次「立即检查并同步」：不重复入库、不重算
    final inserted2 = await c.autoSyncTrades(force: true);
    expect(inserted2, isFalse);
    expect(c.message, contains('已检查，无新增流水'));
    expect(c.message, isNot(contains('已增量重算')));
    expect(await db.select(db.factTrades).get(), hasLength(1));
  });

  test('AppController.syncAndCalc：先刷新交易流水（手动按钮不看自动同步开关），再跑行情+计算', () async {
    final tmp = Directory.systemTemp.createTempSync('grid_trade_app_syncandcalc_');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final dir = '${tmp.path}${Platform.pathSeparator}交割单';
    Directory(dir).createSync();
    File('$dir${Platform.pathSeparator}20261223 交割单.xls').writeAsBytesSync(_stmt());

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db); // 内存库：不启动定时器
    // 自动同步开关关闭、只指向临时交割单目录
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: false, excelPath: '', brokerDir: dir));

    final jobs = <String>[];
    c.debugJobOverride = (kind, full) async {
      jobs.add(kind);
      return 'job:$kind';
    };

    // 第一次：流水入库并并入后面的同步行情+计算
    await c.syncAndCalc();
    expect(c.messageIsError, isFalse, reason: '消息：${c.message}');
    expect(jobs, ['syncAndCalc']);
    expect(c.message, contains('已自动同步交易流水：新增 1 笔'));
    expect(c.message, contains('job:syncAndCalc'));
    final rows = await db.select(db.factTrades).get();
    expect(rows, hasLength(1));
    expect(rows.single.code, '990045');

    // 第二次：来源没变 → 指纹跳过，不重复入库，消息不带流水摘要
    jobs.clear();
    await c.syncAndCalc();
    expect(jobs, ['syncAndCalc']);
    expect(c.message, 'job:syncAndCalc');
    expect(await db.select(db.factTrades).get(), hasLength(1));
  });

  test('启动自动同步（v1.0.2）：有变化就走「同步行情并计算」整条管线；同一收盘日只自动试一次', () async {
    final tmp = Directory.systemTemp.createTempSync('grid_trade_app_startup_');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final dir = '${tmp.path}${Platform.pathSeparator}交割单';
    Directory(dir).createSync();
    File('$dir${Platform.pathSeparator}20261223 交割单.xls').writeAsBytesSync(_stmt());

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: true, excelPath: '', brokerDir: dir));
    final jobs = <String>[];
    c.debugJobOverride = (kind, full) async {
      jobs.add(kind);
      return 'job:$kind';
    };

    // 第一次启动：指纹还没记录过 → 直接走「刷流水 → 日历 → 行情 → 计算」的整条管线
    expect(await c.runStartupAutoSync(), isTrue);
    expect(jobs, ['syncAndCalc'], reason: '不再只刷流水就停：交易日历与行情由同一条管线带起来');
    expect(await db.select(db.factTrades).get(), hasLength(1));

    // 第二次启动：流水没变、数据仍落后（内存库没行情），但本收盘日已经自动试过 → 不再重跑
    jobs.clear();
    expect(await c.runStartupAutoSync(), isFalse);
    expect(jobs, isEmpty);

    // 换一个收盘日（把上次尝试时间改成很久以前）→ 落后时会自动再跑一次
    await db.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('auto_sync.market_attempt_at', '2020-01-01T00:00:00.000Z') "
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value');
    expect(await c.runStartupAutoSync(), isTrue);
    expect(jobs, ['syncAndCalc']);

    // 关掉自动同步开关 → 什么都不做
    await c.saveAutoSyncSettings(TradeAutoSyncSettings(enabled: false, excelPath: '', brokerDir: dir));
    jobs.clear();
    expect(await c.runStartupAutoSync(), isFalse);
    expect(jobs, isEmpty);
  });

  testWidgets('数据管理页：同步流水区可改路径与忽略代码并保存，重启后读回同一套设置', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await tester.pumpAndSettle();

    // 区块与按钮可见
    expect(find.textContaining('同步交易流水（监视'), findsOneWidget);
    expect(find.textContaining('尚未检查'), findsOneWidget);
    expect(find.byKey(const Key('sync-main')), findsOneWidget, reason: 'v1.0：统一为 SyncMenuButton（主按钮 = 同步行情并计算）');

    // v1.0 Wave 5（需求 8.1）：路径设置默认折叠，先展开再填。
    expect(find.text('保存设置'), findsNothing, reason: '默认首屏只留一行状态 + 折叠入口');
    await tester.tap(find.byKey(const Key('sync-setup-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('保存设置'), findsOneWidget);

    await tester.enterText(_fieldByLabel('家庭资产数据.xlsx 路径（只读其中的交易流水工作表）'), r'D:\数据\家庭资产数据.xlsx');
    await tester.enterText(_fieldByLabel('交割单文件夹路径（只读其中的 .xls / .csv 文本交割单）'), r'D:\数据\交割单');
    await tester.enterText(_fieldByLabel('忽略的证券代码（逗号分隔；导入交易流水时整行忽略、不入库，如 940018 场外货币基金）'), '949999，990991 990992');
    await tester.pump();

    await tester.ensureVisible(find.text('保存设置'));
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    expect(find.textContaining('同步设置已保存'), findsOneWidget);
    final saved = await c.loadAutoSyncSettings();
    expect(saved.excelPath, r'D:\数据\家庭资产数据.xlsx');
    expect(saved.brokerDir, r'D:\数据\交割单');
    expect(saved.excludedCodes, {'949999', '990991', '990992'});
    expect(saved.enabled, isTrue);

    // 输入框归一化显示（去重 / 排序）
    expect(find.text('949999, 990991, 990992'), findsOneWidget);

    // 等顶部提示自动消失，避免遗留定时器
    await tester.pump(const Duration(seconds: 3));
  });

  test('保存忽略清单（v1.0.6）：已入库的 940018 流水、账户、账本一并从库里清掉；lastIgnoredPurge 给出摘要', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('940018', '示例货基', '基金', '场外', 1, 0)",
    );
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '940018')");
    await db.customStatement(
      "INSERT INTO fact_trades (code, date, holder, channel, trade_class, qty, price, amount, dedup_key) "
      "VALUES ('940018', '2026-12-23', '我', '示例券商', 'buy', 1000, 1.0, -1000, 'legacy1')",
    );
    await db.customStatement("INSERT INTO fact_position_daily (account_id, date, holding_qty) VALUES (1, '2026-12-23', 1000)");
    await db.customStatement(
      "INSERT INTO fact_account_daily (account_id, date, balance, invest_cost) VALUES (1, '2026-12-23', 1000, 1000)",
    );

    final c = AppController(db);
    await c.startupMaintenance; // 默认只忽略 949999 → 启动清理不动 940018
    expect(c.lastIgnoredPurge, isNull);
    expect(await db.select(db.factTrades).get(), hasLength(1));

    await c.saveAutoSyncSettings(const TradeAutoSyncSettings(excludedCodes: {'949999', '940018'}));
    final p = c.lastIgnoredPurge!;
    expect(p.changed, isTrue);
    expect(p.codes, {'940018'});
    expect(p.trades, 1);
    expect(p.accounts, 1);
    expect(p.positions, 1);
    expect(p.accountDays, 1);
    expect(p.summary, allOf(contains('940018'), contains('交易流水 1 笔')));
    expect(await db.select(db.factTrades).get(), isEmpty);
    expect(await db.select(db.dimAccounts).get(), isEmpty);
    expect(await db.select(db.factPositionDaily).get(), isEmpty);
    expect(await db.select(db.factAccountDaily).get(), isEmpty);
    expect(await db.select(db.dimInstruments).get(), hasLength(1), reason: '品种目录保留');
  });

  test('打开软件时按忽略清单自动清理旧残留（启动维护），并让已打开页面重取', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await TradeAutoSyncService(db).saveSettings(const TradeAutoSyncSettings(excludedCodes: {'949999', '940018'}));
    await db.customStatement(
      "INSERT INTO fact_trades (code, date, trade_class, qty, price, amount, dedup_key) "
      "VALUES ('940018', '2026-12-23', 'buy', 1000, 1.0, -1000, 'legacy2')",
    );
    final c = AppController(db);
    final rev0 = c.revision;
    await c.startupMaintenance;
    expect(c.lastIgnoredPurge?.codes, {'940018'});
    expect(c.revision, greaterThan(rev0), reason: 'revision 变化让 IndexedStack 里的页面重取');
    expect(await db.select(db.factTrades).get(), isEmpty);
  });

  testWidgets('数据管理页：保存忽略代码后提示「已按忽略清单从库里清除…」', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.customStatement(
      "INSERT INTO dim_instruments (code, name, invest_type, invest_way, is_active, is_invested) VALUES ('940018', '示例货基', '基金', '场外', 1, 0)",
    );
    await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '940018')");
    await db.customStatement(
      "INSERT INTO fact_trades (code, date, holder, channel, trade_class, qty, price, amount, dedup_key) "
      "VALUES ('940018', '2026-12-23', '我', '示例券商', 'buy', 1000, 1.0, -1000, 'legacy3')",
    );
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sync-setup-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(
      _fieldByLabel('忽略的证券代码（逗号分隔；导入交易流水时整行忽略、不入库，如 940018 场外货币基金）'),
      '940018',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('保存设置'));
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    expect(find.textContaining('已按忽略清单从库里清除 940018：交易流水 1 笔'), findsOneWidget);
    expect(await db.select(db.factTrades).get(), isEmpty);
    expect(c.lastIgnoredPurge?.trades, 1);

    await tester.pump(const Duration(seconds: 3)); // 等顶部提示消失，避免遗留定时器
  });
}

extension on TradeAutoSyncSettings {
  List<String> excludeAsList() => excludedCodes.toList()..sort();
}