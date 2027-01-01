import 'dart:typed_data';

import 'package:core_calc/core_calc.dart' show computeUndervalueRatio;
import 'package:core_models/core_models.dart';

import 'trade_mapping.dart';
import 'xlsx_reader.dart';

/// 单行解析错误。
class ImportRowError {
  const ImportRowError(this.row, this.message);
  final int row;
  final String message;
  @override
  String toString() => '第 $row 行：$message';
}

/// 导入预览结果（解析但不写库）。
class ImportPreview<T> {
  ImportPreview({
    required this.rows,
    required this.errors,
    required this.totalRows,
  });
  final List<T> rows;
  final List<ImportRowError> errors;
  final int totalRows;

  bool get ok => errors.isEmpty;
}

/// 口径样例：一笔买入 / 一笔卖出 / 一笔股息在「原文 → 入库值」之间的差异（向导第 2 步确认卡）。
class TradeSample {
  const TradeSample({
    required this.rowNo,
    required this.tradeClass,
    required this.rawDir,
    required this.rawQty,
    required this.rawPrice,
    required this.rawAmount,
    required this.qty,
    required this.amount,
  });

  final int rowNo;
  final TradeClass tradeClass;

  /// 原文（文件里的值，未补数量符号、未翻转金额）。
  final String rawDir;
  final double rawQty;
  final double rawPrice;
  final double rawAmount;

  /// 入库值（数量带符号：买正卖负；金额为资金视角：买负卖正）。
  final double qty;
  final double amount;
}

/// 按映射解析的结果：解析预览 + 口径提示（补符号 / 翻转 / 体检 / 样例）。
class MappedTradePreview {
  MappedTradePreview({
    required this.preview,
    required this.fingerprint,
    required this.headers,
    required this.qtySignFilled,
    required this.amountFlipped,
    required this.consistencyWarnings,
    required this.otherCount,
    required this.samples,
  });

  final ImportPreview<TradeDraft> preview;

  /// 表头指纹（[TradeMapping.fingerprintOf]）。
  final String fingerprint;

  /// 表头行的列名（原始文本，去首尾空白）。
  final List<String> headers;

  /// 方向来源 A 且所有非零数量均为正 → 已按方向补正负号（买入为正、卖出为负）。
  final bool qtySignFilled;

  /// 金额口径选了「交易视角」→ 买卖行金额已翻转为资金视角（股息 / 红利税未翻）。
  final bool amountFlipped;

  /// 一致性体检提示（|数量×价格| 与 |金额| 差异 > 5% 且 > 1 元，最多 3 条）。
  final List<String> consistencyWarnings;

  /// 分类为「其他」的行数（不影响持仓，提示用户确认方向列）。
  final int otherCount;

  /// 口径样例（按 买入 → 卖出 → 股息 的顺序，有几类给几类）。
  final List<TradeSample> samples;

  List<TradeDraft> get rows => preview.rows;
  List<ImportRowError> get errors => preview.errors;
  int get totalRows => preview.totalRows;
  bool get ok => preview.ok;
}

/// 交易流水草稿（来自 家庭资产数据.xlsx → 家庭动产(场内投资)）。
class TradeDraft {
  TradeDraft({
    required this.date,
    required this.code,
    required this.name,
    required this.holder,
    required this.channel,
    required this.qty,
    required this.price,
    required this.amount,
    required this.fee,
    required this.stampTax,
    required this.transferFee,
    required this.tradeClass,
    required this.remark,
    required this.dedupKey,
    required this.sourceRow,
  });

  final String date;
  final String code;
  final String name;
  final String holder;
  final String channel;
  final double qty;
  final double price;
  final double amount;
  final double fee;
  final double stampTax;
  final double transferFee;
  final TradeClass tradeClass;
  final String remark;
  final String dedupKey;
  final int sourceRow;
}

/// 网格历史草稿（来自 家庭资产数据.xlsx → 家庭投资网格，旧“已生效建议”留存）。
class GridHistoryDraft {
  GridHistoryDraft({
    required this.effectiveDate,
    required this.holder,
    required this.channel,
    required this.investType,
    required this.code,
    required this.name,
    required this.upStep,
    required this.downStep,
    required this.buyQty,
    required this.sellQty,
    required this.holdingReturn,
    required this.incrReturn,
    required this.sourceRow,
  });

