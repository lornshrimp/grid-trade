import 'package:data/data.dart';
import 'package:test/test.dart';

class _LeakyProvider implements MarketDataProvider {
  @override
  String get name => 'test';

  @override
  Future<List<RawBar>> fetchDailyBars(String code, {DateTime? start, DateTime? end}) async {
    throw StateError(
      '解析失败：发生金额=123456.78，股数：500，资金账号 6222021234567890123，手机 13800138000，邮箱 a.b@example.com\n#0 stack frame',
    );
  }

  @override
  Future<List<AdjFactorEvent>> fetchAdjFactors(String code, {DateTime? start}) async => const [];
  @override
  Future<List<RawBar>> fetchIndexBars(String indexCode, {DateTime? start, DateTime? end}) async {
    throw StateError('指数接口失败：市值 999999.99，账户 6222021234567890123');
  }
  @override
  Future<List<RawBar>> fetchQfqBars(String code, {DateTime? start, DateTime? end}) async => const [];
  @override
  Future<List<String>> fetchTradeCalendar({int? year}) async => const [];
  @override
  Future<List<SymbolSuggestion>> searchSymbols(String keyword, {int count = 20}) async => const [];
}

void main() {
  test('redactSensitiveText 掩码金额/股数/账号/手机/邮箱，保留股票代码与日期', () {
    final s = redactSensitiveText(
      '600519 2026-12-22 成交金额：88,888.50 持仓数量=1,200 股 资金账号：6222021234567890123 '
      '手机 13800138000 邮箱 user@example.com 参考比例 1.25',
    );
    expect(s, isNot(contains('88,888.50')));
    expect(s, isNot(contains('1,200')));
    expect(s, isNot(contains('6222021234567890123')));
    expect(s, isNot(contains('13800138000')));
    expect(s, isNot(contains('user@example.com')));
    expect(s, isNot(contains('1.25')));
    expect(s, contains('600519'));
    expect(s, contains('2026-12-22'));
  });

  test('redactErrorMessage 去掉堆栈并截断超长文本', () {
    final s = redactErrorMessage('失败 账号=6222021234567890 ${'x' * 300}\n#0 foo\n#1 bar', maxLength: 60);
    expect(s, isNot(contains('6222021234567890')));
    expect(s, isNot(contains('#0')));
    expect(s.length, lessThanOrEqualTo(61));
    expect(s.endsWith('…'), isTrue);
  });

  test('同步失败写 sync_logs 与 SyncSummary 前均脱敏', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = MarketSyncService(db, _LeakyProvider());
    final sum = await svc.syncSymbol('600000', fetchAdj: false);
    expect(sum.ok, isFalse);
    final msg = sum.message ?? '';
    for (final secret in ['123456.78', '500', '6222021234567890123', '13800138000', 'a.b@example.com']) {
      expect(msg, isNot(contains(secret)));
    }
    final logs = await db.select(db.syncLogs).get();
    expect(logs, isNotEmpty);
    final logMsg = logs.last.message ?? '';
    for (final secret in ['123456.78', '6222021234567890123', '13800138000', 'a.b@example.com']) {
      expect(logMsg, isNot(contains(secret)));
    }
  });

  test('同步错误日志来自数据源也不落原始金额/账号', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final svc = MarketSyncService(db, _LeakyProvider());
    final sum = await svc.syncSymbol('000300', isIndex: true);
    expect(sum.ok, isFalse);
    expect(sum.message ?? '', isNot(contains('6222021234567890123')));
  });
}