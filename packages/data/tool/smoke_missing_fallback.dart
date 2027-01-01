// 校验：无「对应指数」映射的追踪标的在缺失估值/参考比例时仍能按 PBIX BLANK 语义算出
// 阈值 U、每涨/每跌与买卖委托量。
//
// 运行（packages/data 目录，建议在实数据冒烟库副本上执行）：
//   dart run tool/smoke_missing_fallback.dart <sqlite 路径>

import 'dart:io';

import 'package:data/data.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('用法：dart run tool/smoke_missing_fallback.dart <sqlite 路径>');
    exit(2);
  }
  final path = args.first;
  final db = openAppDatabase(DbOpenConfig(path: path));
  try {
    final sw = Stopwatch()..start();
    final r = await CalcPipeline(db).run(full: true);
    stdout.writeln('全量重算：$r');

    // 无 index_code / index_name 的品种 = 无对应指数映射
    final ins = await db.select(db.dimInstruments).get();
    final noMap = <String>{
      for (final x in ins)
        if ((x.indexCode == null || x.indexCode!.isEmpty) && (x.indexName == null || x.indexName!.isEmpty)) x.code,
    };
    final tracked = (await TrackingService(db).trackedCodes());
    final trackedNoMap = tracked.where(noMap.contains).toList();
    stdout.writeln('无对应指数映射的品种 ${noMap.length} 个；其中在追踪范围 ${trackedNoMap.length} 个：${trackedNoMap.join(', ')}');

    for (final code in trackedNoMap) {
      final decs = await (db.select(db.factDecisionDaily)..where((t) => t.code.equals(code))).get();
      int nNull<T>(List<T> rows, Object? Function(T) f) => rows.where((e) => f(e) == null).length;
      final last = decs.isEmpty ? null : decs.last;
      stdout.writeln('$code 决策 ${decs.length} 天：'
          'upStep空=${nNull(decs, (e) => e.upStep)} downStep空=${nNull(decs, (e) => e.downStep)} '
          'buyQty空=${nNull(decs, (e) => e.buyOrderQty)} sellQty空=${nNull(decs, (e) => e.sellOrderQty)}');
      if (last != null) {
        stdout.writeln('   最新 ${last.date}: upStep=${last.upStep} downStep=${last.downStep} '
            'buy=${last.buyOrderQty} sell=${last.sellOrderQty} invest=${last.investAmount}');
      }
    }

    // 全库追踪标的空值率概览（最新交易日）
    final latest = await db.customSelect('SELECT MAX(date) AS d FROM fact_decision_daily').getSingle();
    final d = latest.read<String>('d');
    final total = await db.customSelect("SELECT COUNT(*) AS c FROM fact_decision_daily WHERE date = '$d'").getSingle();
    final filled = await db.customSelect(
        "SELECT COUNT(*) AS c FROM fact_decision_daily WHERE date = '$d' AND up_step IS NOT NULL "
        'AND down_step IS NOT NULL AND buy_order_qty IS NOT NULL AND sell_order_qty IS NOT NULL').getSingle();
    stdout.writeln('最新交易日 $d：追踪标的 ${total.read<int>('c')} 只，四项齐全 ${filled.read<int>('c')} 只；耗时 ${sw.elapsedMilliseconds}ms');
  } finally {
    await db.close();
  }
}