  final String effectiveDate;
  final String holder;
  final String channel;
  final String investType;
  final String code;
  final String name;
  final double? upStep;
  final double? downStep;
  final double? buyQty;
  final double? sellQty;
  final double? holdingReturn;
  final double? incrReturn;
  final int sourceRow;
}

/// 估值草稿（来自 家庭投资数据.xlsx → 股指估值数据）。
class ValuationDraft {
  ValuationDraft({
    required this.date,
    required this.indexName,
    required this.prosperity,
    required this.pePbPct,
    required this.roe,
    required this.undervalueRatio,
    required this.sourceRow,
  });

  final String date;
  final String indexName;
  final double? prosperity;
  final double? pePbPct;
  final double? roe;
  final double? undervalueRatio;
  final int sourceRow;
}

/// 别名预选结果：映射 + 哪些字段是「按别名自动匹配」出来的（界面据此标注）。
class MappingSuggestion {
  const MappingSuggestion({required this.mapping, required this.autoMatched});

  final TradeMapping mapping;
  final Set<TradeField> autoMatched;
}

/// 按现有别名表（[ExcelImporters.fieldAliases]）为表头预选列映射。
///
/// 每个字段取第一个能在表头里找到的别名列；找不到的字段为 `null`（不导入）。
///
/// [dataRows]：表头之下的数据行（可选）。给了就按「方向列文字 ↔ 金额符号」的对照来选金额列：
/// - 同一张表可能同时有「成交金额」与「发生金额」两列，而不同表里这两列的含义 / 符号并不统一
///   （券商表：发生金额=带费结算额、买负卖正；手工整理表：两列同额但互为反号）；
/// - 于是按别名优先级逐列投票，取**第一个与方向一致（买入为负、卖出为正 = 资金视角）**的列；
///   全部候选都与方向反向（整表买正卖负）→ 取第一顺位列并把口径设为 [AmountConvention.tradeView]；
///   没给数据行 / 没有方向列 → 沿用第一顺位列 + 默认资金视角。
MappingSuggestion suggestMapping(
  List<String> headers, {
  String sheetName = '',
  int headerRowIndex = 1,
  List<List<String>>? dataRows,
}) {
  final byNorm = <String, String>{};
  final normIndex = <String, int>{};
  for (var i = 0; i < headers.length; i++) {
    final h = headers[i];
    final n = normHeader(h);
    if (n.isNotEmpty && !byNorm.containsKey(n)) {
      byNorm[n] = h.trim();
      normIndex[n] = i;
    }
  }
  final cols = <TradeField, String?>{};
  final auto = <TradeField>{};
  for (final f in TradeField.values) {
    if (f == TradeField.amount) continue; // 金额列稍后按「符号是否与方向一致」挑选
    String? hit;
    for (final a in ExcelImporters.fieldAliases[f] ?? const <String>[]) {
      final raw = byNorm[normHeader(a)];
      if (raw != null) {
        hit = raw;
        break;
      }
    }
    cols[f] = hit;
    if (hit != null) auto.add(f);
  }
  // 金额列候选（按别名优先级去重）
  final amountCandidates = <String>[];
  for (final a in ExcelImporters.fieldAliases[TradeField.amount] ?? const <String>[]) {
    final raw = byNorm[normHeader(a)];
    if (raw != null && !amountCandidates.contains(raw)) amountCandidates.add(raw);
  }
  String? amountCol = amountCandidates.isEmpty ? null : amountCandidates.first;
  var convention = AmountConvention.fundsView;
  final dirName = cols[TradeField.direction];
  final dirIdx = dirName == null ? null : normIndex[normHeader(dirName)];
  if (amountCandidates.isNotEmpty && dirIdx != null && dataRows != null && dataRows.isNotEmpty) {
    ({int funds, int trade}) votesOf(String col) {
      final amtIdx = normIndex[normHeader(col)]!;
      var funds = 0;
      var trade = 0;
      for (final r in dataRows) {
        if (r.every((c) => c.trim().isEmpty)) continue;
        final d = dirIdx < r.length ? r[dirIdx].trim() : '';
        final a = amtIdx < r.length ? ExcelImporters._numOrNull(r[amtIdx]) : null;
        if (a == null || a == 0) continue;
        final isBuy = d.contains('买入') || d.contains('申购') || d.contains('配股');
        final isSell = d.contains('卖出');
        if (isBuy && !isSell) {
          a < 0 ? funds++ : trade++;
        } else if (isSell) {
          a > 0 ? funds++ : trade++;
        }
      }
      return (funds: funds, trade: trade);
    }

    var picked = false;
    String? firstInverted;
    for (final col in amountCandidates) {
      final v = votesOf(col);
      if (v.funds + v.trade == 0) continue; // 该列没有可用于对照的行
      if (v.funds >= v.trade) {
        amountCol = col;
        convention = AmountConvention.fundsView;
        picked = true;
        break;
      }
      firstInverted ??= col;
    }
    if (!picked && firstInverted != null) {
      // 所有候选列都是「买正卖负」→ 整表交易视角
      amountCol = firstInverted;
      convention = AmountConvention.tradeView;
    }
  }
  cols[TradeField.amount] = amountCol;
  if (amountCol != null) auto.add(TradeField.amount);
  return MappingSuggestion(
    mapping: TradeMapping(
      sheetName: sheetName,
      headerRowIndex: headerRowIndex,
      columns: cols,
      amountConvention: convention,
      label: TradeMapping.labelOf(headers),
    ),
    autoMatched: auto,
  );
}

