// 关于页（v0.7 2.2）：只放「换机 / 报问题 / 自己忘了这是哪个版本」时真正会看的东西。
//
// 四块内容：身份 / 数据 / 边界 / 依赖。不做反馈渠道、二维码、许可证全文、致谢名单——
// 自用定位下自己就是客服（见 .kiro/specs/v0.7-brand-identity/design.md §2.4）。
//
// 入口：宽屏左侧导航栏底部的 ⓘ 按钮、帮助页底部的「关于本应用」。

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app_info.dart';
import '../format.dart';
import '../trade_colors.dart';
import '../ui_settings.dart';
import '../widgets/top_toast.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, this.dbPath});

  /// 运行期真实数据库路径；传 null 时数据块只显示 `kDataDirHint` 兜底文案。
  final String? dbPath;

  /// 数据目录：能拿到 dbPath 就取它的父目录（7.3 要求与真实路径一致）。
  String get dataDir {
    final p = dbPath;
    if (p == null || p.isEmpty) return kDataDirHint;
    return File(p).parent.path;
  }

  Future<void> _openDataDir(BuildContext context) async {
    final raw = dbPath;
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
      if (context.mounted) showTopToast(context, '打不开文件夹：${fmtError(e)}', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---------- 身份 ----------
                _Block(
                  title: '身份',
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/brand/logo_1024.png',
                          width: 64,
                          height: 64,
                          filterQuality: FilterQuality.high,
                          errorBuilder: (_, _, _) => Container(
                            width: 64,
                            height: 64,
                            color: cs.primaryContainer,
                            child: Icon(Icons.grid_on, size: 34, color: cs.onPrimaryContainer),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(kAppName, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(kAppTagline, style: tt.bodyMedium),
                            const SizedBox(height: 6),
                            Text(kVersionLine, style: tt.bodySmall),
                            Text('构建于 $kBuildDate · 安装目录 GridTrade', style: tt.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ---------- 数据 ----------
                _Block(
                  title: '数据',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(dataDir, style: tt.bodySmall?.copyWith(fontFamily: 'Consolas')),
                      const SizedBox(height: 2),
                      Text(
                        dataDir == kDataDirHint ? '数据目录（未确定实际路径时的默认位置）' : '数据目录（真实路径）',
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _openDataDir(context),
                            icon: const Icon(Icons.folder_open, size: 18),
                            label: const Text('打开文件夹'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '本机 SQLCipher 加密存储，密钥由系统凭据保护；不上传服务器、无遥测。',
                              style: tt.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ---------- 显示设置（v1.0：无 UiScope 的纯组件测试里不出现） ----------
                if (context.uiSettingsOrNull != null)
                  _Block(
                    title: '显示设置',
                    child: _DisplaySettings(ui: context.uiSettingsOrNull!),
                  ),

                // ---------- 边界 ----------
                _Block(
                  title: '边界',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '只做盘后计算与复盘：给出「今天该不该加减仓、加多少」的参考，接券商、下单、成交确认都不在范围内。',
                        style: tt.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cs.errorContainer.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '不构成投资建议，也不提供投资顾问服务；据此交易的风险与后果自负。',
                          style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),

                // ---------- 依赖 ----------
                _Block(
                  title: '依赖（排查环境用）',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _kv(context, 'Dart / 引擎', Platform.version),
                      _kv(context, 'drift', kDriftVersion),
                      _kv(context, 'sqlite3（编译源 SQLCipher）', kSqlite3Version),
                      _kv(context, 'cryptography', kCryptographyVersion),
                      const SizedBox(height: 4),
                      Text(
                        '依赖版本是构建时的快照（随 app/pubspec.lock），由 app_info_test 校验；'
                        'Dart 与平台信息取自运行期。',
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 4),
                Text(
                  '源码以 MIT 许可公开；第三方组件（微软 VC 运行库、Inno Setup 语言文件等）不在 MIT 范围内，见仓库 THIRD_PARTY_NOTICES.md。',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 168, child: Text(k, style: tt.bodySmall)),
          Expanded(child: SelectableText(v, style: tt.bodySmall?.copyWith(fontFamily: 'Consolas'))),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: cs.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

/// 显示设置（v1.0 1.3，DEC-008）：涨跌配色切换 + 一行实时预览。
class _DisplaySettings extends StatelessWidget {
  const _DisplaySettings({required this.ui});

  final UiSettings ui;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final trade = context.trade;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('涨跌配色', style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    '只影响「涨 / 跌」相关的颜色（盈亏、收益率、买卖动作）；体检结论与错误提示的颜色不受影响。',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SegmentedButton<TradeColorScheme>(
              key: const Key('trade-color-toggle'),
              showSelectedIcon: false,
              segments: [
                for (final s in TradeColorScheme.values)
                  ButtonSegment<TradeColorScheme>(value: s, label: Text(s.label)),
              ],
              selected: {ui.tradeColorScheme},
              onSelectionChanged: (sel) async {
                final next = sel.first;
                await ui.setTradeColorScheme(next);
                if (context.mounted) showTopToast(context, '涨跌配色已切换为「${next.label}」');
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('预览', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            Text('涨 +2.35%', style: tt.bodyMedium?.copyWith(color: trade.up, fontWeight: FontWeight.w700)),
            Text('跌 −1.80%', style: tt.bodyMedium?.copyWith(color: trade.down, fontWeight: FontWeight.w700)),
            Text('平 0.00%', style: tt.bodyMedium?.copyWith(color: trade.flat, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 12),
        // v1.0 Wave 5（需求 9.1）：字号三档。与「更多」页的设置区同一份 ui.text_scale。
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('字号', style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    '只放大文字，不改变布局结构；标准 / 较大 / 更大三档都做过不溢出检查。',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SegmentedButton<double>(
              key: const Key('text-scale-toggle-about'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<double>(value: 1.0, label: Text('标准')),
                ButtonSegment<double>(value: 1.12, label: Text('较大')),
                ButtonSegment<double>(value: 1.26, label: Text('更大')),
              ],
              selected: {ui.textScale},
              onSelectionChanged: (sel) async {
                await ui.setTextScale(sel.first);
                if (context.mounted) showTopToast(context, '字号已切换');
              },
            ),
          ],
        ),
      ],
    );
  }
}
