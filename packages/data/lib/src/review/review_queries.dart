/// 复盘看板查询：持仓收益、价格与估值、售出与增量、投资效率、计算过程宽表。
library;

import 'dart:convert';

import 'package:drift/drift.dart';

import '../calc/ignored_codes.dart';
import '../calc/tracking_service.dart';
import '../database.dart';

class ReviewOption {
  const ReviewOption(this.value, this.label);
  final String value;
  final String label;
}

/// 复盘看板里的「账户」= 投资人 × 券商（不含标的代码）。
///
/// 账本内部（`dim_accounts`）按「持有人 × 渠道 × 品种」分主体存（每只标的各滚一本账），
/// 但界面上「一个投资人在一个券商处开的账户」就是一个账户：选项去掉品种代码，
/// 选中后按 持有人 + 渠道 过滤（该账户下的所有标的），与组合页「按账户」分布的口径一致。
class ReviewAccount {
  const ReviewAccount(this.holder, this.channel);
  final String holder;
  final String channel;

  String get label => reviewAccountLabel(holder, channel);
  String get key => reviewAccountKey(holder, channel);
}

String reviewAccountLabel(String holder, String channel) {
  final s = [holder, channel].where((e) => e.isNotEmpty).join(' · ');
  return s.isEmpty ? '未命名账户' : s;
}

/// 账户筛选值：JSON 编码的 `[holder, channel]`（原始字符串含任何分隔符都不会冲突）。
String reviewAccountKey(String holder, String channel) => jsonEncode([holder, channel]);

/// 解析 [reviewAccountKey]；空值或坏值返回 null（= 全部账户）。
({String holder, String channel})? parseReviewAccountKey(String? key) {
  if (key == null || key.isEmpty) return null;
  try {
    final v = jsonDecode(key);
    if (v is List && v.length == 2) return (holder: '${v[0]}', channel: '${v[1]}');
  } catch (_) {}
  return null;
}

class PositionReviewRow {
  const PositionReviewRow({
    required this.code,
    required this.name,
    required this.account,
    required this.date,
    required this.holdingQty,
    required this.openAvgCost,
    required this.investCost,
    required this.balance,
    required this.sellProfit,
    required this.todayAvgPrice,
  });
  final String code;
  final String name;
  final String account;
  final String date;
  final double holdingQty;
  final double openAvgCost;
  final double investCost;
  final double balance;
  final double sellProfit;
  final double todayAvgPrice;
}

class MarketReviewRow {
  const MarketReviewRow({
    required this.code,
    required this.name,
    required this.date,
    required this.close,
    required this.ma7,
    required this.ma28,
    required this.ma84,
    required this.ma120,
    required this.ma250,
    required this.macdPct,
    required this.pos2y,
    required this.klinePatterns,
    required this.indexName,
    required this.pePbPct,
    required this.roe,
    required this.prosperity,
    required this.lowRate,
    required this.valuationSource,
  });
  final String code;
  final String name;
  final String date;
  final double? close;
  final double? ma7;
  final double? ma28;
  final double? ma84;
  final double? ma120;
  final double? ma250;
  final double? macdPct;
  final double? pos2y;
  final List<String> klinePatterns;
  final String? indexName;
  final double? pePbPct;
  final double? roe;
  final double? prosperity;
  final double? lowRate;
  final String? valuationSource;
}

class SellIncrementRow {
  const SellIncrementRow({
    required this.code,
    required this.name,
    required this.sellProfit,
    required this.sellCost,
    required this.investCost,
    required this.balance,
    required this.incrementalReturn,
    required this.annualizedReturn,
  });
  final String code;
  final String name;
  final double sellProfit;
  final double sellCost;
  final double investCost;
  final double balance;
  final double? incrementalReturn;
  final double? annualizedReturn;
}

class EfficiencyRow {
  const EfficiencyRow({
    required this.code,
    required this.name,
    required this.date,
    required this.balance,
    required this.investCost,
    required this.annualizedReturn,
    required this.incrementalReturn,
    required this.latestReturnRate,
    required this.avgAvailableAmount84,
    required this.avgHoldQty28,
  });
  final String code;
  final String name;
  final String date;
  final double balance;
  final double investCost;
  final double? annualizedReturn;
  final double? incrementalReturn;
  final double? latestReturnRate;
  final double? avgAvailableAmount84;
  final double? avgHoldQty28;
}

