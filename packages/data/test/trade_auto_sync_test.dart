import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:excel/excel.dart';
import 'package:fast_gbk/fast_gbk.dart';
import 'package:test/test.dart';

// ---------------------------------------------------------------------------
// 夹具：常见券商式 GBK 制表符文本交割单 + 家庭资产数据.xlsx（仅交易流水表）
// ---------------------------------------------------------------------------

const _stHeader = '发生日期\t证券代码\t证券名称\t业务名称\t成交数量\t成交价格\t成交金额\t手续费\t印花税\t过户费\t发生金额\t股东代码\t席位代码\t委托编号\t成交编号\t本次股票余额\t其他费\t买卖标志\t备注';

String _stRow({
  required String date,
  required String code,
  required String name,
  required String biz,
  required String qty,
  required String price,
  required String amount,
  String fee = '0',
  String stamp = '0',
  String transfer = '0',
  String? dealNo,
  String flag = '',
  String remark = '',
}) =>
    [
      date,
      code,
      name,
      biz,
      qty,
      price,
      amount,
      fee,
      stamp,
      transfer,
      amount,
      'A123',
      '990001',
      '1',
      dealNo ?? '="0"',
      '0',
      '0',
      flag,
      remark,
    ].join('\t');

Uint8List _gbk(List<String> lines) => Uint8List.fromList(gbk.encode(lines.join('\r\n')));

/// 交割单 A（2026-12-23）：949999 拨入（应剔除）、510998 卖出、990045 买入。
Uint8List _stmtA() => _gbk([
      _stHeader,
      _stRow(date: '20261223', code: '949999', name: '示例货币基金', biz: '基金资金拨入', qty: '500.5', price: '1.000', amount: '500.500', flag: '其他'),
      _stRow(date: '20261223', code: '510998', name: '示例ETF', biz: '证券卖出', qty: '-600', price: '1.250', amount: '749.750', fee: '0.250', dealNo: '99000000001', flag: '卖出'),
      _stRow(date: '20261223', code: '="990045"', name: '示例电器', biz: '证券买入', qty: '200', price: '10.000', amount: '-2005.020', fee: '5.000', transfer: '0.020', dealNo: '99000000002', flag: '买入'),
    ]);

/// 交割单 B（2026-12-24）：尾部与 A 重叠 1 行（990045 买入，成交编号相同）+ 新增 512299 买入。
Uint8List _stmtB() => _gbk([
      _stHeader,
      _stRow(date: '20261223', code: '="990045"', name: '示例电器', biz: '证券买入', qty: '200', price: '10.000', amount: '-2005.020', fee: '5.000', transfer: '0.020', dealNo: '99000000002', flag: '买入'),
      _stRow(date: '20261224', code: '512299', name: '示例行业ETF', biz: '证券买入', qty: '500', price: '1.100', amount: '-550.170', fee: '0.170', dealNo: '99000000003', flag: '买入'),
    ]);

/// 交割单 C（2026-12-25）：新增 515999 股息入帐（买卖标志也写「卖出」，方向须取业务名称）。
Uint8List _stmtC() => _gbk([
      _stHeader,
      _stRow(date: '20261225', code: '515999', name: '示例红利ETF', biz: '股息入帐', qty: '0', price: '1.200', amount: '96.000', dealNo: '="0"', flag: '卖出'),
    ]);

Uint8List _xlsx(String sheetName, List<List<Object?>> rows) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet();
  final sheet = excel[sheetName];
  for (final r in rows) {
    sheet.appendRow([
      for (final c in r) c is num ? DoubleCellValue(c.toDouble()) : TextCellValue('${c ?? ''}'),
    ]);
  }
  if (defaultSheet != null && defaultSheet != sheetName) excel.delete(defaultSheet);
  return Uint8List.fromList(excel.save() ?? const []);
}

const _xlsxHeaders = ['日期', '持有人', '投资渠道', '编码', '投资名称', '委托方向', '成交数量', '交易单价', '成交金额', '手续费', '备注'];