/// Excel 导入适配器集合（只解析内存字节，不触碰源文件）。
class ExcelImporters {
  static const String sheetTrades = '家庭动产(场内投资)';
  static const String sheetGrid = '家庭投资网格';
  static const String sheetValuation = '股指估值数据';

  /// 模板与用户自建表常用的工作表名（优先识别）。
  static const String sheetTradesFriendly = '交易流水';

  /// 交易流水表头别名：用户的表可能来自券商导出、自己手记或模板，
  /// 只要包含「日期 + 编码/代码」，其余列按别名匹配即可（v0.5 UX2-02）。
  static const List<String> dateAliases = ['日期', '成交日期', '交易日期', '发生日期', '业务日期', '交割日期'];
  static const List<String> codeAliases = ['编码', '代码', '证券代码', '证券编码', '股票代码', '基金代码', '标的代码'];
  static const List<String> nameAliases = ['投资名称', '证券名称', '名称', '股票名称', '基金名称'];
  static const List<String> dirAliases = ['委托方向', '方向', '买卖', '买卖方向', '买卖标志', '业务名称', '操作'];
  static const List<String> qtyAliases = ['交易数量(股)', '交易数量', '成交数量', '数量', '成交股数', '股数'];
  static const List<String> priceAliases = ['交易单价', '成交价格', '成交单价', '价格', '单价', '成交价'];
  /// 金额列的别名，**按优先级排序**：[suggestMapping] 取第一个命中列，所以「结算金额」口径的列
  /// （发生金额 / 清算金额 / 结算金额）排在「成交金额」前面 —— 券商表里成交金额是 数量×成交价、
  /// 不含税费，用它当成本会把买入价算低、卖出净额算高；「发生金额」才是带费的最终结算金额。
  /// 各表金额列的**符号**不统一（同一列名可能买负卖正，也可能买正卖负），由
  /// [suggestMapping] 按数据行自动判定 [AmountConvention]，不靠列名猜。
  static const List<String> amountAliases = ['发生金额', '清算金额', '结算金额', '成交金额', '金额', '成交额', '发生额'];
  static const List<String> feeAliases = ['手续费', '佣金', '交易手续费', '费用'];
  static const List<String> stampAliases = ['印花税'];
  static const List<String> transferAliases = ['过户费', '过户手续费'];
  static const List<String> holderAliases = ['持有人', '账户', '股东账户', '资金账户', '账户名称'];
  static const List<String> channelAliases = ['投资渠道', '交易渠道', '渠道', '交易市场'];
  static const List<String> remarkAliases = ['备注', '摘要', '说明'];

  /// 模板可用的标准表头（与解析别名一致，用户按此填即可导入）。
  static const List<String> tradeTemplateHeaders = [
    '日期', '编码', '投资名称', '委托方向', '交易数量(股)', '交易单价', '成交金额',
    '手续费', '印花税', '过户费', '持有人', '投资渠道', '备注',
  ];

  /// 归一化：去 BOM / 空格 / 全角括号、统一小写（实现集中在 trade_mapping.normHeader）。
  static String _norm(String s) => normHeader(s);

