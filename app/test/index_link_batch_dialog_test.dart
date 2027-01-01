// v0.9.1 指数关联批量补齐（2.3）：批量弹窗渲染 / 筛选 / 全选高置信 / 校验 / 保存；
// 组合页 indexLink 目标：有未绑定持仓进批量弹窗，全部已绑定回落到单条维护弹窗。
import 'package:data/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_controller.dart';
import 'package:grid_trade_app/src/pages/data_page.dart';
import 'package:grid_trade_app/src/pages/portfolio_page.dart';
import 'package:grid_trade_app/src/widgets/index_link_batch_dialog.dart';
import 'package:grid_trade_app/src/widgets/index_link_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  bool present() {
    try {
      return target.evaluate().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  for (var i = 0; i < 80 && !present(); i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 120));
  }
  // v1.0 起组合页整列一次性构建：元素存在时也要先滚进视口才能点击。
  if (present()) {
    await tester.ensureVisible(target.first);
  }
  await tester.pump(const Duration(milliseconds: 120));
}

/// 假控制器：只记录 batchIndexLinks 的入参并给出成功消息（不跑真实重算/同步）。
class _FakeBatchController extends AppController {
  _FakeBatchController(super.db);

  List<IndexLinkBatchEdit>? captured;

  @override
  Future<void> batchIndexLinks(List<IndexLinkBatchEdit> edits) async {
    captured = edits;
    message = '已更新 ${edits.length} 只（清除 0 只），跳过 0 只；已失效 L4–L6 并重算：完成';
    messageIsError = false;
    revision++;
    notifyListeners();
  }
}

Future<void> _seedTracks(AppDatabase db, {bool bind510300 = false}) async {
  Future<void> ins(String code, String name, String type, {String? indexCode, String? indexName, double? refRatio}) =>
      db.customStatement(
        'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, ref_ratio) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [code, name, type, '场内', indexCode, indexName, refRatio],
      );
  await ins('510300', '沪深300ETF', '基金',
      indexCode: bind510300 ? '000300' : null, indexName: bind510300 ? '沪深300' : null);
  await ins('600001', '甲股', '股票');
  await ins('510500', '中证500ETF', '基金', indexCode: '000905', indexName: '中证500', refRatio: 0.8);
  await db.customStatement(
      "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000300', '沪深300', '沪深300', '指数')");
  await db.customStatement(
      "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000905', '中证500', '中证500', '指数')");
  await db.customStatement(
      "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('399006', '创业板指', '创业板指', '指数')");
  for (final code in ['510300', '600001', '510500']) {
    await db.customStatement(
      'INSERT INTO tracked_instruments (code, created_at) VALUES (?, ?)',
      [code, '2026-12-25T00:00:00Z'],
    );
  }
  // 510300 当前持仓（持仓标记）；600001、510500 手动追踪
  await db.customStatement(
    'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
    "VALUES ('510300', '2026-12-25', 'buy', 1000, -14000, 'k1', 'tr-1')",
  );
}

