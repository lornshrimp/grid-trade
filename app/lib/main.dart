import 'dart:io';

import 'package:data/data.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import 'src/app_controller.dart';
import 'src/app_info.dart';
import 'src/nav.dart';
import 'src/pages/about_page.dart';
import 'src/pages/data_page.dart';
import 'src/pages/decision_page.dart';
import 'src/pages/more_page.dart';
import 'src/pages/onboarding_page.dart';
import 'src/pages/params_page.dart';
import 'src/pages/portfolio_page.dart';
import 'src/pages/review_page.dart';
import 'src/shortcuts.dart';
import 'src/ui_settings.dart';
import 'src/widgets/status_bar.dart';

/// 默认数据库文件路径：环境变量 GRID_TRADE_DB 优先，否则按平台放到用户数据目录。
String defaultDbPath() {
  final env = Platform.environment['GRID_TRADE_DB'];
  if (env != null && env.isNotEmpty) return env;
  final sep = Platform.pathSeparator;
  if (Platform.isWindows) {
    final base = Platform.environment['LOCALAPPDATA'] ?? Platform.environment['APPDATA'] ?? Directory.current.path;
    return '$base${sep}grid_trade${sep}grid_trade.sqlite';
  }
  if (Platform.isMacOS) {
    final home = Platform.environment['HOME'] ?? Directory.current.path;
    return '$home/Library/Application Support/grid_trade/grid_trade.sqlite';
  }
  final home = Platform.environment['HOME'] ?? Directory.current.path;
  return '$home/.local/share/grid_trade/grid_trade.sqlite';
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DatabaseBootstrapApp());
}

/// 启动引导：确认 SQLCipher 可用 → 读取/创建本地密钥（系统凭据保护）→
/// 必要时把明文旧库加密迁移 → 打开加密数据库。首次迁移期间显示等待提示。
class DatabaseBootstrapApp extends StatefulWidget {
  const DatabaseBootstrapApp({super.key});

  @override
  State<DatabaseBootstrapApp> createState() => _DatabaseBootstrapAppState();
}

class _DatabaseBootstrapAppState extends State<DatabaseBootstrapApp> {
  late Future<({AppController controller, String dbPath})> _future;

  @override
  void initState() {
    super.initState();
    _future = _open();
  }

  Future<({AppController controller, String dbPath})> _open() async {
    final path = defaultDbPath();
    assertSqlCipherAvailable();
    final key = await loadOrCreateDatabaseKey(path);
    final db = openAppDatabase(DbOpenConfig(path: path, key: key));
    try {
      final cipher = await databaseCipherVersion(db);
      if (cipher.isEmpty) {
        throw const DatabaseKeyException('当前 SQLite 未启用 SQLCipher，已停止打开数据库');
      }
      await db.customSelect('SELECT COUNT(*) AS n FROM sqlite_master').getSingle();
    } catch (_) {
      await db.close();
      rethrow;
    }
    return (controller: AppController(db, dbPath: path, dbKey: key), dbPath: path);
  }

  void _retry() {
    setState(() {
      _future = _open();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({AppController controller, String dbPath})>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData) {
          final d = snap.data!;
          return GridTradeApp(controller: d.controller, dbPath: d.dbPath);
        }
        if (snap.hasError) {
          return MaterialApp(
            title: kAppName,
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F5F8B)),
              useMaterial3: true,
            ),
            home: Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_outline, size: 48),
                      const SizedBox(height: 16),
                      const Text('无法打开加密数据库', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      SelectableText(redactErrorMessage(snap.error), textAlign: TextAlign.center),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('重试'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        return MaterialApp(
          title: kAppName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F5F8B)),
            useMaterial3: true,
          ),
          home: const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
                  SizedBox(height: 16),
                  Text('正在打开加密数据库…'),
                  SizedBox(height: 6),
                  Text('首次启动会加密迁移明文旧库，可能需要约 30 秒', style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class GridTradeApp extends StatefulWidget {
  const GridTradeApp({super.key, required this.controller, this.dbPath, this.onboardingOverride});
  final AppController controller;
  final String? dbPath;

  /// 仅测试用：强制显示/跳过首次使用向导；null 时按数据库状态自动判断。
  final bool? onboardingOverride;

  @override
  State<GridTradeApp> createState() => _GridTradeAppState();
}

class _GridTradeAppState extends State<GridTradeApp> {
  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F5F8B)),
        useMaterial3: true,
        visualDensity: VisualDensity.compact,
      ),
      // v1.0：界面偏好（涨跌配色 / 字号）通过 UiScope 向下提供；主题本身不重建。
      builder: (context, child) => UiScope(
        settings: widget.controller.ui,
        child: child ?? const SizedBox.shrink(),
      ),
      home: _RootGate(
        controller: widget.controller,
        dbPath: widget.dbPath,
        onboardingOverride: widget.onboardingOverride,
      ),
    );
  }
}

