// 「添加标的」弹窗：输入代码 / 名称 / 拼音在线搜索（东财搜索建议接口），
// 候选列表随输入实时过滤刷新，点击一条即返回该标的（场内股票 / 场内基金）。

import 'dart:async';

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';

class AddTrackedDialog extends StatefulWidget {
  const AddTrackedDialog({super.key, required this.controller, required this.trackedCodes});

  final AppController controller;

  /// 已在追踪中的代码（候选中标记「已追踪」并禁止重复添加）。
  final Set<String> trackedCodes;

  @override
  State<AddTrackedDialog> createState() => _AddTrackedDialogState();
}

class _AddTrackedDialogState extends State<AddTrackedDialog> {
  final _ctl = TextEditingController();
  Timer? _debounce;
  int _seq = 0;
  String _query = '';
  bool _loading = false;
  String? _error;
  List<SymbolSuggestion> _results = [];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    setState(() => _query = q);
    if (q.isEmpty) {
      _seq++;
      setState(() {
        _results = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () => _search(q));
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.controller.searchSymbols(q);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = [];
        _loading = false;
        _error = '搜索失败：${redactErrorMessage(e)}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('添加标的'),
      content: SizedBox(
        width: 540,
        height: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _ctl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: '输入代码 / 名称 / 拼音，如 600519、茅台、gzmt',
                isDense: true,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : null,
              ),
              onChanged: _onChanged,
              onSubmitted: (v) {
                final q = v.trim();
                if (q.isNotEmpty) {
                  _debounce?.cancel();
                  _search(q);
                }
              },
            ),
            const SizedBox(height: 6),
            Text('仅列出沪深场内股票与场内基金（ETF / LOF）；点击一条即加入追踪并自动同步行情、重算。', style: tt.bodySmall),
            const SizedBox(height: 8),
            Expanded(child: _resultsView(context)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
      ],
    );
  }

  Widget _resultsView(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    if (_query.isEmpty) {
      return Center(
        child: Text('输入关键词开始搜索（支持代码、中文名称、拼音首字母）', style: tt.bodySmall, textAlign: TextAlign.center),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: tt.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => _search(_query), child: const Text('重试')),
          ],
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: _loading
            ? const CircularProgressIndicator()
            : Text('没有匹配的场内股票 / 场内基金', style: tt.bodySmall),
      );
    }
    return ListView.separated(
      itemCount: _results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (ctx, i) {
        final s = _results[i];
        final added = widget.trackedCodes.contains(s.code);
        return ListTile(
          dense: true,
          enabled: !added,
          onTap: added ? null : () => Navigator.of(context).pop(s),
          title: Text('${s.code}  ${s.name}'),
          subtitle: Text(
            '${s.typeLabel}${s.securityTypeName.isEmpty || s.securityTypeName == s.typeLabel || s.securityTypeName == '基金' ? '' : ' · ${s.securityTypeName}'}',
            style: tt.bodySmall,
          ),
          trailing: added
              ? Chip(
                  label: Text('已追踪', style: Theme.of(context).textTheme.labelSmall),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                )
              : const Icon(Icons.add_circle_outline, size: 20),
        );
      },
    );
  }
}