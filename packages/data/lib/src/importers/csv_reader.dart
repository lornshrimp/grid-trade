/// 极简 CSV 解析（支持 UTF-8 BOM、双引号包裹、引号内逗号/换行、"" 转义）。
List<Map<String, String>> parseCsv(String text) {
  var s = text;
  if (s.startsWith('\uFEFF')) s = s.substring(1);
  final rows = <List<String>>[];
  var row = <String>[];
  final buf = StringBuffer();
  var inQuotes = false;
  void endField() {
    row.add(buf.toString());
    buf.clear();
  }

  void endRow() {
    endField();
    if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
    row = <String>[];
  }

  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        buf.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      endField();
    } else if (ch == '\r') {
      if (i + 1 < s.length && s[i + 1] == '\n') i++;
      endRow();
    } else if (ch == '\n') {
      endRow();
    } else {
      buf.write(ch);
    }
  }
  if (buf.isNotEmpty || row.isNotEmpty) endRow();
  if (rows.isEmpty) return const [];
  final header = rows.first.map((h) => h.trim()).toList();
  final out = <Map<String, String>>[];
  for (var r = 1; r < rows.length; r++) {
    final m = <String, String>{};
    for (var c = 0; c < header.length; c++) {
      m[header[c]] = c < rows[r].length ? rows[r][c].trim() : '';
    }
    out.add(m);
  }
  return out;
}