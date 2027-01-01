import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/decision_summary.dart';

void main() {
  // 结论卡 4 条规则 + 复制内容：都以现有字段拼文案，不做任何计算口径改动。
  test('建底仓：结论说清为什么，委托用决策基准价', () {
    final s = summarizeDecision(
      code: '510300',
      name: '沪深300ETF',
      buildBase: true,
      buyQty: 0,
      sellQty: 0,
      buildBaseQty: 1000,
      buildBaseAmount: 3000,
      latestReturnRate: -0.08,
      undervalueRatio: 0.21,
      close: 3.2,
      upStep: 0.03,
      downStep: 0.03,
      basePrice: 3.0,
    );
    expect(s.tone, DecisionTone.buildBase);
    expect(s.conclusion, contains('建底仓'));
    expect(s.conclusion, contains('1,000 股'));
    expect(s.orderLine, '510300 沪深300ETF 建底仓 1,000股 @3.000');
    expect(s.csv, startsWith('代码,名称,方向,数量,参考价\n510300,沪深300ETF,建底仓,1,000,3.000'));
  });

  test('减仓：参考价 = 收盘价 ×（1 + 每涨）', () {
    final s = summarizeDecision(
      code: '510500',
      name: '中证500ETF',
      buildBase: false,
      buyQty: 0,
      sellQty: 500,
      buildBaseQty: 0,
      buildBaseAmount: 0,
      latestReturnRate: 0.18,
      undervalueRatio: null,
      close: 4.0,
      upStep: 0.03,
      downStep: 0.03,
      basePrice: null,
    );
    expect(s.tone, DecisionTone.sell);
    expect(s.conclusion, contains('减仓'));
    expect(s.conclusion, contains('+18.00%'));
    expect(s.orderLine, '510500 中证500ETF 卖出 500股 @4.120');
  });

  test('加仓：结论带估值分位，参考价 = 收盘价 ×（1 − 每跌）', () {
    final s = summarizeDecision(
      code: '159915',
      name: '创业板ETF',
      buildBase: false,
      buyQty: 300,
      sellQty: 0,
      buildBaseQty: 0,
      buildBaseAmount: 0,
      latestReturnRate: -0.06,
      undervalueRatio: 0.25,
      close: 4.0,
      upStep: 0.03,
      downStep: 0.03,
      basePrice: null,
    );
    expect(s.tone, DecisionTone.buy);
    expect(s.conclusion, contains('加仓'));
    expect(s.conclusion, contains('25.00% 分位'));
    expect(s.orderLine, '159915 创业板ETF 买入 300股 @3.880');
  });

  test('不动：不给委托文本，也不给 CSV', () {
    final s = summarizeDecision(
      code: '510300',
      name: '沪深300ETF',
      buildBase: false,
      buyQty: 0,
      sellQty: 0,
      buildBaseQty: 0,
      buildBaseAmount: 0,
      latestReturnRate: 0.01,
      undervalueRatio: 0.5,
      close: 3.2,
      upStep: 0.03,
      downStep: 0.03,
      basePrice: null,
    );
    expect(s.tone, DecisionTone.none);
    expect(s.conclusion, contains('无需调整'));
    expect(s.orderLine, isNull);
    expect(s.csv, isNull);
  });

  test('缺价：参考价显示「—」，不猜一个价格', () {
    final s = summarizeDecision(
      code: '510300',
      name: '沪深300ETF',
      buildBase: false,
      buyQty: 100,
      sellQty: 0,
      buildBaseQty: 0,
      buildBaseAmount: 0,
      latestReturnRate: -0.05,
      undervalueRatio: null,
      close: null,
      upStep: 0.03,
      downStep: 0.03,
      basePrice: null,
    );
    expect(s.refPrice, isNull);
    expect(s.orderLine, contains('@—'));
  });
}
