import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:test/test.dart';

class _FakeProvider implements ValuationProvider {
  _FakeProvider(this.outputs);
  final Map<String, List<ValuationInput>> outputs;
  bool throwError = false;
  int calls = 0;

  @override
  Future<List<ValuationInput>> fetch({
    required String endpoint,
    required String indexCode,
    required String indexName,
    required String startDate,
    required String endDate,
    String? token,
  }) async {
    calls++;
    if (throwError) throw Exception('token=SECRET123 connection refused');
    return [
      for (final v in outputs[indexName] ?? const <ValuationInput>[])
        if (v.date.compareTo(startDate) >= 0 && v.date.compareTo(endDate) <= 0) v,
    ];
  }
}

void main() {
  late AppDatabase db;
  late _FakeProvider provider;
  late ValuationSyncService svc;

  setUp(() async {
    db = AppDatabase.memory();
    provider = _FakeProvider({
      '沪深300': const [
        ValuationInput(date: '2026-01-05', pePbPct: 0.2, roe: 0.15, prosperity: 60),
        ValuationInput(date: '2026-01-06', pePbPct: 0.3, roe: 0.15, prosperity: 50),
        ValuationInput(date: '2026-02-01', pePbPct: 0.3, roe: 0.15, prosperity: 50), // 超出区间应被 provider 忽略（假 provider 手动过滤模拟）
      ],
    });
    svc = ValuationSyncService(db, provider: provider);
  });

  tearDown(() async => db.close());

  test('未配置接口时失败但不抛异常', () async {
    final r = await svc.syncIndex(indexCode: '000300', indexName: '沪深300', startDate: '2026-01-01', endDate: '2026-01-31');
    expect(r.ok, isFalse);
    expect(r.message, contains('未配置'));
  });

  test('写入 api 记录并合成低估比例，默认跳过手工来源；失败脱敏写 sync_logs', () async {
    await svc.saveEndpoint('https://example.com/valuation', token: 'tok');
    await db.into(db.factValuations).insertOnConflictUpdate(FactValuationsCompanion.insert(
      indexName: '沪深300',
      date: '2026-01-05',
      undervalueRatio: const Value(0.99),
      source: const Value('manual'),
    ));
    final r = await svc.syncIndex(indexCode: '000300', indexName: '沪深300', startDate: '2026-01-01', endDate: '2026-01-31');
    expect(r.ok, isTrue);
    expect(r.written, 1);
    expect(r.skippedManual, 1);
    final manual = await (db.select(db.factValuations)..where((t) => t.indexName.equals('沪深300') & t.date.equals('2026-01-05'))).getSingle();
    expect(manual.source, 'manual');
    expect(manual.undervalueRatio, 0.99);
    final api = await (db.select(db.factValuations)..where((t) => t.indexName.equals('沪深300') & t.date.equals('2026-01-06'))).getSingle();
    expect(api.source, 'api');
    expect(api.undervalueRatio, isNotNull);
    expect(api.batchId, isNotNull);

    // 覆盖手工开关
    final r2 = await svc.syncIndex(indexCode: '000300', indexName: '沪深300', startDate: '2026-01-01', endDate: '2026-01-31', overwriteManual: true);
    expect(r2.ok, isTrue);
    expect(r2.written, 2);
    final overwritten = await (db.select(db.factValuations)..where((t) => t.indexName.equals('沪深300') & t.date.equals('2026-01-05'))).getSingle();
    expect(overwritten.source, 'api');

    // 非法日期范围
    final r3 = await svc.syncIndex(indexCode: '000300', indexName: '沪深300', startDate: '2026-02-01', endDate: '2026-01-01');
    expect(r3.ok, isFalse);

    // 失败日志脱敏
    provider.throwError = true;
    final r4 = await svc.syncIndex(indexCode: '000300', indexName: '沪深300', startDate: '2026-01-01', endDate: '2026-01-31');
    expect(r4.ok, isFalse);
    final logs = await (db.select(db.syncLogs)..where((t) => t.kind.equals('valuation'))).get();
    expect(logs, isNotEmpty);
    final fail = logs.last;
    expect(fail.ok, isFalse);
    expect(fail.message, isNot(contains('SECRET123')));
  });
}