/// 首屏门卫：决定显示「首次使用向导」还是主界面。加载期间显示启动占位。
class _RootGate extends StatefulWidget {
  const _RootGate({required this.controller, this.dbPath, this.onboardingOverride});
  final AppController controller;
  final String? dbPath;
  final bool? onboardingOverride;

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  bool? _showOnboarding;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    bool show;
    if (widget.onboardingOverride != null) {
      show = widget.onboardingOverride!;
    } else {
      try {
        show = await widget.controller.needsOnboarding();
      } catch (_) {
        show = false;
      }
    }
    if (!mounted) return;
    setState(() => _showOnboarding = show);
  }

  @override
  Widget build(BuildContext context) {
    final show = _showOnboarding;
    if (show == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (show) {
      return OnboardingPage(
        controller: widget.controller,
        onComplete: () {
          if (mounted) setState(() => _showOnboarding = false);
        },
      );
    }
    return AppShell(controller: widget.controller, dbPath: widget.dbPath);
  }
}

class _Destination {
  const _Destination(this.label, this.icon);
  final String label;
  final IconData icon;
}

const _destinations = <_Destination>[
  _Destination('组合', Icons.pie_chart_outline),
  _Destination('决策', Icons.dashboard_outlined),
  _Destination('复盘', Icons.show_chart),
  _Destination('数据', Icons.storage_outlined),
  _Destination('参数', Icons.tune_outlined),
  _Destination('更多', Icons.more_horiz),
];

/// 响应式外壳：宽屏左侧导航栏，窄屏底部导航栏（三端复用同一套页面）。
///
/// v1.0 Wave 5：一级入口 9 → 6；`Ctrl+1..6` 切页、`F5` 同步、`Ctrl+F` 聚焦当前页搜索、
/// `Esc` 关最上层弹窗/抽屉，全部在本层用 `CallbackShortcuts` 统一挂。
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, this.dbPath});
  final AppController controller;
  final String? dbPath;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = NavPage.portfolio;
  late final List<Widget> _pages;
  final FocusNode _shellFocus = FocusNode(debugLabel: 'app-shell');

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    _pages = [
      PortfolioPage(controller: c, onOpenPage: _open),
      DecisionPage(controller: c, onOpenPage: _open),
      ReviewPage(controller: c, onOpenPage: _open),
      DataPage(controller: c, onOpenPage: _open),
      ParamsPage(controller: c),
      MorePage(controller: c, dbPath: widget.dbPath),
    ];
  }

  @override
  void dispose() {
    _shellFocus.dispose();
    super.dispose();
  }

  void _open(int i) => setState(() => _index = i);

  /// F5：同步行情并计算。执行中直接忽略（不让快捷键排队叠任务）。
  void _syncNow() {
    if (widget.controller.busy) return;
    widget.controller.syncAndCalc();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => _open(NavPage.portfolio),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => _open(NavPage.decision),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => _open(NavPage.review),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => _open(NavPage.data),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () => _open(NavPage.params),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () => _open(NavPage.more),
        const SingleActivator(LogicalKeyboardKey.f5): _syncNow,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            SearchFocusRegistry.focus(_index),
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop(),
      },
      // autofocus 让快捷键在没有焦点时也能生效；焦点可见性用默认 focusColor + 外框。
      child: Focus(
        focusNode: _shellFocus,
        autofocus: true,
        child: _buildShell(context),
      ),
    );
  }

  Widget _buildShell(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        final page = IndexedStack(index: _index, children: _pages);
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  // 6 个入口：窗口不够高时只给选中项显示文字，避免标签被挤成两行/溢出。
                  labelType: constraints.maxHeight >= 720
                      ? NavigationRailLabelType.all
                      : NavigationRailLabelType.selected,
                  leading: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Icon(Icons.grid_on, size: 32),
                  ),
                  trailing: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Tooltip(
                          message: widget.dbPath ?? '',
                          child: const Icon(Icons.storage, size: 18, color: Colors.grey),
                        ),
                        IconButton(
                          tooltip: '关于 $kAppName',
                          iconSize: 18,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.info_outline, color: Colors.grey),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => AboutPage(dbPath: widget.dbPath)),
                          ),
                        ),
                        Text(kAppVersionLabel, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                      ],
                    ),
                  ),
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        label: Text(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: page),
                      AppStatusBar(controller: widget.controller),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return Scaffold(
          body: Column(
            children: [
              Expanded(child: page),
              AppStatusBar(controller: widget.controller),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            // 6 个入口时窄屏仍只给选中项显示文字，保证 400 宽度下不挤成两行。
            labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
            destinations: [
              for (final d in _destinations) NavigationDestination(icon: Icon(d.icon), label: d.label),
            ],
          ),
        );
      },
    );
  }
}


