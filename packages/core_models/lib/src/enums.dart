/// 计算口径模式。
enum CalcMode {
  /// 兼容 PBIX 旧口径：自然日窗口 + 原 MAX/MIN + 公司行为混算（仅用于对拍）。
  compat('compat', '兼容口径（对拍用）'),

  /// 新口径：交易日窗口 + clamp 修正 + 公司行为单独入账。
  v2('v2', '新口径（交易日）');

  const CalcMode(this.code, this.label);
  final String code;
  final String label;
}

/// 交易 / 公司行为分类（由流水行特征自动识别，可人工修正）。
enum TradeClass {
  buy('买入'),
  sell('卖出'),
  cashDividend('除息（现金红利）'),
  dividendTax('红利税'),
  shareBonus('送股/转增'),
  shareConvert('拆分/份额折算'),
  rightsIssue('配股'),
  other('其他');

  const TradeClass(this.label);
  final String label;
}

/// 投资类型（对应 PBIX 投资信息.投资类型）。
enum InvestType { stock, fund, indexFund, preciousMetal }

/// 投资方式（对应 PBIX 投资信息.投资方式）。
enum InvestWay { onExchange, indexOnly }
