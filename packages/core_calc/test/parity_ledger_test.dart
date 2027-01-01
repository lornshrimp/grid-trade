/// 账本 PBIX 全量对拍（需先用 tools/export_pbix_parity.py 导出到 `_analysis/parity/`）。
///
/// 环境变量 `PARITY_DIR` 可指定对拍目录；找不到目录时整组跳过（不阻塞日常 `dart test`）。
@Tags(['parity'])
library;

import 'dart:collection';
import 'dart:io';

import 'package:core_calc/src/ledger.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

import 'support/csv_reader.dart';

String? findParityDir() {
  final env = Platform.environment['PARITY_DIR'];
  final cwd = Directory.current.path;
  final cands = [
    if (env != null && env.isNotEmpty) env,
    '$cwd${Platform.pathSeparator}_analysis${Platform.pathSeparator}parity',
    '$cwd${Platform.pathSeparator}..${Platform.pathSeparator}..${Platform.pathSeparator}_analysis${Platform.pathSeparator}parity',
  ];
  for (final c in cands) {
    if (File('$c/px_position_log.csv').existsSync()) return c;
  }
  return null;
}

String _fmt(double? v) => v == null ? '<空>' : v.toStringAsFixed(6);

bool _close(double? a, double? e, [double rel = 1e-6, double abs = 1e-6]) {
  if (a == null && e == null) return true;
  if (a == null || e == null) return false;
  if (a.isNaN || e.isNaN) return false;
  final tol = rel * (e.abs() > 1 ? e.abs() : 1) + abs;
  return (a - e).abs() <= tol;
}

