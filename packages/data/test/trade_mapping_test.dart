import 'dart:typed_data';

import 'package:core_models/core_models.dart';
import 'package:data/data.dart';
import 'package:excel/excel.dart';
import 'package:test/test.dart';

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

/// 模拟券商对账单：前 2 行是账户标题，第 3 行才是表头（列名不是模板名）。
List<List<Object?>> _brokerRows({required bool fundsView}) {
  return [
    ['某券商 交易对账单（示例）', '', '', '', '', '', '', '', '', '', ''],
    ['资金账号：***', '查询区间：2025-01-01 至 2025-01-31', '', '', '', '', '', '', '', '', ''],
    ['成交日期', '证券代码', '证券名称', '业务名称', '成交数量', '成交均价', '发生金额', '佣金', '印花税', '过户费', '备注'],
    ['2025-01-06', '510300', '沪深300ETF', '证券买入', 1000, 4.05, fundsView ? -4052.5 : 4052.5, 2.5, 0, 0, '建仓'],
    ['2025-01-20', '510300', '沪深300ETF', '证券卖出', 600, 4.20, fundsView ? 2517.5 : -2517.5, 2.5, 0, 0, '减仓'],
    ['2025-01-22', '510300', '沪深300ETF', '股息入账', 0, 0, 30, 0, 0, 0, ''],
  ];
}

TradeMapping _brokerMapping({AmountConvention convention = AmountConvention.fundsView}) => TradeMapping(
      sheetName: '对账单',
      headerRowIndex: 3,
      columns: const {
        TradeField.date: '成交日期',
        TradeField.code: '证券代码',
        TradeField.name: '证券名称',
        TradeField.direction: '业务名称',
        TradeField.qty: '成交数量',
        TradeField.price: '成交均价',
        TradeField.amount: '发生金额',
        TradeField.fee: '佣金',
        TradeField.stampTax: '印花税',
        TradeField.transferFee: '过户费',
        TradeField.remark: '备注',
      },
      amountConvention: convention,
      label: '成交日期 / 证券代码 / 证券名称',
    );

