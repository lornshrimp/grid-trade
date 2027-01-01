// 术语表：界面文案与解释的单点来源（v0.6 UX2-05）。
//
// 约定：
//  - 每条包含「界面显示名 / 一句话定义 / 口径（怎么算）/ 常见误解」，口径表述对齐 docs/01 与 docs/02；
//  - 页面通过 InfoTip(termId) 引用，不各自复制文案，避免「帮助里说 A、界面说 B」；
//  - 这里只解释，不改变任何计算。

class Term {
  const Term({
    required this.display,
    required this.definition,
    this.formula,
    this.misuse,
  });

  /// 界面上显示的名字。
  final String display;

  /// 一句话定义（人话）。
  final String definition;

  /// 口径：怎么算出来的（可为空）。
  final String? formula;

  /// 常见误解（可为空）。
  final String? misuse;
}

const Map<String, Term> kTerms = {
  'basePosition': Term(
    display: '底仓',
    definition: '开始跑网格之前先买下的那一层基础持仓，用来保证不会完全踏空。',
    formula: '底仓金额 = 投资金额 × 底仓比例；底仓股数 = 底仓金额 ÷ 建底仓价（按最小交易单位取整）。',
    misuse: '底仓不是「必须买」的指令：现价高于建底仓价时才需要建，价格不合适就不建，等回落再建。',
  ),
  'basePositionRatio': Term(
    display: '底仓比例',
    definition: '底仓占这只标的计划投资金额的比重。',
    formula: '默认按网格参数里的底仓比例取值（默认 0.67），可整体调大调小。',
    misuse: '调大底仓比例会让单只标的占用更多资金，可用金额相应变少，不是「收益更高」的开关。',
  ),
  'availablePosition': Term(
    display: '可用仓位',
    definition: '这只标的现在还剩多少资金可以买（相对于它自己的投资金额）。',
    formula: '可用仓位 = 可用投资金额 ÷ 投资金额。',
  ),
  'availableAmount': Term(
    display: '可用金额',
    definition: '这笔决策最多还能动用多少钱买入。',
    formula: '可用投资金额 = 投资金额 − 已持仓成本；不足最低投资金额时按最低投资金额兜底。',
  ),
  'step': Term(
    display: '每涨 / 每跌',
    definition: '网格的格距：价格每涨这么多减一档仓，每跌这么多加一档仓。',
    formula: '由收益率阈值、留出空间系数和估值水位共同决定，并受最小比例约束。',
    misuse: '格距不是固定的百分比，它会随行情和参数变化；同一天不同标的的格距也不一样。',
  ),
  'waterline': Term(
    display: '计算水位',
    definition: '计算流水线各层已经算到哪个交易日。',
    formula: 'L2 持仓日志 → L3 账户日级 → L4 指标 → L5 阈值 → L6 决策；水位 = 该层最后写入的交易日。',
    misuse: '水位落后不等于数据错，通常只是还没点「同步行情并计算」。',
  ),
  'investAmount': Term(
    display: '投资金额',
    definition: '这只标的计划投入的总金额（网格的"本金池"），不是已经花掉的钱。',
    formula: '投资金额 = 默认投资总额按分组系数分摊 ÷ 投资金额除数（不足最低投资金额时兜底）。',
    misuse: '投资金额合计是所有标的的计划额相加，不等于当天需要准备的现金。',
  ),
  'refRatio': Term(
    display: '参考比例',
    definition: '这只标的和它对应指数之间的敞口比例，用来把指数的估值折算到个股上。',
    formula: '按品种维护（对应指数 + 参考比例），缺失时按空白处理，不影响其他项继续算。',
  ),
  'undervalue': Term(
    display: '低估比例',
    definition: '综合估值与景气度得到的 0–1 位置值：越小说明越便宜。',
    formula: '低估比例 = f(PE/PB 分位, ROE, 景气度)，按原报表公式合成；缺失项按空白跳过。',
    misuse: '低估比例低不等于「一定涨」，它只表示相对历史更便宜，用来决定加仓力度。',
  ),
  'incrementalReturn': Term(
    display: '增量收益率',
    definition: '本次加仓/减仓这一笔相对于上一笔的收益变化幅度。',
    formula: '由最近持仓收益率与上一统计日收益率按决策公式合成。',
  ),
  'stopLossTakeProfit': Term(
    display: '止损 / 止盈阈值',
    definition: '收益率跌到这个位置触发止损，涨到这个位置触发止盈减仓。',
    formula: '由收益率下跌/上涨阈值叠加交易成本补偿得到。',
    misuse: '这两个阈值作用于「持仓收益率」，不是价格涨跌幅。',
  ),
};

Term? termOf(String id) => kTerms[id];
