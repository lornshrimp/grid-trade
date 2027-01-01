// 建议版本：生成草稿版本、看历史版本与「与上期差异」、采纳。

import 'dart:convert';

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../widgets/top_toast.dart';
import '../ui_error.dart';

class _SugData {
  _SugData({required this.versions, this.selectedId, this.items = const []});
  final List<SuggestionVersion> versions;
  final int? selectedId;
  final List<SuggestionItem> items;
}

class SuggestionsPage extends StatefulWidget {
  const SuggestionsPage({super.key, required this.controller});
  final AppController controller;

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends State<SuggestionsPage> {
  int? _selectedId;
  String _flag = 'all';
  final _note = TextEditingController();
  Future<_SugData>? _future;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    _reload();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    _note.dispose();
    super.dispose();
  }

  void _onController() {
    if (!mounted || widget.controller.busy) return;
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<_SugData> _load() async {
    final s = widget.controller.suggestions;
    final versions = await s.versions();
    if (versions.isEmpty) return _SugData(versions: versions);
    var sel = _selectedId;
    if (sel == null || !versions.any((v) => v.id == sel)) {
      // 默认选最近的 app 草稿，否则选最新版本
      sel = versions.firstWhere((v) => v.status == 'draft' && v.source == 'app', orElse: () => versions.first).id;
    }
    final items = await s.itemsOf(sel);
    return _SugData(versions: versions, selectedId: sel, items: items);
  }

  Future<void> _exportSelected() async {
    try {
      final data = await _future;
      if (data == null || data.selectedId == null || data.items.isEmpty) {
        if (mounted) showTopToast(context, '当前没有可导出的建议版本', isError: true);
        return;
      }
      final v = data.versions.firstWhere((e) => e.id == data.selectedId, orElse: () => data.versions.first);
      final meta = ExportMeta(
        title: '建议版本 v${v.id}（生效日 ${v.effectiveDate}）',
        exportedAt: DateTime.now().toIso8601String(),
        dataDate: v.effectiveDate,
        mode: 'v2',
      );
      final table = ExportTable(
        sheetName: '建议明细',
        headers: const ['代码', '名称', '持有人', '渠道', '类型', '每涨', '每跌', '买入量', '卖出量', '持仓收益', '增量收益', '差异'],
        rows: [
          for (final it in data.items)
            [it.code, it.name, it.holder, it.channel, it.investType, it.upStep, it.downStep, it.buyOrderQty, it.sellOrderQty, it.holdingReturn, it.incrReturn, it.changeFlag],
        ],
      );
      final res = await widget.controller.exporter.export(format: ExportFormat.xlsx, baseName: '建议版本_v${v.id}_${v.effectiveDate}', meta: meta, table: table);
      await ExportService.revealInExplorer(res.path);
      if (mounted) showTopToast(context, '已导出 ${data.items.length} 行');
    } catch (e) {
      if (mounted) showTopToast(context, '导出失败：${fmtError(e)}', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      appBar: AppBar(
        title: const Text('建议版本'),
        actions: [
          IconButton(tooltip: '导出当前版本（XLSX）', onPressed: widget.controller.busy ? null : _exportSelected, icon: const Icon(Icons.file_download_outlined)),
          IconButton(tooltip: '刷新', onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<_SugData>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return CenteredErrorPanel(error: snap.error, retry: _reload);
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final data = snap.data!;
          return ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final tt = Theme.of(context).textTheme;
              final busy = c.busy;
              final selected = data.selectedId == null ? null : data.versions.where((v) => v.id == data.selectedId).firstOrNull;
              final counts = <String, int>{'all': data.items.length};
              for (final it in data.items) {
                counts[it.changeFlag] = (counts[it.changeFlag] ?? 0) + 1;
              }
              final filtered = _flag == 'all' ? data.items : data.items.where((e) => e.changeFlag == _flag).toList();
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('生成草稿建议版本', style: tt.titleMedium),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                SizedBox(
                                  width: 360,
                                  child: TextField(
                                    controller: _note,
                                    decoration: const InputDecoration(
                                      labelText: '备注（可选，如：2026-12 月度调网格）',
                                      isDense: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                FilledButton.icon(
                                  onPressed: busy ? null : () => c.generateSuggestion(note: _note.text),
                                  icon: const Icon(Icons.playlist_add_check),
                                  label: const Text('基于最新交易日生成'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('规则：用最新交易日的决策结果生成 draft 版本，并与上一版本（优先已采纳/迁移的版本）对比出 新增 / 变化 / 移除；同一天重复生成会替换当天草稿。',
                                style: tt.bodySmall),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (data.versions.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(child: Text('还没有建议版本。点上方「基于最新交易日生成」即可开始（不需要任何前置导入）；生成并采纳后，决策台的「需调整」才会相对上期网格变化。', style: tt.bodySmall)),
                      )
                    else ...[
                      Text('版本列表（共 ${data.versions.length} 个，按生效日倒序）', style: tt.titleSmall),
                      const SizedBox(height: 6),
                      Card(
                        child: SizedBox(
                          width: double.infinity,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              headingRowHeight: 36,
                              dataRowMinHeight: 32,
                              dataRowMaxHeight: 36,
                              columnSpacing: 16,
                              showCheckboxColumn: false,
                              columns: const [
                                DataColumn(label: Text('版本')),
                                DataColumn(label: Text('生效日')),
                                DataColumn(label: Text('生成时间')),
                                DataColumn(label: Text('状态')),
                                DataColumn(label: Text('来源')),
                                DataColumn(label: Text('备注')),
                              ],
                              rows: [
                                for (final v in data.versions.take(200))
                                  DataRow(
                                    selected: v.id == data.selectedId,
                                    onSelectChanged: (_) {
                                      setState(() => _selectedId = v.id);
                                      _reload();
                                    },
                                    cells: [
                                      DataCell(Text('v${v.id}')),
                                      DataCell(Text(v.effectiveDate)),
                                      DataCell(Text(fmtLocalTime(v.generatedAt))),
                                      DataCell(_statusChip(v.status)),
                                      DataCell(Text(v.source)),
                                      DataCell(Text(v.note ?? '')),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (selected != null) ...[
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                '版本 v${selected.id} 明细 · 生效日 ${selected.effectiveDate} · ${selected.status}${selected.note == null || selected.note!.isEmpty ? '' : ' · ${selected.note}'}',
                                style: tt.titleSmall,
                              ),
                            ),
                            if (selected.status == 'draft')
                              FilledButton.tonalIcon(
                                onPressed: busy ? null : () => c.adoptSuggestion(selected.id),
                                icon: const Icon(Icons.thumb_up_alt_outlined),
                                label: Text('采纳 v${selected.id}'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final f in const [
                              ('all', '全部'),
                              ('changed', '变化'),
                              ('added', '新增'),
                              ('removed', '移除'),
                              ('none', '不变'),
                            ])
                              ChoiceChip(
                                label: Text('${f.$2} ${counts[f.$1] ?? 0}'),
                                selected: _flag == f.$1,
                                onSelected: (_) => setState(() => _flag = f.$1),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Card(
                          child: SizedBox(
                            width: double.infinity,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                headingRowHeight: 36,
                                dataRowMinHeight: 32,
                                dataRowMaxHeight: 36,
                                columnSpacing: 16,
                                columns: const [
                                  DataColumn(label: Text('代码')),
                                  DataColumn(label: Text('名称')),
                                  DataColumn(label: Text('差异')),
                                  DataColumn(label: Text('每涨'), numeric: true),
                                  DataColumn(label: Text('每跌'), numeric: true),
                                  DataColumn(label: Text('买入量'), numeric: true),
                                  DataColumn(label: Text('卖出量'), numeric: true),
                                  DataColumn(label: Text('上期值（每涨/每跌/买/卖）')),
                                ],
                                rows: [
                                  for (final it in filtered)
                                    DataRow(
                                      color: WidgetStateProperty.resolveWith((states) {
                                        if (it.changeFlag == 'changed') return Theme.of(context).colorScheme.tertiaryContainer.withValues(alpha: 0.35);
                                        if (it.changeFlag == 'added') return Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35);
                                        if (it.changeFlag == 'removed') return Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.35);
                                        return null;
                                      }),
                                      cells: [
                                        DataCell(Text(it.code)),
                                        DataCell(Text(it.name ?? '')),
                                        DataCell(_flagChip(it.changeFlag)),
                                        DataCell(Text(fmtPct(it.upStep))),
                                        DataCell(Text(fmtPct(it.downStep))),
                                        DataCell(Text(fmtQty(it.buyOrderQty))),
                                        DataCell(Text(fmtQty(it.sellOrderQty))),
                                        DataCell(Text(_oldVals(it.oldValuesJson))),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (filtered.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Center(child: Text('该筛选条件下没有明细', style: tt.bodySmall)),
                          ),
                      ],
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _statusChip(String status) {
    final label = switch (status) { 'adopted' => '已采纳', 'migrated' => '迁移', 'draft' => '草稿', _ => status };
    return Text(label);
  }

  Widget _flagChip(String flag) {
    final label = switch (flag) { 'changed' => '变化', 'added' => '新增', 'removed' => '移除', _ => '不变' };
    return Text(label);
  }

  static String _oldVals(String? json) {
    if (json == null || json.isEmpty) return '';
    try {
      final m = jsonDecode(json);
      if (m is! Map) return json;
      String pct(Object? v) => v is num ? fmtPct(v) : '—';
      String qty(Object? v) => v is num ? fmtQty(v) : '—';
      return '${pct(m['upStep'])} / ${pct(m['downStep'])} / ${qty(m['buyOrderQty'])} / ${qty(m['sellOrderQty'])}';
    } catch (_) {
      return json;
    }
  }
}