class ProcessRow {
  const ProcessRow({required this.date, required this.code, required this.name, required this.values});
  final String date;
  final String code;
  final String name;
  final Map<String, double?> values;
}

class SeriesPoint {
  const SeriesPoint(this.date, this.value);
  final String date;
  final double? value;
}

class ReviewQueries {
  ReviewQueries(this.db);
  final AppDatabase db;

  static const List<String> processColumns = [
    'close',
    'ma7',
    'ma28',
    'ma84',
    'ma120',
    'ma250',
    'macdPct',
    'pos2y',
    'computedLowRate',
    'stopLossThreshold',
    'takeProfitThreshold',
    'reduceThreshold',
    'adjustFlag',
    'incrementalReturn',
    'annualizedReturn',
    'latestReturnRate',
  ];

  Future<List<ReviewOption>> reviewInstruments() async {
    final hidden = await hiddenCodes();
    final hiddenCond = hidden.isEmpty ? '' : 'AND i.code NOT IN (${List.filled(hidden.length, '?').join(', ')})';
    final rows = await db.customSelect(
      '''SELECT i.code AS code, COALESCE(i.name, i.code) AS name
         FROM dim_instruments i
         WHERE (i.code IN (SELECT code FROM tracked_instruments)
            OR i.code IN (SELECT a.code FROM dim_accounts a JOIN fact_position_daily p ON p.account_id = a.id WHERE p.holding_qty > 0)
            OR i.code IN (SELECT code FROM fact_decision_daily))
           $hiddenCond
         ORDER BY i.code''',
      variables: [for (final c in hidden) Variable<String>(c)],
    ).get();
    return [for (final r in rows) ReviewOption(r.read<String>('code'), '${r.read<String>('code')} ${r.read<String>('name')}')];
  }

