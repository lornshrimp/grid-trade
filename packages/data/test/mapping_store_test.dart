import 'package:core_calc/core_calc.dart' show TradeClass;
import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

TradeMapping _sample({String label = '成交日期 / 证券代码 / 买卖'}) => TradeMapping(
      sheetName: '成交明细',
      headerRowIndex: 3,
      columns: const {
        TradeField.date: '成交日期',
        TradeField.code: '证券代码',
        TradeField.direction: '买卖',
        TradeField.qty: '成交数量',
        TradeField.price: '成交价格',
        TradeField.amount: '发生金额',
      },
      directionSource: DirectionSource.directionColumn,
      amountConvention: AmountConvention.tradeView,
      label: label,
    );

void main() {
  test('save / load 往返：字段与口径完整保留，键为 import.trade_mapping.<指纹>', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final store = TradeMappingStore(db);
    final m = _sample();
    await store.save('fp-aaa', m, now: DateTime.utc(2026, 12, 29, 8));

    final row = await db.select(db.appMeta).getSingle();
    expect(row.key, 'import.trade_mapping.fp-aaa');
    expect(row.value, contains('"fingerprint":"fp-aaa"'));
    expect(row.value, contains('"last_used_at":"2026-12-29T08:00:00.000Z"'));

    final loaded = await store.load('fp-aaa');
    expect(loaded, isNotNull);
    expect(loaded!.sheetName, '成交明细');
    expect(loaded.headerRowIndex, 3);
    expect(loaded.columns[TradeField.date], '成交日期');
    expect(loaded.columns[TradeField.fee], isNull);
    expect(loaded.directionSource, DirectionSource.directionColumn);
    expect(loaded.amountConvention, AmountConvention.tradeView);
    expect(loaded.label, '成交日期 / 证券代码 / 买卖');

    expect(await store.load('fp-other'), isNull);
  });

  test('list 按 last_used_at 倒序；同一指纹再次保存会刷新 last_used_at', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final store = TradeMappingStore(db);
    await store.save('fp-1', _sample(label: 'A'), now: DateTime.utc(2026, 12, 1));
    await store.save('fp-2', _sample(label: 'B'), now: DateTime.utc(2026, 12, 2));
    var all = await store.list();
    expect(all.map((e) => e.fingerprint).toList(), ['fp-2', 'fp-1']);
    expect(all.first.mapping.label, 'B');

    await store.save('fp-1', _sample(label: 'A2'), now: DateTime.utc(2026, 12, 3));
    all = await store.list();
    expect(all.map((e) => e.fingerprint).toList(), ['fp-1', 'fp-2']);
    expect(all.first.mapping.label, 'A2');
    expect(all.length, 2);
  });

  test('最多保留 5 套：新增第 6 套时淘汰最久未用的那套', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final store = TradeMappingStore(db);
    for (var i = 1; i <= 5; i++) {
      await store.save('fp-$i', _sample(label: 'L$i'), now: DateTime.utc(2026, 12, i));
    }
    expect((await store.list()).length, 5);
    await store.save('fp-6', _sample(label: 'L6'), now: DateTime.utc(2026, 12, 6));
    final all = await store.list();
    expect(all.length, 5);
    expect(all.map((e) => e.fingerprint).toSet(), {'fp-2', 'fp-3', 'fp-4', 'fp-5', 'fp-6'});
    expect(await store.load('fp-1'), isNull);
  });

  test('delete 只删记忆（app_meta），不影响已导入的流水数据', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final store = TradeMappingStore(db);
    await ImportService(db).addManualTrade(const ManualTradeInput(
      date: '2026-12-26',
      code: '510300',
      tradeClass: TradeClass.buy,
      qty: 100,
      price: 3.85,
    ));
    await store.save('fp-del', _sample());
    expect(await store.delete('fp-del'), isTrue);
    expect(await store.load('fp-del'), isNull);
    expect(await store.delete('fp-del'), isFalse);
    expect(await db.factTrades.count().getSingle(), 1);
    expect(await store.list(), isEmpty);
  });
}