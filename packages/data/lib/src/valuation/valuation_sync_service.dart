/// 估值数据适配器：从可配置的 HTTP JSON 接口抓取指数估值（PE/PB 百分位、ROE、景气度），
/// 由内核合成低估比例后写入 fact_valuations（source = api）。
library;

import 'dart:convert';

import 'package:core_calc/core_calc.dart';
import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;

import '../database.dart';
import '../security/sensitive_redactor.dart';

class ValuationInput {
  const ValuationInput({
    required this.date,
    this.pePbPct,
    this.roe,
    this.prosperity,
    this.lowRate,
  });
  final String date;
  final double? pePbPct;
  final double? roe;
  final double? prosperity;
  final double? lowRate;
}

abstract class ValuationProvider {
  Future<List<ValuationInput>> fetch({
    required String endpoint,
    required String indexCode,
    required String indexName,
    required String startDate,
    required String endDate,
    String? token,
  });
}

/// 约定接口：GET {endpoint}?indexCode=..&indexName=..&start=..&end=..
/// 返回 {"data":[{"date":"YYYY-MM-DD","pePbPct":0.3,"roe":0.12,"prosperity":60}]}。
class HttpJsonValuationProvider implements ValuationProvider {
  HttpJsonValuationProvider({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  @override
  Future<List<ValuationInput>> fetch({
    required String endpoint,
    required String indexCode,
    required String indexName,
    required String startDate,
    required String endDate,
    String? token,
  }) async {
    final base = endpoint.endsWith('?') ? endpoint.substring(0, endpoint.length - 1) : endpoint;
    final uri = Uri.parse('$base?indexCode=${Uri.encodeQueryComponent(indexCode)}'
        '&indexName=${Uri.encodeQueryComponent(indexName)}'
        '&start=${Uri.encodeQueryComponent(startDate)}'
        '&end=${Uri.encodeQueryComponent(endDate)}');
    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
    final resp = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 20));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('估值接口返回 HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    final list = decoded is Map ? (decoded['data'] as List? ?? const []) : (decoded as List? ?? const []);
    final out = <ValuationInput>[];
    final re = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    for (final item in list) {
      if (item is! Map) continue;
      final date = (item['date'] ?? '').toString().trim();
      if (!re.hasMatch(date) || date.compareTo(startDate) < 0 || date.compareTo(endDate) > 0) continue;
      double? d(String k) => (item[k] as num?)?.toDouble();
      final inp = ValuationInput(
        date: date,
        pePbPct: d('pePbPct'),
        roe: d('roe'),
        prosperity: d('prosperity'),
        lowRate: d('lowRate'),
      );
      if (inp.pePbPct == null && inp.roe == null && inp.prosperity == null && inp.lowRate == null) continue;
      out.add(inp);
    }
    return out;
  }
}

class ValuationSyncResult {
  const ValuationSyncResult({
    required this.indexName,
    required this.fetched,
    required this.written,
    required this.skippedManual,
    required this.ok,
    this.message,
  });
  final String indexName;
  final int fetched;
  final int written;
  final int skippedManual;
  final bool ok;
  final String? message;
}

class ValuationSyncService {
  ValuationSyncService(this.db, {ValuationProvider? provider})
      : provider = provider ?? HttpJsonValuationProvider();
  final AppDatabase db;
  final ValuationProvider provider;

  static const String endpointKey = 'valuation_api.endpoint';
  static const String tokenKey = 'valuation_api.token';

  Future<String?> readEndpoint() async {
    final rows = await (db.select(db.appMeta)..where((t) => t.key.equals(endpointKey))).get();
    return rows.isEmpty ? null : rows.first.value;
  }

  /// 已保存的访问令牌（页面用于回填「••••」掩码，明文不展示）。
  Future<String?> readToken() => _readMeta(tokenKey);

  Future<void> saveEndpoint(String endpoint, {String? token}) async {
    await db.into(db.appMeta).insertOnConflictUpdate(AppMetaCompanion.insert(key: endpointKey, value: endpoint.trim()));
    if (token != null) {
      await db.into(db.appMeta).insertOnConflictUpdate(AppMetaCompanion.insert(key: tokenKey, value: token.trim()));
    }
  }

  Future<String?> _readMeta(String key) async {
    final rows = await (db.select(db.appMeta)..where((t) => t.key.equals(key))).get();
    return rows.isEmpty ? null : rows.first.value;
  }

  /// 抓取指定指数区间估值。overwriteManual=false 时跳过手工/迁移来源（source != api）的已有记录。
  Future<ValuationSyncResult> syncIndex({
    required String indexCode,
    required String indexName,
    required String startDate,
    required String endDate,
    bool overwriteManual = false,
  }) async {
    final started = DateTime.now().toIso8601String();
    final endpoint = (await readEndpoint())?.trim() ?? '';
    if (endpoint.isEmpty) {
      return ValuationSyncResult(indexName: indexName, fetched: 0, written: 0, skippedManual: 0, ok: false, message: '未配置估值接口地址');
    }
    if (!(startDate.compareTo(endDate) <= 0) || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(startDate) || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(endDate)) {
      return ValuationSyncResult(indexName: indexName, fetched: 0, written: 0, skippedManual: 0, ok: false, message: '日期范围不合法');
    }
    final batchId = 'val_${DateTime.now().microsecondsSinceEpoch}';
    try {
      final token = await _readMeta(tokenKey);
      final inputs = await provider.fetch(
        endpoint: endpoint,
        indexCode: indexCode,
        indexName: indexName,
        startDate: startDate,
        endDate: endDate,
        token: token,
      );
      var written = 0, skipped = 0;
      await db.transaction(() async {
        for (final v in inputs) {
          final existing = await (db.select(db.factValuations)
                ..where((t) => t.indexName.equals(indexName) & t.date.equals(v.date)))
              .getSingleOrNull();
          if (existing != null && !overwriteManual && existing.source != 'api') {
            skipped++;
            continue;
          }
          final low = v.lowRate ?? computeUndervalueRatio(pePbPct: v.pePbPct, roe: v.roe, prosperity: v.prosperity);
          await db.into(db.factValuations).insertOnConflictUpdate(FactValuationsCompanion.insert(
                indexName: indexName,
                date: v.date,
                undervalueRatio: Value(low),
                pePbPct: Value(v.pePbPct),
                roe: Value(v.roe),
                prosperity: Value(v.prosperity),
                source: const Value('api'),
                batchId: Value(batchId),
              ));
          written++;
        }
      });
      await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
            kind: 'valuation',
            target: Value(indexName),
            startedAt: started,
            finishedAt: Value(DateTime.now().toIso8601String()),
            rows: Value(written),
            ok: const Value(true),
            message: Value('抓取 ${inputs.length} 条，写入 $written 条，跳过非接口记录 $skipped 条'),
          ));
      return ValuationSyncResult(indexName: indexName, fetched: inputs.length, written: written, skippedManual: skipped, ok: true);
    } catch (e) {
      final msg = redactErrorMessage(e);
      await db.into(db.syncLogs).insert(SyncLogsCompanion.insert(
            kind: 'valuation',
            target: Value(indexName),
            startedAt: started,
            finishedAt: Value(DateTime.now().toIso8601String()),
            ok: const Value(false),
            message: Value(msg),
          ));
      return ValuationSyncResult(indexName: indexName, fetched: 0, written: 0, skippedManual: 0, ok: false, message: msg);
    }
  }
}