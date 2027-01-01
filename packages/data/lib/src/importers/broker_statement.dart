// 券商交割单解析（v0.8 自动同步交易流水）。
//
// 部分券商导出的「.xls 交割单」实际是 GBK（或 UTF-8）编码的制表符分隔文本：
//  - 每行 `\t` 分隔，单元格大量写成 Excel 文本公式 `="0.000"` / `="990045"`；
//  - 表头含「发生日期 / 证券代码 / 业务名称 / 成交数量 / 成交价格 / 发生金额 / 手续费 / 印花税 / 过户费 …」；
//  - 「发生金额」本身就是资金视角带符号（买负、卖正、股息正），与入库 `fact_trades.amount` 同口径；
//  - 可按代码整行剔除（默认 949999：闲置资金理财，不属于证券交易流水）。
//
// 只做解析（纯函数、不写库）：返回 [TradeDraft] 列表 + 剔除行数 + 行级错误。
// 入库由 [ImportService.importTrades] 完成（跨文件与跨来源语义去重见 trade_auto_sync.dart）。

import 'dart:convert';
import 'dart:typed_data';

import 'package:core_models/core_models.dart';
import 'package:fast_gbk/fast_gbk.dart';

import '../import_service.dart' show manualTradeAmount, manualTradeQty;
import 'excel_importers.dart';
import 'xlsx_reader.dart' show fnv1a64Hex, normalizeDateText;

/// 交割单解析结果。
class BrokerStatementParseResult {
  BrokerStatementParseResult({
    required this.rows,
    required this.totalDataRows,
    required this.excludedRows,
    required this.errors,
    required this.encoding,
  });

  /// 解析成功且未被剔除的流水草稿。
  final List<TradeDraft> rows;

  /// 表头之后的非空数据行数（含被剔除行）。
  final int totalDataRows;

  /// 命中忽略代码而整行剔除的行数。
  final int excludedRows;

  /// 行级 / 文件级错误（文件级错误时 rows 为空）。
  final List<ImportRowError> errors;

  /// 实际使用的解码方式：'utf-8' 或 'gbk'。
  final String encoding;
}

/// 券商交割单文本解析器。表头按别名识别（不写死列位置），便于不同券商/不同导出模板复用。
class BrokerStatementParser {
  BrokerStatementParser._();

  /// 默认忽略的证券代码：949999（闲置资金理财的申赎，不属于证券交易）。
  static const Set<String> defaultExcludedCodes = {'949999'};

  /// 交割单里没有「持有人 / 投资渠道」列，入库时用默认值补齐账户维度（均可在设置里改）。
  static const String defaultHolder = '我';
  static const String defaultChannel = '示例券商';

  // 表头别名（按优先级；比较时忽略空白与全半角括号差异之外的符号）。
  static const List<String> dateHeaders = ['发生日期', '成交日期', '交易日期', '清算日期', '日期'];
  static const List<String> codeHeaders = ['证券代码', '股票代码', '基金代码', '代码'];
  static const List<String> nameHeaders = ['证券名称', '股票名称', '基金名称', '证券简称', '名称'];
  static const List<String> bizHeaders = ['业务名称', '业务类型', '业务描述', '委托方向', '交易类别', '买卖方向'];
  static const List<String> flagHeaders = ['买卖标志', '买卖方向', '委托方向', '方向'];
  static const List<String> qtyHeaders = ['成交数量', '成交股数', '数量', '成交量'];
  static const List<String> priceHeaders = ['成交价格', '成交均价', '成交单价', '价格'];
  static const List<String> amountHeaders = ['发生金额', '清算金额', '结算金额', '成交金额', '成交发生额'];
  static const List<String> feeHeaders = ['手续费', '佣金'];
  static const List<String> stampHeaders = ['印花税'];
  static const List<String> transferHeaders = ['过户费'];
  static const List<String> otherFeeHeaders = ['其他费', '其他费用', '杂费'];
  static const List<String> remarkHeaders = ['备注', '摘要'];
  static const List<String> dealNoHeaders = ['成交编号', '成交序号', '合同编号'];
  static const List<String> holderHeaders = ['持有人', '股东姓名', '客户名称'];
  static const List<String> channelHeaders = ['投资渠道', '渠道', '券商', '营业部'];

  static String _normHeader(String s) => s.replaceAll(RegExp(r'\s+'), '').replaceAll('（', '(').replaceAll('）', ')').trim();

