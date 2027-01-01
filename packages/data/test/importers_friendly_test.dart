import 'dart:io';
import 'dart:typed_data';

import 'package:data/data.dart';
import 'package:excel/excel.dart';
import 'package:test/test.dart';

/// v0.5 UX2-01/02：交易流水导入不再绑死作者的工作表名与列名。
Uint8List _buildWorkbook(String sheetName, List<List<Object?>> rows) {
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

void main() {
  test('模板可生成、可被自己解析（3 行示例，买卖符号正确）', () async {
    final dir = await Directory.systemTemp.createTemp('gt_template_');
    addTearDown(() => dir.delete(recursive: true));
    final file = await TradeTemplate.write(dir.path);
    expect(await file.exists(), isTrue);

    final prev = ExcelImporters.parseTrades(await file.readAsBytes());
    expect(prev.errors, isEmpty, reason: prev.errors.join('\n'));
    expect(prev.rows.length, 3);
    expect(prev.rows.first.code, '510300');
    expect(prev.rows.first.date, '2026-12-01');
    expect(prev.rows.first.qty, 1000);
    expect(prev.rows[1].qty, -500);
    expect(prev.rows[1].tradeClass.name, 'sell');
  });

  test('工作表名与列名换成常见券商说法也能导入', () {
    final bytes = _buildWorkbook('成交明细', [
      ['成交日期', '证券代码', '证券名称', '买卖', '成交数量', '成交价格', '发生金额', '佣金', '备注'],
      ['2026/12/1', '600519', '贵州茅台', '买入', 100, 1500.5, 150050, 15, ''],
      ['2026/12/2', '600519', '贵州茅台', '卖出', -100, 1520, -152000, 15.2, '减仓'],
    ]);
    final prev = ExcelImporters.parseTrades(bytes);
    expect(prev.errors, isEmpty, reason: prev.errors.join('\n'));
    expect(prev.rows.length, 2);
    expect(prev.rows.first.code, '600519');
    expect(prev.rows.first.date, '2026-12-01');
    expect(prev.rows.first.name, '贵州茅台');
    expect(prev.rows.first.fee, 15);
    expect(prev.rows[1].tradeClass.name, 'sell');
    expect(prev.rows[1].remark.contains('减仓'), isTrue);
  });

  test('只有日期列时，报错指出缺少「编码」并列出当前表头', () {
    final bytes = _buildWorkbook('交易流水', [
      ['日期', '金额'],
      ['2026-12-01', 100],
    ]);
    final prev = ExcelImporters.parseTrades(bytes);
    expect(prev.rows, isEmpty);
    expect(prev.errors.single.message, contains('缺少必需列'));
    expect(prev.errors.single.message, contains('编码'));
  });

  test('完全不认识的工作簿，报错列出已有工作表名', () {
    final bytes = _buildWorkbook('Sheet1', [
      ['姓名', '年龄'],
      ['张三', 30],
    ]);
    final prev = ExcelImporters.parseTrades(bytes);
    expect(prev.rows, isEmpty);
    expect(prev.errors.single.message, contains('没有识别到交易流水表'));
    expect(prev.errors.single.message, contains('Sheet1'));
  });
}
