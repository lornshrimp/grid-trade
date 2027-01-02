import 'dart:io';

import 'package:data/data.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey, HardwareKeyboard, KeyEvent, KeyDownEvent, KeyRepeatEvent;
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
import 'src/theme/app_theme.dart';
import 'src/theme/tokens.dart';
import 'src/ui_settings.dart';
import 'src/widgets/status_bar.dart';
import 'src/widgets/loading/track_loading.dart';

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
    final controller = AppController(db, dbPath: path, dbKey: key);
    // v1.3 需求 2.3：首帧前读回 ui.theme_mode，首帧即为用户偏好（不出现先浅色再跳暗色）。
    try {
      await controller.ui.load();
    } catch (_) {
      // 读偏好失败不阻断启动：ui 保持默认（跟随系统）。
    }
    return (controller: controller, dbPath: path);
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
            theme: appTheme(),
            darkTheme: appTheme(brightness: Brightness.dark),
            themeMode: ThemeMode.system,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline, size: 48),
                        const SizedBox(height: 16),
                        Text('无法打开加密数据库', style: Theme.of(context).textTheme.headlineSmall),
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
            ),
          );
        }
        return MaterialApp(
          title: kAppName,
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          darkTheme: appTheme(brightness: Brightness.dark),
          themeMode: ThemeMode.system,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const TrackSpinner(size: TrackSpinnerSize.block),
                    const SizedBox(height: 16),
                    const Text('正在打开加密数据库…'),
                    const SizedBox(height: 6),
                    Text('首次启动会加密迁移明文旧库，可能需要约 30 秒',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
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
    final ui = widget.controller.ui;
    // v1.3（DEC-048）：外观偏好变化时 MaterialApp 重建 → themeMode / darkTheme 即时生效；
    // 首帧用 ui.themeMode（_open 已在 runApp 之前 load 完 ui.theme_mode），不出现「先浅后暗」的闪烁。
    return ListenableBuilder(
      listenable: ui,
      builder: (context, _) => MaterialApp(
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        darkTheme: appTheme(brightness: Brightness.dark),
        themeMode: ui.themeMode,
        // v1.0：界面偏好（涨跌配色 / 字号）通过 UiScope 向下提供。
        builder: (context, child) => UiScope(
          settings: ui,
          child: child ?? const SizedBox.shrink(),
        ),
        home: _RootGate(
          controller: widget.controller,
          dbPath: widget.dbPath,
          onboardingOverride: widget.onboardingOverride,
        ),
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
      return const Scaffold(body: TrackLoading());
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

  /// 侧栏选中项指示条定位用：选中图标的 key + 侧栏 Stack 的 key（v1.2 4.1）。
  final _railKey = GlobalKey();
  final _railStackKey = GlobalKey();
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

  /// `Ctrl+1..6` 的按键映射（覆盖主键盘与小键盘；Windows 上注入/输入法的 Ctrl 可能是
  /// generic `control` 或左右独立键，故不用 [SingleActivator] 判断修饰键）。
  static final Map<LogicalKeyboardKey, int> _ctrlDigitPages = <LogicalKeyboardKey, int>{
    LogicalKeyboardKey.digit1: NavPage.portfolio,
    LogicalKeyboardKey.digit2: NavPage.decision,
    LogicalKeyboardKey.digit3: NavPage.review,
    LogicalKeyboardKey.digit4: NavPage.data,
    LogicalKeyboardKey.digit5: NavPage.params,
    LogicalKeyboardKey.digit6: NavPage.more,
    LogicalKeyboardKey.numpad1: NavPage.portfolio,
    LogicalKeyboardKey.numpad2: NavPage.decision,
    LogicalKeyboardKey.numpad3: NavPage.review,
    LogicalKeyboardKey.numpad4: NavPage.data,
    LogicalKeyboardKey.numpad5: NavPage.params,
    LogicalKeyboardKey.numpad6: NavPage.more,
  };

  /// 主键盘 1..6 / 小键盘 1..6（SingleActivator 兜底绑定用）。
  static const List<LogicalKeyboardKey> _ctrlDigitKeys = <LogicalKeyboardKey>[
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
  ];
  static const List<LogicalKeyboardKey> _ctrlNumpadKeys = <LogicalKeyboardKey>[
    LogicalKeyboardKey.numpad1,
    LogicalKeyboardKey.numpad2,
    LogicalKeyboardKey.numpad3,
    LogicalKeyboardKey.numpad4,
    LogicalKeyboardKey.numpad5,
    LogicalKeyboardKey.numpad6,
  ];

  /// Ctrl 是否按下（左/右/generic 三种键位都认）。真机上 `isControlPressed` 只看左右键，
  /// 而某些输入通道只上报 generic `control`，所以这里额外兜一层。
  static bool _ctrlDown() {
    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed) return true;
    final pressed = hw.logicalKeysPressed;
    return pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.control);
  }

  /// 带修饰键的快捷键走原始按键回调（可靠），无修饰键的 F5 / Esc 仍交给 [CallbackShortcuts]。
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    if (!_ctrlDown()) return KeyEventResult.ignored;
    final page = _ctrlDigitPages[event.logicalKey];
    if (page != null) {
      _open(page);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyF) {
      SearchFocusRegistry.focus(_index);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// F5：同步行情并计算。执行中直接忽略（不让快捷键排队叠任务）。
  void _syncNow() {
    if (widget.controller.busy) return;
    widget.controller.syncAndCalc();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        // 带 Ctrl 的组合首先走 [_onKeyEvent]（真机上 generic control / 小键盘要单独认）；
        // 这里再挂一份 SingleActivator 作兜底，两条路径任一命中即可，互不冲突。
        for (var i = 0; i < 6; i++) ...{
          SingleActivator(_ctrlDigitKeys[i], control: true): () => _open(i),
          SingleActivator(_ctrlNumpadKeys[i], control: true): () => _open(i),
        },
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            SearchFocusRegistry.focus(_index),
        const SingleActivator(LogicalKeyboardKey.f5): _syncNow,
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop(),
      },
      // autofocus 让快捷键在没有焦点时也能生效；焦点可见性用默认 focusColor + 外框。
      child: Focus(
        focusNode: _shellFocus,
        autofocus: true,
        onKeyEvent: _onKeyEvent,
        child: _buildShell(context),
      ),
    );
  }

  Widget _buildShell(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        final page = IndexedStack(index: _index, children: _pages);
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                // v1.2（需求 4.1–4.3）：68px 细栏、白底、右侧 1px border、选中左 3px primary 指示条；
                // 仍是 NavigationRail，6 项顺序与快捷键不变。
                Container(
                  width: 68,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    border: Border(right: BorderSide(color: cs.outline)),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Icon(Icons.grid_on, size: 28, color: cs.primary),
                      ),
                      Expanded(
                        // 选中项左侧 3px 主色指示条：用选中图标的 key 定位，随窗口缩放/项数自动同步。
                        child: Stack(
                          key: _railStackKey,
                          children: [
                            Positioned.fill(
                              child: NavigationRail(
                                key: const Key('app-rail'),
                                backgroundColor: cs.surface,
                                selectedIndex: _index,
                                onDestinationSelected: (i) => setState(() => _index = i),
                                // 6 个入口：窗口不够高时只给选中项显示文字，避免标签被挤成两行/溢出。
                                labelType: constraints.maxHeight >= 720
                                    ? NavigationRailLabelType.all
                                    : NavigationRailLabelType.selected,
                                minWidth: 68,
                                minExtendedWidth: 68,
                                selectedIconTheme: IconThemeData(size: 20, color: cs.primary),
                                unselectedIconTheme:
                                    IconThemeData(size: 20, color: cs.onSurfaceVariant),
                                selectedLabelTextStyle: TextStyle(
                                  fontSize: V2Type.label,
                                  fontWeight: FontWeight.w600,
                                  color: cs.primary,
                                  fontFamilyFallback: kV2FontFallback,
                                ),
                                unselectedLabelTextStyle: TextStyle(
                                  fontSize: V2Type.label,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurfaceVariant,
                                  fontFamilyFallback: kV2FontFallback,
                                ),
                                indicatorColor: cs.primary.withValues(alpha: 0.10),
                                indicatorShape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(V2Radius.sm)),
                                ),
                                destinations: [
                                  for (var i = 0; i < _destinations.length; i++)
                                    NavigationRailDestination(
                                      icon: Icon(_destinations[i].icon, size: 20),
                                      selectedIcon: KeyedSubtree(
                                        key: _railKey,
                                        child: Icon(_destinations[i].icon, size: 20),
                                      ),
                                      label: Text(_destinations[i].label),
                                    ),
                                ],
                              ),
                            ),
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: 68,
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _RailBarPainter(_railKey, _railStackKey, cs.primary),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Tooltip(
                              message: widget.dbPath ?? '',
                              child: Icon(Icons.storage, size: 18, color: cs.onSurfaceVariant),
                            ),
                            IconButton(
                              tooltip: '关于 $kAppName',
                              iconSize: 18,
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.info_outline, color: cs.onSurfaceVariant),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(builder: (_) => AboutPage(dbPath: widget.dbPath)),
                              ),
                            ),
                            Text(kAppVersionLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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

/// 侧栏选中项左侧 3px 主色指示条（v1.2 4.1）。
/// 位置由「选中图标」相对侧栏 Stack 的坐标决定；找不到时静默不画，不影响导航。
class _RailBarPainter extends CustomPainter {
  _RailBarPainter(this.iconKey, this.stackKey, this.color);

  final GlobalKey iconKey;
  final GlobalKey stackKey;

  /// v1.3：选中指示条颜色来自当前主题 `cs.primary`（暗色下取暗色主色）。
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final iconBox = iconKey.currentContext?.findRenderObject() as RenderBox?;
    final stackBox = stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (iconBox == null || stackBox == null || !iconBox.hasSize || !stackBox.hasSize) return;
    final iconTopLeft = iconBox.localToGlobal(Offset.zero, ancestor: stackBox);
    // 以图标矩形向上下各扩到该项的可视胶囊高度（图标 20 + 上下各 8 = 36）。
    final top = (iconTopLeft.dy - 8).clamp(0.0, size.height);
    final h = (iconBox.size.height + 16).clamp(0.0, size.height - top);
    final rect = Rect.fromLTWH(0, top, 3, h);
    canvas.drawRRect(
      RRect.fromRectAndCorners(rect,
          topRight: const Radius.circular(2), bottomRight: const Radius.circular(2)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RailBarPainter oldDelegate) => true;
}