void main() {
  final dir = findParityDir();
  group('账本 PBIX 对拍', skip: dir == null ? '未找到对拍 CSV（设置 PARITY_DIR）' : null, () {
    late CsvTable tLog, tDaily, tTrades, tDim, tPrices;
    late Map<String, List<PricePoint>> pricesByInvestIdx;
    late Map<String, ({String code, String investIdx})> dimByAccount;
    late Map<String, List<TradeFlow>> tradesByAccount;
    late Map<String, List<List<String>>> logRowsByAccount;
    late List<String> logDates;
    late List<String> dailyDates;

    setUpAll(() {
      tLog = CsvTable.readFile('$dir/px_position_log.csv');
      tDaily = CsvTable.readFile('$dir/px_account_daily.csv');
      tTrades = CsvTable.readFile('$dir/px_trades.csv');
      tDim = CsvTable.readFile('$dir/dim_family_invest.csv');
      tPrices = CsvTable.readFile('$dir/px_prices.csv');

      pricesByInvestIdx = {};
      for (final r in tPrices.rows) {
        final idx = tPrices.get(r, '投资索引')!;
        final d = tPrices.get(r, '日期');
        final c = tPrices.numOrNull(r, '收盘价');
        if (d == null || c == null) continue;
        pricesByInvestIdx.putIfAbsent(idx, () => []).add(PricePoint(d, c));
      }

      dimByAccount = {};
      for (final r in tDim.rows) {
        final idx = tDim.get(r, '索引');
        if (idx == null) continue;
        dimByAccount[idx] = (
          code: tDim.get(r, '投资编码') ?? '',
          investIdx: tDim.get(r, '投资索引') ?? '',
        );
      }

      tradesByAccount = {};
      for (final r in tTrades.rows) {
        final acc = tTrades.get(r, '资产索引');
        final d = tTrades.get(r, '日期');
        if (acc == null || d == null) continue;
        tradesByAccount.putIfAbsent(acc, () => []).add(TradeFlow(
              date: d,
              accountId: acc,
              code: tTrades.get(r, '投资编码') ?? '',
              qty: tTrades.numOrNull(r, '交易数量(股)') ?? 0,
              amount: tTrades.numOrNull(r, '发生金额') ?? 0,
              remark: tTrades.get(r, '备注'),
            ));
      }

      logDates = SplayTreeSet<String>.of(
        tLog.rows.map((r) => tLog.get(r, '日期')!).where((d) => d.isNotEmpty),
      ).toList();
      dailyDates = SplayTreeSet<String>.of(
        tDaily.rows.map((r) => tDaily.get(r, '统计日期')!).where((d) => d.isNotEmpty),
      ).toList();

      logRowsByAccount = {};
      for (final r in tLog.rows) {
        final acc = tLog.get(r, '资产索引');
        if (acc == null) continue;
        logRowsByAccount.putIfAbsent(acc, () => []).add(r);
      }
    });

    test('结构：账户数 / 日历长度', () {
      expect(dimByAccount.length, 136);
      expect(logDates.length, 2536);
      expect(dailyDates.length, 2537);
      expect(logRowsByAccount.length, dimByAccount.length);
    });

    test('L2 持仓日志逐账户逐日对拍', () {
      final failures = <String>[];
      var compared = 0;
      for (final acc in dimByAccount.keys) {
        final info = dimByAccount[acc]!;
        final logs = LedgerEngine.computePositionLog(
          accountId: acc,
          code: info.code,
          trades: tradesByAccount[acc] ?? const [],
          dates: logDates,
          prices: PriceSeries(pricesByInvestIdx[info.investIdx] ?? const []),
          mode: CalcMode.compat,
        );
        final exp = logRowsByAccount[acc];
        if (exp == null) {
          failures.add('账户 $acc ${info.code}：PBIX 无日志行');
          continue;
        }
        // 对齐：若 PBIX 该账户日志不是从 logDates[0] 开始，则按日期切片
        var off = 0;
        if (exp.isNotEmpty) {
          final firstDate = tLog.get(exp.first, '日期');
          off = logDates.indexOf(firstDate!);
        }
        for (var i = 0; i < exp.length; i++) {
          final r = exp[i];
          final d = tLog.get(r, '日期')!;
          final a = logs[off + i];
          if (a.date != d) {
            failures.add('账户 $acc $d：日期错位（实际 ${a.date}）');
            break;
          }
          compared++;
          void chk(String field, double? actual, String csvCol) {
            final e = tLog.numOrNull(r, csvCol);
            // 对拍 CSV 的数值保留 4 位小数，且 PBIX 中间列有极小的浮点误差，故用相对 1e-7 / 绝对 1e-4
            if (!_close(actual, e, 1e-7, 1e-4)) {
              failures.add('账户 $acc(${info.code}) $d [$field] 实际=${_fmt(actual)} 期望=${_fmt(e)}');
            }
          }

          chk('持有数量', a.holdQty, '持有数量');
          chk('投入成本', a.investCost, '投入成本');
          chk('售出成本', a.sellCost, '售出成本');
          chk('售出收益', a.sellProfit, '售出收益');
          chk('余额', a.balance, '余额');
          chk('今日买入金额', a.todayBuyAmount, '今日买入金额');
          chk('今日买入数量', a.todayBuyQty, '今日买入数量');
          chk('今日售出数量', a.todaySellQty, '今日售出数量');
          chk('今日平均交易价格', a.todayAvgPrice, '今日平均交易价格');
          chk('本周期截至昨日总买入数量', a.cycleBuyQtyBefore, '本周期截至昨日总买入数量');
          chk('本周期截至昨日总买入金额', a.cycleBuyAmountBefore, '本周期截至昨日总买入金额');
          chk('本周期截至昨日总卖出数量', a.cycleSellQtyBefore, '本周期截至昨日总卖出数量');
          chk('截至昨日持有数量', a.heldBefore, '截至昨日持有数量');
          final expLf = tLog.get(r, '上一不持仓日期');
          if (a.lastFlatDate != expLf) {
            failures.add('账户 $acc(${info.code}) $d [上一不持仓日期] 实际=${a.lastFlatDate} 期望=$expLf');
          }
          final expRemark = tLog.get(r, '备注');
          if ((a.remark ?? '') != (expRemark ?? '')) {
            failures.add('账户 $acc(${info.code}) $d [备注] 实际=${a.remark} 期望=$expRemark');
          }
          if (failures.length > 60) break;
        }
        if (failures.length > 60) break;
      }
      // ignore: avoid_print
      print('L2 对拍单元格数: $compared, 失败: ${failures.length}');
      expect(failures, isEmpty, reason: failures.take(40).join('\n'));
    });

    test('L3 账户日分析逐账户逐日对拍', () {
      final failures = <String>[];
      var compared = 0;
      // 按账户分组日分析期望
      final dailyRowsByAccount = <String, List<List<String>>>{};
      for (final r in tDaily.rows) {
        final acc = tDaily.get(r, '资产负债索引');
        if (acc == null) continue;
        dailyRowsByAccount.putIfAbsent(acc, () => []).add(r);
      }
      for (final acc in dimByAccount.keys) {
        final info = dimByAccount[acc]!;
        final logs = LedgerEngine.computePositionLog(
          accountId: acc,
          code: info.code,
          trades: tradesByAccount[acc] ?? const [],
          dates: logDates,
          prices: PriceSeries(pricesByInvestIdx[info.investIdx] ?? const []),
          mode: CalcMode.compat,
        );
        final daily = LedgerEngine.computeAccountDaily(
          accountId: acc,
          code: info.code,
          logs: logs,
          dailyDates: dailyDates,
          mode: CalcMode.compat,
        );
        final exp = dailyRowsByAccount[acc];
        if (exp == null) {
          failures.add('账户 $acc ${info.code}：PBIX 无账户日行');
          continue;
        }
        for (var i = 0; i < exp.length; i++) {
          final r = exp[i];
          final d = tDaily.get(r, '统计日期')!;
          final a = daily[i];
          if (a.date != d) {
            failures.add('账户 $acc $d：日期错位（实际 ${a.date}）');
            break;
          }
          compared++;
          void chk(String field, double? actual, String csvCol) {
            final e = tDaily.numOrNull(r, csvCol);
            if (!_close(actual, e, 1e-5, 1e-4)) {
              failures.add('账户 $acc(${info.code}) $d [$field] 实际=${_fmt(actual)} 期望=${_fmt(e)}');
            }
          }

          chk('投入成本', a.investCost, '投入成本');
          chk('余额', a.balance, '余额');
          chk('收益', a.profit, '收益');
          chk('余额增量', a.balanceDelta, '余额增量');
          chk('投入成本增量', a.investCostDelta, '投入成本增量');
          chk('收益增量', a.profitDelta, '收益增量');
          chk('持有数量', a.holdQty, '持有数量');
          final expBd = tDaily.get(r, '业务日期');
          if ((a.businessDate ?? '') != (expBd ?? '')) {
            failures.add('账户 $acc(${info.code}) $d [业务日期] 实际=${a.businessDate} 期望=$expBd');
          }
          final expPrev = tDaily.get(r, '上一统计日期');
          if ((a.prevDate ?? '') != (expPrev ?? '')) {
            failures.add('账户 $acc(${info.code}) $d [上一统计日期] 实际=${a.prevDate} 期望=$expPrev');
          }
          if (failures.length > 60) break;
        }
        if (failures.length > 60) break;
      }
      // ignore: avoid_print
      print('L3 对拍单元格数: $compared, 失败: ${failures.length}');
      expect(failures, isEmpty, reason: failures.take(40).join('\n'));
    });
  });
}