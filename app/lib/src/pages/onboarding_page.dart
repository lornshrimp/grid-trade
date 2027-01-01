// 首次使用向导：三条上手路径（一键体验 / 导入自己的交易记录 / 先随便看看）。
//
// 设计原则（v0.5）：不假设用户有作者那份 PBIX 报表或交易流水 Excel。
//   - 「一键体验」：添加 3 只常见 ETF → 同步真实行情 → 计算，零文件也能看到决策结果；
//   - 「我有交易记录」：文件选择器 + 通用列名识别（券商导出即可），并提供模板下载；
//   - 「先随便看看」：跳过向导，之后在「数据管理」补。
// 数据全部保存在本机加密数据库；已有数据的老用户不会弹出（见 AppController.needsOnboarding）。

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../app_info.dart';

enum _Stage { choose, excel, sync, done }

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.controller, required this.onComplete});

  final AppController controller;
  final VoidCallback onComplete;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _tradesPath = TextEditingController();
  _Stage _stage = _Stage.choose;
  bool _initializing = true;
  int _trades = 0;
  int _tracked = 0;
  int _decisions = 0;
  String? _note;
  bool _noteIsError = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _tradesPath.dispose();
    super.dispose();
  }

  int get _stepIndex => switch (_stage) {
        _Stage.choose || _Stage.excel => 0,
        _Stage.sync => 1,
        _Stage.done => 2,
      };

  Future<void> _refreshCounts() async {
    final c = await widget.controller.onboardingCounts();
    if (!mounted) return;
    setState(() {
      _trades = c.trades;
      _tracked = c.tracked;
      _decisions = c.decisions;
    });
  }

  Future<void> _init() async {
    await _refreshCounts();
    if (!mounted) return;
    setState(() {
      _initializing = false;
      // 老用户（已有数据）直接落到同步/完成页，避免让他重走入口
      if (_decisions > 0) {
        _stage = _Stage.done;
      } else if (_trades > 0) {
        _stage = _Stage.sync;
      }
    });
  }

  void _setNote(String? msg, bool isError) {
    if (!mounted) return;
    setState(() {
      _note = msg;
      _noteIsError = isError;
    });
  }

  Future<void> _pickFile() async {
    if (widget.controller.busy) return;
    const group = XTypeGroup(label: 'Excel 工作簿', extensions: ['xlsx']);
    final picked = await openFile(acceptedTypeGroups: const [group]);
    if (picked == null || !mounted) return;
    _tradesPath.text = picked.path;
    setState(() {
      _stage = _Stage.excel;
      _note = null;
    });
  }

  Future<void> _downloadTemplate() async {
    await widget.controller.exportTradeTemplate();
    _setNote(widget.controller.message, widget.controller.messageIsError);
  }

  Future<void> _import() async {
    if (widget.controller.busy) return;
    final path = _tradesPath.text.trim();
    if (path.isEmpty) {
      _setNote('还没有选择文件：请点「选择 Excel 文件…」', true);
      return;
    }
    if (!File(path).existsSync()) {
      _setNote('未找到文件：$path。请重新选择。', true);
      return;
    }
    _setNote(null, false);
    await widget.controller.importTradesExcel(path);
    await _refreshCounts();
    final ok = !widget.controller.messageIsError;
    _setNote(widget.controller.message, widget.controller.messageIsError);
    if (ok && mounted) setState(() => _stage = _Stage.sync);
  }

  Future<void> _demo() async {
    if (widget.controller.busy) return;
    _setNote(null, false);
    await widget.controller.loadDemoWatchlist();
    await _refreshCounts();
    final ok = !widget.controller.messageIsError;
    _setNote(widget.controller.message, widget.controller.messageIsError);
    if (ok && mounted) setState(() => _stage = _Stage.done);
  }

  Future<void> _sync() async {
    if (widget.controller.busy) return;
    _setNote(null, false);
    await widget.controller.syncAndCalc();
    await _refreshCounts();
    final ok = !widget.controller.messageIsError;
    _setNote(widget.controller.message, widget.controller.messageIsError);
    if (ok && mounted) setState(() => _stage = _Stage.done);
  }

  Future<void> _finish() async {
    if (widget.controller.busy) return;
    await widget.controller.completeOnboarding();
    widget.onComplete();
  }

  Future<void> _skip() async {
    if (widget.controller.busy) return;
    await widget.controller.completeOnboarding();
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                if (_initializing) return const Center(child: CircularProgressIndicator());
                final busy = widget.controller.busy;
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              'assets/brand/logo_1024.png',
                              width: 48,
                              height: 48,
                              filterQuality: FilterQuality.high,
                              // 资产缺失时退回图标，向导本身不能因为一张图打不开而崩。
                              errorBuilder: (_, _, _) => Container(
                                width: 48,
                                height: 48,
                                color: cs.primaryContainer,
                                child: Icon(Icons.grid_on, size: 28, color: cs.onPrimaryContainer),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('欢迎使用 $kAppName', style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                                Text('$kAppVersionLabel · $kAppTagline', style: tt.bodySmall),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: busy ? null : _skip,
                            child: const Text('跳过向导，稍后设置'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _stepBar(context),
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (busy) ...[
                                LinearProgressIndicator(minHeight: 3, value: widget.controller.busyProgress?.clamp(0.0, 1.0)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(widget.controller.busyLabel ?? '处理中…', style: tt.bodySmall)),
                                  ],
                                ),
                                const SizedBox(height: 12),
                              ],
                              switch (_stage) {
                                _Stage.choose => _buildChoose(context, busy),
                                _Stage.excel => _buildExcel(context, busy),
                                _Stage.sync => _buildSync(context, busy),
                                _Stage.done => _buildDone(context, busy),
                              },
                              if (_note != null && _note!.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: _noteIsError ? cs.errorContainer : cs.secondaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: SelectableText(
                                    _note!,
                                    style: tt.bodySmall?.copyWith(color: _noteIsError ? cs.onErrorContainer : cs.onSecondaryContainer),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '本地优先：数据只保存在本机 SQLCipher 加密数据库（密钥由 Windows 凭据保护），不上传服务器；行情来自公开行情接口（腾讯优先、东方财富备用）。\n'
                        '应用版本 $kVersionLine',
                        style: tt.bodySmall,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final current = _stepIndex;
    Widget item(int i, String label, IconData icon) {
      final active = current == i;
      final done = current > i;
      final fg = active ? cs.onPrimary : (done ? cs.primary : cs.onSurfaceVariant);
      final bg = active ? cs.primary : (done ? cs.primaryContainer : cs.surfaceContainerHighest);
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
          child: Row(
            children: [
              Icon(done ? Icons.check_circle_outline : icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Flexible(child: Text('${i + 1}. $label', style: TextStyle(color: fg, fontWeight: active || done ? FontWeight.w600 : FontWeight.normal), overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        item(0, '准备数据（三选一）', Icons.tune),
        const SizedBox(width: 8),
        item(1, '同步行情并计算', Icons.cloud_download_outlined),
        const SizedBox(width: 8),
        item(2, '进入应用', Icons.check_circle_outline),
      ],
    );
  }

  Widget _buildChoose(BuildContext context, bool busy) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('第 1 步：先选一条开始的路', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text('不需要 Power BI，也不需要整理成我们指定的表格：任选一条即可，之后都能在应用里继续调。', style: tt.bodyMedium),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 780;
          final cards = [
            _entryCard(
              context,
              icon: Icons.rocket_launch_outlined,
              badge: '推荐',
              title: '一键体验',
              desc: '用 3 只常见 ETF（沪深300 / 中证500 / 创业板）走一遍完整流程，不需要准备任何文件，约 1–2 分钟。',
              action: FilledButton.icon(
                onPressed: busy ? null : _demo,
                icon: const Icon(Icons.play_arrow),
                label: const Text('载入体验标的'),
              ),
            ),
            _entryCard(
              context,
              icon: Icons.upload_file_outlined,
              title: '我有交易记录（Excel）',
              desc: '选一个 .xlsx 文件即可：能识别常见券商的成交表，不必改成我们的格式；没有表格可以先下载模板。',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : _pickFile,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('选择 Excel 文件…'),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : _downloadTemplate,
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('下载模板'),
                  ),
                ],
              ),
            ),
            _entryCard(
              context,
              icon: Icons.visibility_outlined,
              title: '先随便看看',
              desc: '暂时什么都不导入，直接进入应用看界面；之后在「数据管理」随时补数据、加标的。',
              action: OutlinedButton.icon(
                onPressed: busy ? null : _skip,
                icon: const Icon(Icons.arrow_forward),
                label: const Text('直接进入'),
              ),
            ),
          ];
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: cards[i]),
                ],
              ],
            );
          }
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                cards[i],
              ],
            ],
          );
        }),
        const SizedBox(height: 12),
        Text('都用不上？也可以直接进入应用，用「决策台 → 添加标的」自己挑几只票开始（同样能出决策，不需要交易流水）。', style: tt.bodySmall),
      ],
    );
  }

  Widget _entryCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String desc,
    required Widget action,
    String? badge,
  }) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: badge == null ? cs.outlineVariant : cs.primary),
        borderRadius: BorderRadius.circular(12),
        color: badge == null ? null : cs.primaryContainer.withValues(alpha: 0.25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(999)),
                  child: Text(badge, style: tt.labelSmall?.copyWith(color: cs.onPrimary)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(desc, style: tt.bodySmall),
          const SizedBox(height: 12),
          action,
        ],
      ),
    );
  }

  Widget _buildExcel(BuildContext context, bool busy) {
    final tt = Theme.of(context).textTheme;
    final path = _tradesPath.text.trim();
    final name = path.isEmpty ? '' : path.split(Platform.pathSeparator).last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('第 1 步：导入你的交易流水', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(
          '已选择：${name.isEmpty ? '—' : name}\n'
          '导入会自动建立账户 / 品种维度、在线补全品种类型（股票 / 基金），并把当前持仓纳入追踪；重复导入按流水去重。',
          style: tt.bodyMedium,
        ),
        const SizedBox(height: 8),
        Text('必填列只有：日期、证券代码、名称、买卖方向、数量、价格；其余列可留空。不认识的表名/列名会给出具体提示。', style: tt.bodySmall),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: busy ? null : _import,
              icon: const Icon(Icons.upload_file),
              label: const Text('开始导入'),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : _pickFile,
              icon: const Icon(Icons.folder_open),
              label: const Text('重新选择文件'),
            ),
            TextButton.icon(
              onPressed: busy ? null : _downloadTemplate,
              icon: const Icon(Icons.description_outlined),
              label: const Text('下载模板'),
            ),
            TextButton(
              onPressed: busy ? null : () => setState(() {
                _stage = _Stage.choose;
                _note = null;
              }),
              child: const Text('返回上一步'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSync(BuildContext context, bool busy) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('第 2 步：同步行情并计算', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(
          '一键完成：交易日历（2019-05 起）→ 追踪标的及其对应指数的前复权行情（腾讯优先、东方财富备用）→ 计算指标 / 阈值 / 决策。',
          style: tt.bodyMedium,
        ),
        const SizedBox(height: 8),
        Text(
          '只同步完整交易日数据（15:30 前不含当日盘中数据）；再次点击只做增量下载与增量计算；发生除权除息时自动整只重下该标的历史并重算。首次约需 1–3 分钟，界面仍可操作。',
          style: tt.bodySmall,
        ),
        const SizedBox(height: 12),
        _countChips(),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: busy ? null : _sync,
              icon: const Icon(Icons.cloud_download_outlined),
              label: const Text('同步行情并计算'),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => setState(() {
                _stage = _Stage.choose;
                _note = null;
              }),
              child: const Text('返回上一步'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _countChips() => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          Chip(label: Text('交易流水 $_trades 行')),
          Chip(label: Text('追踪标的 $_tracked 只')),
          Chip(label: Text('决策 $_decisions 条')),
        ],
      );

  Widget _buildDone(BuildContext context, bool busy) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.celebration_outlined, size: 28),
            const SizedBox(width: 8),
            Text('设置完成', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 8),
        Text('已准备好进入应用：左侧「决策台」看当日网格建议（为什么买、买多少），「盘后简报」一页看完今天要做什么，「复盘看板」看持仓 / 市值 / 盈亏，「数据管理」可重新同步 / 维护指数关联 / 录入估值 / 加密备份。', style: tt.bodyMedium),
        const SizedBox(height: 12),
        _countChips(),
        if (_decisions == 0) ...[
          const SizedBox(height: 10),
          Text('提示：还没有产生决策行。进入应用后到「数据管理」点「同步行情并计算」；或在「决策台 → 添加标的」自己挑几只票。', style: tt.bodySmall),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: busy ? null : _finish,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('进入应用'),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => setState(() {
                _stage = _Stage.choose;
                _note = null;
              }),
              child: const Text('返回上一步'),
            ),
          ],
        ),
      ],
    );
  }
}