  /// 13 个交易字段的列名别名（向导初始预选与自动识别共用同一张表）。
  static const Map<TradeField, List<String>> fieldAliases = {
    TradeField.date: dateAliases,
    TradeField.code: codeAliases,
    TradeField.name: nameAliases,
    TradeField.direction: dirAliases,
    TradeField.qty: qtyAliases,
    TradeField.price: priceAliases,
    TradeField.amount: amountAliases,
    TradeField.fee: feeAliases,
    TradeField.stampTax: stampAliases,
    TradeField.transferFee: transferAliases,
    TradeField.holder: holderAliases,
    TradeField.channel: channelAliases,
    TradeField.remark: remarkAliases,
  };

  /// 在整本工作簿里找交易流水表：先认已知表名，再按「含日期 + 编码列」自动识别。
  static String? findTradesSheet(XlsxWorkbook wb) {
    const known = {sheetTrades, sheetTradesFriendly, '交易记录', '成交记录', '场内交易记录', '交易明细'};
    final knownNorm = {for (final n in known) _norm(n)};
    for (final n in wb.sheetNames) {
      if (knownNorm.contains(_norm(n))) return n;
    }
    for (final n in wb.sheetNames) {
      final rows = wb.sheet(n);
      if (rows == null || rows.isEmpty) continue;
      final keys = {for (final h in rows.first) _norm(h)};
      final hasDate = dateAliases.any((a) => keys.contains(_norm(a)));
      final hasCode = codeAliases.any((a) => keys.contains(_norm(a)));
      if (hasDate && hasCode) return n;
    }
    return null;
  }

  static double _num(String? s, [double fallback = 0]) {
    if (s == null) return fallback;
    final t = s.trim().replaceAll(',', '').replaceAll('%', '');
    if (t.isEmpty || t == '-' || t == 'None' || t == 'null') return fallback;
    return double.tryParse(t) ?? fallback;
  }

  static double? _numOrNull(String? s) {
    if (s == null) return null;
    final t = s.trim().replaceAll(',', '').replaceAll('%', '');
    if (t.isEmpty || t == '-' || t == 'None' || t == 'null') return null;
    return double.tryParse(t);
  }

  /// 委托方向文本 → 交易分类。
  static TradeClass classifyDirection(String dir, double qty, double amount) {
    final d = dir.trim();
    if (d.contains('买入') || d == '证券买入' || d.contains('申购') || d.contains('配股')) {
      if (d.contains('配股')) return TradeClass.rightsIssue;
      return TradeClass.buy;
    }
    if (d.contains('卖出')) return TradeClass.sell;
    if (d.contains('股息红利税') || d.contains('红利税')) return TradeClass.dividendTax;
    if (d.contains('股息') || d.contains('除息') || d.contains('红利入')) return TradeClass.cashDividend;
    if (d.contains('红股') || d.contains('送股') || d.contains('转增')) return TradeClass.shareBonus;
    if (d.contains('折算') || d.contains('拆分') || d.contains('份额')) return TradeClass.shareConvert;
    // 无方向文本时按特征推断
    if (qty == 0 && amount > 0) return TradeClass.cashDividend;
    if (qty == 0 && amount < 0) return TradeClass.dividendTax;
    if (amount == 0 && qty > 0) return TradeClass.shareBonus;
    return TradeClass.other;
  }

