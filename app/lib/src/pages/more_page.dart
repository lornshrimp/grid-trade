// 「更多」页（v1.0 Wave 5，需求 4.3）：一级导航从 9 个收敛到 6 个后，
// 低频入口都放这里 —— 历史网格 / 回测 / 帮助 / 关于 四张卡片 + 设置区（字号 / 涨跌配色 / 数据目录）。
//
// 这些页面此前挂在侧栏第 7、8、9 项，一次都点不到的居多；合成「更多」后侧栏只留 6 项，
// 但功能一个没少（卡片 push 原页面），并且把「设置」从「关于页里翻」提到一级可见。
// v1.0.3：「建议版本」改名为「历史网格」（采纳动作已挪到「决策 → 明细 → 采纳当前网格」，这里只看历史）。

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../app_info.dart';
import '../format.dart';
import '../trade_colors.dart';
import '../ui_settings.dart';
import '../widgets/top_toast.dart';
import 'about_page.dart';
import 'backtest_page.dart';
import 'grid_history_page.dart';
import 'help_page.dart';

class MorePage extends StatefulWidget {
  const MorePage({super.key, required this.controller, this.dbPath});

  final AppController controller;
  final String? dbPath;

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() {}); // 回到本页时刷新设置回显
  }

  String get _dataDir {
    final p = widget.dbPath;
    if (p == null || p.isEmpty) return kDataDirHint;
    return File(p).parent.path;
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final ui = context.uiSettingsOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('更多'), centerTitle: false, toolbarHeight: 56, titleTextStyle: Theme.of(context).textTheme.headlineSmall),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text('工具', style: tt.titleMedium),
          const SizedBox(height: 8),
          _entry(
            key: const Key('more-grid-history'),
            icon: Icons.history_outlined,
            title: '历史网格',
            subtitle: '已采纳的网格版本（「需调整」的对比基准）',
            onTap: () => _push(GridHistoryPage(controller: widget.controller)),
          ),
          _entry(
            key: const Key('more-backtest'),
            icon: Icons.biotech_outlined,
            title: '回测',
            subtitle: '用历史行情验证网格参数（不改动当前参数）',
            onTap: () => _push(BacktestPage(controller: widget.controller)),
          ),
          _entry(
            key: const Key('more-help'),
            icon: Icons.help_outline,
            title: '帮助',
            subtitle: '指标口径、决策怎么来的、数据从哪来',
            onTap: () => _push(HelpPage(dbPath: widget.dbPath)),
          ),
          _entry(
            key: const Key('more-about'),
            icon: Icons.info_outline,
            title: '关于',
            subtitle: '$kAppName $kAppVersionLabel · 数据目录与备份',
            onTap: () => _push(AboutPage(dbPath: widget.dbPath)),
          ),
          const SizedBox(height: 20),
          Text('设置', style: tt.titleMedium),
          const SizedBox(height: 8),
          if (ui != null) ...[
            _textScaleCard(context, ui),
            const SizedBox(height: 10),
            _tradeColorCard(context, ui),
          ],
          const SizedBox(height: 10),
          _dataDirCard(context),
        ],
      ),
    );
  }

  Widget _entry({
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        key: key,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle, style: tt.bodySmall),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Widget _textScaleCard(BuildContext context, UiSettings ui) {
    final tt = Theme.of(context).textTheme;
    final labels = <double, String>{1.0: '标准', 1.12: '较大', 1.26: '更大'};
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('字号', style: tt.titleSmall),
            const SizedBox(height: 2),
            Text('只放大文字，不改变布局结构；三档都做过不溢出检查。', style: tt.bodySmall),
            const SizedBox(height: 8),
            SegmentedButton<double>(
              key: const Key('text-scale-toggle'),
              segments: [
                for (final s in UiSettings.kTextScales)
                  ButtonSegment<double>(value: s, label: Text(labels[s] ?? '$s')),
              ],
              selected: {ui.textScale},
              showSelectedIcon: false,
              onSelectionChanged: (v) async {
                await ui.setTextScale(v.first);
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _tradeColorCard(BuildContext context, UiSettings ui) {
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('涨跌配色', style: tt.titleSmall),
            const SizedBox(height: 2),
            Text('A 股习惯红涨绿跌；选了之后全应用一致（含表格、图表、导出说明）。', style: tt.bodySmall),
            const SizedBox(height: 8),
            SegmentedButton<TradeColorScheme>(
              key: const Key('more-trade-color-toggle'),
              segments: const [
                ButtonSegment<TradeColorScheme>(
                  value: TradeColorScheme.cn,
                  label: Text('红涨绿跌'),
                ),
                ButtonSegment<TradeColorScheme>(
                  value: TradeColorScheme.intl,
                  label: Text('绿涨红跌'),
                ),
              ],
              selected: {ui.tradeColorScheme},
              showSelectedIcon: false,
              onSelectionChanged: (v) async {
                await ui.setTradeColorScheme(v.first);
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _dataDirCard(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('数据目录', style: tt.titleSmall),
            const SizedBox(height: 4),
            SelectableText(_dataDir, style: tt.bodySmall),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  key: const Key('more-open-datadir'),
                  onPressed: _openDataDir,
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: const Text('打开目录'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  key: const Key('more-about-link'),
                  onPressed: () => _push(AboutPage(dbPath: widget.dbPath)),
                  icon: const Icon(Icons.backup_outlined, size: 18),
                  label: const Text('备份与恢复'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDataDir() async {
    final raw = widget.dbPath;
    try {
      final dir = (raw != null && raw.isNotEmpty) ? Directory(File(raw).parent.path) : Directory(kDataDirHint);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [dir.path]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [dir.path]);
      } else {
        await Process.start('xdg-open', [dir.path]);
      }
    } on Object catch (e) {
      if (mounted) showTopToast(context, '打不开目录：${fmtError(e)}', isError: true);
    }
  }
}
