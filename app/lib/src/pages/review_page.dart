// 复盘看板（v0.2）：筛选 + 五个分析 Tab（持仓收益、价格与估值、售出与增量、投资效率、计算过程宽表）+ 统一导出。

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../trade_colors.dart';
import '../ui_settings.dart';
import '../widgets/empty_state.dart';
import '../widgets/line_chart.dart';
import '../widgets/top_toast.dart';
import '../ui_error.dart';
import '../widgets/loading/track_loading.dart';

/// 「计算过程」列的中文显示名（界面表头与导出共用）；未登记的列回退为原始字段名。
const Map<String, String> kProcessColumnLabels = {
  'close': '收盘价(前复权)',
  'ma7': 'MA7',
  'ma28': 'MA28',
  'ma84': 'MA84',
  'ma120': 'MA120',
  'ma250': 'MA250',
  'macdPct': 'MACD百分位',
  'pos2y': '近2年位置',
  'computedLowRate': '合成低估比例',
  'stopLossThreshold': '止损阈值',
  'takeProfitThreshold': '止盈阈值',
  'reduceThreshold': '减仓阈值',
  'adjustFlag': '需调整(1/0)',
  'incrementalReturn': '增量收益率',
  'annualizedReturn': '年化收益率',
  'latestReturnRate': '最新收益率',
};

String processColumnLabel(String column) => kProcessColumnLabels[column] ?? column;

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, required this.controller, this.onOpenPage});
  final AppController controller;
  final ValueChanged<int>? onOpenPage;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewRange {
  const _ReviewRange(this.days, this.label);
  final int days;
  final String label;
}

class _ReviewPageState extends State<ReviewPage> {
  /// Tab 名改成「用户会问的问题」，不出现「?」，避免导出时 sheet 名非法。
  static const _tabLabels = ['赚了多少', '贵不贵', '卖出赚了多少', '钱用得高效吗', '计算过程'];

  /// 每个 Tab 开头的一句「这页回答什么」。
  static const _tabIntro = [
    '这页回答：我现在赚了多少、成本多少、浮盈多少（全部标的时看整体曲线）。',
    '这页回答：现在贵不贵——收盘价与均线位置、以及对应的估值分位。',
    '这页回答：卖出这一部分贡献了多少收益，增量收益率是多少。',
    '这页回答：同样的钱用得高效吗——年化/增量收益率与资金占用。',
    '这页回答：上面的数字是怎么算出来的（逐日中间值，排错与对账用）。',
  ];

  static const _ranges = [
    _ReviewRange(60, '近 60 日'),
    _ReviewRange(120, '近 120 日'),
    _ReviewRange(250, '近 250 日'),
    _ReviewRange(0, '全部'),
  ];

  /// 下拉框里「全部标的 / 全部账户」这一项的值（其余选项的值都是非空字符串）。
  static const String _kAll = '';

  List<ReviewOption> _instruments = const [];
  List<ReviewOption> _accounts = const [];
  String? _code;
  /// 选中的账户（投资人 × 券商，值为 `ReviewQueries` 的账户 key）；null = 全部账户。
  String? _account;
  int _rangeDays = 250;
  int _tabIndex = 0;
  int _requestSeq = 0;
  int _lastRevision = -1;
  bool _loading = false;
  /// 原始异常（交给 `ErrorPanel` 翻译成人话，不再直出 `e.toString()`）。
  Object? _error;
  bool _exporting = false;

  /// 复盘页一次性引导（关掉后在 app_meta 记一笔，不再重复出现）。
  bool _introSeen = true;