  /// 解析交易流水表（自动识别工作表 + 按别名预选列，走与列映射向导同一套行解析）。
  static ImportPreview<TradeDraft> parseTrades(Uint8List bytes) {
    final wb = XlsxWorkbook.decode(bytes);
    final sheetName = findTradesSheet(wb);
    if (sheetName == null) {
      return ImportPreview(
        rows: [],
        errors: [
          ImportRowError(
            0,
            '没有识别到交易流水表。本文件的工作表：${wb.sheetNames.join('、')}。'
                '可下载「交易流水」模板照样子填，或让表头包含「日期」和「编码/代码」两列后重试。',
          ),
        ],
        totalRows: 0,
      );
    }
    final rows = wb.sheet(sheetName)!;
    if (rows.isEmpty) {
      return ImportPreview(rows: [], errors: [ImportRowError(0, '工作表「$sheetName」是空的')], totalRows: 0);
    }
    final headerNorm = {for (final h in rows.first) _norm(h)};
    final missing = <String>[
      if (!dateAliases.any((a) => headerNorm.contains(_norm(a)))) '日期（或成交日期/交易日期）',
      if (!codeAliases.any((a) => headerNorm.contains(_norm(a)))) '编码（或代码/证券代码）',
    ];
    if (missing.isNotEmpty) {
      final found = rows.first.where((h) => h.trim().isNotEmpty).take(12).join('、');
      return ImportPreview(
        rows: [],
        errors: [
          ImportRowError(
            0,
            '工作表「$sheetName」缺少必需列：${missing.join('、')}。'
                '当前表头：${found.isEmpty ? '（空）' : found}。可下载模板对照修改。',
          ),
        ],
        totalRows: 0,
      );
    }
    // 自动识别 = 表头在第 1 行 + 按别名预选列，与列映射向导走同一条行解析路径
    // （lenient：不强制要求数量 / 金额列，保持 v0.5 行为；数量全为正且有方向列时同样按方向补正负号）。
    // 传入数据行，让 suggestMapping 按「方向 vs 金额符号」判定金额口径（各表符号不统一）。
    final sug = suggestMapping(
      rows.first,
      sheetName: sheetName,
      headerRowIndex: 1,
      dataRows: rows.length > 1 ? rows.sublist(1) : const [],
    );
    final mp = _parseMappedRows(rows, sug.mapping, lenient: true);
    return ImportPreview(rows: mp.rows, errors: mp.errors, totalRows: mp.totalRows);
  }

  /// 按列映射解析交易流水（列映射向导用）：表头行偏移、方向来源、数量补符号、金额口径翻转。
  ///
  /// 只在内存解析、不写库；文件不是合法 xlsx（加密 / 损坏 / 伪装）时返回可见错误而不是抛异常。
  static MappedTradePreview parseTradesMapped(Uint8List bytes, TradeMapping mapping) {
    final XlsxWorkbook wb;
    try {
      wb = XlsxWorkbook.decode(bytes);
    } catch (_) {
      return _failedMapped(
        '这个文件无法按 .xlsx 解析（可能已加密、损坏，或只是改了扩展名，不是真正的 xlsx）。请在 Excel/WPS 中重新另存为 .xlsx 后重试',
      );
    }
    final rows = wb.sheet(mapping.sheetName);
    if (rows == null) {
      return _failedMapped('找不到工作表「${mapping.sheetName}」。本文件的工作表：${wb.sheetNames.join('、')}');
    }
    if (rows.isEmpty) return _failedMapped('工作表「${mapping.sheetName}」是空的');
    return _parseMappedRows(rows, mapping);
  }

  static MappedTradePreview _failedMapped(String message) => MappedTradePreview(
        preview: ImportPreview(rows: const [], errors: [ImportRowError(0, message)], totalRows: 0),
        fingerprint: '',
        headers: const [],
        qtySignFilled: false,
        amountFlipped: false,
        consistencyWarnings: const [],
        otherCount: 0,
        samples: const [],
      );

