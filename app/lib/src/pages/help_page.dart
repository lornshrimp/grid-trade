// 帮助页（v0.6 UX2-10）：一句话定位 + 一张流程图 + 5 条常见问题 + 术语表。
//
// 内容全部是本地静态文案，不联网；术语表与页面里的 InfoTip 共用 `terms.dart`，避免两套说法。
// 支持带上下文进入：从决策台点「帮助」时高亮「决策是怎么来的」一节（见 `kHelpFocus`）。

import 'package:material_ui/material_ui.dart';

import '../app_info.dart';
import '../terms.dart';
import 'about_page.dart';

/// 带上下文进入帮助页时高亮的章节 id（`decision` / `params` / `data` / `review`）。
final ValueNotifier<String?> kHelpFocus = ValueNotifier<String?>(null);

class HelpPage extends StatefulWidget {
  const HelpPage({super.key, this.dbPath});

  /// 运行期数据库路径，透传给关于页用于展示真实数据目录（v0.7 4.1）。
  final String? dbPath;

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  @override
  void initState() {
    super.initState();
    kHelpFocus.addListener(_onFocus);
  }

  @override
  void dispose() {
    kHelpFocus.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final focus = kHelpFocus.value;
    return Scaffold(
      appBar: AppBar(title: const Text('帮助')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('这个应用在做什么', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  '它帮你把「今天该不该加减仓、加多少」算出来：你只需要维护跟踪的标的（和可选的交易记录），'
                  '它每天盘后按一套网格规则给出建议，并告诉你这份建议是哪天的数据算的。',
                  style: tt.bodyMedium,
                ),
                const SizedBox(height: 18),
                _Section(
                  id: 'flow',
                  title: '数据怎么变成建议（一张图）',
                  highlighted: focus == 'flow',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, s) in const [
                        ('行情与交易日历', '公开行情接口自动获取，只取完整交易日'),
                        ('持仓与账户', '有交易记录就按流水还原；没有记录也可以只看关注标的'),
                        ('指标 → 阈值 → 决策', '逐日算出每涨/每跌、买卖量、建底仓与具体金额'),
                        ('动作', '决策台 / 盘后简报 → 复制委托 → 自己去券商下单'),
                      ].indexed) ...[
                        if (i > 0) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Icon(Icons.arrow_downward, size: 16, color: Theme.of(context).colorScheme.primary)),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 26, child: Text('${i + 1}.', style: tt.bodySmall)),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.$1, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                  Text(s.$2, style: tt.bodySmall),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                _Section(
                  id: 'decision',
                  title: '决策是怎么来的',
                  highlighted: focus == 'decision',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '每个交易日收盘后，对每只跟踪标的算三件事：现在贵不贵（估值水位）、持仓赚多少（收益率）、还能投多少（可用金额）。'
                        '三者决定「加仓 / 减仓 / 建底仓 / 不动」，以及具体股数与金额。',
                        style: tt.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '所以同一天不同标的的建议可能完全不同，也不存在「一个百分比走天下」——点任意一行的 `?` 能看到具体口径。',
                        style: tt.bodySmall,
                      ),
                    ],
                  ),
                ),
                _Section(
                  id: 'faq',
                  title: '常见问题',
                  highlighted: focus == 'faq',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (q, a) in const [
                        ('我没有交易记录，能用吗？', '能。点「添加标的」搜代码或名称，同步一次就能看到每天的建议；以后有流水再导入即可。'),
                        ('为什么今天全是「不动」？', '价格在水位区间内、还没触到格距就会是「不动」；也可能是行情没更新，看顶部横幅提示。'),
                        ('建议里的价格和券商显示不一样？', '建议价是「收盘价 × 每涨/每跌」的参考委托价，用于挂单参考，不是预测成交价。'),
                        ('改参数会影响历史吗？', '会按新参数重算指标/阈值/决策三层；已采纳的历史网格保留，作为「需调整」的对比基准。'),
                        ('数据存在哪里？', '只在本机加密数据库里（密钥由 Windows 凭据保护），不上传；可随时做加密备份。'),
                      ]) ...[
                        Text(q, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(a, style: tt.bodySmall),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
                _Section(
                  id: 'terms',
                  title: '术语表',
                  highlighted: focus == 'terms',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in kTerms.entries) ...[
                        Text(e.value.display, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(e.value.definition, style: tt.bodySmall),
                        if (e.value.misuse != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text('常见误解：${e.value.misuse}', style: tt.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                          ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text('版本 $kVersionLine · 说明内容与界面共用同一份术语表', style: tt.bodySmall),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => AboutPage(dbPath: widget.dbPath)),
                      ),
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: const Text('关于本应用'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.id, required this.title, required this.child, this.highlighted = false});

  final String id;
  final String title;
  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        key: ValueKey('help-$id'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: highlighted ? cs.primaryContainer.withValues(alpha: 0.35) : null,
          border: Border.all(color: highlighted ? cs.primary : cs.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                if (highlighted)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('你刚问的', style: Theme.of(context).textTheme.labelSmall),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