  /// 账户选项（投资人 × 券商，不含标的代码）。[code] 给了就只列持有过该标的的账户；
  /// 不给（复盘页默认）列全部账户，切换标的时已选账户依然有效。
  ///
  /// 与其它复盘查询一样排除 [hiddenCodes]：名单里只有被忽略代码的账户（如只持有 940018 的
  /// 场外基金账户）不会出现在下拉里。
  Future<List<ReviewOption>> accountsOf([String? code]) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('a.code = ?');
      vars.add(Variable<String>(code));
    }
    await _addHiddenFilter(where, vars, 'a.code');
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.customSelect(
      '''SELECT DISTINCT a.holder AS holder, a.channel AS channel
         FROM dim_accounts a
         $w
         ORDER BY a.holder, a.channel''',
      variables: vars,
    ).get();
    return [
      for (final r in rows)
        ReviewOption(
          reviewAccountKey(r.read<String>('holder'), r.read<String>('channel')),
          reviewAccountLabel(r.read<String>('holder'), r.read<String>('channel')),
        ),
    ];
  }

  /// 复盘看板里应当隐藏的代码：列在「忽略的证券代码」里、且没有被手动添加进追踪（手动添加优先）。
  ///
  /// 忽略清单（数据管理 → 自动同步交易流水）本来就让该代码不取行情、不算指标与决策；
  /// 复盘看板与决策台保持同一口径 —— 被忽略的证券不出现在标的 / 账户下拉、持仓收益、售出与
  /// 效率、趋势、计算过程与价格估值里。账本（L2/L3）与组合页持仓照常保留，不改任何历史数据。
  Future<Set<String>> hiddenCodes() async {
    final ignored = await IgnoredCodesService(db).codes();
    if (ignored.isEmpty) return const {};
    final manual = await TrackingService(db).manualCodes();
    return ignored.difference(manual);
  }

  /// 把 [hiddenCodes] 拼成 `col NOT IN (?, ...)` 条件（没有可隐藏的代码时不加条件）。
  Future<void> _addHiddenFilter(List<String> where, List<Variable> vars, String col) async {
    final hidden = await hiddenCodes();
    if (hidden.isEmpty) return;
    where.add('$col NOT IN (${List.filled(hidden.length, '?').join(', ')})');
    vars.addAll([for (final c in hidden) Variable<String>(c)]);
  }

  /// 账户筛选：命中的是「同持有人 + 同渠道」在 `dim_accounts` 里的全部行（该账户下所有标的）。
  void _addAccountFilter(List<String> where, List<Variable> vars, String? account) {
    final acc = parseReviewAccountKey(account);
    if (acc == null) return;
    where.add('p.account_id IN (SELECT id FROM dim_accounts WHERE holder = ? AND channel = ?)');
    vars.add(Variable<String>(acc.holder));
    vars.add(Variable<String>(acc.channel));
  }

  Future<List<PositionReviewRow>> positionReview({
    String? code,
    String? account,
    String? startDate,
    String? endDate,
  }) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('a.code = ?');
      vars.add(Variable<String>(code));
    }
    _addAccountFilter(where, vars, account);
    await _addHiddenFilter(where, vars, 'a.code');
    if (endDate != null && endDate.isNotEmpty) {
      where.add('p.date <= ?');
      vars.add(Variable<String>(endDate));
    }
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final sql = '''
      SELECT a.code, COALESCE(i.name, a.code) AS name, p.account_id, p.date,
             p.holding_qty, p.open_avg_cost, p.invest_cost, p.balance, p.sell_profit, p.today_avg_price,
             COALESCE(a.holder, '') AS holder, COALESCE(a.channel, '') AS channel
      FROM fact_position_daily p
      JOIN dim_accounts a ON a.id = p.account_id
      LEFT JOIN dim_instruments i ON i.code = a.code
      JOIN (SELECT xa.code, p2.account_id, MAX(p2.date) AS md
            FROM fact_position_daily p2 JOIN dim_accounts xa ON xa.id = p2.account_id
            GROUP BY xa.code, p2.account_id) x
        ON x.code = a.code AND x.account_id = p.account_id AND x.md = p.date
      $w
      ORDER BY a.code, p.account_id
    ''';
    final rows = await db.customSelect(sql, variables: vars).get();
    return [
      for (final r in rows)
        PositionReviewRow(
          code: r.read<String>('code'),
          name: r.read<String>('name'),
          account: reviewAccountLabel(r.read<String>('holder'), r.read<String>('channel')),
          date: r.read<String>('date'),
          holdingQty: r.read<double?>('holding_qty') ?? 0,
          openAvgCost: r.read<double?>('open_avg_cost') ?? 0,
          investCost: r.read<double?>('invest_cost') ?? 0,
          balance: r.read<double?>('balance') ?? 0,
          sellProfit: r.read<double?>('sell_profit') ?? 0,
          todayAvgPrice: r.read<double?>('today_avg_price') ?? 0,
        ),
    ];
  }

  Future<List<MarketReviewRow>> marketReview({String? code, String? endDate}) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('d.code = ?');
      vars.add(Variable<String>(code));
    }
    if (endDate != null && endDate.isNotEmpty) {
      where.add('d.date <= ?');
      vars.add(Variable<String>(endDate));
    }
    await _addHiddenFilter(where, vars, 'd.code');
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.customSelect('''
      SELECT d.code, COALESCE(i.name, d.code) AS name, d.date, d.payload_json,
             i.index_name, i.index_code,
             v.pe_pb_pct, v.roe, v.prosperity, v.undervalue_ratio, v.source,
             j.name AS idx_name, j.valuation_name
      FROM fact_indicator_daily d
      LEFT JOIN dim_instruments i ON i.code = d.code
      LEFT JOIN dim_indices j ON j.code = i.index_code
      LEFT JOIN fact_valuations v
        ON v.index_name = j.valuation_name
       AND v.date = (SELECT MAX(v2.date) FROM fact_valuations v2
                     WHERE v2.index_name = j.valuation_name AND v2.date <= d.date)
      JOIN (SELECT code, MAX(date) AS md FROM fact_indicator_daily GROUP BY code) x
        ON x.code = d.code AND x.md = d.date
      $w
      ORDER BY d.code
    ''', variables: vars).get();
    return [
      for (final r in rows) _marketFromRow(r),
    ];
  }

  MarketReviewRow _marketFromRow(QueryRow r) {
    Map<String, dynamic> p = const {};
    try {
      final raw = r.readNullable<String>('payload_json');
      if (raw != null) p = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {}
    double? n(String k) => (p[k] as num?)?.toDouble();
    final patternsRaw = p['klinePatterns'];
    return MarketReviewRow(
      code: r.read<String>('code'),
      name: r.read<String>('name'),
      date: r.read<String>('date'),
      close: n('close'),
      ma7: n('ma7'),
      ma28: n('ma28'),
      ma84: n('ma84'),
      ma120: n('ma120'),
      ma250: n('ma250'),
      macdPct: n('macdPct'),
      pos2y: n('pos2y'),
      klinePatterns: patternsRaw is List ? [for (final x in patternsRaw) x.toString()] : const [],
      indexName: r.data['idx_name']?.toString() ?? r.data['index_name']?.toString(),
      pePbPct: r.data['pe_pb_pct'] as double?,
      roe: r.data['roe'] as double?,
      prosperity: r.data['prosperity'] as double?,
      lowRate: r.data['undervalue_ratio'] as double?,
      valuationSource: r.data['source']?.toString(),
    );
  }

  Future<List<SeriesPoint>> marketSeries(String code, {int limit = 250, String? endDate}) async {
    final end = endDate ?? '';
    final rows = await db.customSelect(
      '''SELECT date, payload_json FROM fact_indicator_daily
         WHERE code = ? AND (? = '' OR date <= ?)
         ORDER BY date DESC LIMIT ?''',
      variables: [Variable<String>(code), Variable<String>(end), Variable<String>(end), Variable<int>(limit)],
    ).get();
    final out = <SeriesPoint>[];
    for (final r in rows.reversed) {
      double? close;
      try {
        final p = jsonDecode(r.read<String>('payload_json')) as Map;
        close = (p['close'] as num?)?.toDouble();
      } catch (_) {}
      out.add(SeriesPoint(r.read<String>('date'), close));
    }
    return out;
  }

  Future<List<SellIncrementRow>> sellIncrementReview({
    String? code,
    String? account,
    String? startDate,
    String? endDate,
  }) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('a.code = ?');
      vars.add(Variable<String>(code));
    }
    _addAccountFilter(where, vars, account);
    await _addHiddenFilter(where, vars, 'a.code');
    if (startDate != null && startDate.isNotEmpty) {
      where.add('p.date >= ?');
      vars.add(Variable<String>(startDate));
    }
    if (endDate != null && endDate.isNotEmpty) {
      where.add('p.date <= ?');
      vars.add(Variable<String>(endDate));
    }
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.customSelect('''
      SELECT a.code, COALESCE(i.name, a.code) AS name,
             SUM(COALESCE(p.sell_profit, 0)) AS sell_profit,
             SUM(COALESCE(p.sell_cost, 0)) AS sell_cost,
             SUM(COALESCE(p.invest_cost, 0)) AS invest_cost,
             SUM(COALESCE(p.balance, 0)) AS balance
      FROM fact_position_daily p
      JOIN dim_accounts a ON a.id = p.account_id
      LEFT JOIN dim_instruments i ON i.code = a.code
      $w
      GROUP BY a.code
      ORDER BY a.code
    ''', variables: vars).get();
    final out = <SellIncrementRow>[];
    for (final r in rows) {
      final c = r.read<String>('code');
      final dec = await latestDecisionPayload(c, endDate: endDate);
      out.add(SellIncrementRow(
        code: c,
        name: r.read<String>('name'),
        sellProfit: r.read<double?>('sell_profit') ?? 0,
        sellCost: r.read<double?>('sell_cost') ?? 0,
        investCost: r.read<double?>('invest_cost') ?? 0,
        balance: r.read<double?>('balance') ?? 0,
        incrementalReturn: (dec['incrementalReturn'] as num?)?.toDouble(),
        annualizedReturn: (dec['annualizedReturn'] as num?)?.toDouble(),
      ));
    }
    return out;
  }

  Future<Map<String, dynamic>> latestDecisionPayload(String code, {String? endDate}) async {
    final end = endDate ?? '';
    final rows = await db.customSelect(
      '''SELECT payload_json FROM fact_decision_daily
         WHERE code = ? AND (? = '' OR date <= ?)
         ORDER BY date DESC LIMIT 1''',
      variables: [Variable<String>(code), Variable<String>(end), Variable<String>(end)],
    ).get();
    if (rows.isEmpty) return const {};
    try {
      return Map<String, dynamic>.from(jsonDecode(rows.first.read<String>('payload_json')) as Map);
    } catch (_) {
      return const {};
    }
  }

  Future<List<EfficiencyRow>> efficiencyReview({String? code, String? account, String? endDate}) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('a.code = ?');
      vars.add(Variable<String>(code));
    }
    _addAccountFilter(where, vars, account);
    await _addHiddenFilter(where, vars, 'a.code');
    if (endDate != null && endDate.isNotEmpty) {
      where.add('p.date <= ?');
      vars.add(Variable<String>(endDate));
    }
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.customSelect('''
      SELECT a.code, COALESCE(i.name, a.code) AS name, MAX(p.date) AS date,
             SUM(COALESCE(p.invest_cost, 0)) AS invest_cost,
             SUM(COALESCE(p.balance, 0)) AS balance
      FROM fact_position_daily p
      JOIN dim_accounts a ON a.id = p.account_id
      LEFT JOIN dim_instruments i ON i.code = a.code
      JOIN (SELECT xa.code, p2.account_id, MAX(p2.date) AS md
            FROM fact_position_daily p2 JOIN dim_accounts xa ON xa.id = p2.account_id
            GROUP BY xa.code, p2.account_id) x
        ON x.code = a.code AND x.account_id = p.account_id AND x.md = p.date
      $w
      GROUP BY a.code
      ORDER BY a.code
    ''', variables: vars).get();
    final out = <EfficiencyRow>[];
    for (final r in rows) {
      final c = r.read<String>('code');
      final dec = await latestDecisionPayload(c, endDate: endDate);
      out.add(EfficiencyRow(
        code: c,
        name: r.read<String>('name'),
        date: r.read<String>('date'),
        investCost: r.read<double?>('invest_cost') ?? 0,
        balance: r.read<double?>('balance') ?? 0,
        annualizedReturn: (dec['annualizedReturn'] as num?)?.toDouble(),
        incrementalReturn: (dec['incrementalReturn'] as num?)?.toDouble(),
        latestReturnRate: (dec['latestReturnRate'] as num?)?.toDouble(),
        avgAvailableAmount84: (dec['avgAvailableAmount84'] as num?)?.toDouble(),
        avgHoldQty28: (dec['avgHoldQty28'] as num?)?.toDouble(),
      ));
    }
    return out;
  }

  /// 计算过程宽表（按品种的逐日中间值，没有账户维度）。
  Future<List<ProcessRow>> processRows({
    String? code,
    String? startDate,
    String? endDate,
    int limit = 500,
  }) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('d.code = ?');
      vars.add(Variable<String>(code));
    }
    if (startDate != null && startDate.isNotEmpty) {
      where.add('d.date >= ?');
      vars.add(Variable<String>(startDate));
    }
    if (endDate != null && endDate.isNotEmpty) {
      where.add('d.date <= ?');
      vars.add(Variable<String>(endDate));
    }
    await _addHiddenFilter(where, vars, 'd.code');
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    // 先取日期范围：区间起点按交易日（fact_indicator_daily）过滤，再拼宽表。
    final rows = await db.customSelect('''
      SELECT d.date, d.code, COALESCE(i.name, d.code) AS name,
             d.payload_json AS ind_json,
             t.payload_json AS th_json,
             c.payload_json AS dec_json
      FROM fact_indicator_daily d
      LEFT JOIN dim_instruments i ON i.code = d.code
      LEFT JOIN fact_threshold_daily t ON t.code = d.code AND t.date = d.date
      LEFT JOIN fact_decision_daily c ON c.code = d.code AND c.date = d.date
      $w
      ORDER BY d.date DESC, d.code
      LIMIT ?${vars.length + 1}
    ''', variables: [...vars, Variable<int>(limit)]).get();
    Map<String, dynamic> parse(String? raw) {
      if (raw == null) return const {};
      try {
        return Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {
        return const {};
      }
    }

    return [
      for (final r in rows)
        () {
          final p = {
            ...parse(r.readNullable<String>('ind_json')),
            ...parse(r.readNullable<String>('th_json')),
            ...parse(r.readNullable<String>('dec_json')),
          };
          return ProcessRow(
            date: r.read<String>('date'),
            code: r.read<String>('code'),
            name: r.read<String>('name'),
            values: {for (final col in processColumns) col: (p[col] as num?)?.toDouble()},
          );
        }(),
    ];
  }
}


