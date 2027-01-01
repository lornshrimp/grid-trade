/// 极简 CSV 读取器（支持双引号包裹、字段内逗号/换行、"" 转义），仅用于对拍测试。
library;

import 'dart:convert';
import 'dart:io';

class CsvTable {
  CsvTable(this.header, this.rows);
  final List<String> header;
  final List<List<String>> rows;
  final Map<String, int> _idx = {};

  int col(String name) => _idx.putIfAbsent(name, () {
        final i = header.indexOf(name);
        if (i < 0) throw StateError('CSV 缺少列: $name（实际列: $header）');
        return i;
      });

  String? get(List<String> r, String name) {
    final s = r[col(name)];
    return s.isEmpty ? null : s;
  }

  double? numOrNull(List<String> r, String name) {
    final s = get(r, name);
    if (s == null) return null;
    return double.tryParse(s);
  }

  static CsvTable parse(String text) {
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final rows = <List<String>>[];
    var field = StringBuffer();
    var row = <String>[];
    var inQuote = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inQuote) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuote = false;
          }
        } else {
          field.write(ch);
        }
      } else if (ch == '"') {
        inQuote = true;
      } else if (ch == ',') {
        row.add(field.toString());
        field = StringBuffer();
      } else if (ch == '\n') {
        row.add(field.toString());
        field = StringBuffer();
        if (row.length > 1 || row[0].isNotEmpty) rows.add(row);
        row = <String>[];
      } else if (ch == '\r') {
        // skip
      } else {
        field.write(ch);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      if (row.length > 1 || row[0].isNotEmpty) rows.add(row);
    }
    if (rows.isEmpty) return CsvTable(const [], const []);
    return CsvTable(rows.first, rows.sublist(1));
  }

  static CsvTable readFile(String path) => parse(File(path).readAsStringSync(encoding: utf8));
}