  /// 解码字节：去 BOM → 优先 UTF-8（严格），失败回退 GBK（券商导出常见）。
  static (String, String) decodeBytes(Uint8List bytes) {
    var b = bytes;
    if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) {
      b = Uint8List.sublistView(b, 3);
    }
    try {
      return (utf8.decode(b, allowMalformed: false), 'utf-8');
    } on FormatException {
      // 非 UTF-8：按 GBK 解码（遇到非法字节时宽松替换，不抛异常）
      try {
        return (gbk.decode(b, allowMalformed: true), 'gbk');
      } catch (_) {
        return (latin1.decode(b), 'latin1');
      }
    }
  }

  /// 单元格清洗：去首尾空白、去 Excel 文本公式包裹 `="…"`、去外层引号、去不换行空格。
  static String cleanCell(String raw) {
    var s = raw.replaceAll('\uFEFF', '').trim();
    final m = RegExp(r'^=\s*"(.*)"\s*$').firstMatch(s);
    if (m != null) s = m.group(1)!;
    if (s.length >= 2 && s.startsWith('"') && s.endsWith('"')) {
      s = s.substring(1, s.length - 1);
    }
    return s.replaceAll('\u00A0', ' ').trim();
  }

  static double? _num(String s) {
    final t = s.trim().replaceAll(',', '').replaceAll('%', '');
    if (t.isEmpty || t == '-' || t == '--' || t == 'None' || t == 'null') return null;
    return double.tryParse(t);
  }

  static int? _col(Map<String, int> byNorm, List<String> aliases) {
    for (final a in aliases) {
      final c = byNorm[_normHeader(a)];
      if (c != null) return c;
    }
    return null;
  }

  /// 解析交割单字节。
  ///
  /// [fileName] 仅用于错误提示；[excludedCodes] 命中的证券代码整行剔除并计入
  /// [BrokerStatementParseResult.excludedRows]；[defaultHolder] / [defaultChannel] 用于补齐账户维度。
  static BrokerStatementParseResult parseBytes(
    Uint8List bytes, {
    String fileName = '',
    Set<String> excludedCodes = defaultExcludedCodes,
    String defaultHolder = BrokerStatementParser.defaultHolder,
    String defaultChannel = BrokerStatementParser.defaultChannel,
  }) {
    final (text, encoding) = decodeBytes(bytes);
    final label = fileName.isEmpty ? '交割单' : '交割单「$fileName」';
    final lines = text.split(RegExp(r'\r\n|\r|\n'));

    // 1) 找表头行：前 30 行内同时含「日期」与「代码」列且含制表符的一行。
    var headerIdx = -1;
    var headers = const <String>[];
    for (var i = 0; i < lines.length && i < 30; i++) {
      if (!lines[i].contains('\t')) continue;
      final cells = lines[i].split('\t').map(cleanCell).toList();
      final norm = <String>{for (final c in cells) _normHeader(c)};
      final hasDate = dateHeaders.any((h) => norm.contains(_normHeader(h)));
      final hasCode = codeHeaders.any((h) => norm.contains(_normHeader(h)));
      if (hasDate && hasCode) {
        headerIdx = i;
        headers = cells;
        break;
      }
    }
    if (headerIdx < 0) {
      final hint = bytes.isNotEmpty && bytes[0] == 0x50 && bytes.length > 1 && bytes[1] == 0x4B
          ? '它看起来是 xlsx 文件，请改为导出文本交割单（.xls 文本 / .csv）'
          : '没有找到含「发生日期」「证券代码」列的表头行（可能不是常见券商式文本交割单，或为二进制 .xls）';
      return BrokerStatementParseResult(
        rows: const [],
        totalDataRows: 0,
        excludedRows: 0,
        errors: [ImportRowError(0, '$label：$hint')],
        encoding: encoding,
      );
    }

    final byNorm = <String, int>{};
    for (var c = 0; c < headers.length; c++) {
      byNorm.putIfAbsent(_normHeader(headers[c]), () => c);
    }
    final dateCol = _col(byNorm, dateHeaders);
    final codeCol = _col(byNorm, codeHeaders);
    final nameCol = _col(byNorm, nameHeaders);
    final bizCol = _col(byNorm, bizHeaders);
    final flagCol = _col(byNorm, flagHeaders);
    final qtyCol = _col(byNorm, qtyHeaders);
    final priceCol = _col(byNorm, priceHeaders);
    final amountCol = _col(byNorm, amountHeaders);
    final feeCol = _col(byNorm, feeHeaders);
    final stampCol = _col(byNorm, stampHeaders);
    final transferCol = _col(byNorm, transferHeaders);
    final otherFeeCol = _col(byNorm, otherFeeHeaders);
    final remarkCol = _col(byNorm, remarkHeaders);
    final dealNoCol = _col(byNorm, dealNoHeaders);
    final holderCol = _col(byNorm, holderHeaders);
    final channelCol = _col(byNorm, channelHeaders);

    final missing = <String>[
      if (dateCol == null) '发生日期',
      if (codeCol == null) '证券代码',
      if (bizCol == null && flagCol == null) '业务名称（或买卖标志）',
      if (qtyCol == null && amountCol == null) '成交数量（或发生金额）',
    ];
    if (missing.isNotEmpty) {
      return BrokerStatementParseResult(
        rows: const [],
        totalDataRows: 0,
        excludedRows: 0,
        errors: [ImportRowError(headerIdx + 1, '$label 表头缺少必需列：${missing.join('、')}')],
        encoding: encoding,
      );
    }

    final excl = {for (final c in excludedCodes) c.trim().toUpperCase()};
    final rows = <TradeDraft>[];
    final errors = <ImportRowError>[];
    var totalDataRows = 0;
    var excludedRows = 0;
    final occ = <String, int>{};

    for (var i = headerIdx + 1; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty) continue;
      final cells = line.split('\t').map(cleanCell).toList();
      if (cells.every((c) => c.isEmpty)) continue;
      String cell(int? c) => (c == null || c >= cells.length) ? '' : cells[c];
      final rowNo = i + 1; // 文件行号（1 起）
      totalDataRows++;

      final rawDate = cell(dateCol);
      final date = normalizeDateText(rawDate);
      // 合计/汇总行（「合计」「小计」等）不是流水，直接忽略不报错。
      if (rawDate.contains('合计') || rawDate.contains('小计') || rawDate.contains('总计')) continue;
      final code = cell(codeCol).trim().toUpperCase();
      if (date == null) {
        errors.add(ImportRowError(rowNo, '日期无法识别：「$rawDate」'));
        continue;
      }
      if (code.isEmpty) {
        errors.add(ImportRowError(rowNo, '证券代码为空'));
        continue;
      }
      // 硬性规则：忽略代码整行剔除（默认 949999 闲置资金理财），不报错、不计入错误。
      if (excl.contains(code)) {
        excludedRows++;
        continue;
      }

      final rawQty = _num(cell(qtyCol));
      final rawAmt = _num(cell(amountCol));
      final price = _num(cell(priceCol)) ?? 0.0;
      final fee1 = _num(cell(feeCol)) ?? 0.0;
      final stamp = _num(cell(stampCol)) ?? 0.0;
      final transfer = _num(cell(transferCol)) ?? 0.0;
      final otherFee = _num(cell(otherFeeCol)) ?? 0.0;
      final fee = fee1 + otherFee;

      final biz = cell(bizCol);
      final flag = cell(flagCol);
      final dirText = biz.isNotEmpty ? biz : flag;
      // 方向优先用「业务名称」（股息入帐的买卖标志也写「卖出」，不能取信）；业务名称识别不出时再看买卖标志。
      var cls = ExcelImporters.classifyDirection(dirText, rawQty ?? 0, rawAmt ?? 0);
      if (cls == TradeClass.other && flag.isNotEmpty && flag != biz) {
        cls = ExcelImporters.classifyDirection(flag, rawQty ?? 0, rawAmt ?? 0);
      }
      if (rawQty == null && rawAmt == null) {
        errors.add(ImportRowError(rowNo, '成交数量与发生金额都为空（$code ${dirText.isEmpty ? '无方向' : dirText}）'));
        continue;
      }
      final qtyAbs = (rawQty ?? 0.0).abs();
      // 数量：买正卖负、股息 0（「其他」保留原符号）。
      final qty = manualTradeQty(cls, rawQty ?? 0.0);
      // 金额：归一为资金视角（买负卖正、股息正、红利税负、送转 0；「其他」保留发生金额原值）。
      // 有「发生金额」就原样用（券商结算金额，已含手续费/印花税/过户费，买入价更高、卖出净额更低）；
      // 该列为空时才退化为「数量 × 价格 ± 三费」，仍把费用算进成本，不退回「成交价 × 数量」。
      final amount = manualTradeAmount(
        tradeClass: cls,
        qty: qtyAbs,
        price: price,
        amount: rawAmt,
        fee: fee,
        stampTax: stamp,
        transferFee: transfer,
      );

      final holder = cell(holderCol);
      final channel = cell(channelCol);
      final dealNo = cell(dealNoCol);
      final bizText = biz.isNotEmpty ? biz : (flag.isNotEmpty ? flag : dirText);
      final note = cell(remarkCol);
      final remark = note.isEmpty ? bizText : '$bizText；$note';

      // 去重键：内容 + 成交编号 + 文件内同内容序号（occurrence）。
      // 同一笔交易出现在多个交割单文件时 base 相同、occurrence 均为 0 → 同键 → 入库幂等去重；
      // 同文件内完全相同的多行靠 occurrence 区分，不会被误并。
      final base = [
        date,
        code,
        holder.isEmpty ? defaultHolder : holder,
        channel.isEmpty ? defaultChannel : channel,
        bizText,
        (rawQty ?? 0.0).toString(),
        price.toString(),
        (rawAmt ?? 0.0).toString(),
        fee.toString(),
        stamp.toString(),
        transfer.toString(),
        dealNo,
      ].join('|');
      final seq = occ[base] ?? 0;
      occ[base] = seq + 1;
      final dedupKey = fnv1a64Hex('broker|$base|$seq');

      rows.add(
        TradeDraft(
          date: date,
          code: code,
          name: cell(nameCol),
          holder: holder.isEmpty ? defaultHolder : holder,
          channel: channel.isEmpty ? defaultChannel : channel,
          qty: qty,
          price: price.abs(),
          amount: amount,
          fee: fee.abs(),
          stampTax: stamp.abs(),
          transferFee: transfer.abs(),
          tradeClass: cls,
          remark: remark,
          dedupKey: dedupKey,
          sourceRow: rowNo,
        ),
      );
    }

    return BrokerStatementParseResult(
      rows: rows,
      totalDataRows: totalDataRows,
      excludedRows: excludedRows,
      errors: errors,
      encoding: encoding,
    );
  }
}