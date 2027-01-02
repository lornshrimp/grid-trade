// 决策页（v1.0 Wave 5，需求 4.1–4.3）：把原来的「决策台」与「盘后简报」合成一页，
// 页内两个 Tab —— 「今天做什么」（简报，回答"今天要不要动手"）与「明细」（决策台，回答"每只为什么"）。
//
// 为什么合成：一级导航 9 个入口时，用户要点两页才能把「今天做什么」和「为什么」对上；
// 合成一页后共用同一条顶部快照条与同一个同步入口，跳转不再跨页。
// 两个 Tab 内嵌原始页面（`embedded: true`），只去掉各自的 Scaffold/AppBar，逻辑零改动。

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../nav.dart';
import '../widgets/portfolio_snapshot_bar.dart';
import '../widgets/sync_menu_button.dart';
import 'brief_page.dart';
import 'dashboard_page.dart';

class DecisionPage extends StatefulWidget {
  const DecisionPage({
    super.key,
    required this.controller,
    this.onOpenPage,
    this.initialTab = DecisionTab.today,
  });

  final AppController controller;
  final ValueChanged<int>? onOpenPage;
  final int initialTab;

  @override
  State<DecisionPage> createState() => _DecisionPageState();
}

class _DecisionPageState extends State<DecisionPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
    kDecisionTabRequest.addListener(_onTabRequest);
    // 进页前别人可能已经写好请求（点「去决策台看这只」→ 切页 + 切 Tab）。
    WidgetsBinding.instance.addPostFrameCallback((_) => _onTabRequest());
  }

  @override
  void dispose() {
    kDecisionTabRequest.removeListener(_onTabRequest);
    _tabs.dispose();
    super.dispose();
  }

  void _onTabRequest() {
    final want = kDecisionTabRequest.value;
    if (want == null || !mounted) return;
    kDecisionTabRequest.value = null; // 取一次即失效
    if (want < 0 || want >= _tabs.length) return;
    if (_tabs.index != want) _tabs.animateTo(want);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('决策'),
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        actions: [
          SyncMenuButton(controller: widget.controller, scope: '决策'),
          const SizedBox(width: 6),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(key: Key('decision-tab-today'), text: '今天做什么'),
            Tab(key: Key('decision-tab-detail'), text: '明细'),
          ],
        ),
      ),
      body: Column(
        children: [
          PortfolioSnapshotBar(
            controller: widget.controller,
            onOpenPortfolio:
                widget.onOpenPage == null ? null : () => widget.onOpenPage!(NavPage.portfolio),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                BriefPage(
                  controller: widget.controller,
                  onOpenPage: widget.onOpenPage,
                  embedded: true,
                ),
                DashboardPage(
                  controller: widget.controller,
                  onOpenPage: widget.onOpenPage,
                  embedded: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