class PositionSeriesPoint {
  const PositionSeriesPoint({required this.date, required this.balance, required this.investCost, required this.profit});
  final String date;
  final double balance;
  final double investCost;
  final double profit;
}

class MarketSeriesData {
  const MarketSeriesData({
    required this.labels,
    required this.close,
    required this.ma7,
    required this.ma28,
    required this.ma84,
    required this.ma120,
    required this.ma250,
    required this.amplitude,
    this.patterns = const [],
  });
  final List<String> labels;
  final List<double?> close;
  final List<double?> ma7;
  final List<double?> ma28;
  final List<double?> ma84;
  final List<double?> ma120;
  final List<double?> ma250;
  final List<double?> amplitude;

  /// 与 [labels] 等长的 K 线形态名列表；无形态为空列表。
  final List<List<String>> patterns;

  /// 最新一个“有形态”的交易日在 [labels] 中的下标；无形态返回 -1。
  int get latestPatternIndex {
    for (var i = patterns.length - 1; i >= 0; i--) {
      if (patterns[i].isNotEmpty) return i;
    }
    return -1;
  }
}

/// 价格主图上的买卖点标注（来自交易流水）。
class TradeMarkPoint {
  const TradeMarkPoint({
    required this.date,
    required this.code,
    required this.side,
    required this.price,
    required this.qty,
  });

