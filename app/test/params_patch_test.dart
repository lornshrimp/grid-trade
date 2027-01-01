import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/param_spec.dart';

void main() {
  test('简单模式：只覆盖展示的字段，其它参数必须保持现值', () {
    final base = const CalcParams().copyWith(patch: {'ma28Days': 40, 'stockCostBuyMid': 0.0023});
    expect(base.ma28Days, 40);

    final next = paramPatch(base, {'basePositionRatio': 0.5, 'minInvestAmount': 2000.0});
    expect(next.basePositionRatio, 0.5);
    expect(next.minInvestAmount, 2000.0);
    expect(next.ma28Days, 40, reason: '简单模式没展示的字段不能被重置为默认值');
    expect(next.stockCostBuyMid, 0.0023);

    // 逐字段核对：未出现在 patch 里的字段一个都不能变。
    final before = base.toJson();
    final after = next.toJson();
    for (final e in before.entries) {
      if (e.key == 'basePositionRatio' || e.key == 'minInvestAmount') continue;
      expect(after[e.key], e.value, reason: '字段 ${e.key} 不应变化');
    }
  });

  test('简单模式白名单：不超过 5 项，且都存在于参数表', () {
    expect(kSimpleParamKeys.length, lessThanOrEqualTo(5));
    expect(kSimpleParamKeys.toSet().length, kSimpleParamKeys.length, reason: '白名单不能重复');
    for (final k in kSimpleParamKeys) {
      expect(kParamSpecByKey.containsKey(k), isTrue, reason: '白名单里的 $k 必须在参数表里');
    }
    expect(kSimpleParams.length, kSimpleParamKeys.length);
    expect(kSimpleParams.every((s) => s.hint.isNotEmpty), isTrue, reason: '简单模式每项都要有单位/口径说明');
  });

  test('高级模式：提交全部分组字段时，输入值原样写入', () {
    const base = CalcParams();
    final patch = <String, dynamic>{};
    for (final g in kParamGroups) {
      for (final s in g.$2) {
        final current = base.toJson()[s.key];
        if (current == null) continue;
        patch[s.key] = s.isInt ? (current as num).toInt() + 1 : (current as num).toDouble() + 0.001;
      }
    }
    final next = paramPatch(base, patch);
    final json = next.toJson();
    for (final s in [for (final g in kParamGroups) ...g.$2]) {
      if (!patch.containsKey(s.key)) continue;
      expect(json[s.key], patch[s.key], reason: '参数 ${s.key} 保存后应等于输入值');
    }
  });
}
