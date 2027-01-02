// 投资组合看板（v1.0 体验收口）：默认首页，回答「我现在有什么、赚了多少、今天变了什么、下一步看什么」。
//
// 结构（design.md §4–§6）：
//   顶部条 → 一句结论（PortfolioHeadline）+ 4 主数字 + 更多指标 ▾ → 下一步（NextActionTile）
//   → 粘性子导航（体检 / 分布 / 走势 / 今日 / 明细）→ 各段 SectionHeader（GlobalKey 可定位）
// 页面只读，不改任何表；数据全部来自 PortfolioQueries（代码维度跨账户聚合）。

import 'dart:async';
import 'dart:ui' as ui;

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../widgets/cash_dialog.dart';
import '../widgets/top_toast.dart';
import '../nav.dart';
import '../theme/tokens.dart';
import '../trade_colors.dart';
import '../ui_settings.dart';
import '../widgets/taxonomy_dialog.dart';
import '../widgets/allocation_donut.dart';
import '../widgets/freshness_bar.dart';
import '../widgets/holding_detail_drawer.dart';
import '../widgets/index_link_batch_dialog.dart';
import '../widgets/index_link_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/line_chart.dart';
import '../widgets/stat_pill.dart';
import '../widgets/portfolio_headline.dart';
import '../widgets/section_header.dart';
import '../widgets/sync_menu_button.dart';
import '../ui_error.dart';
import '../widgets/loading/track_loading.dart';

/// 盈亏区间预设（chip 作预设，与类型 / 是否绑指数 / 是否持有中可叠加）。
enum _PnlPreset {
  all('全部'),
  loss('浮亏'),
  deepLoss('深亏 >20%'),
  profit('盈利');

  const _PnlPreset(this.label);
  final String label;

  bool match(HoldingRow h) => switch (this) {
        _PnlPreset.all => true,
        _PnlPreset.loss => (h.pnlRate ?? 0) < 0,
        _PnlPreset.deepLoss => (h.pnlRate ?? 0) < -0.20,
        _PnlPreset.profit => (h.pnlRate ?? 0) > 0,
      };
}

/// 组合筛选（值对象）：类型 × 盈亏区间 × 是否绑指数 × 是否持有中。
class _HoldingFilter {
  const _HoldingFilter({
    this.pnl = _PnlPreset.all,
    this.type = '',
    this.tag = '',
    this.unlinkedOnly = false,
    this.heldOnly = true,
  });

  final _PnlPreset pnl;
  final String type; // '' = 全部类型；否则为 HoldingRow.typeLabel

  /// v0.9.2 任务 2.4：'' = 全部赛道；否则为 tagId 或 [kUnclassifiedTagId]（未分类）。
  final String tag;
  final bool unlinkedOnly;
  final bool heldOnly;

  _HoldingFilter copyWith({_PnlPreset? pnl, String? type, String? tag, bool? unlinkedOnly, bool? heldOnly}) =>
      _HoldingFilter(
        pnl: pnl ?? this.pnl,
        type: type ?? this.type,
        tag: tag ?? this.tag,
        unlinkedOnly: unlinkedOnly ?? this.unlinkedOnly,
        heldOnly: heldOnly ?? this.heldOnly,
      );

  bool match(HoldingRow h) {
    if (!pnl.match(h)) return false;
    if (type.isNotEmpty && h.typeLabel != type) return false;
    if (tag.isNotEmpty) {
      if (tag == kUnclassifiedTagId) {
        if (h.tagId != null) return false;
      } else if (h.tagId != tag) {
        return false;
      }
    }
    if (unlinkedOnly && h.indexName.trim().isNotEmpty) return false;
    if (heldOnly && h.qty <= 0) return false;
    return true;
  }
}

/// 持仓表一列的定义。
class _Col {
  const _Col(this.id, this.label, {this.numeric = false, this.hideable = false, this.sortable = false});
  final String id;
  final String label;
  final bool numeric;
  final bool hideable;
  final bool sortable;
}

const List<_Col> _kCols = [
  _Col('code', '代码'),
  _Col('name', '名称'),
  _Col('type', '类型', hideable: true),
  _Col('tag', '赛道', hideable: true),
  _Col('qty', '数量', numeric: true, sortable: true),
  _Col('avgCost', '成本价', numeric: true, hideable: true),
  _Col('price', '现价', numeric: true, hideable: true),
  _Col('marketValue', '市值', numeric: true, sortable: true),
  _Col('weight', '权重', numeric: true, sortable: true),
  _Col('pnl', '浮动盈亏', numeric: true, sortable: true),
  _Col('pnlRate', '收益率', numeric: true, sortable: true),
  _Col('today', '今日', numeric: true, sortable: true),
  _Col('accounts', '账号数', numeric: true, hideable: true),
  _Col('lastTrade', '最近成交', hideable: true),
];

/// 可隐藏的列（至少这些；核心列始终显示）。
/// v0.9.2 任务 2.4：新增 `tag`（赛道）列——仅配置了标签（hasTaxonomy）时出现在列菜单并默认可见；
/// 隐藏状态与其它可隐藏列一样持久化在 `ui.holdings_columns`。
const List<String> kHideableHoldingColumns = ['type', 'tag', 'avgCost', 'price', 'accounts', 'lastTrade'];

/// 粘性子导航的段落顺序与标签。
const List<(String, String)> _kSections = [
  ('health', '体检'),
  ('allocation', '分布'),
  ('history', '走势'),
  ('changes', '今日'),
  ('holdings', '明细'),
];

const double _kSubNavHeight = 48;
const double _kCurrentThreshold = 150;
const int kHoldingsPageSize = 200;

