import 'dart:convert';

import 'package:core_models/core_models.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'calc/calc_pipeline.dart' show CalcScope;
import 'calc/ignored_codes.dart';
import 'importers/excel_importers.dart';
import 'importers/xlsx_reader.dart' show fnv1a64Hex;
import 'ledger/trade_ledger.dart';

/// 疑似与手工记录重复而被跳过的一行（导入结果提示用，最多 3 条）。
class DuplicateHint {
  const DuplicateHint({required this.date, required this.code, required this.qty});
  final String date;
  final String code;
  final double qty;
}

/// 导入结果摘要。
class ImportSummary {
  ImportSummary({
    required this.batchId,
    required this.total,
    required this.inserted,
    required this.skipped,
    required this.finishedAt,
    this.manualDuplicates = 0,
    this.manualDuplicateHints = const [],
    this.semanticDuplicates = 0,
    this.excludedByIgnore = 0,
    this.tradeId,
  });

  final String batchId;
  final int total;
  final int inserted;
  final int skipped;
  final String finishedAt;

  /// 手工记账写入的 `fact_trades.id`（v1.0 需求 7.5：「撤销」需要知道删哪一条）；其他导入为 null。
  final int? tradeId;

  /// 本次导入中被判定为「与手工记录语义相同」而跳过的行数（v0.7 反向查重）。
  final int manualDuplicates;

  /// 前 3 条疑似重复明细（日期 / 代码 / 数量）。
  final List<DuplicateHint> manualDuplicateHints;

  /// 本次导入中被判定为「与库内已有流水（Excel / 交割单 / 历史迁移）语义相同」而跳过的行数
  /// （v0.8 跨来源语义去重；仅 [ImportService.importTrades] 调用方传 `semanticSkip: true` 时生效）。
  final int semanticDuplicates;

  /// 本次导入中命中「忽略的证券代码」清单、整行跳过不入库的行数（v1.0.6 起所有交易流水入口统一过滤，
  /// 包括 Excel、列映射、历史迁移与交割单；交割单解析阶段已经预先剔除的行不重复计在这里）。
  final int excludedByIgnore;

  Map<String, dynamic> toJson() => {
        'batchId': batchId,
        'total': total,
        'inserted': inserted,
        'skipped': skipped,
        'finishedAt': finishedAt,
        'manualDuplicates': manualDuplicates,
      };
}

/// 入库数量（fact_trades.qty，带符号）：买入 / 配股 / 送转股 / 折算为正，卖出为负，
/// 股息与红利税固定为 0，「其他」按用户填写的原值（可为负，如托管转出）。
double manualTradeQty(TradeClass tradeClass, double qtyAbs) => switch (tradeClass) {
      TradeClass.buy || TradeClass.rightsIssue || TradeClass.shareBonus || TradeClass.shareConvert => qtyAbs.abs(),
      TradeClass.sell => -qtyAbs.abs(),
      TradeClass.cashDividend || TradeClass.dividendTax => 0,
      TradeClass.other => qtyAbs,
    };

/// 资金视角金额（入库 fact_trades.amount，与 calc_pipeline._toFlow 的假设一致）：
/// - 买入 / 配股：负（付出 = 数量×价格 + 费用）
/// - 卖出：正（收到 = 数量×价格 − 费用）
/// - 股息入账：正；红利税：负；送转股 / 折算：0
/// - 其他：按用户填写的原值（正 = 收到、负 = 付出）
///
/// [amount] 是界面填写的金额：买 / 卖 / 股息 / 红利税 填正数（界面不暴露正负号），null 表示留空
/// （按「数量 × 价格 ± 费用」自动推导）；「其他」方向下 [amount] 为带符号原值。
double manualTradeAmount({
  required TradeClass tradeClass,
  required double qty,
  required double price,
  double? amount,
  double fee = 0,
  double stampTax = 0,
  double transferFee = 0,
}) {
  final fees = fee.abs() + stampTax.abs() + transferFee.abs();
  final gross = qty.abs() * price.abs();
  switch (tradeClass) {
    case TradeClass.buy:
    case TradeClass.rightsIssue:
      final v = amount?.abs() ?? (gross + fees);
      return v == 0 ? 0 : -v;
    case TradeClass.sell:
      return amount?.abs() ?? (gross - fees);
    case TradeClass.cashDividend:
      return amount?.abs() ?? 0;
    case TradeClass.dividendTax:
      final v = amount?.abs() ?? 0;
      return v == 0 ? 0 : -v;
    case TradeClass.shareBonus:
    case TradeClass.shareConvert:
      return 0;
    case TradeClass.other:
      return amount ?? 0;
  }
}

