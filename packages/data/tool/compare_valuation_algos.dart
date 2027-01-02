// 只读对比脚本（v1.1）：在同一数据库的**临时副本**上比较高估比例两套口径：
//   legacy  = 旧 Excel 三指标合成（lowRate ?? computeUndervalueRatio）
//   auto_v2 = 蛋卷 PE/PB 分位 + 股息率分位合成（resolveValuationLowRate）
//
// 用法：
//   dart run tool/compare_valuation_algos.dart --db <db_path> [--out <file.txt>]
//   （未给 --db 时读环境变量 GRID_TRADE_DB）
//
// 安全保护：原库绝不写入；先复制到系统临时目录再打开副本，结束后删除副本。
// 输出只含公开指数代码与统计值，不含持仓金额 / 股数 / 账号 / 姓名。
import 'dart:io';

import 'package:core_calc/core_calc.dart';
import 'package:data/data.dart';

Future<void> main(List<String> args) async {
  String? dbArg;
  String? outPath;
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a == '--db' && i + 1 < args.length) {
      dbArg = args[++i];
    } else if (a.startsWith('--db=')) {
      dbArg = a.substring('--db='.length);
    } else if (a == '--out' && i + 1 < args.length) {
      outPath = args[++i];
    } else if (a.startsWith('--out=')) {
      outPath = a.substring('--out='.length);
    }
  }
  final dbPath = (dbArg ?? Platform.environment['GRID_TRADE_DB'] ?? '').trim();
  if (dbPath.isEmpty) {
    stderr.writeln('用法：dart run tool/compare_valuation_algos.dart --db <db_path> [--out <file.txt>]');
    exitCode = 64;
    return;
  }
  final src = File(dbPath);
  if (!src.existsSync()) {
    stderr.writeln('数据库不存在：$dbPath');
    exitCode = 66;
    return;
  }
  final key = await readStoredDatabaseKey(dbPath);
  final tmpDir = Directory.systemTemp.createTempSync('grid_trade_valcompare_');
  AppDatabase? app;
  final buf = StringBuffer();
  try {
    final copyPath = '${tmpDir.path}${Platform.pathSeparator}copy.sqlite';
    src.copySync(copyPath);
    for (final suffix in const ['-wal', '-shm']) {
      final side = File('$dbPath$suffix');
      if (side.existsSync()) side.copySync('$copyPath$suffix');
    }
    app = openAppDatabase(DbOpenConfig(path: copyPath, key: key));

    // ---- 1) 估值序列对比（V 口径，直接从 fact_valuations 读） ----
    final vRows = await app.customSelect(
      'SELECT index_name, date, undervalue_ratio, pe_pb_pct, roe, prosperity, pe_pct, pb_pct, div_pct, source '
      'FROM fact_valuations ORDER BY index_name, date',
    ).get();
    final ctx = await loadValuationKeyContext(app);
    final idxRows = await app.select(app.dimIndices).get();
    final pbPrimaryByValName = <String, bool>{};
    for (final r in idxRows) {
      final vn = (r.valuationName ?? r.name ?? r.code).trim();
      pbPrimaryByValName[vn] = isPbPrimaryIndex(
        code: r.code.trim().toUpperCase(),
        name: (r.name ?? '').trim().isEmpty ? r.code : r.name!.trim(),
        pbFlag: ctx.djPbFlags[normalizeDanjuanIndexCode(r.code.trim().toUpperCase())],
        overrideCodes: ctx.pbPrimaryOverride,
      );
    }
    final legacySeries = <String, List<({String date, double? v})>>{};
    final autoSeries = <String, List<({String date, double? v})>>{};
    for (final row in vRows) {
      final name = (row.data['index_name'] as String? ?? '').trim();
      final date = (row.data['date'] as String? ?? '').trim();
      if (name.isEmpty || date.isEmpty) continue;
      double? d(Object? x) => x is num ? x.toDouble() : null;
      final low = d(row.data['undervalue_ratio']);
      final pePb = d(row.data['pe_pb_pct']);
      final roe = d(row.data['roe']);
      final pros = d(row.data['prosperity']);
      final pePct = d(row.data['pe_pct']);
      final pbPct = d(row.data['pb_pct']);
      final divPct = d(row.data['div_pct']);
      final pbPrimary = pbPrimaryByValName[name] ?? false;
      final legacyLow = resolveValuationLowRate(
        mode: CalcMode.v2,
        algo: ValuationAlgo.legacy,
        lowRate: low,
        pePbPct: pePb,
        roe: roe,
        prosperity: pros,
        pePct: pePct,
        pbPct: pbPct,
        divPct: divPct,
        pbPrimary: pbPrimary,
      );
      final autoLow = resolveValuationLowRate(
        mode: CalcMode.v2,
        algo: ValuationAlgo.autoV2,
        lowRate: low,
        pePbPct: pePb,
        roe: roe,
        prosperity: pros,
        pePct: pePct,
        pbPct: pbPct,
        divPct: divPct,
        pbPrimary: pbPrimary,
      );
      legacySeries.putIfAbsent(name, () => []).add((date: date, v: legacyLow));
      autoSeries.putIfAbsent(name, () => []).add((date: date, v: autoLow));
    }

    buf.writeln('== 低估比例 V 口径对比（每指数最近 250 条记录） ==');
    final names = (legacySeries.keys.toList()..sort());
    for (final name in names) {
      final lg = legacySeries[name]!;
      final au = autoSeries[name]!;
      final tailLg = lg.length > 250 ? lg.sublist(lg.length - 250) : lg;
      final tailAu = au.length > 250 ? au.sublist(au.length - 250) : au;
      final lv = _stats(tailLg.map((e) => e.v).whereType<double>().toList());
      final av = _stats(tailAu.map((e) => e.v).whereType<double>().toList());
      final lastL = _lastNonNull(lg);
      final lastA = _lastNonNull(au);
      buf.writeln('$name | legacy 最新 ${_f(lastL)} 均值 ${_f(lv.mean)} 中位 ${_f(lv.median)} | '
          'auto 最新 ${_f(lastA)} 均值 ${_f(av.mean)} 中位 ${_f(av.median)}');
    }

    // ---- 2) 阈值 U / 决策信号对比（副本上跑两次 L4–L6，原库不动） ----
    final params = await ParamSetService(app).loadDefault();
    final algoBefore = await ValuationAlgoSetting.read(app);
    final uLegacy = await _runAndDump(app, params, ValuationAlgo.legacy);
    final uAuto = await _runAndDump(app, params, ValuationAlgo.autoV2);
    // 恢复副本设置（副本随即删除，仅保持一致）
    await ValuationAlgoSetting.write(app, algoBefore);

    final uDiffs = <double>[];
    var uChanged = 0;
    final keys = uLegacy.keys.where((k) => uAuto.containsKey(k)).toList()..sort();
    for (final k in keys) {
      final a = uLegacy[k]!.u;
      final b = uAuto[k]!.u;
      if (a == null || b == null) continue;
      final diff = b - a;
      if (diff.abs() > 1e-9) uChanged++;
      uDiffs.add(diff);
    }
    final ud = _stats(uDiffs);
    buf.writeln();
    buf.writeln('== 阈值 U 差值（auto_v2 − legacy；最近一次重算覆盖的 标的-交易日 行） ==');
    buf.writeln('可比行 ${uDiffs.length}，变化行 $uChanged，'
        '差值均值 ${_f(ud.mean)} 中位 ${_f(ud.median)} '
        'P10 ${_f(ud.p10)} P90 ${_f(ud.p90)} 最小 ${_f(ud.min)} 最大 ${_f(ud.max)}');

    var rowCount = 0;
    var dirMismatch = 0;
    final mismatchCodes = <String, int>{};
    final allKeys = uLegacy.keys.where((k) => uAuto.containsKey(k)).toList()..sort();
    for (final k in allKeys) {
      final a = uLegacy[k]!;
      final b = uAuto[k]!;
      rowCount++;
      final dirA = _dir(a);
      final dirB = _dir(b);
      if (dirA != dirB) {
        dirMismatch++;
        mismatchCodes[a.code] = (mismatchCodes[a.code] ?? 0) + 1;
      }
    }
    buf.writeln();
    buf.writeln('== 决策方向对比（买量 / 卖量 的方向符号） ==');
    buf.writeln('可比 标的-交易日 $rowCount 行，方向不一致 $dirMismatch 行');
    if (mismatchCodes.isNotEmpty) {
      final list = mismatchCodes.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
      buf.writeln('方向不一致标的（代码: 天数，前 20）：${list.take(20).map((e) => '${e.key}:${e.value}').join('、')}');
    }

    final text = buf.toString();
    stdout.write(text);
    if (outPath != null && outPath.trim().isNotEmpty) {
      File(outPath.trim()).writeAsStringSync(text);
      stdout.writeln('已写入：$outPath');
    }
  } finally {
    try {
      await app?.close();
    } catch (_) {}
    try {
      tmpDir.deleteSync(recursive: true);
    } catch (_) {}
  }
}

