/// 统一导出：xlsx 多 sheet / CSV（UTF-8 BOM），带脱敏元信息与固定导出目录。
library;

import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;

enum ExportFormat { xlsx, csv }

class ExportMeta {
  const ExportMeta({
    required this.title,
    required this.exportedAt,
    this.dataDate,
    this.paramName,
    this.paramVersion,
    this.mode,
    this.instrument,
    this.range,
    this.watermark,
  });
  final String title;
  final String exportedAt;
  final String? dataDate;
  final String? paramName;
  final int? paramVersion;
  final String? mode;
  final String? instrument;
  final String? range;
  final String? watermark;

  List<List<Object?>> metaRows() => [
        ['标题', title],
        ['导出时间', exportedAt],
        if (dataDate != null) ['数据日期', dataDate],
        if (paramName != null) ['参数集', paramName],
        if (paramVersion != null) ['参数版本', paramVersion],
        if (mode != null) ['计算口径', mode],
        if (instrument != null) ['标的', instrument],
        if (range != null) ['区间', range],
        ['数据说明', watermark ?? '仅含脱敏后的交易与计算结果，不含账号、密钥等敏感信息'],
        [],
      ];

  Map<String, Object?> toJson() => {
        'title': title,
        'exportedAt': exportedAt,
        'dataDate': dataDate,
        'paramName': paramName,
        'paramVersion': paramVersion,
        'mode': mode,
        'instrument': instrument,
        'range': range,
        'watermark': watermark,
      };
}

class ExportTable {
  const ExportTable({required this.sheetName, required this.headers, required this.rows});
  final String sheetName;
  final List<String> headers;
  final List<List<Object?>> rows;
}

class ExportResult {
  const ExportResult({required this.path, required this.format, required this.rows});
  final String path;
  final ExportFormat format;
  final int rows;
}

class ExportService {
  ExportService({required this.outputDir});

  /// 导出目录：appDataDir 下的 exports。
  final String outputDir;

  String _timestamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}${two(n.second)}_${n.millisecond.toString().padLeft(3, '0')}';
  }

  String _safe(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');

  Future<ExportResult> export({
    required ExportFormat format,
    required String baseName,
    required ExportMeta meta,
    ExportTable? table,
    List<ExportTable>? tables,
  }) async {
    final list = tables ?? [?table];
    final sheets = list.isEmpty
        ? [const ExportTable(sheetName: '数据', headers: ['说明'], rows: [])]
        : list;
    final dir = Directory(outputDir);
    await dir.create(recursive: true);
    final ext = format == ExportFormat.xlsx ? 'xlsx' : 'csv';
    final file = File(p.join(outputDir, '${_safe(baseName)}_${_timestamp()}.$ext'));
    final totalRows = sheets.fold<int>(0, (s, t) => s + t.rows.length);
    if (format == ExportFormat.xlsx) {
      final excel = Excel.createExcel();
      final defaultSheet = excel.getDefaultSheet();
      for (var i = 0; i < sheets.length; i++) {
        final t = sheets[i];
        final name = _sheetName(t.sheetName, i);
        final sheet = excel[name];
        for (final row in meta.metaRows()) {
          sheet.appendRow([for (final c in row) _cell(c)]);
        }
        sheet.appendRow([for (final h in t.headers) TextCellValue(h)]);
        for (final r in t.rows) {
          sheet.appendRow([for (final c in r) _cell(c)]);
        }
      }
      if (defaultSheet != null && sheets.isNotEmpty && _sheetName(sheets.first.sheetName, 0) != defaultSheet) {
        excel.delete(defaultSheet);
      }
      final bytes = excel.save();
      await file.writeAsBytes(bytes ?? const [], flush: true);
    } else {
      // CSV 为单表：多表时按顺序拼接并加分隔标题。
      final b = StringBuffer('\uFEFF');
      void line(List<Object?> cells) {
        b.writeln(cells.map(_csvCell).join(','));
      }

      for (final row in meta.metaRows()) {
        line(row);
      }
      for (var i = 0; i < sheets.length; i++) {
        final t = sheets[i];
        if (sheets.length > 1) {
          if (i > 0) b.writeln();
          line(['# ${t.sheetName}']);
        }
        line(t.headers);
        for (final r in t.rows) {
          line(r);
        }
      }
      await file.writeAsString(b.toString(), encoding: utf8, flush: true);
    }
    return ExportResult(path: file.path, format: format, rows: totalRows);
  }

  String _sheetName(String raw, int index) {
    var s = raw.replaceAll(RegExp(r'[\[\]:*?/\\]'), '_').trim();
    if (s.isEmpty) s = 'Sheet${index + 1}';
    if (s.length > 31) s = s.substring(0, 31);
    return s;
  }

  CellValue? _cell(Object? v) {
    if (v == null) return null;
    if (v is num) return DoubleCellValue(v.toDouble());
    if (v is bool) return BoolCellValue(v);
    return TextCellValue(v.toString());
  }

  String _csvCell(Object? v) {
    if (v == null) return '';
    final s = v.toString();
    if (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  /// Windows 资源管理器定位到导出文件；其他平台返回 false。
  static Future<bool> revealInExplorer(String filePath) async {
    if (!Platform.isWindows) return false;
    try {
      await Process.run('explorer.exe', ['/select,', p.normalize(filePath)]);
      return true;
    } catch (_) {
      return false;
    }
  }
}
