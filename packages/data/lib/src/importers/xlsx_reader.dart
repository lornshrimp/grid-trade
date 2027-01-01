import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// 轻量 xlsx 读取器：只读单元格文本值，不处理样式（避免第三方库对样式表的兼容问题）。
///
/// 支持：sharedStrings、inlineStr、数值、布尔、公式缓存值；日期返回 Excel 序列号文本，
/// 由 [excelSerialToDate] 转成 'YYYY-MM-DD'。
class XlsxWorkbook {
  XlsxWorkbook._(this._sheets);

  final Map<String, List<List<String>>> _sheets;

  static XlsxWorkbook decode(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final files = <String, List<int>>{
      for (final f in archive.files)
        if (f.isFile) f.name: f.content as List<int>,
    };
    String? readText(String path) {
      final data = files[path];
      if (data == null) return null;
      return utf8.decode(data);
    }

    final shared = <String>[];
    final ssText = readText('xl/sharedStrings.xml');
    if (ssText != null) {
      final ss = XmlDocument.parse(ssText).rootElement;
      for (final si in _elems(ss, 'si')) {
        // 只取 <t>，跳过 <rPh> 注音
        final buf = StringBuffer();
        for (final t in _elems(si, 't')) {
          buf.write(t.innerText);
        }
        if (buf.isEmpty) {
          for (final r in _elems(si, 'r')) {
            for (final t in _elems(r, 't')) {
              buf.write(t.innerText);
            }
          }
        }
        shared.add(buf.toString());
      }
    }

    final wb = XmlDocument.parse(readText('xl/workbook.xml')!).rootElement;
    final relsRoot = XmlDocument.parse(readText('xl/_rels/workbook.xml.rels')!).rootElement;
    final relMap = <String, String>{
      for (final r in _elems(relsRoot, 'Relationship'))
        (r.getAttribute('Id') ?? ''): (r.getAttribute('Target') ?? ''),
    };

    final sheets = <String, List<List<String>>>{};
    for (final sh in _elems(_elems(wb, 'sheets').first, 'sheet')) {
      final name = sh.getAttribute('name') ?? '';
      final rid = sh.getAttribute('id') ??
          sh.attributes.firstWhere((a) => a.name.local == 'id', orElse: () => XmlAttribute(XmlName('id'), '')).value;
      var target = relMap[rid] ?? '';
      if (target.startsWith('/')) {
        target = target.substring(1);
      } else if (!target.startsWith('xl/')) {
        target = 'xl/$target';
      }
      final text = readText(target);
      if (text == null) continue;
      sheets[name] = _parseSheet(text, shared);
    }
    return XlsxWorkbook._(sheets);
  }

  List<String> get sheetNames => _sheets.keys.toList();

  List<List<String>>? sheet(String name) => _sheets[name];

  /// 把行转成以表头为键的 Map（表头为空则用列序号）。
  static List<Map<String, String>> toMaps(List<List<String>> rows) {
    if (rows.isEmpty) return const [];
    final header = rows.first.map((h) => h.trim()).toList();
    final out = <Map<String, String>>[];
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.every((c) => c.trim().isEmpty)) continue;
      final m = <String, String>{};
      for (var c = 0; c < header.length; c++) {
        final key = header[c].isEmpty ? '#$c' : header[c];
        m[key] = c < r.length ? r[c].trim() : '';
      }
      out.add(m);
    }
    return out;
  }

  static List<List<String>> _parseSheet(String xmlText, List<String> shared) {
    final root = XmlDocument.parse(xmlText).rootElement;
    final rows = <List<String>>[];
    final sd = _elems(root, 'sheetData');
    if (sd.isEmpty) return rows;
    for (final row in _elems(sd.first, 'row')) {
      final cells = <String>[];
      for (final c in _elems(row, 'c')) {
        final ref = c.getAttribute('r') ?? '';
        final col = _colIndex(ref);
        while (cells.length <= col) {
          cells.add('');
        }
        cells[col] = _cellValue(c, shared);
      }
      rows.add(cells);
    }
    return rows;
  }

  static String _cellValue(XmlElement c, List<String> shared) {
    final t = c.getAttribute('t');
    if (t == 'inlineStr') {
      final isEl = _elems(c, 'is');
      if (isEl.isEmpty) return '';
      return _elems(isEl.first, 't').map((e) => e.innerText).join();
    }
    final v = _elems(c, 'v');
    if (v.isEmpty) return '';
    final raw = v.first.innerText;
    switch (t) {
      case 's':
        final i = int.tryParse(raw);
        if (i == null || i < 0 || i >= shared.length) return '';
        return shared[i];
      case 'b':
        return raw == '1' ? 'TRUE' : 'FALSE';
      default:
        return raw;
    }
  }

  static int _colIndex(String ref) {
    var col = 0;
    for (final code in ref.codeUnits) {
      if (code >= 65 && code <= 90) {
        col = col * 26 + (code - 64);
      } else if (code >= 97 && code <= 122) {
        col = col * 26 + (code - 96);
      } else {
        break;
      }
    }
    return col == 0 ? 0 : col - 1;
  }

  static Iterable<XmlElement> _elems(XmlElement parent, String local) =>
      parent.childElements.where((e) => e.name.local == local);
}

/// Excel 日期序列号 → 'YYYY-MM-DD'（1900 日期系统）。
String excelSerialToDate(num serial) {
  // Excel 把 1900 当闰年（序列号 60 = 1900-02-29 不存在），以 1899-12-30 为零点可抵消
  final days = serial.floor();
  final dt = DateTime.utc(1899, 12, 30).add(Duration(days: days));
  return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}

/// 文本日期归一化：支持 'YYYY-MM-DD'、'YYYY/M/D'、'YYYYMMDD'（券商交割单）、Excel 序列号。
String? normalizeDateText(String s) {
  final t = s.trim();
  if (t.isEmpty) return null;
  final compact = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:\.0+)?$').firstMatch(t);
  if (compact != null) {
    final y = int.parse(compact.group(1)!);
    final mo = int.parse(compact.group(2)!);
    final d = int.parse(compact.group(3)!);
    if (y >= 1990 && y <= 2100 && mo >= 1 && mo <= 12 && d >= 1 && d <= 31) {
      return '${compact.group(1)}-${compact.group(2)}-${compact.group(3)}';
    }
    return null;
  }
  final numTry = num.tryParse(t);
  if (numTry != null && numTry > 20000 && numTry < 80000) {
    return excelSerialToDate(numTry);
  }
  final m = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(t);
  if (m != null) {
    final y = m.group(1)!.padLeft(4, '0');
    final mo = m.group(2)!.padLeft(2, '0');
    final d = m.group(3)!.padLeft(2, '0');
    return '$y-$mo-$d';
  }
  return null;
}

/// FNV-1a 64 位哈希（hex），用于流水幂等去重键（无需引入加密库）。
String fnv1a64Hex(String input) {
  // Dart 的 int 为 64 位有符号整数，按 32 位分两段计算避免溢出
  var h = BigInt.parse('14695981039346656037');
  final prime = BigInt.parse('1099511628211');
  final mask = (BigInt.one << 64) - BigInt.one;
  for (final b in input.codeUnits) {
    h = h ^ BigInt.from(b & 0xff);
    h = (h * prime) & mask;
  }
  return h.toRadixString(16).padLeft(16, '0');
}