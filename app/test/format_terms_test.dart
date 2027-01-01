import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/format.dart';
import 'package:grid_trade_app/src/terms.dart';

void main() {
  group('fmtLocalTime', () {
    test('UTC 时间转本地展示（去掉 (UTC) 后缀）', () {
      final utc = DateTime.utc(2026, 12, 26, 1, 5);
      final out = fmtLocalTime(utc.toIso8601String());
      final local = utc.toLocal();
      String two(int v) => v.toString().padLeft(2, '0');
      expect(out, '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}');
      expect(out, isNot(contains('UTC')));
    });

    test('空值与无法解析时降级显示，不抛异常', () {
      expect(fmtLocalTime(null), '—');
      expect(fmtLocalTime(''), '—');
      expect(fmtLocalTime('not-a-date'), 'not-a-date');
    });
  });

  test('fmtPrice：价格固定 3 位小数并带千分位，缺失显示 —', () {
    expect(fmtPrice(3.2), '3.200');
    expect(fmtPrice(1234.5), '1,234.500');
    expect(fmtPrice(null), '—');
  });

  group('术语表', () {
    test('每条都有界面名与一句话定义；键名不重复', () {
      expect(kTerms.length, greaterThanOrEqualTo(10));
      for (final e in kTerms.entries) {
        expect(e.value.display.trim(), isNotEmpty, reason: '${e.key} 缺显示名');
        expect(e.value.definition.trim(), isNotEmpty, reason: '${e.key} 缺定义');
        expect(e.value.display, isNot(e.key), reason: '${e.key} 不应把代码名当显示名');
      }
    });

    test('termOf 命中与未命中', () {
      expect(termOf('basePosition')?.display, '底仓');
      expect(termOf('not-exist'), isNull);
    });

    test('关键术语含「口径」或「常见误解」，避免只给一句空话', () {
      for (final id in ['basePosition', 'step', 'undervalue', 'waterline']) {
        final t = termOf(id)!;
        expect(t.formula != null || t.misuse != null, isTrue, reason: '$id 缺口径与误解');
      }
    });
  });
}