/// 手工记账输入（界面字段的原始值；符号由 [manualTradeQty] / [manualTradeAmount] 推导）。
class ManualTradeInput {
  const ManualTradeInput({
    required this.date,
    required this.code,
    this.name = '',
    required this.tradeClass,
    required this.qty,
    required this.price,
    this.amount,
    this.fee = 0,
    this.stampTax = 0,
    this.transferFee = 0,
    this.holder = '',
    this.channel = '',
    this.remark = '',
  });

  final String date;
  final String code;
  final String name;
  final TradeClass tradeClass;

  /// 数量（绝对值；股息 / 红利税为 0，「其他」可带符号）。
  final double qty;
  final double price;

  /// 界面填写的金额（null = 按数量×价格±费用自动推导；买/卖/股息/红利税为正数，「其他」带符号）。
  final double? amount;
  final double fee;
  final double stampTax;
  final double transferFee;
  final String holder;
  final String channel;
  final String remark;
}

/// 数据写入服务：批次登记、幂等导入、维度自动补齐。
class ImportService {
  ImportService(this.db);

  final AppDatabase db;

  static String _now() => DateTime.now().toUtc().toIso8601String();
  static String _batchId(String prefix) =>
      '$prefix-${DateTime.now().toUtc().millisecondsSinceEpoch}';

