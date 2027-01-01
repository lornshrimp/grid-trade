import 'package:core_calc/core_calc.dart';
import 'package:test/test.dart';

void main() {
  group('actionKindOf', () {
    test('建底仓优先于买卖', () {
      expect(actionKindOf(buildBase: true, buyQty: 100, sellQty: 200), ActionKind.buildBase);
    });

    test('卖出优先于买入（同一标的当日只展示一个动作）', () {
      expect(actionKindOf(buyQty: 100, sellQty: 200), ActionKind.sell);
    });

    test('买卖量为 0 或 null 视为无需动作', () {
      expect(actionKindOf(buyQty: 0, sellQty: null), ActionKind.none);
      expect(actionKindOf(), ActionKind.none);
    });

    test('动作数量：0 股不生成委托行', () {
      expect(actionQtyOf(kind: ActionKind.buy, buyQty: 0), isNull);
      expect(actionQtyOf(kind: ActionKind.buildBase, buildBaseQty: 300), 300);
    });
  });

  group('referenceOrderPrice', () {
    test('卖出 = 收盘 × (1 + 每涨)', () {
      final p = referenceOrderPrice(kind: ActionKind.sell, close: 10, upStep: 0.05);
      expect(p, closeTo(10.5, 1e-9));
    });

    test('买入 = 收盘 × (1 − 每跌)', () {
      final p = referenceOrderPrice(kind: ActionKind.buy, close: 10, downStep: 0.04);
      expect(p, closeTo(9.6, 1e-9));
    });

    test('建底仓优先用决策载荷里的基准价', () {
      final p = referenceOrderPrice(
        kind: ActionKind.buildBase,
        close: 10,
        downStep: 0.04,
        buildBasePrice: 3.21,
      );
      expect(p, 3.21);
    });

    test('建底仓缺基准价时按买入口径推算', () {
      final p = referenceOrderPrice(kind: ActionKind.buildBase, close: 10, downStep: 0.04);
      expect(p, closeTo(9.6, 1e-9));
    });

    test('缺价或缺比例返回 null（界面显示 —，不猜）', () {
      expect(referenceOrderPrice(kind: ActionKind.sell, close: null, upStep: 0.05), isNull);
      expect(referenceOrderPrice(kind: ActionKind.sell, close: 10, upStep: null), isNull);
      expect(referenceOrderPrice(kind: ActionKind.none, close: 10, upStep: 0.05), isNull);
    });
  });

  group('orderAmountOf', () {
    test('建底仓用决策金额，不用价格重算', () {
      expect(
        orderAmountOf(kind: ActionKind.buildBase, refPrice: 3.2, qty: 100, buildBaseAmount: 320),
        320,
      );
    });

    test('委托金额 = 参考价 × 数量', () {
      expect(orderAmountOf(kind: ActionKind.buy, refPrice: 9.5, qty: 200), closeTo(1900, 1e-9));
    });
  });

  group('资金缺口与覆盖', () {
    test('缺口 = 委托金额合计 − 可用金额合计（不足才算缺口）', () {
      expect(fundGap(orderAmounts: [1000, 500, null], availableFunds: 2000), 0);
      expect(fundGap(orderAmounts: [1000, 1500], availableFunds: 2000), closeTo(500, 1e-9));
    });

    test('可用金额未知时不报缺口', () {
      expect(fundGap(orderAmounts: [1000], availableFunds: null), 0);
    });

    test('覆盖前 N 只按金额降序取前缀（遇到装不下就停）', () {
      expect(coverableFirstN(orderAmounts: [300, 100, 500, null], availableFunds: 900), 3);
      expect(coverableFirstN(orderAmounts: [300, 100, 500, null], availableFunds: 800), 2);
      expect(coverableFirstN(orderAmounts: [300, 100], availableFunds: 0), 0);
      expect(coverableFirstN(orderAmounts: [null], availableFunds: 500), 0);
    });
  });
}