  List<PositionReviewRow> _positions = const [];
  List<MarketReviewRow> _markets = const [];
  List<PositionSeriesPoint> _posSeries = const [];
  MarketSeriesData? _marketData;
  List<TradeMarkPoint> _tradeMarks = const [];
  List<SeriesPoint> _sellSeries = const [];
  List<SellIncrementRow> _sells = const [];
  List<EfficiencyRow> _efficiency = const [];
  List<ProcessRow> _process = const [];

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastRevision = c.revision;
    c.addListener(_onController);
    _loadIntro();
    _bootstrap();
  }

  Future<void> _loadIntro() async {
    try {
      final rows = await c.db.customSelect("SELECT value FROM app_meta WHERE key = 'review_intro_seen'").get();
      final seen = rows.isNotEmpty && (rows.first.data['value'] as String?) == '1';
      if (!mounted) return;
      setState(() => _introSeen = seen);
    } catch (_) {
      // 读不到就当没看过，引导多出现一次也无害。
    }
  }

  Future<void> _dismissIntro() async {
    setState(() => _introSeen = true);
    try {
      await c.db.customStatement(
        "INSERT INTO app_meta (key, value) VALUES ('review_intro_seen', '1') "
        "ON CONFLICT(key) DO UPDATE SET value = '1'",
      );
    } catch (_) {}
  }

  Widget _introBanner(TextTheme tt) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(V2Radius.md)),
        child: Row(
          children: [
            Icon(Icons.tips_and_updates_outlined, size: 16, color: cs.onSecondaryContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '第一次来？先选「标的 / 账户 / 区间」，下面 5 个 Tab 依次回答「赚了多少、贵不贵、卖出贡献、钱用得高效吗、怎么算的」。',
                style: tt.bodySmall?.copyWith(color: cs.onSecondaryContainer),
              ),
            ),
            IconButton(
              tooltip: '不再提示',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close, size: 16, color: cs.onSecondaryContainer),
              onPressed: _dismissIntro,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    c.removeListener(_onController);
    super.dispose();
  }

  void _onController() {
    if (!mounted) return;
    if (c.revision != _lastRevision && !c.busy) {
      _lastRevision = c.revision;
      _bootstrap(keepSelection: true);
    }
  }

  Future<void> _bootstrap({bool keepSelection = false}) async {
    try {
      final list = await c.review.reviewInstruments();
      // 账户列表不再随标的联动：账户 = 投资人 × 券商，切换标的时已选账户依然有效
      final acc = await c.review.accountsOf();
      if (!mounted) return;
      setState(() {
        _instruments = list;
        _accounts = acc;
        if (!keepSelection || (_code != null && !list.any((e) => e.value == _code))) {
          _code = null;
        }
        if (_account != null && !acc.any((e) => e.value == _account)) {
          _account = null;
        }
      });
      await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  String? _startDate(String? maxDate) {
    if (_rangeDays <= 0 || maxDate == null) return null;
    final d = DateTime.tryParse(maxDate);
    if (d == null) return null;
    final s = d.subtract(Duration(days: _rangeDays));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${s.year}-${two(s.month)}-${two(s.day)}';
  }

  Future<void> _reload() async {
    final seq = ++_requestSeq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final markets = await c.review.marketReview(code: _code);
      final latestDate = markets.isEmpty
          ? null
          : markets.map((e) => e.date).reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
      final start = _startDate(latestDate);
      final acc = await c.review.accountsOf();
      // 已选账户若不在列表里（例如账户名改过）就退回「全部账户」，避免下拉框断言失败
      final account = (_account != null && acc.any((e) => e.value == _account)) ? _account : null;
      final hasCode = _code != null && _code!.isNotEmpty;
      final results = await Future.wait<Object>([
        c.review.positionReview(code: _code, account: account, startDate: start, endDate: latestDate),
        c.review.sellIncrementReview(code: _code, account: account, startDate: start, endDate: latestDate),
        c.review.efficiencyReview(code: _code, account: account, endDate: latestDate),
        c.review.processRows(code: _code, startDate: start, endDate: latestDate, limit: 500),
        c.review.positionSeries(code: _code, account: account, startDate: start, endDate: latestDate),
        c.review.sellSeries(code: _code, account: account, startDate: start, endDate: latestDate),
        if (hasCode) c.review.marketSeriesFull(_code!, limit: _rangeDays <= 0 ? 1000 : _rangeDays, endDate: latestDate),
        if (hasCode) c.review.tradeMarks(_code!, startDate: start, endDate: latestDate),
      ]);
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _accounts = acc;
        _account = account;
        _markets = markets;
        _positions = results[0] as List<PositionReviewRow>;
        _sells = results[1] as List<SellIncrementRow>;
        _efficiency = results[2] as List<EfficiencyRow>;
        _process = results[3] as List<ProcessRow>;
        _posSeries = results[4] as List<PositionSeriesPoint>;
        _sellSeries = results[5] as List<SeriesPoint>;
        _marketData = hasCode && results.length > 6 ? results[6] as MarketSeriesData : null;
        _tradeMarks = hasCode && results.length > 7 ? results[7] as List<TradeMarkPoint> : const [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  String get _rangeLabel {
    final maxDate = _markets.isEmpty
        ? null
        : _markets.map((e) => e.date).reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    final start = _startDate(maxDate);
    if (start == null) return '全部';
    return '$start ~ ${maxDate ?? ''}';
  }

  /// 导出作用域说明：导出的就是「当前 Tab + 当前筛选」，避免用户误以为是全部数据（UX-07）。
  String get _exportScopeText {
    var code = '全部标的';
    for (final o in _instruments) {
      if (o.value == _code) {
        code = o.label;
        break;
      }
    }
    var account = '全部账户';
    for (final o in _accounts) {
      if (o.value == _account) {
        account = o.label;
        break;
      }
    }
    return '导出范围＝当前 Tab「${_tabLabels[_tabIndex]}」 · $code · $account · $_rangeLabel'
        '（与界面筛选一致；计算过程 Tab 最多 500 行）';
  }

  Future<void> _export(ExportFormat format) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final maxDate = _markets.isEmpty
          ? null
          : _markets.map((e) => e.date).reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
      final meta = ExportMeta(
        title: '复盘看板 · ${['持仓收益', '价格与估值', '售出与增量', '投资效率', '计算过程'][_tabIndex]}',
        exportedAt: DateTime.now().toIso8601String(),
        dataDate: maxDate,
        mode: 'v2',
        instrument: _code ?? '全部标的',
        range: _rangeLabel,
      );
      late ExportTable table;
      late String baseName;
      switch (_tabIndex) {
        case 0:
          baseName = '复盘_持仓收益';
          table = ExportTable(
            sheetName: '持仓收益',
            headers: ['代码', '名称', '账户', '日期', '持仓数量', '期初均价', '投入成本', '市值', '浮动盈亏', '盈亏率', '今日均价'],
            rows: [
              for (final r in _positions)
                [
                  r.code, r.name, r.account, r.date, r.holdingQty, r.openAvgCost, r.investCost, r.balance,
                  r.balance - r.investCost,
                  r.investCost == 0 ? null : (r.balance - r.investCost) / r.investCost,
                  r.todayAvgPrice,
                ],
            ],
          );
        case 1:
          baseName = '复盘_价格与估值';
          table = ExportTable(
            sheetName: '价格与估值',
            headers: ['代码', '名称', '日期', '收盘价', 'MA7', 'MA28', 'MA84', 'MA120', 'MA250', 'MACD百分位', '2年位置', 'K线形态', '关联指数', 'PE/PB百分位', 'ROE', '景气度', '低估比例', '估值来源'],
            rows: [
              for (final r in _markets)
                [
                  r.code, r.name, r.date, r.close, r.ma7, r.ma28, r.ma84, r.ma120, r.ma250, r.macdPct, r.pos2y,
                  r.klinePatterns.join('、'), r.indexName, r.pePbPct, r.roe, r.prosperity, r.lowRate, r.valuationSource,
                ],
            ],
          );
        case 2:
          baseName = '复盘_售出与增量';
          table = ExportTable(
            sheetName: '售出与增量',
            headers: ['代码', '名称', '区间售出收益', '区间售出成本', '投入成本', '市值', '增量收益率', '年化收益率'],
            rows: [
              for (final r in _sells)
                [r.code, r.name, r.sellProfit, r.sellCost, r.investCost, r.balance, r.incrementalReturn, r.annualizedReturn],
            ],
          );
        case 3:
          baseName = '复盘_投资效率';
          table = ExportTable(
            sheetName: '投资效率',
            headers: ['代码', '名称', '日期', '市值', '投入成本', '年化收益率', '增量收益率', '最新收益率', '84日平均可用投资金额', '28日平均持仓'],
            rows: [
              for (final r in _efficiency)
                [
                  r.code, r.name, r.date, r.balance, r.investCost, r.annualizedReturn, r.incrementalReturn,
                  r.latestReturnRate, r.avgAvailableAmount84, r.avgHoldQty28,
                ],
            ],
          );
        default:
          baseName = '复盘_计算过程';
          table = ExportTable(
            sheetName: '计算过程',
            headers: ['日期', '代码', '名称', ...ReviewQueries.processColumns.map(processColumnLabel)],
            rows: [
              for (final r in _process) [r.date, r.code, r.name, for (final col in ReviewQueries.processColumns) r.values[col]],
            ],
          );
      }
      final res = await c.exporter.export(format: format, baseName: baseName, meta: meta, table: table);
      if (!await ExportService.revealInExplorer(res.path)) {
        // 非 Windows 或资源管理器不可用时只提示路径。
      }
      if (!mounted) return;
      showTopToast(context, '已导出 ${res.rows} 行');
    } catch (e) {
      if (!mounted) return;
      showTopToast(context, '导出失败：${fmtError(e)}', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('复盘'),
          centerTitle: false,
          toolbarHeight: 56,
          titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        ),
        body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 240,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: '标的', border: OutlineInputBorder(), isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const Key('review-code-filter'),
                        value: _code ?? _kAll,
                        isExpanded: true,
                        isDense: true,
                        items: [
                          // 显式的「全部标的」项：选过某只标的后还能选回全部
                          const DropdownMenuItem<String>(value: _kAll, child: Text('全部标的')),
                          for (final o in _instruments) DropdownMenuItem<String>(value: o.value, child: Text(o.label, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) {
                          setState(() => _code = (v == null || v == _kAll) ? null : v);
                          _bootstrap(keepSelection: true);
                        },
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 230,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: '账户', border: OutlineInputBorder(), isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const Key('review-account-filter'),
                        value: _account ?? _kAll,
                        isExpanded: true,
                        isDense: true,
                        items: [
                          // 账户 = 投资人 × 券商（不含标的代码）；显式「全部账户」项用于返回全部
                          const DropdownMenuItem<String>(value: _kAll, child: Text('全部账户')),
                          for (final o in _accounts) DropdownMenuItem<String>(value: o.value, child: Text(o.label, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) {
                          setState(() => _account = (v == null || v == _kAll) ? null : v);
                          _reload();
                        },
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 140,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: '区间', border: OutlineInputBorder(), isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _rangeDays,
                        isExpanded: true,
                        isDense: true,
                        items: [for (final r in _ranges) DropdownMenuItem(value: r.days, child: Text(r.label))],
                        onChanged: (v) {
                          setState(() => _rangeDays = v ?? 250);
                          _reload();
                        },
                      ),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _reload,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('刷新'),
                ),
                Tooltip(
                  message: _exportScopeText,
                  child: OutlinedButton.icon(
                    onPressed: _exporting ? null : () => _export(ExportFormat.xlsx),
                    icon: const Icon(Icons.file_download_outlined, size: 18),
                    label: const Text('导出 XLSX'),
                  ),
                ),
                Tooltip(
                  message: _exportScopeText,
                  child: OutlinedButton.icon(
                    onPressed: _exporting ? null : () => _export(ExportFormat.csv),
                    icon: const Icon(Icons.table_view_outlined, size: 18),
                    label: const Text('导出 CSV'),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 16, 6),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 14, color: cs.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _exportScopeText,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          TabBar(
            onTap: (i) => setState(() => _tabIndex = i),
            tabs: const [
              Tab(text: '赚了多少'),
              Tab(text: '贵不贵'),
              Tab(text: '卖出赚了多少'),
              Tab(text: '钱用得高效吗'),
              Tab(text: '计算过程'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(_tabIntro[_tabIndex.clamp(0, _tabIntro.length - 1)], style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ),
          if (!_introSeen) _introBanner(tt),
          if (_loading) const TrackProgress(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: ErrorPanel(error: _error),
            ),
          Expanded(
            child: TabBarView(
              children: [
                _buildPositions(tt),
                _buildMarket(tt, cs),
                _buildSells(tt),
                _buildEfficiency(tt),
                _buildProcess(tt),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _empty(String text) => EmptyState(icon: Icons.inbox_outlined, title: text);

  Widget _tableWrap(BuildContext context, Widget child) => SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: child),
      );

  Widget _buildPositions(TextTheme tt) {
    if (_positions.isEmpty) return _empty('暂无持仓数据（请先在数据管理页同步行情并计算）');
    final totalBalance = _positions.fold<double>(0, (s, r) => s + r.balance);
    final totalCost = _positions.fold<double>(0, (s, r) => s + r.investCost);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_posSeries.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('持仓成本 / 市值 / 浮盈曲线', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  '左轴：市值 / 投入成本（元）；右轴：浮动盈亏（元）',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                LineChart(
                  labels: [for (final p in _posSeries) p.date],
                  series: [
                    ChartSeries('市值', [for (final p in _posSeries) p.balance], Theme.of(context).colorScheme.primary),
                    ChartSeries('投入成本', [for (final p in _posSeries) p.investCost], Theme.of(context).colorScheme.tertiary, dashed: true),
                    ChartSeries('浮动盈亏', [for (final p in _posSeries) p.profit],
                        context.trade.forValue(_posSeries.isEmpty ? null : _posSeries.last.profit),
                        axis: ChartAxis.right),
                  ],
                  height: 200,
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text(
            '合计市值 ${fmtMoney(totalBalance)} · 投入成本 ${fmtMoney(totalCost)} · 浮动盈亏 ${fmtMoney(totalBalance - totalCost)}',
            style: tt.titleSmall,
          ),
        ),
        Expanded(
          child: _tableWrap(
            context,
            DataTable(
              headingRowHeight: 38,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 40,
              columns: const [
                DataColumn(label: Text('代码')),
                DataColumn(label: Text('名称')),
                DataColumn(label: Text('账户')),
                DataColumn(label: Text('日期')),
                DataColumn(label: Text('持仓数量'), numeric: true),
                DataColumn(label: Text('期初均价'), numeric: true),
                DataColumn(label: Text('投入成本'), numeric: true),
                DataColumn(label: Text('市值'), numeric: true),
                DataColumn(label: Text('浮动盈亏'), numeric: true),
                DataColumn(label: Text('盈亏率'), numeric: true),
              ],
              rows: [
                for (final r in _positions)
                  DataRow(cells: [
                    DataCell(Text(r.code)),
                    DataCell(Text(r.name)),
                    DataCell(Text(r.account)),
                    DataCell(Text(r.date)),
                    DataCell(Text(fmtQty(r.holdingQty))),
                    DataCell(Text(fmtMoney(r.openAvgCost))),
                    DataCell(Text(fmtMoney(r.investCost))),
                    DataCell(Text(fmtMoney(r.balance))),
                    DataCell(Text(fmtMoney(r.balance - r.investCost))),
                    DataCell(Text(fmtPct(r.investCost == 0 ? null : (r.balance - r.investCost) / r.investCost))),
                  ]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 价格主图的点位标记：K 线形态（空心圆）+ 买卖点（涨跌色三角：红涨绿跌时红买绿卖），纵坐标取当日收盘价。
  List<ChartMarker> _priceMarkers(ColorScheme cs, TradeColors trade) {
    final data = _marketData;
    if (data == null) return const [];
    final labels = data.labels;
    final close = data.close;
    final out = <ChartMarker>[];
    for (var i = 0; i < data.patterns.length && i < labels.length; i++) {
      final pats = data.patterns[i];
      final v = i < close.length ? close[i] : null;
      if (pats.isEmpty || v == null) continue;
      out.add(ChartMarker(index: i, value: v, kind: ChartMarkKind.pattern, label: '形态：${pats.join('、')}', color: cs.tertiary));
    }
    if (_tradeMarks.isNotEmpty) {
      final indexByDate = <String, int>{for (var i = 0; i < labels.length; i++) labels[i]: i};
      for (final t in _tradeMarks) {
        final i = indexByDate[t.date];
        if (i == null) continue;
        final v = i < close.length ? close[i] : null;
        if (v == null) continue;
        final isBuy = t.side == 'buy';
        out.add(ChartMarker(
          index: i,
          value: v,
          kind: isBuy ? ChartMarkKind.buy : ChartMarkKind.sell,
          label: '${isBuy ? '买入' : '卖出'} ${fmtQty(t.qty)} 股 @ ${fmtPrice(t.price)}',
          color: isBuy ? trade.up : trade.down,
        ));
      }
    }
    return out;
  }

  /// 价格主图说明：最新形态提示 + 买卖点数量 + 图例与交互提示。
  String _priceHint() {
    final data = _marketData!;
    final lpi = data.latestPatternIndex;
    final pattern = lpi >= 0 ? '最新形态：${data.patterns[lpi].join('、')}（${data.labels[lpi]}）' : '区间内无 K 线形态';
    final marks = _tradeMarks.isEmpty ? '区间内无买卖点' : '买卖点 ${_tradeMarks.length} 个';
    return '$pattern · $marks · ▲ 买点 ▼ 卖点 ○ 形态 · 鼠标悬停/拖动查看每日数值';
  }

  Widget _buildMarket(TextTheme tt, ColorScheme cs) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_code == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('提示：选择单个标的可查看价格主图、买卖点标注与 K 线形态标记。', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ),
        if (_code != null && _marketData != null && _marketData!.labels.isNotEmpty) ...[
          Text('${_code!} 收盘价与均线', style: tt.titleSmall),
          const SizedBox(height: 4),
          Text(
            _priceHint(),
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          LineChart(
            labels: _marketData!.labels,
            series: [
              ChartSeries('收盘价（前复权）', _marketData!.close, cs.primary),
              ChartSeries('MA7', _marketData!.ma7, cs.tertiary),
              ChartSeries('MA28', _marketData!.ma28, cs.secondary),
              // v1.3：图表分类色不随主题语义变；暗底上取稍亮的中性紫（暗色下 #6A1B9A 对比不足），浅色保持原值。
              ChartSeries('MA84', _marketData!.ma84,
                  Theme.of(context).brightness == Brightness.dark ? const Color(0xFFC792EA) : V2Colors.chartSeries4,
                  dashed: true), // 中性分类色（不再是 error 红）
              ChartSeries('MA120', _marketData!.ma120, cs.outline, dashed: true),
              ChartSeries('MA250', _marketData!.ma250, cs.onSurfaceVariant, dashed: true),
            ],
            markers: _priceMarkers(cs, context.trade),
            height: 250,
          ),
          const SizedBox(height: 8),
          Text('单日振幅（%）', style: tt.titleSmall),
          const SizedBox(height: 4),
          LineChart(
            labels: _marketData!.labels,
            series: [ChartSeries('振幅', [for (final v in _marketData!.amplitude) v == null ? null : v * 100], cs.tertiary)],
            height: 120,
          ),
          const SizedBox(height: 12),
        ],
        if (_markets.isEmpty)
          Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('暂无指标数据')))
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 38,
              dataRowMinHeight: 34,
              dataRowMaxHeight: 44,
              columns: const [
                DataColumn(label: Text('代码')),
                DataColumn(label: Text('名称')),
                DataColumn(label: Text('日期')),
                DataColumn(label: Text('收盘价'), numeric: true),
                DataColumn(label: Text('MA7'), numeric: true),
                DataColumn(label: Text('MA28'), numeric: true),
                DataColumn(label: Text('MA84'), numeric: true),
                DataColumn(label: Text('MA120'), numeric: true),
                DataColumn(label: Text('MA250'), numeric: true),
                DataColumn(label: Text('MACD百分位'), numeric: true),
                DataColumn(label: Text('2年位置'), numeric: true),
                DataColumn(label: Text('K线形态')),
                DataColumn(label: Text('关联指数')),
                DataColumn(label: Text('PE/PB百分位'), numeric: true),
                DataColumn(label: Text('ROE'), numeric: true),
                DataColumn(label: Text('景气度'), numeric: true),
                DataColumn(label: Text('低估比例'), numeric: true),
              ],
              rows: [
                for (final r in _markets)
                  DataRow(cells: [
                    DataCell(Text(r.code)),
                    DataCell(Text(r.name)),
                    DataCell(Text(r.date)),
                    DataCell(Text(fmtNum(r.close, digits: 3))),
                    DataCell(Text(fmtNum(r.ma7, digits: 3))),
                    DataCell(Text(fmtNum(r.ma28, digits: 3))),
                    DataCell(Text(fmtNum(r.ma84, digits: 3))),
                    DataCell(Text(fmtNum(r.ma120, digits: 3))),
                    DataCell(Text(fmtNum(r.ma250, digits: 3))),
                    DataCell(Text(fmtPct(r.macdPct))),
                    DataCell(Text(fmtPct(r.pos2y))),
                    DataCell(
                      r.klinePatterns.isEmpty
                          ? const Text('—')
                          : Wrap(
                              spacing: 4,
                              children: [for (final p in r.klinePatterns) Chip(label: Text(p, style: Theme.of(context).textTheme.labelSmall), visualDensity: VisualDensity.compact, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap)],
                            ),
                    ),
                    DataCell(Text(r.indexName ?? '—')),
                    DataCell(Text(fmtPct(r.pePbPct))),
                    DataCell(Text(fmtPct(r.roe))),
                    DataCell(Text(fmtNum(r.prosperity, digits: 1))),
                    DataCell(Text(fmtPct(r.lowRate))),
                  ]),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSells(TextTheme tt) {
    if (_sells.isEmpty) return _empty('该区间暂无售出记录');
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_sellSeries.isNotEmpty) ...[
          Text('每日售出收益趋势', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          LineChart(
            labels: [for (final p in _sellSeries) p.date],
            series: [ChartSeries('售出收益', [for (final p in _sellSeries) p.value], Theme.of(context).colorScheme.primary)],
            height: 200,
          ),
          const SizedBox(height: 12),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
        headingRowHeight: 38,
        dataRowMinHeight: 34,
        dataRowMaxHeight: 40,
        columns: const [
          DataColumn(label: Text('代码')),
          DataColumn(label: Text('名称')),
          DataColumn(label: Text('区间售出收益'), numeric: true),
          DataColumn(label: Text('区间售出成本'), numeric: true),
          DataColumn(label: Text('投入成本'), numeric: true),
          DataColumn(label: Text('市值'), numeric: true),
          DataColumn(label: Text('增量收益率'), numeric: true),
          DataColumn(label: Text('年化收益率'), numeric: true),
        ],
        rows: [
          for (final r in _sells)
            DataRow(cells: [
              DataCell(Text(r.code)),
              DataCell(Text(r.name)),
              DataCell(Text(fmtMoney(r.sellProfit))),
              DataCell(Text(fmtMoney(r.sellCost))),
              DataCell(Text(fmtMoney(r.investCost))),
              DataCell(Text(fmtMoney(r.balance))),
              DataCell(Text(fmtPct(r.incrementalReturn))),
              DataCell(Text(fmtPct(r.annualizedReturn))),
            ]),
        ],
          ),
        ),
      ],
    );
  }

  Widget _buildEfficiency(TextTheme tt) {
    if (_efficiency.isEmpty) return _empty('暂无投资效率数据');
    return _tableWrap(
      context,
      DataTable(
        headingRowHeight: 38,
        dataRowMinHeight: 34,
        dataRowMaxHeight: 40,
        columns: const [
          DataColumn(label: Text('代码')),
          DataColumn(label: Text('名称')),
          DataColumn(label: Text('日期')),
          DataColumn(label: Text('市值'), numeric: true),
          DataColumn(label: Text('投入成本'), numeric: true),
          DataColumn(label: Text('年化收益率'), numeric: true),
          DataColumn(label: Text('增量收益率'), numeric: true),
          DataColumn(label: Text('最新收益率'), numeric: true),
          DataColumn(label: Text('84日均可用金额'), numeric: true),
          DataColumn(label: Text('28日均持仓'), numeric: true),
        ],
        rows: [
          for (final r in _efficiency)
            DataRow(cells: [
              DataCell(Text(r.code)),
              DataCell(Text(r.name)),
              DataCell(Text(r.date)),
              DataCell(Text(fmtMoney(r.balance))),
              DataCell(Text(fmtMoney(r.investCost))),
              DataCell(Text(fmtPct(r.annualizedReturn))),
              DataCell(Text(fmtPct(r.incrementalReturn))),
              DataCell(Text(fmtPct(r.latestReturnRate))),
              DataCell(Text(fmtMoney(r.avgAvailableAmount84))),
              DataCell(Text(fmtQty(r.avgHoldQty28))),
            ]),
        ],
      ),
    );
  }

  Widget _buildProcess(TextTheme tt) {
    if (_process.isEmpty) return _empty('该区间暂无计算过程数据');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text('最近 ${_process.length} 行（最多展示 500 行，完整结果请导出）；列名已中文化，鼠标悬停表头可看字段名', style: tt.bodySmall),
        ),
        Expanded(
          child: _tableWrap(
            context,
            DataTable(
              headingRowHeight: 38,
              dataRowMinHeight: 32,
              dataRowMaxHeight: 38,
              columns: [
                const DataColumn(label: Text('日期')),
                const DataColumn(label: Text('代码')),
                const DataColumn(label: Text('名称')),
                for (final col in ReviewQueries.processColumns)
                  DataColumn(
                    label: Tooltip(message: '字段：$col', child: Text(processColumnLabel(col))),
                    numeric: true,
                  ),
              ],
              rows: [
                for (final r in _process)
                  DataRow(cells: [
                    DataCell(Text(r.date)),
                    DataCell(Text(r.code)),
                    DataCell(Text(r.name)),
                    for (final col in ReviewQueries.processColumns) DataCell(Text(fmtNum(r.values[col]))),
                  ]),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