class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key, required this.controller, this.onOpenPage});

  final AppController controller;
  final ValueChanged<int>? onOpenPage;

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> {
  static const _ranges = <int>[60, 120, 250, 0];
  static const _rangeLabels = <String>['近 60 日', '近 120 日', '近 250 日', '全部'];

  PortfolioView? _view;
  List<AccountSlice> _accounts = const [];
  /// 原始异常（交给 `ErrorPanel` 翻译成人话，不再直出 `e.toString()`）。
  Object? _error;
  int _lastRevision = -1;
  bool _lastBusy = false;
  int _rangeDays = 250;
  _HoldingFilter _filter = const _HoldingFilter();
  String _sortKey = 'marketValue';
  bool _sortAscending = false;
  Set<String> _hiddenColumns = <String>{};
  bool _showAll = false;
  bool _showMoreKpi = false;
  bool _showRestSlices = false;
  String _keyword = '';
  String _currentSection = 'health';
  String? _flashCode;
  Timer? _flashTimer;

  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _keys = {for (final s in _kSections) s.$1: GlobalKey()};
  UiSettings? _settings;

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastRevision = c.revision;
    _lastBusy = c.busy;
    c.addListener(_onController);
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = context.uiSettingsOrNull;
    if (s != _settings) {
      _settings?.removeListener(_onUiSettings);
      _settings = s;
      s?.addListener(_onUiSettings);
      if (s != null) _hiddenColumns = {...s.hiddenHoldingColumns};
    }
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _settings?.removeListener(_onUiSettings);
    c.removeListener(_onController);
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onUiSettings() {
    final s = _settings;
    if (s == null || !mounted) return;
    setState(() => _hiddenColumns = {...s.hiddenHoldingColumns});
  }

  void _onController() {
    final busy = c.busy;
    final revChanged = c.revision != _lastRevision;
    if (!revChanged && busy == _lastBusy) return;
    _lastRevision = c.revision;
    _lastBusy = busy;
    if (mounted) setState(() {});
    if (revChanged) _load();
  }

  Future<void> _load() async {
    try {
      final map = await Future.wait([
        c.portfolio.load(),
        c.portfolio.accountAllocation(),
      ]);
      final view = map[0] as PortfolioView;
      final accounts = map[1] as List<AccountSlice>;
      if (!mounted) return;
      setState(() {
        _view = view;
        _accounts = accounts;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
      });
    }
  }

  void _go(int page) => widget.onOpenPage?.call(page);

  // ────────── 子导航与滚动 ──────────

  void _onScroll() {
    if (!mounted || !_scroll.hasClients) return;
    var current = _kSections.first.$1;
    for (final s in _kSections) {
      final ctx = _keys[s.$1]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      if (box.localToGlobal(Offset.zero).dy <= _kCurrentThreshold) current = s.$1;
    }
    if (current != _currentSection) setState(() => _currentSection = current);
  }

  Future<void> _jumpTo(String id) async {
    final ctx = _keys[id]?.currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(ctx, alignment: 0.0, duration: Duration.zero);
    if (!mounted || !_scroll.hasClients) return;
    final target = (_scroll.offset - _kSubNavHeight - 8).clamp(0.0, _scroll.position.maxScrollExtent);
    await _scroll.animateTo(target, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    if (mounted) setState(() => _currentSection = id);
  }

  /// 指数关联目标：有未绑定持仓 → 批量补齐弹窗；否则回落到单条维护弹窗。
  void _openIndexLink() {
    if (c.busy) return;
    final hasUnlinked = _view?.holdings.any((h) => h.indexName.trim().isEmpty) ?? false;
    showDialog<void>(
      context: context,
      builder: (_) => hasUnlinked
          ? IndexLinkBatchDialog(controller: c)
          : IndexLinkDialog(controller: c),
    );
  }

  void _handleTarget(PortfolioTarget target) {
    switch (target) {
      case PortfolioTarget.none:
        break;
      case PortfolioTarget.sync:
        c.syncAndCalc();
      case PortfolioTarget.indexLink:
        if (mounted) _openIndexLink();
      case PortfolioTarget.holdingsAll:
        setState(() {
          _filter = _filter.copyWith(pnl: _PnlPreset.all);
          _showAll = true;
        });
        _scrollToHoldingsLater();
      case PortfolioTarget.holdingsLoss:
        setState(() {
          _filter = _filter.copyWith(pnl: _PnlPreset.deepLoss);
          _showAll = true;
        });
        _scrollToHoldingsLater();
      case PortfolioTarget.holdingsWatch:
        setState(() {
          _filter = _filter.copyWith(pnl: _PnlPreset.loss);
          _showAll = true;
        });
        _scrollToHoldingsLater();
      case PortfolioTarget.dataPage:
        _go(NavPage.data);
      case PortfolioTarget.decisionPage:
        _openDecisionDetail();
      case PortfolioTarget.taxonomy:
        _openTaxonomyDialog();
    }
  }

  void _scrollToHoldingsLater() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _jumpTo('holdings');
    });
  }

  /// v0.9.2 任务 2.3：打开「赛道与目标」弹窗；保存成功后由弹窗返回文案，这里在弹窗关闭后显示顶部 toast。
  /// （保存会 `revision++` 触发本页 `_load()` 重新拉取分类 / 目标与健康度。）
  Future<void> _openTaxonomyDialog() async {
    final msg = await showTaxonomyDialog(context, c, holdings: _view?.holdings);
    if (msg == null || !mounted) return;
    showTopToast(context, msg);
  }

  /// 环形图扇区 / 图例点击：与下方明细行联动。
  void _onDonutSelect(AllocationSlice s) {
    final key = s.key;
    if (key.startsWith('tag:')) {
      final tagId = key.substring('tag:'.length);
      setState(() {
        _filter = _filter.copyWith(tag: _filter.tag == tagId ? '' : tagId);
        _showAll = true;
      });
      _scrollToHoldingsLater();
      return;
    }
    if (key.startsWith('bucket:')) {
      final b = key.substring('bucket:'.length);
      final preset = switch (b) {
        'profit' => _PnlPreset.profit,
        'lossOver20' => _PnlPreset.deepLoss,
        'loss0to10' || 'loss10to20' => _PnlPreset.loss,
        _ => _PnlPreset.all,
      };
      setState(() {
        _filter = _HoldingFilter(pnl: preset, unlinkedOnly: _filter.unlinkedOnly, heldOnly: _filter.heldOnly);
        _showAll = true;
      });
      _scrollToHoldingsLater();
      return;
    }
    if (key.startsWith('type:')) {
      final label = s.label;
      setState(() {
        _filter = _filter.copyWith(type: _filter.type == label ? '' : label);
        _showAll = true;
      });
      _scrollToHoldingsLater();
      return;
    }
    if (key == 'index:__none__') {
      setState(() {
        _filter = _filter.copyWith(unlinkedOnly: !_filter.unlinkedOnly);
        _showAll = true;
      });
      _scrollToHoldingsLater();
      return;
    }
    // 指数 / 账户切片：明细表暂不按指数或账户筛选，只把明细段滚进视口。
    _jumpTo('holdings');
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 720;
    return Scaffold(
      appBar: AppBar(
        title: const Text('投资组合'),
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        actions: [
          // v1.0 单一同步入口：主按钮「同步行情并计算」+ 四档菜单（只刷新本页 / 只检查交易流水 / 全量重算）。
          SyncMenuButton(controller: c, scope: '投资组合', onRefreshPage: _load, compact: narrow),
          const SizedBox(width: 8),
        ],
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: ErrorPanel(
                error: _error,
                retry: _load,
              ),
            ),
          ],
        ),
      );
    }
    final view = _view;
    if (view == null) return const TrackLoading();
    if (view.snapshot.isEmpty) return _empty(context);

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PortfolioHeadline(
                    snapshot: view.snapshot,
                    health: view.health,
                    changes: view.changes,
                    busy: c.busy,
                    trailing: TextButton.icon(
                      key: const Key('cash-edit'),
                      onPressed: _openCashDialog,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.account_balance_wallet_outlined, size: 16),
                      label: Text(view.snapshot.hasCash ? '编辑现金与仓位' : '录入现金与仓位'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  NextActionTile(
                    health: view.health,
                    onTarget: _handleTarget,
                    onJump: (id) => _jumpTo(id),
                  ),
                  // v1.2 首屏预算（≤ 370px）：新鲜度条 + 「更多指标 / 口径自检」合成一行，
                  // 高度与主数字并排，而不是各占一行。
                  Row(
                    children: [
                      Expanded(
                        child: FreshnessBar(
                            controller: c, scope: '投资组合', onRefreshPage: _load, compact: true),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        key: const Key('kpi-more-toggle'),
                        onPressed: () => setState(() => _showMoreKpi = !_showMoreKpi),
                        icon: Icon(_showMoreKpi ? Icons.expand_less : Icons.expand_more, size: 18),
                        label: Text(_showMoreKpi ? '收起更多指标' : '更多指标'),
                      ),
                      TextButton.icon(
                        key: const Key('pnl-audit-entry'),
                        onPressed: _showPnlAudit,
                        icon: const Icon(Icons.fact_check_outlined, size: 16),
                        label: const Text('口径自检'),
                      ),
                    ],
                  ),
                  if (_showMoreKpi) ...[
                    const SizedBox(height: 4),
                    _moreKpiWrap(context, view.snapshot),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SubNavDelegate(
              current: _currentSection,
              onTap: (id) => _jumpTo(id),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    key: _keys['health'],
                    title: '健康度体检',
                    subtitle: '分项红黄绿 + 计数概览，不给综合分；阈值可按自己的习惯调整。',
                  ),
                  _panel(context, _healthBody(context, view.health)),
                  const SizedBox(height: 24),
                  SectionHeader(
                    key: _keys['allocation'],
                    title: '资产分布',
                    subtitle: '按类型、按指数、按盈亏、按账户看同一笔钱的分法；配置赛道标签后可按赛道看目标偏离。',
                    trailing: TextButton.icon(
                      key: const Key('taxonomy-edit'),
                      onPressed: _openTaxonomyDialog,
                      icon: const Icon(Icons.category_outlined, size: 16),
                      label: const Text('赛道与目标'),
                    ),
                  ),
                  _panel(context, _allocationBody(context, view.allocation)),
                  const SizedBox(height: 24),
                  SectionHeader(
                    key: _keys['history'],
                    title: '组合走势与回撤',
                    subtitle: '按资金流调整（TWR）后的收益指数，剔除买卖资金进出，因此能反映真实投资表现。',
                    trailing: Wrap(
                      spacing: 6,
                      children: [
                        for (var i = 0; i < _ranges.length; i++)
                          ChoiceChip(
                            label: Text(_rangeLabels[i]),
                            selected: _rangeDays == _ranges[i],
                            onSelected: (_) => setState(() => _rangeDays = _ranges[i]),
                          ),
                      ],
                    ),
                  ),
                  _panel(context, _historyBody(context, view.history)),
                  const SizedBox(height: 24),
                  SectionHeader(
                    key: _keys['changes'],
                    title: '今日变化与关注',
                    subtitle: '今天变在哪、成交了什么、有没有需要看一眼的（不是买卖信号）。',
                  ),
                  _panel(context, _changesBody(context, view.changes)),
                  const SizedBox(height: 24),
                  SectionHeader(
                    key: _keys['holdings'],
                    title: '持仓明细',
                    subtitle: '按代码聚合（跨账户合并）；成本价 = 投入成本 ÷ 数量。',
                  ),
                  _panel(context, _holdingsBody(context, view.holdings)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, Widget child) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: child,
    );
  }

  // ────────── 空态 ──────────

  Widget _empty(BuildContext context) {
    return EmptyState(
      icon: Icons.pie_chart_outline,
      title: '这里会显示你的持仓总市值、成本与分布',
      message: '还没有持仓数据：先在「数据管理」导入交易流水（或一键体验），再同步行情并计算；'
          '之后每次打开软件会自动检查一次交易流水，也可随时点本页右上角「同步行情并计算」。',
      action: FilledButton.icon(
        onPressed: () => _go(NavPage.data),
        icon: const Icon(Icons.storage_outlined),
        label: const Text('去数据管理'),
      ),
    );
  }

  // ────────── 更多指标（折叠的其余 4 项） ──────────

  Widget _moreKpiWrap(BuildContext context, PortfolioSnapshot s) {
    Widget card({
      Key? key,
      required String title,
      required String value,
      String? sub,
      Color? color,
      String? tooltip,
    }) =>
        _KpiCard(key: key, title: title, value: value, sub: sub, valueColor: color, tooltip: tooltip);

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        card(
          title: '投入成本',
          value: fmtMoney(s.investCost),
          sub: '成本价口径：投入成本 ÷ 持仓数量（按流水「发生金额」累计，含税费）',
          tooltip: '持仓的投入成本合计：买入取交割单「发生金额」（结算金额，含手续费 / 印花税 / 过户费），'
              '卖出按均价结转并扣掉费用，所以成本价高于买入成交价、卖出净额低于卖出成交价；'
              '清仓会重置投入成本，因此它不等于累计净投入。',
        ),
        card(
          title: '已实现 + 分红',
          value: fmtMoney(s.realizedAndDividend),
          sub: '投入成本 + Σ发生金额',
          tooltip: '= 投入成本 + Σ发生金额（现金流恒等式）；点开右上角『口径自检』看与账本清仓收益的交叉核对。',
        ),
        card(
          title: '累计净投入',
          value: fmtMoney(s.cumulativeNetInvest),
          sub: 'Σ买入 − Σ卖出（现金口径）',
          tooltip: '累计净投入 = −Σ发生金额；是历史投入的本金口径，与当前持仓成本不是同一个数。',
        ),
        card(
          title: '等效等权只数',
          value: '${s.effectiveHoldings}',
          sub: '最大单一 ${fmtPct(s.top1Weight, digits: 1)} · 前五 ${fmtPct(s.top5Weight, digits: 1)}',
          tooltip: '由赫芬达尔指数换算（1 / Σ权重²）：越接近持仓只数说明越分散。',
        ),
        // v0.10 需求 3.2：仅配置了手工现金快照时才出现这两张卡（未配置时页面与既有测试逐项不变）。
        if (s.hasCash) ...[
          card(
            key: const Key('cash-kpi-total-assets'),
            title: '含现金总资产',
            value: fmtMoney(s.totalAssets),
            sub: '场内 ${fmtMoney(s.marketValue)} + 手工现金 ${fmtMoney(s.cashBalance)}（截至 ${fmtDate(s.cashAsOf)}）'
                '${_cashStale(s) ? ' · 现金数据截至 ${fmtDate(s.cashAsOf)}，早于持仓日 ${fmtDate(s.asOf)}' : ''}',
            tooltip: '含现金总资产 = 场内持仓总市值 + 手工录入的现金余额快照（截至 ${fmtDate(s.cashAsOf)}）；'
                '不是家庭总资产，未含其他场外资产。现金只用于计算仓位比例，不参与收益、回测与决策。',
          ),
          card(
            key: const Key('cash-kpi-position-ratio'),
            title: '仓位比例',
            value: fmtPct(s.positionRatio, digits: 1),
            sub: '持仓 ${fmtPct(s.positionRatio, digits: 1)} · 现金 ${fmtPct(s.cashRatio, digits: 1)}'
                '${_cashStale(s) ? ' · 现金数据截至 ${fmtDate(s.cashAsOf)}，早于持仓日 ${fmtDate(s.asOf)}' : ''}',
            tooltip: '仓位比例 = 场内持仓总市值 ÷ 含现金总资产（按手工现金快照）；'
                '总资产为 0 时无意义显示 —。',
          ),
        ],
      ],
    );
  }

  /// 现金快照日期早于最新持仓日（仅提示、不阻断，AC 3.3）。
  bool _cashStale(PortfolioSnapshot s) =>
      s.cashAsOf != null && s.asOf != null && s.asOf!.isNotEmpty && s.cashAsOf!.compareTo(s.asOf!) < 0;

  // ────────── 现金与仓位比例（v0.10-cash-position） ──────────

  /// 打开现金弹窗；保存 / 清空成功后由弹窗返回文案，这里在弹窗关闭后显示顶部 toast。
  Future<void> _openCashDialog() async {
    final msg = await showCashDialog(context, c);
    if (msg == null || !mounted) return;
    showTopToast(context, msg);
  }

  // ────────── 口径自检 ──────────

  /// 口径自检（v0.9.1）：弹窗打开时单独查询，不拖慢首屏加载。
  Future<void> _showPnlAudit() async {
    PnlAudit? audit;
    String? err;
    try {
      audit = await c.portfolio.pnlAudit();
    } catch (e) {
      err = fmtError(e);
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: SingleChildScrollView(
              child: err != null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('口径自检失败', style: Theme.of(ctx).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(err),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('关闭'),
                          ),
                        ),
                      ],
                    )
                  : _PnlAuditDialog(audit: audit!),
            ),
          ),
        ),
      ),
    );
  }

  // ────────── 健康度 ──────────

  Widget _healthBody(BuildContext context, PortfolioHealth h) {
    final pills = <Widget>[
      if (h.alertCount > 0) StatPill(label: '${h.alertCount} 预警', tone: StatTone.warn),
      if (h.watchCount > 0) StatPill(label: '${h.watchCount} 留意', tone: StatTone.watch),
      if (h.goodCount > 0) StatPill(label: '${h.goodCount} 良好', tone: StatTone.good),
      if (h.missingCount > 0) StatPill(label: '${h.missingCount} 待补数据', tone: StatTone.neutral),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          key: const Key('health-summary'),
          spacing: 8,
          runSpacing: 8,
          children: pills.isEmpty ? [const StatPill(label: '暂无检查结果')] : pills,
        ),
        const SizedBox(height: 8),
        if (h.suggestions.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in h.suggestions)
                ActionChip(
                  avatar: const Icon(Icons.arrow_forward, size: 16),
                  label: Text(s.text),
                  onPressed: () => _handleTarget(s.target),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        for (final check in h.checks) _checkRow(context, check),
      ],
    );
  }

  Widget _checkRow(BuildContext context, PortfolioCheck check) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final sc = context.statusColors;
    final (Color bg, Color fg) = switch (check.level) {
      PortfolioLevel.good => (sc.goodBg, sc.goodFg),
      PortfolioLevel.watch => (sc.watchBg, sc.watchFg),
      PortfolioLevel.alert => (cs.errorContainer, cs.onErrorContainer),
      PortfolioLevel.missing => (cs.surfaceContainerHighest, cs.onSurfaceVariant),
      PortfolioLevel.info => (cs.secondaryContainer, cs.onSecondaryContainer),
    };
    return InkWell(
      onTap: check.target == PortfolioTarget.none ? null : () => _handleTarget(check.target),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Text(check.level.icon, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(check.title, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      Text(check.valueText, style: tt.bodyMedium),
                    ],
                  ),
                  Text(check.ruleText, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                  if (check.detail != null)
                    Text(check.detail!, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(check.level.label, style: tt.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w700)),
            if (check.target != PortfolioTarget.none)
              Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  // ────────── 资产分布 ──────────

  /// 「按赛道」环形图切片：来自 `allocation.tags`（`buildTagAllocations` 结果，含恒列的未分类项），
  /// 过滤 0 市值切片（去掉 0 值图例噪音）；`key = tag:<tagId>` 供 [_onDonutSelect] 设置赛道筛选。
  static List<AllocationSlice> _tagSlices(PortfolioAllocation a) {
    if (!a.hasTaxonomy) return const [];
    final total = a.total;
    return [
      for (final t in a.tags)
        if (t.marketValue > 0)
          AllocationSlice(
            key: 'tag:${t.tagId}',
            label: t.name,
            value: t.marketValue,
            weight: total <= 0 ? 0 : t.marketValue / total,
            count: t.count,
          ),
    ];
  }

  /// 「按赛道」空态：没有任何已归类持仓的市值（空仓，或全部持仓都未归类）。
  static bool _isAllUnclassified(PortfolioAllocation a) {
    if (a.tags.isEmpty) return true;
    for (final t in a.tags) {
      if (!t.isUnclassified && t.marketValue > 0) return false;
    }
    return true;
  }

  Widget _allocationBody(BuildContext context, PortfolioAllocation a) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final trade = context.trade;
    // 资产分布条：与全站进度条同一条 3px 圆角轨道，仅填充色按分类着色。
    Widget bar(double weight, Color color) => TrackProgress(value: weight, color: color);

    Widget row(String label, String value, double weight, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              SizedBox(width: 150, child: Text(label, style: tt.bodySmall, overflow: TextOverflow.ellipsis)),
              Expanded(child: bar(weight, color ?? cs.primary)),
              SizedBox(
                width: 150,
                child: Text(value, style: tt.bodySmall, textAlign: TextAlign.right),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AllocationChart(
          allocation: a,
          accounts: _accounts,
          tagSlices: _tagSlices(a),
          showTagDimension: a.hasTaxonomy,
          onSelect: _onDonutSelect,
          onSelectRest: () => setState(() => _showRestSlices = true),
        ),
        // v0.9.2 需求 2.3：环形图「按赛道」空态提示——全部持仓未归类（未分类占 100%）或空仓（无任何切片）。
        if (a.hasTaxonomy && _isAllUnclassified(a))
          Padding(
            key: const Key('tag-chart-empty'),
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '按赛道：未分类占 100%——还没有把持仓归到任何赛道，在上方「赛道与目标」里归类后可按赛道查看分布。',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        const SizedBox(height: 12),
        Text('类型明细', style: tt.titleSmall),
        for (final t in a.types)
          row(
            t.label,
            '${t.count} 只 · ${fmtMoney(t.marketValue)} · ${fmtPct(t.weight, digits: 1)}',
            t.weight,
          ),
        const SizedBox(height: 10),
        Text('Top ${a.topLimit} 与其余', style: tt.titleSmall),
        for (final s in a.topSlices)
          row(
            '${s.code} ${s.name}',
            '${fmtMoney(s.marketValue)} · ${fmtPct(s.weight, digits: 1)}',
            s.weight,
          ),
        if (a.restCount > 0) ...[
          InkWell(
            key: const Key('allocation-rest-toggle'),
            borderRadius: BorderRadius.circular(4),
            onTap: () => setState(() => _showRestSlices = !_showRestSlices),
            child: row(
              '${_showRestSlices ? '▾' : '▸'} 其余 ${a.restCount} 只',
              '${fmtMoney(a.restValue)} · ${fmtPct(a.total == 0 ? 0 : a.restValue / a.total, digits: 1)}',
              a.total == 0 ? 0 : a.restValue / a.total,
              color: cs.outline,
            ),
          ),
          if (_showRestSlices)
            for (final s in a.restSlices)
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: row(
                  '${s.code} ${s.name}',
                  '${fmtMoney(s.marketValue)} · ${fmtPct(s.weight, digits: 1)}',
                  s.weight,
                  color: cs.outline,
                ),
              ),
        ],
        const SizedBox(height: 10),
        Text('盈亏分桶', style: tt.titleSmall),
        for (final b in a.buckets)
          row(
            b.label,
            '${b.count} 只 · ${fmtMoney(b.marketValue)} · ${fmtPct(b.weight, digits: 1)}',
            b.weight,
            color: switch (b.key) {
              // 盈亏分桶用涨跌色：盈利 = 涨色，亏损 = 跌色（亏得越深越实）。
              'profit' => trade.up,
              'loss0to10' => trade.down.withValues(alpha: 0.45),
              'loss10to20' => trade.down.withValues(alpha: 0.7),
              'lossOver20' => trade.down,
              _ => cs.primary,
            },
          ),
        const SizedBox(height: 10),
        Text('指数归属', style: tt.titleSmall),
        if (a.indexes.isEmpty && a.unclassifiedCount > 0)
          Text(
            '${a.unclassifiedCount} 只持仓（${fmtMoney(a.unclassifiedValue)}）还没有绑定对应指数。'
            '绑定后可以按指数看分布，并用估值分位修正决策。',
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          )
        else ...[
          for (final i in a.indexes)
            row(i.indexName, '${i.count} 只 · ${fmtMoney(i.marketValue)} · ${fmtPct(i.weight, digits: 1)}', i.weight),
          if (a.unclassifiedCount > 0)
            row(
              '未绑定指数',
              '${a.unclassifiedCount} 只 · ${fmtMoney(a.unclassifiedValue)}',
              a.total == 0 ? 0 : a.unclassifiedValue / a.total,
              color: cs.outline,
            ),
        ],
        if (_accounts.length > 1) ...[
          const SizedBox(height: 10),
          Text('账户明细', style: tt.titleSmall),
          for (final acc in _accounts)
            row(acc.label, '${acc.count} 只 · ${fmtMoney(acc.marketValue)} · ${fmtPct(acc.weight, digits: 1)}', acc.weight),
        ],
      ],
    );
  }

  // ────────── 走势与回撤 ──────────

  Widget _historyBody(BuildContext context, PortfolioHistory full) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final h = full.window(_rangeDays);
    final points = h.points;
    final labels = [for (final p in points) p.date];
    // 指数换算成百分比（0 表示区间起点），避免纵轴出现 1.0x 这种不好读的刻度。
    final values = [for (final p in points) (p.index - 1) * 100];
    final color = context.trade.forValue(h.periodReturn);

    Widget stat(String label, String value, {Color? c}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            Text(value, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: c)),
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (points.length < 2)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text('历史数据不足：至少需要两个有效交易日才能画走势。', style: tt.bodySmall),
          )
        else
          LineChart(
            labels: labels,
            height: 220,
            tooltipLabel: '日期',
            series: [
              ChartSeries('资金流调整收益指数', values, color),
            ],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            stat('区间收益', fmtPct(h.periodReturn, signed: true), c: color),
            stat('当前回撤', fmtPct(h.currentDrawdown)),
            stat('区间最大回撤', fmtPct(full.maxDrawdown)),
            stat('近 20 日', fmtPct(h.near20, signed: true)),
            stat('近 60 日', fmtPct(h.near60, signed: true)),
            stat('近 250 日', fmtPct(h.near250, signed: true)),
            stat('起点', fmtDate(h.from)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '区间从 ${fmtDate(h.from)} 起：更早的历史清仓标的没有行情，硬算会得到假回撤。'
          '${full.maxDrawdownDate != null ? '最大回撤发生在 ${full.maxDrawdownDate}。' : ''}'
          '${full.skippedDays > 0 ? '有 ${full.skippedDays} 个交易日因账户缺市值被跳过。' : ''}',
          style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  // ────────── 今日变化与关注 ──────────

  Widget _changesBody(BuildContext context, PortfolioChanges ch) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final trade = context.trade;
    Widget contrib(ChangeContribution c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              SizedBox(width: 64, child: Text(c.code, style: tt.bodySmall)),
              Expanded(child: Text(c.name, style: tt.bodySmall, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              Text(
                '${fmtMoney(c.delta)} (${fmtPct(c.changePct, signed: true)})',
                style: tt.labelSmall?.copyWith(color: trade.forValue(c.delta)),
              ),
            ],
          ),
        );

    final tradesBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('今日成交', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
        Text(
          ch.hasTrades ? '${ch.tradeCount} 笔 · ${fmtMoney(ch.tradeAmount)}' : '无成交（当天没有交易）',
          style: tt.titleSmall,
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ch.tradeSources.isEmpty ? '—' : '来源：${ch.tradeSources.join(' / ')}',
              style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            if (ch.hasTrades && ch.asOf != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, size: 14, color: cs.primary),
              Text('查看流水', style: tt.labelSmall?.copyWith(color: cs.primary)),
            ],
          ],
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 今日盈亏数字只在首屏主数字卡出现（去重）；这里只说驱动因素、成交与持仓变动。
        Wrap(
          spacing: 24,
          runSpacing: 12,
          children: [
            if (ch.hasTrades && ch.asOf != null)
              InkWell(
                key: const Key('changes-trades-link'),
                borderRadius: BorderRadius.circular(6),
                onTap: () => _openTodayTrades(ch),
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: tradesBlock),
              )
            else
              tradesBlock,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('持仓变动', style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                Text(
                  '新增 ${ch.addedCodes.length} 只 · 清仓 ${ch.removedCodes.length} 只',
                  style: tt.titleSmall,
                ),
                Text(
                  [
                    if (ch.addedCodes.isNotEmpty) '新增：${ch.addedCodes.take(4).join('、')}',
                    if (ch.removedCodes.isNotEmpty) '清仓：${ch.removedCodes.take(4).join('、')}',
                  ].join(' · '),
                  style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 24,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 320,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('今日涨得最多', style: tt.titleSmall),
                  if (ch.gainers.isEmpty) Text('—', style: tt.bodySmall),
                  for (final g in ch.gainers) contrib(g),
                ],
              ),
            ),
            SizedBox(
              width: 320,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('今日跌得最多', style: tt.titleSmall),
                  if (ch.losers.isEmpty) Text('—', style: tt.bodySmall),
                  for (final l in ch.losers) contrib(l),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('今日关注', style: tt.titleSmall),
        if (ch.watchItems.isEmpty)
          Text('今天没有需要特别看一眼的：没有临近阈值、没有单日异动、没有浮亏加深。', style: tt.bodySmall)
        else
          for (final w in ch.watchItems)
            InkWell(
              onTap: () => _handleTarget(w.target),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(w.kind, style: tt.labelSmall),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(w.text, style: tt.bodySmall)),
                    Icon(Icons.chevron_right, size: 16, color: cs.onSurfaceVariant),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  // ────────── 持仓明细 ──────────

  int _compareHoldings(HoldingRow a, HoldingRow b) {
    int cmp;
    switch (_sortKey) {
      case 'qty':
        cmp = a.qty.compareTo(b.qty);
      case 'weight':
        cmp = a.weight.compareTo(b.weight);
      case 'pnl':
        cmp = a.pnl.compareTo(b.pnl);
      case 'pnlRate':
        cmp = (a.pnlRate ?? double.negativeInfinity).compareTo(b.pnlRate ?? double.negativeInfinity);
      case 'today':
        cmp = (a.todayPct ?? double.negativeInfinity).compareTo(b.todayPct ?? double.negativeInfinity);
      case 'marketValue':
      default:
        cmp = a.marketValue.compareTo(b.marketValue);
    }
    return _sortAscending ? cmp : -cmp;
  }

  /// 稳定排序：比较相等时保持原始顺序。
  List<HoldingRow> _sorted(List<HoldingRow> rows) {
    final indexed = [for (var i = 0; i < rows.length; i++) (i, rows[i])];
    indexed.sort((x, y) {
      final c = _compareHoldings(x.$2, y.$2);
      return c != 0 ? c : x.$1.compareTo(y.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  void _onSortColumn(String id) {
    setState(() {
      if (_sortKey == id) {
        _sortAscending = !_sortAscending;
      } else {
        _sortKey = id;
        // 数值列切换时默认从大到小（「今日涨跌」想先看跌得多的可再点一次切换）。
        _sortAscending = false;
      }
    });
  }

  Future<void> _toggleColumn(String id) async {
    final next = {..._hiddenColumns};
    if (!next.remove(id)) next.add(id);
    setState(() => _hiddenColumns = next);
    await _settings?.setHiddenHoldingColumns(next);
  }

  void _flashRow(String code) {
    _flashTimer?.cancel();
    setState(() => _flashCode = code);
    _flashTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _flashCode = null);
    });
  }

  void _onTableRowTap(BuildContext context, HoldingRow h) {
    if (_flashCode != null) _flashRow(h.code);
    _showHolding(context, h);
  }

  Widget _holdingsBody(BuildContext context, List<HoldingRow> holdings) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final trade = context.trade;
    // v0.9.2 任务 2.4：配置了标签（hasTaxonomy）才出现「赛道」列与赛道筛选项；无标签时与现状逐项一致。
    // 有标签时「赛道」列默认可见（未在隐藏列集合中），可隐藏并持久化到 ui.holdings_columns。
    final showTag = _view?.allocation.hasTaxonomy ?? false;
    Color? pnlColor(double? v) => trade.forValue(v);

    final types = <String>[];
    for (final h in holdings) {
      if (!types.contains(h.typeLabel)) types.add(h.typeLabel);
    }
    types.sort();

    final filtered = holdings.where(_filter.match).toList();
    final sorted = _sorted(filtered);
    final kw = _keyword.trim().toLowerCase();
    final matched = kw.isEmpty
        ? sorted
        : sorted.where((h) => h.code.toLowerCase().contains(kw) || h.name.toLowerCase().contains(kw)).toList();
    final visible = _showAll ? matched : matched.take(kHoldingsPageSize).toList();

    final cols = [
      for (final col in _kCols)
        if ((showTag || col.id != 'tag') && (!_hiddenColumns.contains(col.id) || !col.hideable)) col,
    ];
    final sortColIndex = cols.indexWhere((c) => c.id == _sortKey);

    final totalMv = matched.fold<double>(0, (s, h) => s + h.marketValue);
    final totalCost = matched.fold<double>(0, (s, h) => s + h.investCost);
    final totalPnl = totalMv - totalCost;
    final allMv = holdings.fold<double>(0, (s, h) => s + h.marketValue);

    DataCell cellOf(HoldingRow h, _Col col) {
      switch (col.id) {
        case 'code':
          return DataCell(Text(h.code, style: tt.bodySmall));
        case 'name':
          return DataCell(
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(h.name, style: tt.bodySmall, overflow: TextOverflow.ellipsis),
            ),
          );
        case 'type':
          return DataCell(Text(h.typeLabel, style: tt.bodySmall));
        case 'tag':
          return DataCell(Text(h.tagName ?? kUnclassifiedTagName, style: tt.bodySmall));
        case 'qty':
          return DataCell(_numCell(fmtQty(h.qty), tt));
        case 'avgCost':
          return DataCell(_numCell(fmtPrice(h.avgCost), tt));
        case 'price':
          return DataCell(_numCell(fmtPrice(h.price), tt));
        case 'marketValue':
          return DataCell(_numCell(fmtMoney(h.marketValue), tt));
        case 'weight':
          return DataCell(_numCell(fmtPct(h.weight, digits: 1), tt));
        case 'pnl':
          return DataCell(_numCell(fmtMoney(h.pnl), tt, color: pnlColor(h.pnlRate)));
        case 'pnlRate':
          return DataCell(_numCell(fmtPct(h.pnlRate, signed: true), tt, color: pnlColor(h.pnlRate)));
        case 'today':
          return DataCell(_numCell(fmtPct(h.todayPct, signed: true), tt, color: pnlColor(h.todayPct)));
        case 'accounts':
          return DataCell(_numCell('${h.accountCount}', tt));
        case 'lastTrade':
          return DataCell(Text(fmtDate(h.lastTradeDate), style: tt.bodySmall));
      }
      return const DataCell(Text(''));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _holdingsControls(context, holdings, types),
        const SizedBox(height: 8),
        if (matched.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('当前筛选下没有持仓。', style: tt.bodySmall),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              key: const Key('holdings-table'),
              columnSpacing: 18,
              headingRowHeight: 36,
              dataRowMinHeight: 32,
              dataRowMaxHeight: 40,
              sortColumnIndex: sortColIndex >= 0 ? sortColIndex : null,
              sortAscending: _sortAscending,
              columns: [
                for (final col in cols)
                  DataColumn(
                    label: Text(col.label),
                    numeric: col.numeric,
                    onSort: col.sortable ? (_, _) => _onSortColumn(col.id) : null,
                  ),
              ],
              rows: [
                for (final h in visible)
                  DataRow(
                    key: ValueKey('holding-row-${h.code}'),
                    color: _flashCode == h.code
                        ? WidgetStatePropertyAll<Color>(cs.primaryContainer.withValues(alpha: 0.6))
                        : null,
                    onSelectChanged: (_) => _onTableRowTap(context, h),
                    cells: [for (final col in cols) cellOf(h, col)],
                  ),
              ],
            ),
          ),
        if (!_showAll && matched.length > visible.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _showAll = true),
              child: Text('显示全部 ${matched.length} 只'),
            ),
          )
        else if (_showAll && matched.length > kHoldingsPageSize)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _showAll = false),
              child: const Text('收起，只看前 200 只'),
            ),
          ),
        if (matched.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '共 ${matched.length} 只，合计市值 ${fmtMoney(totalMv)}（全组合 ${fmtMoney(allMv)}）'
                  '${_showAll ? '' : ' · 当前显示前 ${visible.length} 只'}',
                  style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                Text(
                  '表尾合计：市值 ${fmtMoney(totalMv)} · 浮动盈亏 ${fmtMoney(totalPnl)}'
                  '（${fmtPct(totalCost.abs() < 1e-9 ? null : totalPnl / totalCost, signed: true)}）',
                  key: const Key('holdings-footer-total'),
                  style: tt.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// 明细上方的控件行：搜索 + 组合筛选 + 列显隐。
  Widget _holdingsControls(BuildContext context, List<HoldingRow> holdings, List<String> types) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final f = _filter;
    final hasTag = _view?.allocation.hasTaxonomy ?? false;
    // 赛道下拉的可选项（有标签时）：全部赛道 / 各标签 / 未分类（恒列出）+ 当前筛选生效值。
    final tagIds = <String>{
      if (hasTag) ...{
        for (final t in _view!.allocation.tags)
          if (!t.isUnclassified) t.tagId,
      },
    };
    final tagFilterValue = (!hasTag || f.tag.isEmpty || (!tagIds.contains(f.tag) && f.tag != kUnclassifiedTagId))
        ? ''
        : f.tag;
    final unlinkedCount = holdings.where((h) => h.indexName.trim().isEmpty).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 180,
              height: 40,
              child: TextField(
                key: const Key('holdings-search'),
                decoration: const InputDecoration(
                  hintText: '搜索代码 / 名称',
                  prefixIcon: Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                style: tt.bodySmall,
                onChanged: (v) => setState(() => _keyword = v),
              ),
            ),
            for (final p in _PnlPreset.values)
              ChoiceChip(
                key: Key('filter-pnl-${p.name}'),
                label: Text('${p.label}（${holdings.where(p.match).length}）'),
                selected: f.pnl == p,
                onSelected: (_) => setState(() {
                  _filter = f.copyWith(pnl: p);
                  _showAll = false;
                }),
              ),
            FilterChip(
              key: const Key('filter-unlinked'),
              label: Text('未绑指数（$unlinkedCount）'),
              selected: f.unlinkedOnly,
              onSelected: (v) => setState(() {
                _filter = f.copyWith(unlinkedOnly: v);
                _showAll = false;
              }),
            ),
            if (hasTag)
              SizedBox(
                width: 170,
                height: 40,
                child: DropdownButtonFormField<String>(
                  key: const Key('filter-tag'),
                  initialValue: tagFilterValue,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    border: OutlineInputBorder(),
                  ),
                  style: tt.bodySmall?.copyWith(color: cs.onSurface),
                  items: [
                    const DropdownMenuItem<String>(
                      value: '',
                      child: Text('全部赛道', overflow: TextOverflow.ellipsis),
                    ),
                    for (final t in _view!.allocation.tags)
                      if (!t.isUnclassified)
                        DropdownMenuItem<String>(
                          value: t.tagId,
                          child: Text(t.name, overflow: TextOverflow.ellipsis),
                        ),
                    const DropdownMenuItem<String>(
                      value: kUnclassifiedTagId,
                      child: Text(kUnclassifiedTagName, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    _filter = f.copyWith(tag: v ?? '');
                    _showAll = false;
                  }),
                ),
              ),
            PopupMenuButton<String>(
              key: const Key('holdings-columns-menu'),
              tooltip: '选择要显示或隐藏的列',
              onSelected: _toggleColumn,
              itemBuilder: (_) => [
                for (final id in kHideableHoldingColumns)
                  if (id != 'tag' || hasTag)
                    CheckedPopupMenuItem<String>(
                      key: Key('col-toggle-$id'),
                      value: id,
                      checked: !_hiddenColumns.contains(id),
                      child: Text(_kCols.firstWhere((c) => c.id == id).label),
                    ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.view_column_outlined, size: 18, color: cs.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text('列', style: tt.bodySmall),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (types.length > 1) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                key: const Key('filter-type-all'),
                label: Text('全部类型（${holdings.length}）'),
                selected: f.type.isEmpty,
                onSelected: (_) => setState(() {
                  _filter = _HoldingFilter(
                    pnl: f.pnl,
                    tag: f.tag,
                    unlinkedOnly: f.unlinkedOnly,
                    heldOnly: f.heldOnly,
                  );
                  _showAll = false;
                }),
              ),
              for (final t in types)
                ChoiceChip(
                  key: Key('filter-type-$t'),
                  label: Text('$t（${holdings.where((h) => h.typeLabel == t).length}）'),
                  selected: f.type == t,
                  onSelected: (_) => setState(() {
                    _filter = f.copyWith(type: f.type == t ? '' : t);
                    _showAll = false;
                  }),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// 单只持仓详情（v1.0 需求 7.1–7.2）：右抽屉 / 窄屏 sheet，替换旧的 11 行 AlertDialog。
  Future<void> _showHolding(BuildContext context, HoldingRow h) async {
    await showHoldingDetailDrawer(
      context,
      queries: c.portfolio,
      row: h,
      asOf: _view?.snapshot.asOf,
      onOpenData: () {
        c.openTradeList(code: h.code);
        _go(NavPage.data);
      },
      onOpenDecision: _openDecisionDetail,
    );
  }

  /// 去「决策」页的「明细」Tab（v1.0 Wave 5：决策页与简报页已合成一页，跳转要指定 Tab）。
  void _openDecisionDetail() {
    kDecisionTabRequest.value = DecisionTab.detail;
    _go(NavPage.decision);
  }

  /// 组合页「今日成交」→ 数据管理流水区并预置「今日 + 来源」过滤（v1.0 需求 7.3）。
  void _openTodayTrades(PortfolioChanges ch) {
    final date = ch.asOf;
    if (date == null || !ch.hasTrades) return;
    TradeSource? src;
    if (ch.tradeSources.length == 1) {
      src = switch (ch.tradeSources.first) {
        '手工录入' => TradeSource.manual,
        'Excel 导入' => TradeSource.excel,
        '交割单' => TradeSource.broker,
        '历史迁移' => TradeSource.migrated,
        _ => null,
      };
    }
    c.openTradeList(date: date, source: src);
    _go(NavPage.data);
  }

  Widget _numCell(String text, TextTheme tt, {Color? color}) => Text(
        text,
        textAlign: TextAlign.right,
        style: tt.bodySmall?.copyWith(
          color: color,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      );
}

// ────────────────────────── 粘性子导航 ──────────────────────────

class _SubNavDelegate extends SliverPersistentHeaderDelegate {
  _SubNavDelegate({required this.current, required this.onTap});

  final String current;
  final ValueChanged<String> onTap;

  @override
  double get minExtent => _kSubNavHeight;

  @override
  double get maxExtent => _kSubNavHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      key: const Key('portfolio-subnav'),
      color: cs.surface,
      elevation: overlapsContent || shrinkOffset > 0 ? 2 : 0,
      child: Container(
        height: _kSubNavHeight,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: cs.outlineVariant)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final s in _kSections)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('subnav-${s.$1}'),
                    label: Text(s.$2),
                    selected: current == s.$1,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onTap(s.$1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _SubNavDelegate old) => old.current != current;
}

// ────────────────────────── 口径自检弹窗 ──────────────────────────

/// 口径自检弹窗内容（v0.9.1 需求 1.3）：A 现金流恒等式 vs B 账本路径两列并列，附差额、结论与原因。
class _PnlAuditDialog extends StatelessWidget {
  const _PnlAuditDialog({required this.audit});

  final PnlAudit audit;

  static String _m(double? v) => v == null ? '—' : formatPnlAuditMoney(v);

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final a = audit;
    final (Color statusColor, String conclusion) = switch (a.conclusion) {
      PnlAuditConclusion.consistent => (context.statusColors.goodFg, '两条路径差额 ≤ ¥1，口径一致'),
      PnlAuditConclusion.differs => (
          cs.error,
          '两条路径相差 ${formatPnlAuditMoney(a.diff ?? 0)}，原因见下',
        ),
      PnlAuditConclusion.insufficient => (cs.onSurfaceVariant, '数据不足，无法交叉核对'),
    };
    final gray = tt.bodySmall?.copyWith(color: cs.onSurfaceVariant);

    Widget cell(String text, {bool alignRight = false, bool bold = false, Color? color, bool header = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          child: Text(
            text,
            textAlign: alignRight ? TextAlign.right : TextAlign.left,
            style: (header ? tt.labelMedium : tt.bodyMedium)?.copyWith(
              fontWeight: bold || header ? FontWeight.w700 : null,
              color: color ?? (header ? cs.onSurfaceVariant : null),
            ),
          ),
        );

    Widget labelCell(String title, {String? note}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: tt.bodyMedium),
              if (note != null)
                Text(note, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        );

    final sellRange = a.sellProfitFirstDate == null ? '无非零记录' : '${a.sellProfitFirstDate} ~ ${a.sellProfitLastDate}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '口径自检（${a.asOf.isEmpty ? '—' : a.asOf}）',
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: '关闭',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: cs.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(2.3),
              1: FlexColumnWidth(1.7),
              2: FlexColumnWidth(1.7),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(color: cs.surfaceContainerHighest),
                children: [
                  cell('项目', header: true),
                  cell('显示口径 A（现金流恒等式）', alignRight: true, header: true),
                  cell('账本路径 B', alignRight: true, header: true),
                ],
              ),
              TableRow(children: [
                labelCell('累计总收益', note: '持仓总市值 + Σ发生金额'),
                cell(_m(a.totalPnlIdentity), alignRight: true),
                cell('—', alignRight: true),
              ]),
              TableRow(
                decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.4)),
                children: [
                  labelCell('已实现 + 分红', note: 'A：投入成本 + Σ发生金额 · B：B1 + B2'),
                  cell(_m(a.realizedIdentity), alignRight: true, bold: true),
                  cell(_m(a.realizedLedger), alignRight: true, bold: true),
                ],
              ),
              TableRow(children: [
                labelCell('　· 清仓/售出收益 B1', note: '${a.sellProfitRows} 行 · $sellRange'),
                cell('—', alignRight: true),
                cell(_m(a.sellProfitSum), alignRight: true),
              ]),
              TableRow(children: [
                labelCell('　· 股息净额 B2', note: '现金股息 + 红利税'),
                cell('—', alignRight: true),
                cell(_m(a.dividendNet), alignRight: true),
              ]),
              TableRow(
                decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.4)),
                children: [
                  labelCell('差额（A2 − B）'),
                  cell(_m(a.diff), alignRight: true, bold: true, color: statusColor),
                  cell('', alignRight: true),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.circle, size: 10, color: statusColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '结论：${a.conclusion.label} —— $conclusion',
                style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: statusColor),
              ),
            ),
          ],
        ),
        if (a.reasons.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('原因（按数据事实列出，只列命中的项）：', style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          for (final r in a.reasons)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('· $r', style: tt.bodySmall),
            ),
        ],
        const SizedBox(height: 12),
        Text('只展示不自改数；组合页显示口径始终为现金流恒等式（A），账本路径（B）仅作交叉核对。', style: gray),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ),
      ],
    );
  }
}

// ────────────────────────── 基础组件 ──────────────────────────

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    super.key,
    required this.title,
    required this.value,
    this.sub,
    this.valueColor,
    this.tooltip,
  });

  final String title;
  final String value;
  final String? sub;
  final Color? valueColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final card = Container(
      width: 210,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(V2Radius.md),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
              ),
              if (tooltip != null) Icon(Icons.info_outline, size: 12, color: cs.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: tt.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          if (sub != null)
            Text(sub!, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant), maxLines: 3),
        ],
      ),
    );
    return tooltip == null ? card : Tooltip(message: tooltip!, child: card);
  }
}