class _LegacyRow {
  const _LegacyRow(this.code, this.u, this.buy, this.sell);
  final String code;
  final double? u;
  final double? buy;
  final double? sell;
}

int _dir(_LegacyRow r) {
  final b = r.buy ?? 0;
  final s = r.sell ?? 0;
  if (b > 0 && s <= 0) return 1;
  if (s > 0 && b <= 0) return -1;
  if (b == 0 && s == 0) return 0;
  return 2;
}

Future<Map<String, _LegacyRow>> _runAndDump(AppDatabase app, CalcParams params, ValuationAlgo algo) async {
  await ValuationAlgoSetting.write(app, algo);
  await TrackingService(app).invalidateCalc();
  final cal = await app.select(app.dimCalendar).get();
  final lastCal = cal.map((e) => e.date).fold<String?>(null, (a, b) => a == null || b.compareTo(a) > 0 ? b : a);
  await CalcPipeline(app, params: params).run(upTo: lastCal, full: true);
  final tRows = await app.customSelect(
    'SELECT code, date, undervalue_ratio FROM fact_threshold_daily',
  ).get();
  final dRows = await app.customSelect(
    'SELECT code, date, buy_order_qty, sell_order_qty FROM fact_decision_daily',
  ).get();
  final dMap = <String, ({double? buy, double? sell})>{};
  for (final r in dRows) {
    final c = r.data['code'] as String? ?? '';
    final d = r.data['date'] as String? ?? '';
    dMap['$c|$d'] = (
      buy: (r.data['buy_order_qty'] as num?)?.toDouble(),
      sell: (r.data['sell_order_qty'] as num?)?.toDouble(),
    );
  }
  final out = <String, _LegacyRow>{};
  for (final r in tRows) {
    final code = r.data['code'] as String? ?? '';
    final date = r.data['date'] as String? ?? '';
    final u = (r.data['undervalue_ratio'] as num?)?.toDouble();
    final dd = dMap['$code|$date'];
    out['$code|$date'] = _LegacyRow(code, u, dd?.buy, dd?.sell);
  }
  return out;
}

class _Stats {
  const _Stats(this.mean, this.median, this.p10, this.p90, this.min, this.max);
  final double? mean;
  final double? median;
  final double? p10;
  final double? p90;
  final double? min;
  final double? max;
}

double? _lastNonNull(List<({String date, double? v})> list) {
  for (var i = list.length - 1; i >= 0; i--) {
    final v = list[i].v;
    if (v != null) return v;
  }
  return null;
}

_Stats _stats(List<double> raw) {
  if (raw.isEmpty) return const _Stats(null, null, null, null, null, null);
  final xs = [...raw]..sort();
  double pct(double p) {
    if (xs.length == 1) return xs.first;
    final pos = (xs.length - 1) * p;
    final lo = pos.floor();
    final hi = pos.ceil();
    if (lo == hi) return xs[lo];
    return xs[lo] + (xs[hi] - xs[lo]) * (pos - lo);
  }

  final mean = xs.fold<double>(0, (a, b) => a + b) / xs.length;
  return _Stats(mean, pct(0.5), pct(0.1), pct(0.9), xs.first, xs.last);
}

String _f(double? v) => v == null ? '—' : v.toStringAsFixed(4);