void main() {
  test('表头指纹：归一化后相同即同值，换列序或改一个字即不同', () {
    final a = TradeMapping.fingerprintOf(['日期', '代码', '成交金额']);
    final b = TradeMapping.fingerprintOf([' 日期 ', '\uFEFF代码', '成交　金额']);
    final c = TradeMapping.fingerprintOf(['代码', '日期', '成交金额']);
    final d = TradeMapping.fingerprintOf(['日期', '代码', '成交额']);
    expect(a, b);
    expect(a, isNot(c));
    expect(a, isNot(d));
    // 全角括号归一
    expect(normHeader('成交金额（元）'), normHeader('成交金额(元)'));
    expect(TradeMapping.labelOf([' 成交日期 ', '', '证券代码', '证券名称', '备注']), '成交日期 / 证券代码 / 证券名称');
  });

  test('suggestMapping：按别名表预选 13 个字段，并标出「按别名自动匹配」', () {
    final headers = ['成交日期', '证券代码', '证券名称', '买卖', '成交数量', '成交价格', '发生金额', '佣金', '印花税', '过户费', '备注'];
    final sug = suggestMapping(headers, sheetName: '成交明细', headerRowIndex: 1);
    final m = sug.mapping;
    expect(m.columns[TradeField.date], '成交日期');
    expect(m.columns[TradeField.code], '证券代码');
    expect(m.columns[TradeField.name], '证券名称');
    expect(m.columns[TradeField.direction], '买卖');
    expect(m.columns[TradeField.qty], '成交数量');
    expect(m.columns[TradeField.price], '成交价格');
    expect(m.columns[TradeField.amount], '发生金额');
    expect(m.columns[TradeField.fee], '佣金');
    expect(m.columns[TradeField.stampTax], '印花税');
    expect(m.columns[TradeField.transferFee], '过户费');
    expect(m.columns[TradeField.remark], '备注');
    expect(m.columns[TradeField.holder], isNull);
    expect(m.columns[TradeField.channel], isNull);
    expect(sug.autoMatched, containsAll([TradeField.date, TradeField.code, TradeField.direction, TradeField.qty]));
    expect(sug.autoMatched, isNot(contains(TradeField.holder)));
    expect(m.isValid, isTrue);
    expect(m.label, '成交日期 / 证券代码 / 证券名称');
  });

  test('suggestMapping：同表既有「成交金额」又有「发生金额」→ 取「发生金额」（结算金额口径）', () {
    // 成交金额 = 数量 × 成交价、不含费；发生金额 = 券商的最终结算金额（含手续费/印花税/过户费）。
    // 成本与收益必须用后者，否则买入价偏低、卖出净额偏高，收益虚高。
    final sug = suggestMapping(
      ['日期', '代码', '方向', '数量', '价格', '成交金额', '发生金额', '手续费'],
      sheetName: '流水',
      headerRowIndex: 1,
    );
    expect(sug.mapping.columns[TradeField.amount], '发生金额');
    // 只有「成交金额」时才退用它（兼容老表）
    final sug2 = suggestMapping(['日期', '代码', '方向', '数量', '价格', '成交金额'], sheetName: '流水');
    expect(sug2.mapping.columns[TradeField.amount], '成交金额');
  });

  test('suggestMapping：金额口径按「方向 vs 金额符号」自动判定（买负卖正=资金视角，买正卖负=交易视角）', () {
    const headers = ['日期', '代码', '方向', '数量', '价格', '发生金额'];
    // 资金视角（买入为负、卖出为正）
    final funds = suggestMapping(headers, sheetName: '流水', dataRows: const [
      ['2021-06-24', '510999', '证券买入', '100', '4.500', '-455.00'],
      ['2021-06-25', '510999', '证券卖出', '-100', '4.000', '405.00'],
    ]);
    expect(funds.mapping.amountConvention, AmountConvention.fundsView);
    // 交易视角（买入为正、卖出为负）—— 手工整理表的「发生金额」列常是这样
    final trade = suggestMapping(headers, sheetName: '流水', dataRows: const [
      ['2021-06-24', '510999', '证券买入', '100', '4.500', '455.00'],
      ['2021-06-25', '510999', '证券卖出', '100', '4.000', '-405.00'],
    ]);
    expect(trade.mapping.amountConvention, AmountConvention.tradeView);
    // 不给数据行（或数据行全是 0 金额）→ 保持默认资金视角
    final none = suggestMapping(headers, sheetName: '流水');
    expect(none.mapping.amountConvention, AmountConvention.fundsView);
    final zeros = suggestMapping(headers, sheetName: '流水', dataRows: const [
      ['2021-06-24', '510999', '证券买入', '900', '4.500', ''],
    ]);
    expect(zeros.mapping.amountConvention, AmountConvention.fundsView);
  });

  test('parseTrades：同表「成交金额」买负卖正、「发生金额」恰好反号 → 取与方向一致的「成交金额」', () {
    // 手工整理表同构：两列同额、符号相反（成交金额：买负卖正；发生金额：买正卖负）。
    // 必须取与方向一致的那列（成交金额），否则股息 / 红利税的符号也会跟着反。
    final bytes = _xlsx('家庭动产(场内投资)', [
      ['日期', '编码', '投资名称', '委托方向', '交易数量(股)', '交易单价', '成交金额', '发生金额', '手续费'],
      ['2021-06-24', '510999', '示例消费ETF', '证券买入', 100, 4.500, -455.00, 455.00, 5.0],
      ['2021-06-25', '510999', '示例消费ETF', '证券卖出', -100, 4.000, 405.00, -405.00, 5.0],
    ]);
    final pre = ExcelImporters.parseTrades(bytes);
    expect(pre.errors, isEmpty, reason: pre.errors.map((e) => e.message).join('\n'));
    final buy = pre.rows.firstWhere((r) => r.tradeClass.name == 'buy');
    final sell = pre.rows.firstWhere((r) => r.tradeClass.name == 'sell');
    expect(buy.amount, closeTo(-455.0, 1e-9));
    expect(sell.amount, closeTo(405.0, 1e-9));
    expect(buy.qty, 100);
    expect(sell.qty, -100);
  });

  test('parseTrades：整表只有「买正卖负」的一列金额 → 自动按交易视角翻转', () {
    final bytes = _xlsx('流水', [
      ['日期', '代码', '方向', '数量', '价格', '发生金额', '手续费'],
      ['2021-06-24', '510999', '证券买入', 100, 4.500, 455.00, 5.0],
      ['2021-06-25', '510999', '证券卖出', 100, 4.000, -405.00, 5.0],
    ]);
    final pre = ExcelImporters.parseTrades(bytes);
    expect(pre.errors, isEmpty, reason: pre.errors.map((e) => e.message).join('\n'));
    final buy = pre.rows.firstWhere((r) => r.tradeClass.name == 'buy');
    final sell = pre.rows.firstWhere((r) => r.tradeClass.name == 'sell');
    expect(buy.amount, closeTo(-455.0, 1e-9));
    expect(sell.amount, closeTo(405.0, 1e-9));
  });

  test('parseTrades：买入行金额记成正数（源表符号笔误）→ 以方向为准归一为负，不吃掉这笔买入', () {
    final bytes = _xlsx('流水', [
      ['日期', '代码', '方向', '数量', '价格', '成交金额', '手续费'],
      ['2023-05-08', '990045', '证券买入', 100, 8.50, -855.00, 5.00],
      ['2023-05-10', '990045', '证券买入', 100, 8.40, 845.00, 5.00], // 符号笔误：买入记成正数
    ]);
    final pre = ExcelImporters.parseTrades(bytes);
    expect(pre.errors, isEmpty, reason: pre.errors.map((e) => e.message).join('\n'));
    expect(pre.rows.map((r) => r.amount).toList(), [-855.00, -845.00]);
    expect(pre.rows.every((r) => r.tradeClass == TradeClass.buy), isTrue);
  });

  test('金额列为空（份额拆分新增份额行）→ 不补金额：amount 保持 0，交给账本按公司行为处理', () {
    // 示例：某 ETF 于 2021-06-25 拆分 1:4；券商流水在 06-24 记「证券买入 900 @4.500、金额空」。
    // 绝不能按 数量 × 价格 补成本（否则会把成本价显著抬高）。
    final bytes = _xlsx('流水', [
      ['日期', '代码', '方向', '数量', '价格', '发生金额', '手续费', '印花税', '过户费'],
      ['2021-06-24', '510999', '买入', 900, 4.500, null, 5, 0, 0.08], // 金额为空（拆分新增份额）
      ['2021-06-25', '510999', '卖出', 100, 4.00, 405.0, 5, 0, 0.08],
    ]);
    final mapping = TradeMapping(
      sheetName: '流水',
      columns: const {
        TradeField.date: '日期',
        TradeField.code: '代码',
        TradeField.direction: '方向',
        TradeField.qty: '数量',
        TradeField.price: '价格',
        TradeField.amount: '发生金额',
        TradeField.fee: '手续费',
        TradeField.stampTax: '印花税',
        TradeField.transferFee: '过户费',
      },
    );
    final mp = ExcelImporters.parseTradesMapped(bytes, mapping);
    expect(mp.errors, isEmpty, reason: mp.errors.join('\n'));
    final buy = mp.rows.firstWhere((r) => r.tradeClass == TradeClass.buy);
    expect(buy.amount, 0); // 不补金额
    expect(mp.consistencyWarnings, isEmpty);
    final sell = mp.rows.firstWhere((r) => r.tradeClass == TradeClass.sell);
    expect(sell.amount, closeTo(405.0, 0.001));
  });

  test('parseTradesMapped：表头行偏移（第 3 行表头）+ 方向列 + 数量全为正 → 按方向补符号', () {
    final bytes = _xlsx('对账单', _brokerRows(fundsView: true));
    final mp = ExcelImporters.parseTradesMapped(bytes, _brokerMapping());
    expect(mp.errors, isEmpty, reason: mp.errors.join('\n'));
    expect(mp.totalRows, 3);
    expect(mp.rows.length, 3);
    // 行号 = 工作表实际行号（表头在第 3 行 → 数据从第 4 行起）
    expect(mp.rows.map((r) => r.sourceRow).toList(), [4, 5, 6]);
    expect(mp.qtySignFilled, isTrue);
    expect(mp.amountFlipped, isFalse);
    // 买入：数量正、金额负；卖出：数量负、金额正
    expect(mp.rows[0].tradeClass.name, 'buy');
    expect(mp.rows[0].qty, 1000);
    expect(mp.rows[0].amount, closeTo(-4052.5, 1e-9));
    expect(mp.rows[1].tradeClass.name, 'sell');
    expect(mp.rows[1].qty, -600);
    expect(mp.rows[1].amount, closeTo(2517.5, 1e-9));
    // 股息
    expect(mp.rows[2].tradeClass.name, 'cashDividend');
    expect(mp.rows[2].qty, 0);
    expect(mp.rows[2].amount, 30);
    // 口径样例：买入 / 卖出 / 股息
    expect(mp.samples.map((s) => s.tradeClass.name).toList(), ['buy', 'sell', 'cashDividend']);
    expect(mp.samples.first.rawQty, 1000);
    expect(mp.samples.first.qty, 1000);
    expect(mp.samples[1].rawQty, 600);
    expect(mp.samples[1].qty, -600);
    expect(mp.fingerprint, TradeMapping.fingerprintOf(mp.headers));
    expect(mp.consistencyWarnings, isEmpty);
  });

  test('parseTradesMapped：金额口径 B（交易视角，买正卖负）→ 买卖行翻转，股息不翻', () {
    final bytes = _xlsx('对账单', _brokerRows(fundsView: false));
    final mp = ExcelImporters.parseTradesMapped(bytes, _brokerMapping(convention: AmountConvention.tradeView));
    expect(mp.errors, isEmpty, reason: mp.errors.join('\n'));
    expect(mp.amountFlipped, isTrue);
    expect(mp.rows[0].tradeClass.name, 'buy');
    expect(mp.rows[0].amount, closeTo(-4052.5, 1e-9));
    expect(mp.rows[1].tradeClass.name, 'sell');
    expect(mp.rows[1].amount, closeTo(2517.5, 1e-9));
    expect(mp.rows[2].tradeClass.name, 'cashDividend');
    expect(mp.rows[2].amount, 30); // 股息不翻
  });

  test('parseTradesMapped：数量带符号（不读方向列）→ 按正负判定买/卖，数量为 0 按金额分类', () {
    final bytes = _xlsx('流水', [
      ['日期', '代码', '数量', '价格', '金额'],
      ['2025-01-06', '510300', 100, 3.85, -385],
      ['2025-01-07', '510300', -100, 3.95, 395],
      ['2025-01-08', '510300', 0, 0, 12.5],
      ['2025-01-09', '510300', 0, 0, -1.25],
      ['2025-01-10', '510300', 20, 0, 0],
    ]);
    final mapping = TradeMapping(
      sheetName: '流水',
      columns: const {
        TradeField.date: '日期',
        TradeField.code: '代码',
        TradeField.qty: '数量',
        TradeField.price: '价格',
        TradeField.amount: '金额',
      },
      directionSource: DirectionSource.signedQty,
    );
    final mp = ExcelImporters.parseTradesMapped(bytes, mapping);
    expect(mp.errors, isEmpty, reason: mp.errors.join('\n'));
    expect(mp.qtySignFilled, isFalse);
    // 数量带符号时不读方向列：正数即买入（含 qty 20 / 金额 0 的那行）
    expect(mp.rows.map((r) => r.tradeClass.name).toList(), ['buy', 'sell', 'cashDividend', 'dividendTax', 'buy']);
    expect(mp.rows.map((r) => r.qty).toList(), [100, -100, 0, 0, 20]);
    expect(mp.rows.map((r) => r.amount).toList(), [-385, 395, 12.5, -1.25, 0]);
  });

  test('校验：缺日期/代码、数量与金额都未映射、未映射方向列却选「有方向列」、列名不存在', () {
    final bytes = _xlsx('流水', [
      ['日期', '代码', '数量'],
      ['2025-01-06', '510300', 100],
    ]);
    // 未映射方向列却用 A（有方向列）
    final noDir = TradeMapping(
      sheetName: '流水',
      columns: const {TradeField.date: '日期', TradeField.code: '代码', TradeField.qty: '数量'},
    );
    expect(noDir.validationErrors.single, contains('方向'));
    final mpNoDir = ExcelImporters.parseTradesMapped(bytes, noDir);
    expect(mpNoDir.rows, isEmpty);
    expect(mpNoDir.errors.single.message, contains('方向'));

    // 数量与金额都未映射
    final noQtyAmt = TradeMapping(
      sheetName: '流水',
      columns: const {TradeField.date: '日期', TradeField.code: '代码'},
      directionSource: DirectionSource.signedQty,
    );
    expect(noQtyAmt.validationErrors.single, contains('至少要映射一个'));

    // 缺日期 / 缺代码
    final noDate = TradeMapping(
      sheetName: '流水',
      columns: const {TradeField.code: '代码', TradeField.qty: '数量'},
      directionSource: DirectionSource.signedQty,
    );
    expect(noDate.validationErrors.join('；'), contains('日期'));
    final noCode = TradeMapping(
      sheetName: '流水',
      columns: const {TradeField.date: '日期', TradeField.qty: '数量'},
      directionSource: DirectionSource.signedQty,
    );
    expect(noCode.validationErrors.join('；'), contains('代码'));

    // 映射里写的列名在当前表头中找不到
    final wrongCol = TradeMapping(
      sheetName: '流水',
      columns: const {TradeField.date: '成交日期', TradeField.code: '代码', TradeField.qty: '数量'},
      directionSource: DirectionSource.signedQty,
    );
    final mpWrong = ExcelImporters.parseTradesMapped(bytes, wrongCol);
    expect(mpWrong.rows, isEmpty);
    expect(mpWrong.errors.single.message, contains('找不到这些列'));
    expect(mpWrong.errors.single.message, contains('成交日期'));
  });

  test('校验：工作表不存在 / 表头行越界 / 只有表头 / 非 xlsx 文件', () {
    final bytes = _xlsx('流水', [
      ['日期', '代码', '数量'],
    ]);
    final m = TradeMapping(
      sheetName: '不存在',
      columns: const {TradeField.date: '日期', TradeField.code: '代码', TradeField.qty: '数量'},
      directionSource: DirectionSource.signedQty,
    );
    expect(ExcelImporters.parseTradesMapped(bytes, m).errors.single.message, contains('找不到工作表'));

    final outOfRange = m.copyWith(sheetName: '流水', headerRowIndex: 9);
    expect(ExcelImporters.parseTradesMapped(bytes, outOfRange).errors.single.message, contains('超出工作表范围'));

    final empty = m.copyWith(sheetName: '流水');
    expect(ExcelImporters.parseTradesMapped(bytes, empty).errors.single.message, contains('没有数据行'));

    final notXlsx = Uint8List.fromList('not a zip file'.codeUnits);
    expect(ExcelImporters.parseTradesMapped(notXlsx, empty).errors.single.message, contains('无法按 .xlsx 解析'));
  });

  test('一致性体检：|数量×价格| 与 |金额| 差异 > 5% 且 > 1 元 → 提示行号但不阻断', () {
    final bytes = _xlsx('流水', [
      ['日期', '代码', '数量', '价格', '金额'],
      ['2025-01-06', '510300', 100, 4.0, -410], // 400 vs 410：差 2.4% → 不提示
      ['2025-01-07', '510300', 100, 4.0, -500], // 400 vs 500：差 20% → 提示
      ['2025-01-08', '510300', 100, 4.0, -400.5], // 差 0.5 元 → 不提示
    ]);
    final mapping = TradeMapping(
      sheetName: '流水',
      columns: const {
        TradeField.date: '日期',
        TradeField.code: '代码',
        TradeField.qty: '数量',
        TradeField.price: '价格',
        TradeField.amount: '金额',
      },
      directionSource: DirectionSource.signedQty,
    );
    final mp = ExcelImporters.parseTradesMapped(bytes, mapping);
    expect(mp.errors, isEmpty);
    expect(mp.rows.length, 3); // 只提示不阻断
    expect(mp.consistencyWarnings.length, 1);
    expect(mp.consistencyWarnings.single, contains('第 3 行'));
    expect(mp.consistencyWarnings.single, contains('差得较多'));
  });

  test('「其他」分类单独计数', () {
    final bytes = _xlsx('流水', [
      ['日期', '代码', '方向', '数量', '价格', '金额'],
      ['2025-01-06', '510300', '托管转出', -17332, 0, 0],
      ['2025-01-07', '510300', '买入', 100, 4.0, -400],
    ]);
    final mapping = TradeMapping(
      sheetName: '流水',
      columns: const {
        TradeField.date: '日期',
        TradeField.code: '代码',
        TradeField.direction: '方向',
        TradeField.qty: '数量',
        TradeField.price: '价格',
        TradeField.amount: '金额',
      },
    );
    final mp = ExcelImporters.parseTradesMapped(bytes, mapping);
    expect(mp.errors, isEmpty);
    expect(mp.otherCount, 1);
    expect(mp.rows.first.tradeClass.name, 'other');
  });
}