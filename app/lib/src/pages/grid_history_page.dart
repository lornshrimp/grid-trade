// 历史网格（原名「建议版本」，v1.0.3 改名）：查看已采纳的网格版本与「与上期差异」。
//
// 采纳动作已挪到「决策 → 明细」的「采纳当前网格」：在决策台看完建议、照着调好之后一键标记为已采纳，
// 那一刻就生成（或更新）当日的已采纳版本，它同时成为「需调整（adjust_flag）」的对比基准。
// 本页只负责回看：版本列表、选中版本的明细、与上一版的差异（新增 / 变化 / 移除 / 不变）与导出。

import 'dart:convert';

import 'package:data/data.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../format.dart';
import '../widgets/top_toast.dart';
import '../ui_error.dart';
import '../widgets/loading/track_loading.dart';

class _GridHistoryData {
  _GridHistoryData({required this.versions, this.selectedId, this.items = const []});
  final List<SuggestionVersion> versions;
  final int? selectedId;
  final List<SuggestionItem> items;
}

class GridHistoryPage extends StatefulWidget {
  const GridHistoryPage({super.key, required this.controller});
  final AppController controller;

  @override
  State<GridHistoryPage> createState() => _GridHistoryPageState();
}

class _GridHistoryPageState extends State<GridHistoryPage> {
  int? _selectedId;
  String _flag = 'all';
  Future<_GridHistoryData>? _future;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    _reload();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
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

  Future<_GridHistoryData> _load() async {
    final s = widget.controller.suggestions;
    final versions = await s.versions();
    if (versions.isEmpty) return _GridHistoryData(versions: versions);
    var sel = _selectedId;
    if (sel == null || !versions.any((v) => v.id == sel)) {
      // 默认选最新版本（versions 已按生效日倒序）
      sel = versions.first.id;
    }
    final items = await s.itemsOf(sel);
    return _GridHistoryData(versions: versions, selectedId: sel, items: items);
  }

  Future<void> _exportSelected() async {
    try {
      final data = await _future;
      if (data == null || data.selectedId == null || data.items.isEmpty) {
        if (mounted) showTopToast(context, '当前没有可导出的历史网格', isError: true);
        return;
      }
      final v = data.versions.firstWhere((e) => e.id == data.selectedId, orElse: () => data.versions.first);
      final meta = ExportMeta(
        title: '历史网格 v${v.id}（生效日 ${v.effectiveDate}）',
        exportedAt: DateTime.now().toIso8601String(),
        dataDate: v.effectiveDate,
        mode: 'v2',
      );
      final table = ExportTable(
        sheetName: '网格明细',
        headers: const ['代码', '名称', '持有人', '渠道', '类型', '每涨', '每跌', '买入量', '卖出量', '持仓收益', '增量收益', '差异'],
        rows: [
          for (final it in data.items)
            [it.code, it.name, it.holder, it.channel, it.investType, it.upStep, it.downStep, it.buyOrderQty, it.sellOrderQty, it.holdingReturn, it.incrReturn, it.changeFlag],
        ],
      );
      final res = await widget.controller.exporter.export(format: ExportFormat.xlsx, baseName: '历史网格_v${v.id}_${v.effectiveDate}', meta: meta, table: table);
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
        title: const Text('历史网格'),
        actions: [
          IconButton(tooltip: '导出当前版本（XLSX）', onPressed: widget.controller.busy ? null : _exportSelected, icon: const Icon(Icons.file_download_outlined)),
          IconButton(tooltip: '刷新', onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<_GridHistoryData>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return CenteredErrorPanel(error: snap.error, retry: _reload);
          }
          if (!snap.hasData) return const TrackLoading();
          final data = snap.data!;
          return ListenableBuilder(
            listenable: c,
            builder: (context, _) {
              final tt = Theme.of(context).textTheme;
              final selected = data.selectedId == null ? null : data.versions.where((v) => v.id == data.selectedId).firstOrNull;
              final counts = <String, int>{'all': data.items.length};
              for (final it in data.items) {
                counts[it.changeFlag] = (counts[it.changeFlag] ?? 0) + 1;
              }
              final filtered = _flag == 'all' ? data.items : data.items.where((e) => e.changeFlag == _flag).toList();
              final hasDraft = data.versions.any((v) => v.status == 'draft');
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
                            Text('历史网格', style: tt.titleMedium),
                            const SizedBox(height: 6),
                            Text(
                              '这里保存的是已采纳的网格版本（含从旧版 PBIX 迁移来的历史网格）。最近一个已采纳版本就是「决策 → 明细」里判断「需调整」的对比基准：'
                              '和它一致的不再标「需调整」、有变化才标；每采纳一次，这里就多一个版本。'
                              '要新增版本：到「决策 → 明细」看完建议、照着调好之后点「采纳当前网格」。',
                              style: tt.bodySmall,
                            ),
                            if (hasDraft) ...[
                              const SizedBox(height: 6),
                              Text('带「草稿（未采纳）」的版本是旧版两步流程留下的，不参与「需调整」对比，可以忽略或导出留档。',
                                  style: tt.bodySmall),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (data.versions.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Text(
                            '还没有历史网格。到「决策 → 明细」看完建议、照着调好之后点「采纳当前网格」，这里就会出现第一个版本。',
                            style: tt.bodySmall,
                          ),
                        ),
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
                                DataColumn(label: Text('采纳 / 生成时间')),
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
                        Text(
                          '版本 v${selected.id} 明细 · 生效日 ${selected.effectiveDate} · ${_statusLabel(selected.status)}${selected.note == null || selected.note!.isEmpty ? '' : ' · ${selected.note}'}'
                          '${selected.status == 'draft' ? '（不参与「需调整」对比）' : ''}',
                          style: tt.titleSmall,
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
                                  DataColumn(label: Text('较上一版')),
                                  DataColumn(label: Text('每涨'), numeric: true),
                                  DataColumn(label: Text('每跌'), numeric: true),
                                  DataColumn(label: Text('买入量'), numeric: true),
                                  DataColumn(label: Text('卖出量'), numeric: true),
                                  DataColumn(label: Text('上一版值（每涨/每跌/买/卖）')),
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

  static String _statusLabel(String status) =>
      switch (status) { 'adopted' => '已采纳', 'migrated' => '迁移', 'draft' => '草稿（未采纳）', _ => status };

  Widget _statusChip(String status) => Text(_statusLabel(status));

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
