// 列映射模型（v0.6 列映射向导）：把「表头列 → 交易字段」变成可保存的数据。
//
// 券商导出的列名与模板不同，且有三处口径差异（数量符号、金额视角、列错位）。
// 这里只描述「哪一列是什么字段 + 两处口径选择」，不碰写库与计算；
// 解析在 ExcelImporters.parseTradesMapped，记忆在 TradeMappingStore（app_meta）。

import 'xlsx_reader.dart' show fnv1a64Hex;

/// 可映射的 13 个交易字段（与 TradeDraft 字段一一对应）。
enum TradeField { date, code, name, direction, qty, price, amount, fee, stampTax, transferFee, holder, channel, remark }

extension TradeFieldMeta on TradeField {
  /// 界面中文名。
  String get label => switch (this) {
        TradeField.date => '日期',
        TradeField.code => '代码',
        TradeField.name => '名称',
        TradeField.direction => '方向',
        TradeField.qty => '数量',
        TradeField.price => '价格',
        TradeField.amount => '金额',
        TradeField.fee => '手续费',
        TradeField.stampTax => '印花税',
        TradeField.transferFee => '过户费',
        TradeField.holder => '持有人',
        TradeField.channel => '渠道',
        TradeField.remark => '备注',
      };

  /// 必需字段：日期、代码（数量与金额「至少一个」由 [TradeMapping.validationErrors] 检查）。
  bool get required => this == TradeField.date || this == TradeField.code;
}

/// 方向来源：
/// - [directionColumn] A. 有方向列（读列文本，走 classifyDirection）；
/// - [signedQty] B. 数量带符号（不读方向列，按正负判定买 / 卖）。
enum DirectionSource { directionColumn, signedQty }

/// 金额口径：
/// - [fundsView] A. 资金视角（买入为负、卖出为正；内核 calc_pipeline._toFlow 的假设，默认）；
/// - [tradeView] B. 交易视角（买入为正、卖出为负；导入边界统一翻转买卖行，股息/红利税不翻）。
enum AmountConvention { fundsView, tradeView }

/// 表头归一化：去 BOM / 空格 / 全角括号、统一小写（列名匹配与指纹共用同一规则）。
String normHeader(String s) => s
    .replaceAll('\uFEFF', '')
    .replaceAll('（', '(')
    .replaceAll('）', ')')
    .replaceAll('　', '')
    .replaceAll(' ', '')
    .trim()
    .toLowerCase();

/// 列 → 字段的映射（可 JSON 化，保存在 app_meta）。
class TradeMapping {
  const TradeMapping({
    required this.sheetName,
    this.headerRowIndex = 1,
    required this.columns,
    this.directionSource = DirectionSource.directionColumn,
    this.amountConvention = AmountConvention.fundsView,
    this.label = '',
  });

  /// 工作表名（读取 `wb.sheet(sheetName)`）。
  final String sheetName;

  /// 表头所在行（1 起始；1 = 工作表第一行；券商导出前几行常是账户标题）。
  final int headerRowIndex;

  /// 字段 → 表头列名（表头单元格原文，去掉首尾空白）；缺省 / null 表示「不导入」。
  /// 按归一化表头名解析到列（同名表头取第一列）。
  final Map<TradeField, String?> columns;

  final DirectionSource directionSource;
  final AmountConvention amountConvention;

  /// 人读标签（表头前 3 列拼接），用于「管理已保存的对应关系」。
  final String label;

  String? columnOf(TradeField f) => columns[f];

  /// 校验映射完整性（不检查列是否真的存在于某张表，那是解析器的事）：
  /// 必需 日期 + 代码；数量或金额至少一个；未映射方向列时必须显式选「数量带符号」。
  List<String> get validationErrors {
    final errs = <String>[];
    if ((columns[TradeField.date] ?? '').trim().isEmpty) {
      errs.add('缺少「日期」列：必须指定哪一列是交易日期');
    }
    if ((columns[TradeField.code] ?? '').trim().isEmpty) {
      errs.add('缺少「代码」列：必须指定哪一列是证券 / 基金代码');
    }
    final hasQty = (columns[TradeField.qty] ?? '').trim().isNotEmpty;
    final hasAmount = (columns[TradeField.amount] ?? '').trim().isNotEmpty;
    if (!hasQty && !hasAmount) {
      errs.add('「数量」与「金额」至少要映射一个：两者都不映射就无法判断买卖方向与发生金额');
    }
    if (directionSource == DirectionSource.directionColumn && (columns[TradeField.direction] ?? '').trim().isEmpty) {
      errs.add('未映射「方向」列时，请选择按数量正负判定买卖（数量带符号约定 B）');
    }
    return errs;
  }

  bool get isValid => validationErrors.isEmpty;

  TradeMapping copyWith({
    String? sheetName,
    int? headerRowIndex,
    Map<TradeField, String?>? columns,
    DirectionSource? directionSource,
    AmountConvention? amountConvention,
    String? label,
  }) {
    return TradeMapping(
      sheetName: sheetName ?? this.sheetName,
      headerRowIndex: headerRowIndex ?? this.headerRowIndex,
      columns: columns ?? this.columns,
      directionSource: directionSource ?? this.directionSource,
      amountConvention: amountConvention ?? this.amountConvention,
      label: label ?? this.label,
    );
  }

  Map<String, dynamic> toJson() => {
        'sheetName': sheetName,
        'headerRowIndex': headerRowIndex,
        'columns': {
          for (final e in columns.entries)
            if ((e.value ?? '').trim().isNotEmpty) e.key.name: e.value!.trim(),
        },
        'directionSource': directionSource.name,
        'amountConvention': amountConvention.name,
        'label': label,
      };

  static TradeMapping fromJson(Map<String, dynamic> m) {
    final cols = <TradeField, String?>{};
    final raw = m['columns'];
    if (raw is Map) {
      for (final f in TradeField.values) {
        final v = raw[f.name];
        if (v is String && v.trim().isNotEmpty) cols[f] = v.trim();
      }
    }
    return TradeMapping(
      sheetName: '${m['sheetName'] ?? ''}',
      headerRowIndex: (m['headerRowIndex'] as num?)?.toInt() ?? 1,
      columns: cols,
      directionSource: DirectionSource.values.firstWhere(
        (e) => e.name == m['directionSource'],
        orElse: () => DirectionSource.directionColumn,
      ),
      amountConvention: AmountConvention.values.firstWhere(
        (e) => e.name == m['amountConvention'],
        orElse: () => AmountConvention.fundsView,
      ),
      label: '${m['label'] ?? ''}',
    );
  }

  /// 表头指纹：归一化表头列表的 FNV-1a 64 位哈希（同表头同值，换列序 / 改一个字即不同值）。
  static String fingerprintOf(List<String> headers) => fnv1a64Hex([for (final h in headers) normHeader(h)].join('\u0001'));

  /// 表头前 3 个非空列名拼接成的人读标签。
  static String labelOf(List<String> headers) {
    final names = [for (final h in headers) if (h.trim().isNotEmpty) h.trim()];
    return names.take(3).join(' / ');
  }
}