  /// 行解析的唯一实现：`parseTrades`（自动识别）与 `parseTradesMapped`（列映射）都走这里。
  static MappedTradePreview _parseMappedRows(List<List<String>> rows, TradeMapping mapping, {bool lenient = false}) {
    final headerIdx = mapping.headerRowIndex - 1;
    if (headerIdx < 0 || headerIdx >= rows.length) {
      return _failedMapped('表头行（第 ${mapping.headerRowIndex} 行）超出工作表范围：这张表共 ${rows.length} 行');
    }
    final headers = [for (final h in rows[headerIdx]) h.trim()];
    final fingerprint = TradeMapping.fingerprintOf(headers);
    // 列名 → 列下标（按归一化表头，同名取第一列）
    final colIndex = <String, int>{};
    for (var c = 0; c < headers.length; c++) {
      final n = normHeader(headers[c]);
      if (n.isNotEmpty) colIndex.putIfAbsent(n, () => c);
    }
    final fieldCol = <TradeField, int>{};
    final missingCols = <String>[];
    for (final f in TradeField.values) {
      final name = mapping.columnOf(f);
      if (name == null || name.trim().isEmpty) continue;
      final idx = colIndex[normHeader(name)];
      if (idx == null) {
        missingCols.add('${f.label}→「${name.trim()}」');
      } else {
        fieldCol[f] = idx;
      }
    }
    if (!lenient) {
      final errs = <String>[...mapping.validationErrors];
      if (missingCols.isNotEmpty) errs.add('当前表头中找不到这些列：${missingCols.join('、')}');
      if (fieldCol[TradeField.qty] == null && fieldCol[TradeField.amount] == null && !errs.any((e) => e.contains('数量'))) {
        errs.add('「数量」与「金额」至少要映射一个：两者都不映射就无法判断买卖方向与发生金额');
      }
      if (errs.isNotEmpty) {
        return MappedTradePreview(
          preview: ImportPreview(rows: const [], errors: [ImportRowError(0, errs.join('；'))], totalRows: 0),
          fingerprint: fingerprint,
          headers: headers,
          qtySignFilled: false,
          amountFlipped: false,
          consistencyWarnings: const [],
          otherCount: 0,
          samples: const [],
        );
      }
    }
    String cell(List<String> row, TradeField f) {
      final c = fieldCol[f];
      if (c == null || c >= row.length) return '';
      return row[c].trim();
    }

    final hasDirectionCol = fieldCol[TradeField.direction] != null;
    final directionByColumn = mapping.directionSource == DirectionSource.directionColumn;
    // 预扫描：方向来源 A 且所有非零数量均为正 → 数量列恒为正，导入时按方向补正负号
    var qtySignFilled = false;
    if (directionByColumn && hasDirectionCol && fieldCol[TradeField.qty] != null) {
      var sawNonZero = false;
      var allPositive = true;
      for (var i = headerIdx + 1; i < rows.length; i++) {
        final r = rows[i];
        if (r.every((c) => c.trim().isEmpty)) continue;
        final q = _num(cell(r, TradeField.qty));
        if (q != 0) {
          sawNonZero = true;
          if (q < 0) {
            allPositive = false;
            break;
          }
        }
      }
      qtySignFilled = sawNonZero && allPositive;
    }
    final drafts = <TradeDraft>[];
    final errors = <ImportRowError>[];
    final seen = <String, int>{};
    final warnings = <String>[];
    final samples = <TradeClass, TradeSample>{};
    var otherCount = 0;
    var dataRows = 0;
    for (var i = headerIdx + 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.every((c) => c.trim().isEmpty)) continue;
      dataRows++;
      final rowNo = i + 1;
      final dateRaw = cell(r, TradeField.date);
      final date = normalizeDateText(dateRaw);
      final code = cell(r, TradeField.code).toUpperCase();
      if (date == null) {
        errors.add(ImportRowError(rowNo, '日期无法解析：$dateRaw'));
        continue;
      }
      if (code.isEmpty) {
        errors.add(ImportRowError(rowNo, '缺少编码'));
        continue;
      }
      final dirRaw = directionByColumn ? cell(r, TradeField.direction) : '';
      final rawQty = _num(cell(r, TradeField.qty));
      final price = _num(cell(r, TradeField.price));
      final rawAmount = _num(cell(r, TradeField.amount));
      final fee = _num(cell(r, TradeField.fee));
      final stamp = _num(cell(r, TradeField.stampTax));
      final transfer = _num(cell(r, TradeField.transferFee));
      final remark = cell(r, TradeField.remark);
      final holder = cell(r, TradeField.holder);
      final channel = cell(r, TradeField.channel);
      final name = cell(r, TradeField.name);

      final TradeClass cls;
      var qty = rawQty;
      var amount = rawAmount;
      if (directionByColumn) {
        cls = classifyDirection(dirRaw, rawQty, rawAmount);
        if (qtySignFilled) {
          if (cls == TradeClass.buy || cls == TradeClass.rightsIssue) {
            qty = rawQty.abs();
          } else if (cls == TradeClass.sell) {
            qty = -rawQty.abs();
          }
        }
      } else {
        // 数量带符号：不读方向列，按正负判定买 / 卖；数量为 0 时按金额特征分类（股息 / 红利税）
        if (rawQty > 0) {
          cls = TradeClass.buy;
        } else if (rawQty < 0) {
          cls = TradeClass.sell;
        } else {
          cls = classifyDirection('', 0, rawAmount);
        }
      }
      if (mapping.amountConvention == AmountConvention.tradeView &&
          (cls == TradeClass.buy || cls == TradeClass.sell || cls == TradeClass.rightsIssue)) {
        amount = -rawAmount;
      }
      // 方向与金额符号互相矛盾的行（源表偶发：证券买入却记了正金额）
      // → 以方向为准归一为资金视角（买负卖正）。
      // 不归一的话这类行进账本时既不算买也不算卖（qty>0 但 amount<0 会被跳过），等于凭空少一笔买入。
      // 只在有数量（真实买卖份额）时归一；qty == 0 的行是现金类（股息 / 红利税等），金额正负本身带含义，不动。
      if (amount != 0 && qty != 0) {
        final bool wrongSign = (cls == TradeClass.buy || cls == TradeClass.rightsIssue) ? amount > 0 : (cls == TradeClass.sell && amount < 0);
        if (wrongSign) {
          amount = -amount;
          if (warnings.length < 3) {
            warnings.add('第 $rowNo 行「$dirRaw」与金额符号相反（${rawAmount.toStringAsFixed(2)}），已按方向归一为资金视角（买入为负、卖出为正）');
          }
        }
      }
      // 注意：这里**不**给「金额为空」的买卖行补金额。
      // 源表里「有数量、没有金额」的买入行不是漏填，而是 ETF 份额拆分（1:4 等）的新增份额：
      // 券商流水中以「证券买入、成交数量 = 新增份额（= 拆分前持仓 × 3）、金额为空」记录
      // （例：某 ETF 份额拆分，拆分前一日买入新增份额、金额空）。
      // 原样保留 amount = 0 进账本，账本会按「公司行为：只增数量、成本不变」处理
      // （见 core_calc TradeFlow.isShareCorporate）。按 数量×价格 补成本会把成本价抬高。
      // 一致性体检：|数量 × 价格| 与 |金额| 差得较多 → 只提示不阻断
      if ((cls == TradeClass.buy || cls == TradeClass.sell || cls == TradeClass.rightsIssue) &&
          rawQty != 0 &&
          price != 0 &&
          rawAmount != 0) {
        final calc = (rawQty.abs() * price.abs()).abs();
        final got = rawAmount.abs();
        final diff = (calc - got).abs();
        final base = calc > got ? calc : got;
        if (base > 0 && diff > 1.0 && diff / base > 0.05 && warnings.length < 3) {
          warnings.add(
            '第 $rowNo 行「数量 × 价格」（${calc.toStringAsFixed(2)}）与「金额」（${got.toStringAsFixed(2)}）差得较多，请确认这三列有没有选错',
          );
        }
      }
      if (cls == TradeClass.other) otherCount++;
      if ((cls == TradeClass.buy || cls == TradeClass.sell || cls == TradeClass.cashDividend) && !samples.containsKey(cls)) {
        samples[cls] = TradeSample(
          rowNo: rowNo,
          tradeClass: cls,
          rawDir: dirRaw,
          rawQty: rawQty,
          rawPrice: price,
          rawAmount: rawAmount,
          qty: qty,
          amount: amount,
        );
      }
      final base = [
        date, code, holder, channel, dirRaw, rawQty, price, rawAmount, fee, stamp, transfer, remark,
      ].join('|');
      final occurrence = (seen[base] ?? 0) + 1;
      seen[base] = occurrence;
      final remarkText = remark.isEmpty ? dirRaw : (dirRaw.isEmpty ? remark : '$dirRaw；$remark');
      drafts.add(TradeDraft(
        date: date,
        code: code,
        name: name,
        holder: holder,
        channel: channel,
        qty: qty,
        price: price,
        amount: amount,
        fee: fee,
        stampTax: stamp,
        transferFee: transfer,
        tradeClass: cls,
        remark: remarkText,
        dedupKey: fnv1a64Hex('$base|$occurrence'),
        sourceRow: rowNo,
      ));
    }
    if (!lenient && dataRows == 0) {
      return MappedTradePreview(
        preview: ImportPreview(rows: const [], errors: [ImportRowError(0, '这张表有表头但没有数据行')], totalRows: 0),
        fingerprint: fingerprint,
        headers: headers,
        qtySignFilled: qtySignFilled,
        amountFlipped: mapping.amountConvention == AmountConvention.tradeView,
        consistencyWarnings: const [],
        otherCount: 0,
        samples: const [],
      );
    }
    return MappedTradePreview(
      preview: ImportPreview(rows: drafts, errors: errors, totalRows: dataRows),
      fingerprint: fingerprint,
      headers: headers,
      qtySignFilled: qtySignFilled,
      amountFlipped: mapping.amountConvention == AmountConvention.tradeView,
      consistencyWarnings: warnings,
      otherCount: otherCount,
      samples: [
        for (final c in const [TradeClass.buy, TradeClass.sell, TradeClass.cashDividend])
          if (samples.containsKey(c)) samples[c]!,
      ],
    );
  }

  /// 解析 家庭资产数据.xlsx 的“家庭投资网格”历史表。
  static ImportPreview<GridHistoryDraft> parseGridHistory(Uint8List bytes) {
    final wb = XlsxWorkbook.decode(bytes);
    final rows = wb.sheet(sheetGrid);
    if (rows == null || rows.isEmpty) {
      return ImportPreview(rows: [], errors: [ImportRowError(0, '找不到工作表“$sheetGrid”')], totalRows: 0);
    }
    final maps = XlsxWorkbook.toMaps(rows);
    final drafts = <GridHistoryDraft>[];
    final errors = <ImportRowError>[];
    for (var i = 0; i < maps.length; i++) {
      final m = maps[i];
      final rowNo = i + 2;
      final date = normalizeDateText(m['生效日期'] ?? '');
      final code = (m['投资编码'] ?? '').trim();
      if (date == null || code.isEmpty) {
        errors.add(ImportRowError(rowNo, '生效日期或投资编码缺失'));
        continue;
      }
      drafts.add(GridHistoryDraft(
        effectiveDate: date,
        holder: (m['投资人'] ?? '').trim(),
        channel: (m['投资渠道'] ?? '').trim(),
        investType: (m['资产负债类型'] ?? '').trim(),
        code: code,
        name: (m['投资资产名'] ?? '').trim(),
        upStep: _numOrNull(m['每上涨']),
        downStep: _numOrNull(m['每下跌']),
        buyQty: _numOrNull(m['买委量']),
        sellQty: _numOrNull(m['卖委量']),
        holdingReturn: _numOrNull(m['当时持仓收益率']),
        incrReturn: _numOrNull(m['当时增量收益率']),
        sourceRow: rowNo,
      ));
    }
    return ImportPreview(rows: drafts, errors: errors, totalRows: maps.length);
  }

  /// 解析 家庭投资数据.xlsx 的“股指估值数据”表。
  ///
  /// 列为：日期、股指名称、景气度、PE/PB百分位、净资产收益率、低估比例。
  /// 估值来自东方财富 App“指数估值”页人工抄录；空串表示未填（NULL）。
  /// 原 Excel 的「低估比例」是公式列（无缓存值，读出来为空），此时按原表公式
  /// 由 PE/PB百分位、ROE、景气度现场合成（见 [computeUndervalueRatio]）；若单元格本身有数值则优先使用它。
  static ImportPreview<ValuationDraft> parseValuations(Uint8List bytes) {
    final wb = XlsxWorkbook.decode(bytes);
    final rows = wb.sheet(sheetValuation);
    if (rows == null || rows.isEmpty) {
      return ImportPreview(rows: [], errors: [ImportRowError(0, '找不到工作表“$sheetValuation”')], totalRows: 0);
    }
    final maps = XlsxWorkbook.toMaps(rows);
    final drafts = <ValuationDraft>[];
    final errors = <ImportRowError>[];
    final seen = <String>{};
    for (var i = 0; i < maps.length; i++) {
      final m = maps[i];
      final rowNo = i + 2;
      final date = normalizeDateText(m['日期'] ?? '');
      final name = (m['股指名称'] ?? '').trim();
      if (date == null || name.isEmpty) {
        errors.add(ImportRowError(rowNo, '日期或股指名称缺失'));
        continue;
      }
      if (!seen.add('$name|$date')) {
        errors.add(ImportRowError(rowNo, '重复的（股指名称, 日期）：$name $date'));
        continue;
      }
      final prosperity = _numOrNull(m['景气度']);
      final pePbPct = _numOrNull(m['PE/PB百分位']);
      final roe = _numOrNull(m['净资产收益率']);
      drafts.add(ValuationDraft(
        date: date,
        indexName: name,
        prosperity: prosperity,
        pePbPct: pePbPct,
        roe: roe,
        undervalueRatio: _numOrNull(m['低估比例']) ??
            computeUndervalueRatio(pePbPct: pePbPct, roe: roe, prosperity: prosperity),
        sourceRow: rowNo,
      ));
    }
    return ImportPreview(rows: drafts, errors: errors, totalRows: maps.length);
  }
}