  final String date;
  final String code;

  /// buy / sell
  final String side;

  /// 实际成交价（未复权口径，仅用于提示，不作为图中纵坐标）。
  final double price;
  final double qty;
}

extension ReviewSeriesQueries on ReviewQueries {
  /// 持仓成本/市值/收益按日序列（用于持仓收益 Tab 曲线）。
  Future<List<PositionSeriesPoint>> positionSeries({
    String? code,
    String? account,
    String? startDate,
    String? endDate,
  }) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('a.code = ?');
      vars.add(Variable<String>(code));
    }
    _addAccountFilter(where, vars, account);
    await _addHiddenFilter(where, vars, 'a.code');
    if (startDate != null && startDate.isNotEmpty) {
      where.add('p.date >= ?');
      vars.add(Variable<String>(startDate));
    }
    if (endDate != null && endDate.isNotEmpty) {
      where.add('p.date <= ?');
      vars.add(Variable<String>(endDate));
    }
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.customSelect('''
      SELECT p.date, SUM(COALESCE(p.balance, 0)) AS balance,
             SUM(COALESCE(p.invest_cost, 0)) AS invest_cost
      FROM fact_position_daily p
      JOIN dim_accounts a ON a.id = p.account_id
      $w
      GROUP BY p.date ORDER BY p.date
    ''', variables: vars).get();
    return [
      for (final r in rows)
        () {
          final bal = r.read<double?>('balance') ?? 0;
          final cost = r.read<double?>('invest_cost') ?? 0;
          return PositionSeriesPoint(date: r.read<String>('date'), balance: bal, investCost: cost, profit: bal - cost);
        }(),
    ];
  }

  /// 价格 + 均线 + 单日振幅序列（用于价格与估值 Tab 主图）。
  Future<MarketSeriesData> marketSeriesFull(String code, {int limit = 250, String? endDate}) async {
    final end = endDate ?? '';
    final rows = await db.customSelect(
      '''SELECT date, payload_json FROM fact_indicator_daily
         WHERE code = ? AND (? = '' OR date <= ?)
         ORDER BY date DESC LIMIT ?''',
      variables: [Variable<String>(code), Variable<String>(end), Variable<String>(end), Variable<int>(limit)],
    ).get();
    final labels = <String>[];
    final close = <double?>[], ma7 = <double?>[], ma28 = <double?>[], ma84 = <double?>[], ma120 = <double?>[], ma250 = <double?>[], amp = <double?>[];
    final patterns = <List<String>>[];
    for (final r in rows.reversed) {
      Map<String, dynamic> p = const {};
      try {
        p = Map<String, dynamic>.from(jsonDecode(r.read<String>('payload_json')) as Map);
      } catch (_) {}
      double? n(String k) => (p[k] as num?)?.toDouble();
      labels.add(r.read<String>('date'));
      close.add(n('close'));
      ma7.add(n('ma7'));
      ma28.add(n('ma28'));
      ma84.add(n('ma84'));
      ma120.add(n('ma120'));
      ma250.add(n('ma250'));
      amp.add(n('vol1d'));
      final raw = p['klinePatterns'];
      patterns.add(raw is List ? [for (final x in raw) x.toString()] : const []);
    }
    return MarketSeriesData(
      labels: labels,
      close: close,
      ma7: ma7,
      ma28: ma28,
      ma84: ma84,
      ma120: ma120,
      ma250: ma250,
      amplitude: amp,
      patterns: patterns,
    );
  }

  /// 区间内某标的的买卖点（交易流水 buy/sell），用于价格主图标注。
  Future<List<TradeMarkPoint>> tradeMarks(String code, {String? startDate, String? endDate}) async {
    final where = <String>['code = ?', "trade_class IN ('buy', 'sell')"];
    final vars = <Variable>[Variable<String>(code)];
    if (startDate != null && startDate.isNotEmpty) {
      where.add('date >= ?');
      vars.add(Variable<String>(startDate));
    }
    if (endDate != null && endDate.isNotEmpty) {
      where.add('date <= ?');
      vars.add(Variable<String>(endDate));
    }
    final rows = await db.customSelect('''
      SELECT date, code, trade_class, COALESCE(price, 0) AS price, COALESCE(qty, 0) AS qty
      FROM fact_trades
      WHERE ${where.join(' AND ')}
      ORDER BY date
    ''', variables: vars).get();
    return [
      for (final r in rows)
        TradeMarkPoint(
          date: r.read<String>('date'),
          code: r.read<String>('code'),
          side: r.read<String>('trade_class'),
          price: r.read<double?>('price') ?? 0,
          qty: r.read<double?>('qty') ?? 0,
        ),
    ];
  }

  /// 区间每日售出收益趋势。
  Future<List<SeriesPoint>> sellSeries({String? code, String? account, String? startDate, String? endDate}) async {
    final where = <String>[];
    final vars = <Variable>[];
    if (code != null && code.isNotEmpty) {
      where.add('a.code = ?');
      vars.add(Variable<String>(code));
    }
    _addAccountFilter(where, vars, account);
    await _addHiddenFilter(where, vars, 'a.code');
    if (startDate != null && startDate.isNotEmpty) {
      where.add('p.date >= ?');
      vars.add(Variable<String>(startDate));
    }
    if (endDate != null && endDate.isNotEmpty) {
      where.add('p.date <= ?');
      vars.add(Variable<String>(endDate));
    }
    final w = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.customSelect('''
      SELECT p.date, SUM(COALESCE(p.sell_profit, 0)) AS sell_profit
      FROM fact_position_daily p
      JOIN dim_accounts a ON a.id = p.account_id
      $w
      GROUP BY p.date ORDER BY p.date
    ''', variables: vars).get();
    return [for (final r in rows) SeriesPoint(r.read<String>('date'), r.read<double?>('sell_profit'))];
  }
}