/// 家庭资产数据.xlsx（交易流水表）：510998 卖出与交割单 A 重合；510300 买入仅 Excel 有。
Uint8List _familyAssetsXlsx({bool includeOnlyExcel = true, bool includeOverlap = true}) => _xlsx('家庭动产(场内投资)', [
      _xlsxHeaders,
      if (includeOverlap)
        ['2026-12-23', '我', '示例券商', '510998', '示例ETF', '证券卖出', -600, 1.250, 749.75, 0.250, '证券卖出'],
      if (includeOnlyExcel) ['2026-12-20', '我', '示例券商', '510300', '沪深300ETF', '证券买入', 1000, 4.000, -4005.0, 5.0, '证券买入'],
    ]);

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late Directory tmp;
  late String excelPath;
  late String brokerDir;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('grid_trade_autosync_');
    brokerDir = '${tmp.path}${Platform.pathSeparator}交割单';
    Directory(brokerDir).createSync(recursive: true);
    excelPath = '${tmp.path}${Platform.pathSeparator}家庭资产数据.xlsx';
    File(excelPath).writeAsBytesSync(_familyAssetsXlsx());
    File('$brokerDir${Platform.pathSeparator}20261223 交割单.xls').writeAsBytesSync(_stmtA());
    File('$brokerDir${Platform.pathSeparator}20261224 交割单.xls').writeAsBytesSync(_stmtB());
  });

  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('设置与状态：未保存时回退默认值；保存后可读回（含忽略代码 / 默认账户）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    const fallback = TradeAutoSyncSettings(excelPath: 'A', brokerDir: 'B');
    final loaded = await svc.loadSettings(fallback);
    expect(loaded.excelPath, 'A');
    expect(loaded.brokerDir, 'B');
    expect(loaded.excludedCodes, {'949999'});
    expect(loaded.enabled, isTrue);

    await svc.saveSettings(const TradeAutoSyncSettings(
      enabled: false,
      excelPath: r'D:\x\家庭资产数据.xlsx',
      brokerDir: r'D:\x\交割单',
      excludedCodes: {'949999', '511990'},
      holder: '张三',
      channel: '某券商',
    ));
    final back = await svc.loadSettings(fallback);
    expect(back.enabled, isFalse);
    expect(back.excelPath, r'D:\x\家庭资产数据.xlsx');
    expect(back.brokerDir, r'D:\x\交割单');
    expect(back.excludedCodes, {'949999', '511990'});
    expect(back.holder, '张三');
    expect(back.channel, '某券商');

    final st0 = await svc.loadState();
    expect(st0.fingerprint, isNull);
    expect(st0.lastRunAt, isNull);
  });

  test('首次同步：Excel + 交割单（两文件重叠）合并入库；949999 剔除；跨来源重合只留一条；二次同步未变化直接跳过', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    final settings = TradeAutoSyncSettings(enabled: true, excelPath: excelPath, brokerDir: brokerDir);

    final r1 = await svc.sync(force: false, settingsOverride: settings);
    expect(r1.ran, isTrue);
    expect(r1.unchanged, isFalse);
    expect(r1.filesScanned, 2);
    expect(r1.excludedRows, 1); // 949999 基金资金拨入
    expect(r1.excelInserted, 2); // 510998 卖出 + 510300 买入
    // 交割单 A(510998, 990045) + B(990045 重叠 → 跨文件去重, 512299)；入库时 510998 与 Excel 语义相同被跳过
    expect(r1.brokerInserted, 2);
    expect(r1.inserted, 4);
    expect(r1.duplicatesSkipped, 1);
    expect(r1.retryable, isFalse);
    expect(r1.warnings, isEmpty);
    expect(r1.summary, contains('新增 4 笔'));

    final rows = await db.select(db.factTrades).get();
    expect(rows, hasLength(4));
    expect(rows.any((t) => t.code == '949999'), isFalse, reason: '949999 必须全部剔除');
    final byCode = {for (final t in rows) t.code: t};
    expect(byCode.keys.toSet(), {'510300', '510998', '990045', '512299'});
    // 语义核对：990045 买入 qty +200、amount -2005.02（资金视角）
    expect(byCode['990045']!.qty, 200);
    expect(byCode['990045']!.amount, closeTo(-2005.02, 1e-9));
    expect(byCode['990045']!.tradeClass, 'buy');
    // 512299 买入
    expect(byCode['512299']!.qty, 500);
    expect(byCode['512299']!.amount, closeTo(-550.17, 1e-9));
    // 510998 卖出（来自 Excel 批次，较早入库）
    expect(byCode['510998']!.qty, -600);
    expect(byCode['510998']!.amount, closeTo(749.75, 1e-9));

    // 来源派生：Excel 2、交割单 2
    final ledger = TradeLedgerQueries(db);
    final counts = await ledger.sourceCounts();
    expect(counts[TradeSource.excel], 2);
    expect(counts[TradeSource.broker], 2);
    expect(counts[TradeSource.manual], 0);
    for (final t in rows.where((t) => t.code == '990045' || t.code == '512299')) {
      expect(t.importBatch, startsWith(kBrokerBatchPrefix));
      expect(tradeSourceOf(t.importBatch), TradeSource.broker);
    }

    // 状态：指纹保存、上次结果记录
    final st = await svc.loadState();
    expect(st.fingerprint, isNotNull);
    expect(st.fingerprint, isNotEmpty);
    expect(st.lastInserted, 4);
    expect(st.lastRunAt, isNotNull);
    expect(st.lastResult, contains('已自动同步交易流水'));

    // 未变化 → 第二轮直接跳过，不扫描不重复入库
    final r2 = await svc.sync(force: false, settingsOverride: settings);
    expect(r2.ran, isFalse);
    expect(r2.unchanged, isTrue);
    expect(r2.inserted, 0);
    expect(await db.select(db.factTrades).get(), hasLength(4));
  });

  test('新增交割单文件 → 指纹变化触发同步，只入库新增的一笔；force=true 全量重扫仍幂等', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    final settings = TradeAutoSyncSettings(enabled: true, excelPath: excelPath, brokerDir: brokerDir);
    await svc.sync(force: false, settingsOverride: settings);

    // 新文件 C：515999 股息入帐 96 元
    File('$brokerDir${Platform.pathSeparator}20261225 交割单.xls').writeAsBytesSync(_stmtC());
    final r2 = await svc.sync(force: false, settingsOverride: settings);
    expect(r2.ran, isTrue);
    expect(r2.filesScanned, 3);
    expect(r2.inserted, 1);
    expect(r2.brokerInserted, 1);
    expect(r2.excelInserted, 0);
    expect(r2.excludedRows, 1); // A 里的 949999 每轮都剔除
    expect(r2.duplicatesSkipped, greaterThanOrEqualTo(4)); // Excel 2 行 + 交割单去重后的其它行全部跳过

    final rows = await db.select(db.factTrades).get();
    expect(rows, hasLength(5));
    final div = rows.firstWhere((t) => t.code == '515999');
    expect(div.tradeClass, 'cashDividend');
    expect(div.qty, 0);
    expect(div.amount, closeTo(96.0, 1e-9));
    expect(tradeSourceOf(div.importBatch), TradeSource.broker);

    // 强制重扫：什么都不新增
    final r3 = await svc.sync(force: true, settingsOverride: settings);
    expect(r3.ran, isTrue);
    expect(r3.inserted, 0);
    expect(await db.select(db.factTrades).get(), hasLength(5));
  });

  test('反向顺序：先同步交割单、后出现 Excel → Excel 与库内交割单语义去重（重合行不再以 tr- 重复入库）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);

    // 第一步：仅交割单目录（尚无 Excel 路径）
    final onlyBroker = TradeAutoSyncSettings(enabled: true, excelPath: '', brokerDir: brokerDir);
    final r1 = await svc.sync(force: false, settingsOverride: onlyBroker);
    expect(r1.inserted, 3); // 510998、990045、512299（B 的重叠行跨文件去重）
    expect(r1.excludedRows, 1);
    expect(r1.brokerInserted, 3);
    expect(r1.excelInserted, 0);

    // 第二步：Excel 路径出现（510998 卖出与交割单重合 + 510300 仅 Excel 有）
    final withExcel = TradeAutoSyncSettings(enabled: true, excelPath: excelPath, brokerDir: brokerDir);
    final r2 = await svc.sync(force: false, settingsOverride: withExcel);
    expect(r2.ran, isTrue);
    expect(r2.excelInserted, 1); // 仅 510300
    expect(r2.brokerInserted, 0); // 交割单内容都已在库（dedupKey / 语义）
    expect(r2.inserted, 1);
    expect(r2.duplicatesSkipped, greaterThanOrEqualTo(4)); // Excel 重合 1 行 + 交割单 3 行

    final rows = await db.select(db.factTrades).get();
    expect(rows, hasLength(4));
    final sell510998 = rows.where((t) => t.code == '510998').toList();
    expect(sell510998, hasLength(1));
    expect(tradeSourceOf(sell510998.single.importBatch), TradeSource.broker);
    final counts = await TradeLedgerQueries(db).sourceCounts();
    expect(counts[TradeSource.broker], 3);
    expect(counts[TradeSource.excel], 1);
  });

  test('只增不删：Excel 删行 / Excel 文件消失都不删库内已有流水；缺失路径只给警告不报错', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    final settings = TradeAutoSyncSettings(enabled: true, excelPath: excelPath, brokerDir: brokerDir);
    await svc.sync(force: false, settingsOverride: settings);
    expect(await db.select(db.factTrades).get(), hasLength(4));

    // Excel 改为只剩 1 行（删掉 510300 和 510998 两行）→ 新指纹触发同步，但不删库内 tr- 记录
    File(excelPath).writeAsBytesSync(_xlsx('家庭动产(场内投资)', [
      _xlsxHeaders,
      ['2026-12-26', '我', '示例券商', '159915', '创业板ETF', '证券买入', 500, 2.5, -1250.0, 1.0, '证券买入'],
    ]));
    final r2 = await svc.sync(force: false, settingsOverride: settings);
    expect(r2.ran, isTrue);
    expect(r2.excelInserted, 1);
    final rows = await db.select(db.factTrades).get();
    expect(rows, hasLength(5)); // 旧的 510300 / 510998 仍在
    expect(rows.any((t) => t.code == '510300'), isTrue);
    expect(rows.any((t) => t.code == '159915'), isTrue);

    // Excel 被移走 + 交割单文件夹不存在 → 指纹变化触发一次检查，只出警告，不删数据不抛错
    File(excelPath).deleteSync();
    Directory(brokerDir).deleteSync(recursive: true);
    final r3 = await svc.sync(force: false, settingsOverride: settings);
    expect(r3.ran, isTrue);
    expect(r3.inserted, 0);
    expect(r3.retryable, isFalse);
    expect(r3.warnings, hasLength(2));
    expect(r3.summary, contains('未找到 Excel'));
    expect(await db.select(db.factTrades).get(), hasLength(5));

    // 路径都未变（都缺失）→ 下次直接跳过
    final r4 = await svc.sync(force: false, settingsOverride: settings);
    expect(r4.ran, isFalse);
    expect(r4.unchanged, isTrue);
  });

  test('坏交割单文件（非文本 / 二进制）不阻断其它文件与 Excel；返回警告', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    File('$brokerDir${Platform.pathSeparator}坏的二进制.xls')
        .writeAsBytesSync(Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, ...List.filled(64, 0x20)]));
    // Office 临时锁文件与隐藏文件应被忽略（不参与指纹与扫描）
    File('$brokerDir${Platform.pathSeparator}~\$20261223 交割单.xls').writeAsStringSync('locked');
    File('$brokerDir${Platform.pathSeparator}.hidden.xls').writeAsStringSync('hidden');

    final settings = TradeAutoSyncSettings(enabled: true, excelPath: excelPath, brokerDir: brokerDir);
    final r = await svc.sync(force: false, settingsOverride: settings);
    expect(r.filesScanned, 3); // A、B、坏的二进制；~$ 与隐藏文件不计
    expect(r.inserted, 4); // 好文件与 Excel 照常入库
    expect(r.warnings, hasLength(1));
    expect(r.warnings.single, contains('坏的二进制.xls'));
    expect(r.summary, contains('未导入'));
    expect(r.retryable, isFalse);

    // ~$ 临时文件出现/消失不改变指纹
    final svcFp1 = await svc.fingerprintFor(settings);
    File('$brokerDir${Platform.pathSeparator}~\$另一个.xls').writeAsStringSync('x');
    expect(await svc.fingerprintFor(settings), svcFp1);
  });

  test('忽略代码可配置：把 512299 加入忽略清单后不再入库；改动忽略清单会触发重扫', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    final s1 = TradeAutoSyncSettings(
      enabled: true,
      excelPath: excelPath,
      brokerDir: brokerDir,
      excludedCodes: const {'949999', '512299'},
    );
    final r1 = await svc.sync(force: false, settingsOverride: s1);
    expect(r1.excludedRows, 2); // 949999 拨入 + 512299 买入
    expect(r1.brokerInserted, 1); // 仅 990045（510998 与 Excel 重合）
    final rows = await db.select(db.factTrades).get();
    expect(rows.any((t) => t.code == '512299'), isFalse);

    // 仅改忽略清单（去掉 512299）→ 指纹变化 → 重扫补回 512299
    final s2 = TradeAutoSyncSettings(enabled: true, excelPath: excelPath, brokerDir: brokerDir);
    final r2 = await svc.sync(force: false, settingsOverride: s2);
    expect(r2.ran, isTrue);
    expect(r2.inserted, 1);
    expect((await db.select(db.factTrades).get()).any((t) => t.code == '512299'), isTrue);
  });

  test('Excel 同样按忽略清单整行忽略：命中行不入库、不建账户，摘要计入「剔除忽略代码」', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    // Excel 里多一行被忽略的场外货基 940018 + 一行正常 510300；只看 Excel（不扫交割单）
    File(excelPath).writeAsBytesSync(_xlsx('家庭动产(场内投资)', [
      _xlsxHeaders,
      ['2026-12-23', '我', '示例券商', '940018', '示例货基', '证券买入', 10000, 1.000, -10000.0, 0.0, '证券买入'],
      ['2026-12-20', '我', '示例券商', '510300', '沪深300ETF', '证券买入', 1000, 4.000, -4005.0, 5.0, '证券买入'],
    ]));
    final settings = TradeAutoSyncSettings(
      enabled: true,
      excelPath: excelPath,
      brokerDir: '',
      excludedCodes: const {'949999', '940018'},
    );
    final r = await svc.sync(force: false, settingsOverride: settings);
    expect(r.ran, isTrue);
    expect(r.excelInserted, 1);
    expect(r.excludedRows, 1, reason: 'Excel 里的 940018 计入剔除忽略代码');
    expect(r.duplicatesSkipped, 0, reason: '被忽略的行不算重复');
    expect(r.summary, contains('剔除忽略代码 1 行'));
    final rows = await db.select(db.factTrades).get();
    expect(rows.map((t) => t.code).toList(), ['510300']);
    final accs = await db.select(db.dimAccounts).get();
    expect(accs.map((a) => a.code).toList(), ['510300'], reason: '被忽略的代码连账户维度也不建');
  });

  test('指纹：Excel 内容变化 / 交割单新增文件 都会变化；纯 stat 不依赖读取内容', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = TradeAutoSyncService(db);
    final s = TradeAutoSyncSettings(enabled: true, excelPath: excelPath, brokerDir: brokerDir);
    final fp1 = await svc.fingerprintFor(s);
    expect(await svc.fingerprintFor(s), fp1);
    File('$brokerDir${Platform.pathSeparator}20261225 交割单.xls').writeAsBytesSync(_stmtC());
    final fp2 = await svc.fingerprintFor(s);
    expect(fp2, isNot(fp1));
    File('$brokerDir${Platform.pathSeparator}20261225 交割单.xls').deleteSync();
    expect(await svc.fingerprintFor(s), fp1);
  });
}