  /// 交易流水导入（幂等：按 dedupKey 去重）。
  ///
  /// v0.7 新增：
  /// - [note] 写入 `import_batches.message`（列映射向导写「本次使用映射：…」）；
  /// - [skipDedupKeys] 调用方指定跳过的 dedupKey 集合；
  /// - 反向语义查重：与「手工录入（import_batch 前缀 manual-）」的流水同日期 + 同代码 + 同方向
  ///   + 数量 ±0.001 + 金额差 < 1 元 → 跳过不入库，结果里给出 [ImportSummary.manualDuplicates]
  ///   与前 3 条明细（日期 / 代码 / 数量）。
  ///
  /// v0.8 新增（自动同步跨来源去重）：
  /// - [batchPrefix] 批次 id 前缀（默认 `tr` = Excel；交割单同步传 `jt` = 交割单）；
  /// - [semanticSkip] 为 true 时，与库内已有流水（可限定 [semanticSkipBatchPrefix] 前缀，如 Excel 只对
  ///   交割单 `jt-` 比较）按「同日期 + 同代码 + 同方向 + 数量 ±0.001 + 金额差 < 1 元」做一对一语义去重，
  ///   命中即跳过并计入 [ImportSummary.semanticDuplicates]；同一次导入内多行相同内容只消耗一条已有记录。
  Future<ImportSummary> importTrades(
    List<TradeDraft> rows, {
    String? sourceFile,
    String? note,
    Set<String> skipDedupKeys = const {},
    String batchPrefix = 'tr',
    bool semanticSkip = false,
    String? semanticSkipBatchPrefix,
    Set<String>? excludedCodes,
  }) async {
    final batchId = _batchId(batchPrefix);
    final started = _now();
    var inserted = 0;
    var semanticDup = 0;
    var ignoredRows = 0;
    final dupHints = <TradeDraft>[];
    // v1.0.6：忽略的证券代码 = 导入交易流水时整行忽略（不写 fact_trades、不建账户）。
    // 不传 [excludedCodes] 时读「自动同步交易流水」设置里的那份唯一清单。
    final ignored = excludedCodes == null
        ? await IgnoredCodesService(db).codes()
        : {
            for (final c in excludedCodes)
              if (c.trim().isNotEmpty) c.trim().toUpperCase(),
          };
    await db.transaction(() async {
      final manualIdx = <String, List<FactTrade>>{};
      for (final m in await _manualTrades()) {
        manualIdx.putIfAbsent('${m.date}|${m.code}|${m.tradeClass}', () => []).add(m);
      }
      // 跨来源语义去重索引：只读库内已有流水（本事务内的新增由 dedupKey 幂等 + 已消耗桶共同兜住）。
      final semIdx = <String, List<({double qty, double amount})>>{};
      if (semanticSkip) {
        final q = db.select(db.factTrades);
        if (semanticSkipBatchPrefix != null && semanticSkipBatchPrefix.isNotEmpty) {
          q.where((t) => t.importBatch.like('$semanticSkipBatchPrefix%'));
        }
        for (final t in await q.get()) {
          semIdx.putIfAbsent('${t.date}|${t.code}|${t.tradeClass}', () => []).add((qty: t.qty, amount: t.amount));
        }
      }
      for (final r in rows) {
        if (skipDedupKeys.contains(r.dedupKey)) continue;
        if (ignored.contains(r.code.trim().toUpperCase())) {
          ignoredRows++;
          continue;
        }
        final cands = manualIdx['${r.date}|${r.code}|${r.tradeClass.name}'];
        if (cands != null && cands.any((m) => _sameTrade(m.qty, r.qty, m.amount, r.amount))) {
          dupHints.add(r);
          continue;
        }
        if (semanticSkip) {
          final bucket = semIdx['${r.date}|${r.code}|${r.tradeClass.name}'];
          final hit = bucket?.indexWhere((c) => _sameTrade(c.qty, r.qty, c.amount, r.amount)) ?? -1;
          if (hit >= 0) {
            bucket!.removeAt(hit);
            semanticDup++;
            continue;
          }
        }
        if (await _insertTradeRow(r, batchId: batchId, sourceRow: r.sourceRow)) inserted++;
      }
      final parts = <String>[
        if ((note ?? '').trim().isNotEmpty) note!.trim(),
        if (dupHints.isNotEmpty)
          '疑似与手工记录重复 ${dupHints.length} 行，已跳过（前 ${dupHints.length > 3 ? 3 : dupHints.length} 条：'
              '${dupHints.take(3).map((d) => '${d.date} ${d.code} 数量 ${d.qty}').join('；')}）',
        if (semanticDup > 0) '与已有记录相同 $semanticDup 行，已跳过',
        if (ignoredRows > 0) '命中忽略代码 $ignoredRows 行，整行不导入',
      ];
      await db.into(db.importBatches).insert(
            ImportBatchesCompanion.insert(
              id: batchId,
              kind: 'trades',
              sourceFile: Value(sourceFile),
              startedAt: started,
              finishedAt: Value(_now()),
              totalRows: Value(rows.length),
              insertedRows: Value(inserted),
              skippedRows: Value(rows.length - inserted),
              ok: const Value(true),
              message: Value(parts.isEmpty ? null : parts.join('；')),
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return ImportSummary(
      batchId: batchId,
      total: rows.length,
      inserted: inserted,
      skipped: rows.length - inserted,
      finishedAt: _now(),
      manualDuplicates: dupHints.length,
      manualDuplicateHints: [
        for (final d in dupHints.take(3)) DuplicateHint(date: d.date, code: d.code, qty: d.qty),
      ],
      semanticDuplicates: semanticDup,
      excludedByIgnore: ignoredRows,
    );
  }

  /// 手工记一笔（v0.7 记录成交一笔）：与 [importTrades] 共用同一写入函数（维度补齐 → fact_trades
  /// → import_batches 一个事务）；差别只有 dedupKey 用 `manual-<时间戳>-<序号>`、source_row 留空、
  /// 批次 kind='manual' / source_file='手工录入'，不参与文件级 dedupKey 去重。
  Future<ImportSummary> addManualTrade(ManualTradeInput input) async {
    final now = DateTime.now().toUtc();
    final batchId = '$kManualBatchPrefix${now.millisecondsSinceEpoch}-${_manualSeq++}';
    final started = _now();
    final code = input.code.trim().toUpperCase();
    await _rejectIfIgnored(code);
    final date = input.date.trim();
    final cls = input.tradeClass;
    final qty = manualTradeQty(cls, input.qty);
    final amount = manualTradeAmount(
      tradeClass: cls,
      qty: input.qty,
      price: input.price,
      amount: input.amount,
      fee: input.fee,
      stampTax: input.stampTax,
      transferFee: input.transferFee,
    );
    final draft = TradeDraft(
      date: date,
      code: code,
      name: input.name.trim(),
      holder: input.holder.trim(),
      channel: input.channel.trim(),
      qty: qty,
      price: input.price.abs(),
      amount: amount,
      fee: input.fee.abs(),
      stampTax: input.stampTax.abs(),
      transferFee: input.transferFee.abs(),
      tradeClass: cls,
      remark: input.remark.trim(),
      dedupKey: batchId,
      sourceRow: 0,
    );
    final qtyText = qty == 0 ? '' : ' 数量 ${qty.abs() == qty.abs().roundToDouble() ? qty.abs().toStringAsFixed(0) : qty.abs()}';
    final message = '${cls.label} $code $date$qtyText';
    int? tradeId;
    await db.transaction(() async {
      await _insertTradeRow(draft, batchId: batchId, sourceRow: null);
      tradeId = (await (db.select(db.factTrades)..where((t) => t.dedupKey.equals(batchId))).getSingleOrNull())?.id;
      await db.into(db.importBatches).insert(
            ImportBatchesCompanion.insert(
              id: batchId,
              kind: 'manual',
              sourceFile: const Value('手工录入'),
              startedAt: started,
              finishedAt: Value(_now()),
              totalRows: const Value(1),
              insertedRows: const Value(1),
              skippedRows: const Value(0),
              ok: const Value(true),
              message: Value(message),
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return ImportSummary(
      batchId: batchId,
      total: 1,
      inserted: 1,
      skipped: 0,
      finishedAt: _now(),
      tradeId: tradeId,
    );
  }

  /// 语义查重：同日期 + 同代码 + 同方向 + 数量相同（±0.001）+ 金额差 < 1 元 → 返回命中记录。
  Future<List<DuplicateTrade>> findDuplicateTrades({
    required String date,
    required String code,
    required TradeClass tradeClass,
    required double qty,
    required double amount,
  }) async {
    final rows = await (db.select(db.factTrades)
          ..where((t) =>
              t.date.equals(date.trim()) &
              t.code.equals(code.trim().toUpperCase()) &
              t.tradeClass.equals(tradeClass.name))
          ..orderBy([(t) => OrderingTerm.desc(t.id)]))
        .get();
    return [
      for (final t in rows)
        if (_sameTrade(t.qty, qty, t.amount, amount)) DuplicateTrade(t),
    ];
  }

  /// 编辑一条手工录入的流水（v1.0 需求 7.4）：单事务更新 `fact_trades`（含维度补齐）。
  ///
  /// 只允许编辑手工来源（`manual-` 批次）；Excel / 交割单 / 历史迁移的记录抛 [StateError]
  /// （应改源文件后重新同步）。返回改动后的代码、原代码与这次改动的影响范围（[CalcScope]，
  /// 入队重算由调用方按它做局部重算，与 [addManualTrade] 同一模式）。
  Future<({String code, String oldCode, CalcScope scope})> updateManualTrade(int id, ManualTradeInput input) async {
    final row = await (db.select(db.factTrades)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) throw StateError('这条流水不存在（可能已被删除）');
    if (tradeSourceOf(row.importBatch) != TradeSource.manual) {
      throw StateError('只能编辑手工录入的流水；其他来源请改源文件后重新同步');
    }
    final code = input.code.trim().toUpperCase();
    await _rejectIfIgnored(code);
    final date = input.date.trim();
    final cls = input.tradeClass;
    final qty = manualTradeQty(cls, input.qty);
    final amount = manualTradeAmount(
      tradeClass: cls,
      qty: input.qty,
      price: input.price,
      amount: input.amount,
      fee: input.fee,
      stampTax: input.stampTax,
      transferFee: input.transferFee,
    );
    final name = input.name.trim();
    final holder = input.holder.trim();
    final channel = input.channel.trim();
    final remark = input.remark.trim();
    await db.transaction(() async {
      await db.into(db.dimAccounts).insert(
            DimAccountsCompanion.insert(holder: holder, channel: channel, code: code),
            mode: InsertMode.insertOrIgnore,
          );
      await db.into(db.dimInstruments).insert(
            DimInstrumentsCompanion.insert(code: code, name: Value(name.isEmpty ? null : name)),
            mode: InsertMode.insertOrIgnore,
          );
      await (db.update(db.factTrades)..where((t) => t.id.equals(id))).write(
        FactTradesCompanion(
          date: Value(date),
          code: Value(code),
          name: Value(name.isEmpty ? null : name),
          holder: Value(holder.isEmpty ? null : holder),
          channel: Value(channel.isEmpty ? null : channel),
          qty: Value(qty),
          price: Value(input.price.abs()),
          amount: Value(amount),
          fee: Value(input.fee.abs()),
          stampTax: Value(input.stampTax.abs()),
          transferFee: Value(input.transferFee.abs()),
          tradeClass: Value(cls.name),
          remark: Value(remark.isEmpty ? null : remark),
        ),
      );
    });
    return (
      code: code,
      oldCode: row.code,
      scope: await scopeForChange(
        code: code,
        date: date,
        holder: holder,
        channel: channel,
        oldCode: row.code,
        oldDate: row.date,
        oldHolder: row.holder,
        oldChannel: row.channel,
      ),
    );
  }

  /// 删除一条手工录入的流水：连同它的 kind='manual' 批次登记一起删（保持手工批次与手工记录一一对应）。
  /// 只允许删手工记录；Excel 导入 / 历史迁移的记录会抛 [StateError]（应修源文件后重新导入）。
  Future<bool> deleteManualTrade(int id) async {
    final row = await (db.select(db.factTrades)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return false;
    if (tradeSourceOf(row.importBatch) != TradeSource.manual) {
      throw StateError('只能删除手工录入的流水；Excel 导入的记录请修正源文件后重新导入');
    }
    await db.transaction(() async {
      await (db.delete(db.factTrades)..where((t) => t.id.equals(id))).go();
      final b = row.importBatch;
      if (b != null && b.isNotEmpty) {
        await (db.delete(db.importBatches)..where((t) => t.id.equals(b) & t.kind.equals('manual'))).go();
      }
    });
    return true;
  }

  /// 一条流水影响哪些账户（与 [CalcPipeline] 的账本归属口径一致）：代码 + 持有人 + 渠道严格
  /// 匹配；流水未填持有人/渠道时，归入同代码且持有人/渠道为空的账户（兜底）。
  Future<Set<int>> accountsOfTrade({
    required String code,
    String? holder,
    String? channel,
  }) async {
    final c = code.trim().toUpperCase();
    final rows = await (db.select(db.dimAccounts)..where((t) => t.code.equals(c))).get();
    final h = (holder ?? '').trim();
    final ch = (channel ?? '').trim();
    final strict = [for (final r in rows) if (r.holder == h && r.channel == ch) r.id];
    if (strict.isNotEmpty) return strict.toSet();
    return {
      for (final r in rows)
        if (r.holder.isEmpty && r.channel.isEmpty) r.id,
    };
  }

  /// 手工流水变更的作用范围（见 [CalcScope]）：受影响账户 × 起始日期。
  ///
  /// 起始日期取「改动前 / 改动后」两个日期里更早的那个；账户取两边的并集
  /// （改代码时新旧代码的账户都受影响）。
  Future<CalcScope> scopeForChange({
    required String code,
    required String date,
    String? holder,
    String? channel,
    String? oldCode,
    String? oldDate,
    String? oldHolder,
    String? oldChannel,
  }) async {
    final ids = <int>{};
    ids.addAll(await accountsOfTrade(code: code, holder: holder, channel: channel));
    if ((oldCode ?? '').trim().isNotEmpty) {
      ids.addAll(await accountsOfTrade(code: oldCode!, holder: oldHolder, channel: oldChannel));
    }
    var from = date.trim();
    final od = (oldDate ?? '').trim();
    if (od.isNotEmpty && od.compareTo(from) < 0) from = od;
    return CalcScope(accountIds: ids, fromDate: from);
  }

  /// 某条流水的当前归属（删除前调用）：返回它影响的范围与代码，找不到返回 null。
  Future<({CalcScope scope, String code})?> scopeOfTrade(int id) async {
    final row = await (db.select(db.factTrades)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return (
      scope: await scopeForChange(
        code: row.code,
        date: row.date,
        holder: row.holder,
        channel: row.channel,
      ),
      code: row.code,
    );
  }

  /// 手工录入也不允许写进忽略清单里的代码（v1.0.6：忽略 = 库里不应存在它的流水）。
  Future<void> _rejectIfIgnored(String code) async {
    if (code.isEmpty) return;
    if ((await IgnoredCodesService(db).codes()).contains(code)) {
      throw StateError(
        '$code 在「忽略的证券代码」清单里（导入交易流水时整行忽略、不入库）。'
        '要记录它的流水，请先到「数据管理 → 同步交易流水 → 路径与忽略代码」把它移出忽略清单',
      );
    }
  }

  /// 写入一行流水（维度补齐 + fact_trades 幂等插入）；已存在同 dedupKey 返回 false。
  /// [sourceRow] 为 null 时不写行号（手工录入）。
  Future<bool> _insertTradeRow(TradeDraft r, {required String batchId, int? sourceRow}) async {
    // 幂等：已存在相同 dedupKey 的流水直接跳过
    final exists = await (db.select(db.factTrades)..where((t) => t.dedupKey.equals(r.dedupKey)))
        .getSingleOrNull();
    if (exists != null) return false;
    // 自动补齐账户与品种维度（已存在则忽略）
    await db.into(db.dimAccounts).insert(
          DimAccountsCompanion.insert(holder: r.holder, channel: r.channel, code: r.code),
          mode: InsertMode.insertOrIgnore,
        );
    await db.into(db.dimInstruments).insert(
          DimInstrumentsCompanion.insert(
            code: r.code,
            name: Value(r.name.isEmpty ? null : r.name),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    final res = await db.into(db.factTrades).insert(
          FactTradesCompanion.insert(
            date: r.date,
            code: r.code,
            name: Value(r.name.isEmpty ? null : r.name),
            holder: Value(r.holder.isEmpty ? null : r.holder),
            channel: Value(r.channel.isEmpty ? null : r.channel),
            qty: r.qty,
            price: Value(r.price),
            amount: r.amount,
            fee: Value(r.fee),
            stampTax: Value(r.stampTax),
            transferFee: Value(r.transferFee),
            tradeClass: r.tradeClass.name,
            remark: Value(r.remark.isEmpty ? null : r.remark),
            importBatch: Value(batchId),
            dedupKey: r.dedupKey,
            sourceRow: Value(sourceRow),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return res != 0;
  }

  Future<List<FactTrade>> _manualTrades() =>
      (db.select(db.factTrades)..where((t) => t.importBatch.like('$kManualBatchPrefix%'))).get();

  static bool _sameTrade(double qtyA, double qtyB, double amountA, double amountB) =>
      (qtyA - qtyB).abs() <= 0.001 && (amountA - amountB).abs() < 1.0;

  static int _manualSeq = 0;

  /// 估值导入（同一 指数+日期 以最新值为准，记 updated）。
  Future<ImportSummary> importValuations(
    List<ValuationDraft> rows, {
    String? sourceFile,
    String source = 'excel',
  }) async {
    final batchId = _batchId('val');
    final started = _now();
    var inserted = 0;
    await db.transaction(() async {
      for (final r in rows) {
        final existing = await (db.select(db.factValuations)
              ..where((t) => t.indexName.equals(r.indexName) & t.date.equals(r.date)))
            .getSingleOrNull();
        await db.into(db.factValuations).insert(
              FactValuationsCompanion.insert(
                indexName: r.indexName,
                date: r.date,
                undervalueRatio: Value(r.undervalueRatio),
                pePbPct: Value(r.pePbPct),
                roe: Value(r.roe),
                prosperity: Value(r.prosperity),
                source: Value(source),
                batchId: Value(batchId),
              ),
              mode: InsertMode.insertOrReplace,
            );
        if (existing == null) inserted++;
      }
      await db.into(db.importBatches).insert(
            ImportBatchesCompanion.insert(
              id: batchId,
              kind: 'valuations',
              sourceFile: Value(sourceFile),
              startedAt: started,
              finishedAt: Value(_now()),
              totalRows: Value(rows.length),
              insertedRows: Value(inserted),
              updatedRows: Value(rows.length - inserted),
              skippedRows: const Value(0),
              ok: const Value(true),
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return ImportSummary(
      batchId: batchId,
      total: rows.length,
      inserted: inserted,
      skipped: rows.length - inserted,
      finishedAt: _now(),
    );
  }

  /// 把“家庭投资网格”历史（每个生效日一批）迁移为历史建议版本。
  ///
  /// 与上一版本对比给出变更标记：
  ///  - added：上次没有该标的；
  ///  - removed：该标的本次消失；
  ///  - changed：每上涨/每下跌/买委量/卖委量 任一变化；
  ///  - none：无变化。
  Future<ImportSummary> importGridHistory(List<GridHistoryDraft> rows) async {
    final batchId = _batchId('grid');
    final started = _now();
    final byDate = <String, List<GridHistoryDraft>>{};
    for (final r in rows) {
      byDate.putIfAbsent(r.effectiveDate, () => []).add(r);
    }
    final dates = byDate.keys.toList()..sort();
    var insertedItems = 0;
    var insertedVersions = 0;
    await db.transaction(() async {
      Map<String, SuggestionItem> prevItems = {};
      for (final d in dates) {
        final existing = await (db.select(db.suggestionVersions)
              ..where((t) => t.effectiveDate.equals(d) & t.source.equals('migration')))
            .getSingleOrNull();
        if (existing != null) {
          // 已迁移过该日期：跳过但保持 prevItems 正确
          final items = await (db.select(db.suggestionItems)
                ..where((t) => t.versionId.equals(existing.id)))
              .get();
          prevItems = {for (final it in items) if (it.changeFlag != 'removed') it.code: it};
          continue;
        }
        final vid = await db.into(db.suggestionVersions).insert(
              SuggestionVersionsCompanion.insert(
                effectiveDate: d,
                generatedAt: d,
                status: const Value('migrated'),
                source: const Value('migration'),
                note: const Value('从家庭投资网格历史迁移'),
              ),
            );
        insertedVersions++;
        final cur = byDate[d]!;
        final curCodes = <String>{};
        for (final r in cur) {
          if (!curCodes.add(r.code)) continue;
          final prev = prevItems[r.code];
          String flag;
          Map<String, dynamic>? oldVals;
          if (prev == null) {
            flag = 'added';
          } else if (prev.upStep != r.upStep ||
              prev.downStep != r.downStep ||
              prev.buyOrderQty != r.buyQty ||
              prev.sellOrderQty != r.sellQty) {
            flag = 'changed';
            oldVals = {
              'upStep': prev.upStep,
              'downStep': prev.downStep,
              'buyOrderQty': prev.buyOrderQty,
              'sellOrderQty': prev.sellOrderQty,
            };
          } else {
            flag = 'none';
          }
          await db.into(db.suggestionItems).insert(
                SuggestionItemsCompanion.insert(
                  versionId: vid,
                  code: r.code,
                  name: Value(r.name.isEmpty ? null : r.name),
                  holder: Value(r.holder.isEmpty ? null : r.holder),
                  channel: Value(r.channel.isEmpty ? null : r.channel),
                  investType: Value(r.investType.isEmpty ? null : r.investType),
                  upStep: Value(r.upStep),
                  downStep: Value(r.downStep),
                  buyOrderQty: Value(r.buyQty),
                  sellOrderQty: Value(r.sellQty),
                  holdingReturn: Value(r.holdingReturn),
                  incrReturn: Value(r.incrReturn),
                  changeFlag: Value(flag),
                  oldValuesJson: Value(oldVals == null ? null : jsonEncode(oldVals)),
                ),
              );
          insertedItems++;
        }
        // 上次有、本次没有的标的，记一条 removed（便于 diff 展示）
        for (final e in prevItems.entries) {
          if (curCodes.contains(e.key)) continue;
          await db.into(db.suggestionItems).insert(
                SuggestionItemsCompanion.insert(
                  versionId: vid,
                  code: e.value.code,
                  name: Value(e.value.name),
                  holder: Value(e.value.holder),
                  channel: Value(e.value.channel),
                  investType: Value(e.value.investType),
                  upStep: Value(e.value.upStep),
                  downStep: Value(e.value.downStep),
                  buyOrderQty: Value(e.value.buyOrderQty),
                  sellOrderQty: Value(e.value.sellOrderQty),
                  holdingReturn: Value(e.value.holdingReturn),
                  incrReturn: Value(e.value.incrReturn),
                  changeFlag: const Value('removed'),
                  oldValuesJson: Value(jsonEncode({
                    'upStep': e.value.upStep,
                    'downStep': e.value.downStep,
                    'buyOrderQty': e.value.buyOrderQty,
                    'sellOrderQty': e.value.sellOrderQty,
                  })),
                ),
              );
        }
        final curItems = await (db.select(db.suggestionItems)
              ..where((t) => t.versionId.equals(vid)))
            .get();
        // removed 只是 diff 标记，不属于该版本的真实建议清单
        prevItems = {for (final it in curItems) if (it.changeFlag != 'removed') it.code: it};
      }
      await db.into(db.importBatches).insert(
            ImportBatchesCompanion.insert(
              id: batchId,
              kind: 'grid_history',
              sourceFile: const Value('家庭投资网格'),
              startedAt: started,
              finishedAt: Value(_now()),
              totalRows: Value(rows.length),
              insertedRows: Value(insertedItems),
              skippedRows: Value(rows.length - insertedItems),
              ok: const Value(true),
              message: Value('版本数 $insertedVersions'),
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return ImportSummary(
      batchId: batchId,
      total: rows.length,
      inserted: insertedItems,
      skipped: insertedVersions == 0 ? rows.length : 0,
      finishedAt: _now(),
    );
  }

  /// 迁移维度：投资信息（PBIX 投资信息导出 CSV）。
  Future<ImportSummary> importInstruments(List<Map<String, String>> rows) async {
    final batchId = _batchId('dim');
    final started = _now();
    var inserted = 0;
    await db.transaction(() async {
      for (final m in rows) {
        final code = (m['编码'] ?? m['code'] ?? '').trim();
        if (code.isEmpty) continue;
        final existed = await (db.select(db.dimInstruments)..where((t) => t.code.equals(code)))
            .getSingleOrNull();
        await db.into(db.dimInstruments).insert(
              DimInstrumentsCompanion.insert(
                code: code,
                name: Value(_nil(m['名称'] ?? m['name'])),
                investType: Value(_nil(m['投资类型'] ?? m['investType'])),
                investWay: Value(_nil(m['投资方式'] ?? m['investWay'])),
                indexCode: Value(_nil(m['指数编码'] ?? m['indexCode'])),
                indexName: Value(_nil(m['对应指数'] ?? m['indexName'])),
                refRatio: Value(double.tryParse((m['参考比例'] ?? m['refRatio'] ?? '').trim())),
                isInvested: Value((m['是否投资'] ?? m['isInvested'] ?? '').trim() == '是'),
                groupName: Value(_nil(m['投资分组'] ?? m['groupName'])),
              ),
              mode: InsertMode.insertOrReplace,
            );
        if (existed == null) inserted++;
      }
      await db.into(db.importBatches).insert(
            ImportBatchesCompanion.insert(
              id: batchId,
              kind: 'instruments',
              startedAt: started,
              finishedAt: Value(_now()),
              totalRows: Value(rows.length),
              insertedRows: Value(inserted),
              updatedRows: Value(rows.length - inserted),
              ok: const Value(true),
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return ImportSummary(
      batchId: batchId,
      total: rows.length,
      inserted: inserted,
      skipped: 0,
      finishedAt: _now(),
    );
  }

  Future<ImportSummary> importGroupCoefs(List<Map<String, String>> rows) async {
    final batchId = _batchId('grp');
    final started = _now();
    var n = 0;
    await db.transaction(() async {
      for (final m in rows) {
        final g = (m['投资分组'] ?? m['groupName'] ?? '').trim();
        final c = double.tryParse((m['投资系数'] ?? m['coef'] ?? '').trim());
        if (g.isEmpty || c == null) continue;
        await db.into(db.dimGroupCoefs).insert(
              DimGroupCoefsCompanion.insert(groupName: g, coef: c),
              mode: InsertMode.insertOrReplace,
            );
        n++;
      }
      await db.into(db.importBatches).insert(
            ImportBatchesCompanion.insert(
              id: batchId,
              kind: 'group_coefs',
              startedAt: started,
              finishedAt: Value(_now()),
              totalRows: Value(rows.length),
              insertedRows: Value(n),
              ok: const Value(true),
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return ImportSummary(batchId: batchId, total: rows.length, inserted: n, skipped: rows.length - n, finishedAt: _now());
  }

  /// 家庭投资事件（PBIX 导出 CSV）。
  Future<ImportSummary> importEvents(List<Map<String, String>> rows) async {
    final batchId = _batchId('evt');
    final started = _now();
    var n = 0;
    await db.transaction(() async {
      for (var i = 0; i < rows.length; i++) {
        final m = rows[i];
        final date = (m['日期'] ?? '').trim();
        if (date.isEmpty) continue;
        final key = fnv1a64Hex([date, m['事件'] ?? '', m['详细信息'] ?? '', m['投资名称'] ?? '', m['影响金额'] ?? ''].join('|'));
        final res = await db.into(db.factEvents).insert(
              FactEventsCompanion.insert(
                date: date,
                event: Value(_nil(m['事件'])),
                detail: Value(_nil(m['详细信息'])),
                investType: Value(_nil(m['投资类型'])),
                investName: Value(_nil(m['投资名称'])),
                impactAmount: Value(double.tryParse((m['影响金额'] ?? '').trim())),
                dedupKey: key,
              ),
              mode: InsertMode.insertOrIgnore,
            );
        if (res != 0) n++;
      }
      await db.into(db.importBatches).insert(
            ImportBatchesCompanion.insert(
              id: batchId,
              kind: 'events',
              startedAt: started,
              finishedAt: Value(_now()),
              totalRows: Value(rows.length),
              insertedRows: Value(n),
              ok: const Value(true),
            ),
            mode: InsertMode.insertOrReplace,
          );
    });
    return ImportSummary(batchId: batchId, total: rows.length, inserted: n, skipped: rows.length - n, finishedAt: _now());
  }

  static String? _nil(String? s) {
    final t = (s ?? '').trim();
    return t.isEmpty || t == 'null' ? null : t;
  }
}