void main() {
  testWidgets('批量补齐弹窗：只显示未绑定 / 持仓标记 / 置信度与依据 / 全选高置信 / 校验 / 保存调用 batchIndexLinks', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedTracks(db);
    final c = _FakeBatchController(db);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => showDialog<void>(
                context: ctx,
                builder: (_) => IndexLinkBatchDialog(controller: c),
              ),
              child: const Text('打开批量'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('打开批量'));
    await _settle(tester);

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('批量补齐指数关联'), findsOneWidget);
    expect(find.textContaining('只在本机匹配，不联网'), findsOneWidget);

    // 默认「只显示未绑定」：510300（高置信推荐 000300）与 600001（无候选）；已绑定的 510500 不显示
    expect(find.byKey(const ValueKey('batch-row-510300')), findsOneWidget);
    expect(find.byKey(const ValueKey('batch-row-600001')), findsOneWidget);
    expect(find.byKey(const ValueKey('batch-row-510500')), findsNothing);
    expect(find.text('持仓'), findsOneWidget);
    expect(find.textContaining('当前：未绑定'), findsWidgets);
    expect(find.textContaining('依据：'), findsWidgets);
    expect(
      find.descendant(of: find.byKey(const ValueKey('batch-conf-510300')), matching: find.text('高')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const ValueKey('batch-conf-600001')), matching: find.text('无')),
      findsOneWidget,
    );

    // 关闭筛选：已绑定的 510500 出现，显示当前绑定与「已绑定」标记
    await tester.tap(find.byKey(const Key('batch-only-unbound')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('batch-row-510500')), findsOneWidget);
    expect(find.textContaining('当前：已绑定 000905 中证500'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('batch-conf-510500')), matching: find.text('已绑定')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('batch-only-unbound')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('batch-row-510500')), findsNothing);

    // 未勾选直接保存：提示先勾选，不调用控制器
    await tester.tap(find.byKey(const Key('batch-index-link-save')));
    await _settle(tester);
    expect(find.textContaining('请先勾选要保存的标的'), findsOneWidget);
    expect(c.captured, isNull);

    // 全选高置信建议：只勾 510300（600001 无候选不勾）
    await tester.tap(find.text('全选高置信建议'));
    await _settle(tester);
    expect(find.text('已勾选 1 只'), findsOneWidget);
    expect(find.text('保存并重算（计算 1 只）'), findsOneWidget);

    // 参考比例非法：拦下并提示
    await tester.enterText(find.byKey(const ValueKey('batch-ratio-510300')), 'abc');
    await tester.tap(find.byKey(const Key('batch-index-link-save')));
    await _settle(tester);
    expect(find.textContaining('参考比例需为 0–10 的数字'), findsOneWidget);
    expect(c.captured, isNull);

    // 合法参考比例：保存 → 调用 batchIndexLinks(edits) → 关闭弹窗并提示结果
    await tester.enterText(find.byKey(const ValueKey('batch-ratio-510300')), '0.6');
    await tester.tap(find.byKey(const Key('batch-index-link-save')));
    await _settle(tester);
    expect(c.captured, isNotNull);
    expect(c.captured!.length, 1);
    expect(c.captured!.first.code, '510300');
    expect(c.captured!.first.indexCode, '000300');
    expect(c.captured!.first.refRatio, 0.6);
    expect(find.byType(Dialog), findsNothing);
    expect(find.textContaining('已更新 1 只'), findsOneWidget);

    // 清空勾选：再次打开后勾选计数归零
    await tester.tap(find.text('打开批量'));
    await _settle(tester);
    await tester.tap(find.text('全选高置信建议'));
    await _settle(tester);
    expect(find.text('已勾选 1 只'), findsOneWidget);
    await tester.tap(find.text('清空勾选'));
    await _settle(tester);
    expect(find.text('已勾选 0 只'), findsOneWidget);
  });

  testWidgets('批量弹窗 + 真实控制器：全部已绑定时提示可显示全部，改参考比例后写库并重算（内存库）', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    // 510300 已绑定 000300（参考比例空），指数有行情 → 只改参考比例不触发行情同步
    await _seedTracks(db, bind510300: true);
    await db.customStatement(
      'INSERT INTO fact_quote_raw (code, date, open, close, fetched_at) VALUES (?, ?, ?, ?, ?)',
      ['000300', '2026-12-25', 4000, 4000, 't'],
    );
    await db.customStatement(
      'INSERT INTO fact_quote_adj (code, date, qfq_open, qfq_high, qfq_low, qfq_close, hfq_close, raw_close, adj_factor) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)',
      ['000300', '2026-12-25', 4000, 4000, 4000, 4000, 4000, 4000],
    );
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => showDialog<void>(
                context: ctx,
                builder: (_) => IndexLinkBatchDialog(controller: c),
              ),
              child: const Text('打开批量'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('打开批量'));
    await _settle(tester);

    // 510300 已绑定被筛掉，只剩 600001（无候选）
    expect(find.byKey(const ValueKey('batch-row-600001')), findsOneWidget);
    expect(find.byKey(const ValueKey('batch-row-510300')), findsNothing);
    // 关筛选后全部都在，勾选 510300 改参考比例
    await tester.tap(find.byKey(const Key('batch-only-unbound')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('batch-row-510300')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('batch-check-510300')));
    await _settle(tester);
    expect(find.text('已勾选 1 只'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('batch-ratio-510300')), '0.6');
    await tester.tap(find.byKey(const Key('batch-index-link-save')));
    // v1.0 起保存反馈改为顶部 toast（2.6 秒后自动消失）：只推进 1.6 秒，保证断言时提示仍在。
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    final row = (await (db.select(db.dimInstruments)..where((t) => t.code.equals('510300'))).getSingle());
    expect(row.indexCode, '000300');
    expect(row.indexName, '沪深300');
    expect(row.refRatio, 0.6);
    expect(find.byType(Dialog), findsNothing);
    expect(find.textContaining('已更新 1 只'), findsOneWidget);
    // 让 toast 自动消失的定时器走完，避免测试结束时留 pending timer。
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('组合页 indexLink 目标：有未绑定持仓进批量弹窗；全部已绑定回落到单条维护弹窗', (tester) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<AppDatabase> seed({required bool allLinked}) async {
      final db = AppDatabase.memory();
      Future<void> ins(String code, String name, String? indexCode, String? indexName) => db.customStatement(
            'INSERT INTO dim_instruments (code, name, invest_type, invest_way, index_code, index_name, is_active, is_invested) '
            "VALUES (?, ?, '基金', '场内', ?, ?, 1, 1)",
            [code, name, indexCode, indexName],
          );
      await ins('510001', '乙基金', '000300', allLinked ? '沪深300' : null);
      if (!allLinked) await ins('600001', '甲股', null, null);
      await db.customStatement(
          "INSERT INTO dim_indices (code, name, valuation_name, invest_type) VALUES ('000300', '沪深300', '沪深300', '指数')");
      await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (1, '我', '示例券商', '510001')");
      await db.customStatement(
          'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (1, ?, 2000, 30000, 31000)',
          ['2026-12-25']);
      await db.customStatement(
          'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
          "VALUES ('510001', '2026-12-25', 'buy', 2000, -30000, 'k1', 'tr-1')");
      if (!allLinked) {
        await db.customStatement("INSERT INTO dim_accounts (id, holder, channel, code) VALUES (2, '我', '示例券商', '600001')");
        await db.customStatement(
            'INSERT INTO fact_position_daily (account_id, date, holding_qty, invest_cost, balance) VALUES (2, ?, 1000, 20000, 21000)',
            ['2026-12-25']);
        await db.customStatement(
            'INSERT INTO fact_trades (code, date, trade_class, qty, amount, dedup_key, import_batch) '
            "VALUES ('600001', '2026-12-25', 'buy', 1000, -20000, 'k2', 'tr-2')");
      }
      await db.customStatement(
          "INSERT INTO dim_calendar (date, is_trading_day) VALUES ('2026-12-25', 1)");
      return db;
    }

    // 1) 有未绑定持仓 → 批量弹窗
    final db1 = await seed(allLinked: false);
    addTearDown(db1.close);
    final c1 = AppController(db1);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(controller: c1, onOpenPage: (_) {})));
    await _settle(tester);
    await _scrollTo(tester, find.text('指数关联覆盖'));
    expect(find.text('指数关联覆盖'), findsOneWidget);
    await tester.tap(find.text('指数关联覆盖'));
    await _settle(tester);
    expect(find.byKey(const Key('index-link-batch-dialog')), findsOneWidget);
    expect(find.text('批量补齐指数关联'), findsOneWidget);
    expect(find.byType(IndexLinkDialog), findsNothing);
    await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.byTooltip('关闭')));
    await _settle(tester);
    expect(find.byType(Dialog), findsNothing);

    // 2) 全部已绑定 → 单条维护弹窗（保持原有入口）
    final db2 = await seed(allLinked: true);
    addTearDown(db2.close);
    final c2 = AppController(db2);
    await tester.pumpWidget(MaterialApp(home: PortfolioPage(key: UniqueKey(), controller: c2, onOpenPage: (_) {})));
    await _settle(tester);
    await _scrollTo(tester, find.text('指数关联覆盖'));
    expect(find.text('指数关联覆盖'), findsOneWidget);
    await tester.tap(find.text('指数关联覆盖'));
    await _settle(tester);
    expect(find.byType(IndexLinkDialog), findsOneWidget);
    expect(find.text('对应指数 / 参考比例'), findsOneWidget);
    expect(find.byKey(const Key('index-link-batch-dialog')), findsNothing);
  });

  testWidgets('数据管理页：维护与配置区有「批量补齐」按钮，点击打开批量弹窗', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.memory();
    addTearDown(db.close);
    await _seedTracks(db);
    final c = AppController(db);
    await tester.pumpWidget(MaterialApp(home: DataPage(controller: c)));
    await _settle(tester);

    final tile = find.text('维护与配置（按需）：对应指数 · 备份与恢复');
    await _scrollTo(tester, tile);
    expect(tile, findsOneWidget);
    await tester.ensureVisible(tile);
    await _settle(tester);
    await tester.tap(tile);
    await _settle(tester);

    final btn = find.byKey(const Key('index-link-batch-entry'));
    await _scrollTo(tester, btn);
    expect(btn, findsOneWidget);
    expect(find.text('批量补齐'), findsOneWidget);
    await tester.ensureVisible(btn);
    await _settle(tester);
    await tester.tap(btn);
    await _settle(tester);
    expect(find.byKey(const Key('index-link-batch-dialog')), findsOneWidget);
    expect(find.text('批量补齐指数关联'), findsOneWidget);
    expect(find.byKey(const ValueKey('batch-row-510300')), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.byTooltip('关闭')));
    await _settle(tester);
    expect(find.byType(Dialog), findsNothing);
  });
}
