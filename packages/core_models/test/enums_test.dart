import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

void main() {
  test('CalcMode 两种口径', () {
    expect(CalcMode.values.map((e) => e.code), ['compat', 'v2']);
  });
}
