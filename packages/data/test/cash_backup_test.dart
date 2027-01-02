// v0.10-cash-position 任务 3.1（AC 4.3 / 4.2）：现金快照随 `.gtbackup` 加密备份 / 恢复往返一致。
//
// 断言：写入 CashService 现金快照 → BackupService 导出 .gtbackup → restoreToFile 还原到新库 →
// 还原库 CashService.load() 与原快照逐字段相等（asOf / items / totalAmount）；且备份文件不含明文标记。
// 金额与名称均为合成值。
import 'dart:convert';
import 'dart:io';

import 'package:data/data.dart';
import 'package:test/test.dart';

void main() {
  test('现金快照随 .gtbackup 备份 / 恢复往返一致（app_meta 随库携带）', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final cash = CashService(db, clock: () => DateTime(2026, 12, 25, 10, 30));
    final saved = await cash.save(const CashSettings(
      asOf: '2026-12-24',
      items: [
        CashItem(id: 'cash-a', label: '活期存款', kind: CashKind.bank, amount: 50000),
        CashItem(id: 'cash-b', label: '货币基金', kind: CashKind.moneyFund, amount: 30000.5, note: 'T+0 可取'),
      ],
      note: '年末盘点',
    ));
    expect(saved.hasCash, isTrue);

    final tmp = await Directory.systemTemp.createTemp('grid_trade_cash_backup_');
    addTearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });
    final backupDir = '${tmp.path}${Platform.pathSeparator}backups';
    final info = await BackupService(db).createBackup(password: 'pass1234', backupDir: backupDir, note: '现金往返');
    expect(info.name, endsWith('.gtbackup'));

    // 加密文件不应出现明文金额 / 名称标记。
    final raw = await File(info.path).readAsBytes();
    final text = latin1.decode(raw, allowInvalid: true);
    expect(text.contains('活期存款'), isFalse);
    expect(text.contains('50000'), isFalse);
    final head = utf8.decode(raw.take(8).toList(), allowMalformed: true);
    expect(head.contains('GTBKP'), isTrue);

    // 还原到新库后现金快照一致。
    final outPath = '${tmp.path}${Platform.pathSeparator}restored.sqlite';
    await BackupService.restoreToFile(
      backupPath: info.path,
      password: 'pass1234',
      outSqlitePath: outPath,
    );
    final restored = openAppDatabase(DbOpenConfig(path: outPath));
    addTearDown(restored.close);
    final back = await CashService(restored).load();
    expect(back.hasCash, isTrue);
    expect(back.asOf, '2026-12-24');
    expect(back.note, '年末盘点');
    expect(back.items, hasLength(2));
    expect(back.items[0].id, 'cash-a');
    expect(back.items[0].label, '活期存款');
    expect(back.items[0].kind, CashKind.bank);
    expect(back.items[0].amount, 50000);
    expect(back.items[1].label, '货币基金');
    expect(back.items[1].kind, CashKind.moneyFund);
    expect(back.items[1].amount, closeTo(30000.5, 1e-9));
    expect(back.items[1].note, 'T+0 可取');
    expect(back.totalAmount, closeTo(80000.5, 1e-9));
    expect(back.updatedAt, saved.updatedAt);
  });
}
