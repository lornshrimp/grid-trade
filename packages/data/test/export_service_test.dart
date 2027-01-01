import 'dart:convert';
import 'dart:io';

import 'package:data/data.dart';
import 'package:excel/excel.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('grid_export_test_');
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('xlsx 多 sheet：元信息 + 表头 + 数据；空表仅含表头', () async {
    final svc = ExportService(outputDir: tmp.path);
    final meta = ExportMeta(title: '测试导出', exportedAt: '2026-01-01T00:00:00Z', dataDate: '2026-01-01', mode: 'v2');
    final res = await svc.export(
      format: ExportFormat.xlsx,
      baseName: 'demo',
      meta: meta,
      tables: [
        const ExportTable(sheetName: '汇总', headers: ['指标', '数值'], rows: [['收益', 0.12], ['笔数', 3]]),
        const ExportTable(sheetName: '空表', headers: ['列A', '列B'], rows: []),
      ],
    );
    final file = File(res.path);
    expect(await file.exists(), isTrue);
    expect(res.rows, 2);
    final excel = Excel.decodeBytes(await file.readAsBytes());
    expect(excel.tables.keys, containsAll(['汇总', '空表']));
    final rows = excel.tables['空表']!.rows;
    // 元信息 10 行 + 空行 + 表头
    expect(rows.last.map((c) => c?.value?.toString()).toList(), ['列A', '列B']);
    final summary = excel.tables['汇总']!.rows;
    expect(summary.any((r) => r.isNotEmpty && r.first?.value?.toString() == '指标'), isTrue);
  });

  test('CSV 带 UTF-8 BOM，空数据仍包含表头，含逗号字段正确转义', () async {
    final svc = ExportService(outputDir: tmp.path);
    final meta = ExportMeta(title: '标题,含逗号', exportedAt: '2026-01-01T00:00:00Z');
    final res = await svc.export(
      format: ExportFormat.csv,
      baseName: 'demo',
      meta: meta,
      table: const ExportTable(sheetName: '数据', headers: ['名称', '值'], rows: [['a,b', 1]]),
    );
    final bytes = await File(res.path).readAsBytes();
    expect(bytes.take(3).toList(), [0xEF, 0xBB, 0xBF]);
    final text = utf8.decode(bytes.skip(3).toList());
    expect(text, contains('"标题,含逗号"'));
    expect(text, contains('名称,值'));
    expect(text, contains('"a,b",1'));
  });
}