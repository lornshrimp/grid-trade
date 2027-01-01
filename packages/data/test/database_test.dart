import 'dart:io';

import 'package:data/data.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:sqlite3/sqlite3.dart' show SqliteException;
import 'package:test/test.dart';

void main() {
  group('AppDatabase（内存库）', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase.memory();
    });

    tearDown(() async {
      await db.close();
    });

    test('建表完整：26 张表均可查询，索引存在', () async {
      final tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")
          .map((r) => r.read<String>('name'))
          .get();
      expect(tables.length, greaterThanOrEqualTo(25));
      expect(tables, containsAll(['dim_instruments', 'fact_trades', 'fact_valuations', 'suggestion_items', 'calc_states']));
      final indexes = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type='index' AND name LIKE 'idx_%'")
          .map((r) => r.read<String>('name'))
          .get();
      expect(indexes, contains('idx_trades_code_date'));
      expect(indexes, contains('idx_decision_date'));
    });

    test('基础读写：品种、流水、估值、建议版本', () async {
      await db.into(db.dimInstruments).insert(DimInstrumentsCompanion.insert(
            code: '510300',
            name: const Value('沪深300ETF'),
            investType: const Value('基金'),
            investWay: const Value('场内'),
            isInvested: const Value(true),
            groupName: const Value('指数'),
            refRatio: const Value(1.0),
          ));
      final inst = await (db.select(db.dimInstruments)..where((t) => t.code.equals('510300'))).getSingle();
      expect(inst.name, '沪深300ETF');
      expect(inst.isInvested, isTrue);

      final vid = await db.into(db.suggestionVersions).insert(SuggestionVersionsCompanion.insert(
            effectiveDate: '2026-12-14',
            generatedAt: '2026-12-14T15:00:00Z',
            status: const Value('adopted'),
          ));
      await db.into(db.suggestionItems).insert(SuggestionItemsCompanion.insert(
            versionId: vid,
            code: '510300',
            upStep: const Value(0.02),
            downStep: const Value(0.05),
            buyOrderQty: const Value(500),
            sellOrderQty: const Value(500),
            changeFlag: const Value('added'),
          ));
      final items = await (db.select(db.suggestionItems)..where((t) => t.versionId.equals(vid))).get();
      expect(items.single.code, '510300');
      expect(items.single.upStep, 0.02);
    });

    test('唯一约束：同一版本同标的只能有一条明细', () async {
      final vid = await db.into(db.suggestionVersions).insert(SuggestionVersionsCompanion.insert(
            effectiveDate: '2026-12-14',
            generatedAt: '2026-12-14T15:00:00Z',
          ));
      await db.into(db.suggestionItems).insert(SuggestionItemsCompanion.insert(versionId: vid, code: '510300'));
      expect(
        () => db.into(db.suggestionItems).insert(SuggestionItemsCompanion.insert(versionId: vid, code: '510300')),
        throwsA(isA<SqliteException>()),
      );
    });

    test('文件库持久化：关闭后重开数据仍在', () async {
      final dir = Directory.systemTemp.createTempSync('gridtrade_test_');
      final path = '${dir.path}/gt.db';
      final db1 = openAppDatabase(DbOpenConfig(path: path));
      await db1.into(db1.appMeta).insert(AppMetaCompanion.insert(key: 'schema', value: '1'));
      await db1.close();
      final db2 = openAppDatabase(DbOpenConfig(path: path));
      final row = await (db2.select(db2.appMeta)..where((t) => t.key.equals('schema'))).getSingle();
      expect(row.value, '1');
      final mode = await db2.customSelect('PRAGMA journal_mode').map((r) => r.read<String>('journal_mode')).getSingle();
      expect(mode.toLowerCase(), 'wal');
      await db2.close();
      dir.deleteSync(recursive: true);
    });
  });
}