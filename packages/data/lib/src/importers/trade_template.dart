/// 交易流水导入模板：生成一份「照着填就能导入」的 xlsx（v0.5 UX2-01/02）。
///
/// 表头与 [ExcelImporters] 的别名解析保持一致；示例数据只有 3 行，导入前请删除或替换。
library;

import 'dart:io';

import 'package:excel/excel.dart';

import 'excel_importers.dart';

class TradeTemplate {
  TradeTemplate._();

  static const String sheetName = ExcelImporters.sheetTradesFriendly;

  /// 标准表头（顺序即模板列顺序）。
  static const List<String> headers = ExcelImporters.tradeTemplateHeaders;

  /// 示例行：说明「买入为正、卖出为负」以及各列填法。
  static List<List<Object?>> sampleRows() => [
        ['2026-12-01', '510300', '沪深300ETF', '买入', 1000, 3.982, 3982.00, 2.00, 0, 0, '我', '证券账户A', '示例行：可删除'],
        ['2026-12-08', '510300', '沪深300ETF', '卖出', -500, 4.115, -2057.50, 1.03, 0, 0, '我', '证券账户A', '示例行：卖出数量填负数'],
        ['2026-12-10', '510300', '沪深300ETF', '股息红利', 0, 0, 12.30, 0, 0, 0, '我', '证券账户A', '示例行：分红数量填 0，金额为正'],
      ];

  /// 生成模板文件到 [dir]，返回文件。
  static Future<File> write(String dir, {String fileName = '交易流水模板.xlsx'}) async {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    final sheet = excel[sheetName];
    sheet.appendRow([for (final h in headers) TextCellValue(h)]);
    for (final row in sampleRows()) {
      sheet.appendRow([
        for (final c in row)
          c is num ? DoubleCellValue(c.toDouble()) : TextCellValue('${c ?? ''}'),
      ]);
    }
    if (defaultSheet != null && defaultSheet != sheetName) {
      excel.delete(defaultSheet);
    }
    final directory = Directory(dir);
    await directory.create(recursive: true);
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    final bytes = excel.save();
    await file.writeAsBytes(bytes ?? const [], flush: true);
    return file;
  }
}
