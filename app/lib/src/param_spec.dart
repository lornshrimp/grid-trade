// 参数元数据（v0.6 UX2-11 / UX2-12）：业务化名称 + 单位说明 + 简单模式白名单。
//
// 约定：
//  - label 是界面上给人看的名字；hint 说明「这一项在业务上是什么 + 单位」；code 仅高级模式显示为弱化小字；
//  - 简单模式只展示 `kSimpleParamKeys`，保存时只提交这些字段（patch 语义），未展示字段一律沿用数据库现值；
//  - 白名单只影响展示与提交范围，不改变任何计算。

import 'package:core_models/core_models.dart';

class ParamSpec {
  const ParamSpec(this.key, this.label, {this.isInt = false, this.hint = ''});

  /// 对应 `CalcParams` 的 JSON 键（高级模式里作为代码名展示）。
  final String key;

  /// 业务化名称（界面主文案）。
  final String label;

  /// 整数参数（股数 / 交易日个数）。
  final bool isInt;

  /// 单位与口径（helperText）。
  final String hint;
}

const kParamGroups = <(String, List<ParamSpec>)>[
  ('窗口（单位：交易日）', [
    ParamSpec('ma7Days', '短期均线', isInt: true, hint: '短期均线长度，单位：交易日'),
    ParamSpec('ma28Days', '中期均线', isInt: true, hint: '中期均线长度，单位：交易日'),
    ParamSpec('ma84Days', '半年均价线', isInt: true, hint: '用于均价与成本参照，单位：交易日'),
    ParamSpec('deaWindowDays', '指标平滑窗口', isInt: true, hint: 'DIF 的均值窗口，单位：交易日'),
    ParamSpec('halfYearDays', '半年窗口', isInt: true, hint: '单位：交易日'),
    ParamSpec('oneYearDays', '1 年窗口', isInt: true, hint: '单位：交易日'),
    ParamSpec('twoYearDays', '2 年窗口', isInt: true, hint: '单位：交易日'),
  ]),
  ('估值与收益阈值', [
    ParamSpec('basePositionRatio', '底仓比例', hint: '底仓占总投资的比重，小数（0.67 = 67%）'),
    ParamSpec('lossRateThreshold', '加仓收益率阈值', hint: '收益率跌到多少算"该加仓"，小数（−0.05 = −5%）'),
    ParamSpec('gainRateThreshold', '减仓收益率阈值', hint: '收益率涨到多少算"该减仓"，小数（0.15 = 15%）'),
    ParamSpec('quantileBucket', '估值分位档数', hint: '估值分位切成几档，单位：档'),
    ParamSpec('keepSpaceCoef', '留出空间系数', hint: '每跌一档留出的空间，系数越小格距越密'),
    ParamSpec('invKeepSpaceCoef', '留出空间系数倒数', hint: '与「留出空间系数」互为倒数，改一个即可'),
    ParamSpec('upCapMultiple', '减仓上限倍数', hint: '上沿 = 每涨 × 该倍数'),
    ParamSpec('downFloorMultiple', '加仓下限倍数', hint: '下沿 = 每跌 × 该倍数'),
    ParamSpec('breakEvenFeeRate', '保本费率', hint: '覆盖交易成本的费率，小数（0.001 = 0.1%）'),
    ParamSpec('stockBreakEvenAdd', '股票保本加价', hint: '单位：元/股'),
  ]),
  ('交易成本补偿', [
    ParamSpec('stockCostBuyMid', '买入成本补偿（≥10 元）', hint: '股票价格 ≥ 低价阈值时的买入补偿，小数'),
    ParamSpec('stockCostSellMid', '卖出成本补偿（≥10 元）', hint: '小数'),
    ParamSpec('stockCostBuySmall', '买入成本补偿（<10 元）', hint: '小数'),
    ParamSpec('stockCostSellSmall', '卖出成本补偿（<10 元）', hint: '小数'),
    ParamSpec('stockSmallPrice', '低价阈值', hint: '区分上述两档的价格线，单位：元'),
    ParamSpec('fundCostBuy', '基金买入补偿', hint: '小数'),
    ParamSpec('fundCostSell', '基金卖出补偿', hint: '小数'),
  ]),
  ('委托数量与资金', [
    ParamSpec('minLotDefault', '每手股数（默认）', isInt: true, hint: '最小交易单位，单位：股'),
    ParamSpec('minLotStar', '每手股数（688 开头）', isInt: true, hint: '科创板最小交易单位，单位：股'),
    ParamSpec('defaultInvestTotal', '默认投资总额', hint: '全部标的的计划投入总额，单位：元'),
    ParamSpec('minInvestAmount', '单只最低投入', hint: '单只标的至少投入的金额，单位：元'),
    ParamSpec('avgPriceTimesShares', '半年均价 × 股数', hint: '用于建底仓上限，单位：元'),
    ParamSpec('minBaseTargetShares', '建底仓最低股数', isInt: true, hint: '单位：股'),
    ParamSpec('investAmountDivisor', '投资金额除数', hint: '放大/缩小单只标的的计划额'),
    ParamSpec('minStepRatio', '每涨/每跌最小比例', hint: '格距下限，小数（0.01 = 1%）'),
  ]),
  ('减仓阈值', [
    ParamSpec('reduceThresholdOnExchange', '场内减仓阈值', hint: '小数'),
    ParamSpec('reduceThresholdOffExchange', '场外减仓阈值', hint: '小数（仅作历史口径保留）'),
  ]),
  ('建底仓价格修正', [
    ParamSpec('stockBasePriceAdjust', '股票建底仓价格修正', hint: '小数（0.98 = 按 98% 计）'),
    ParamSpec('fundBasePriceAdjust', '基金建底仓价格修正', hint: '小数'),
  ]),
  ('止盈收益率差 clamp', [
    ParamSpec('tpDiffClampLowerMultiple', '下限倍数 × 底仓比例', hint: '限制止盈收益率差的下界'),
    ParamSpec('tpDiffClampUpperMultiple', '上限倍数 × 底仓比例', hint: '限制止盈收益率差的上界'),
  ]),
];

/// 简单模式展示（并提交）的字段：只留最影响结果、且用户能自己判断的 5 项。
const kSimpleParamKeys = <String>[
  'basePositionRatio',
  'lossRateThreshold',
  'gainRateThreshold',
  'keepSpaceCoef',
  'minInvestAmount',
];

/// 全部参数规格（按 key 索引）。
final Map<String, ParamSpec> kParamSpecByKey = {
  for (final g in kParamGroups)
    for (final s in g.$2) s.key: s,
};

/// 简单模式要展示的规格（顺序按白名单）。
List<ParamSpec> get kSimpleParams => [for (final k in kSimpleParamKeys) kParamSpecByKey[k]!];

/// 用「只包含部分字段」的 patch 覆盖当前参数：未出现在 patch 里的字段保持原值。
///
/// 这是简单模式保存的语义保障点，测试见 `app/test/params_patch_test.dart`。
CalcParams paramPatch(CalcParams base, Map<String, dynamic> patch) => base.copyWith(patch: patch);
