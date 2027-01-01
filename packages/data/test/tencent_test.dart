import 'dart:convert';

import 'package:data/data.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

RawBar _b(String code, String d, double c) => RawBar(
      code: code,
      date: d,
      open: c,
      high: c,
      low: c,
      close: c,
      preClose: c,
      changePct: 0,
      volume: 100,
      amount: 100 * c,
      turnover: 0,
      amplitude: 0,
    );

String _d(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  test('symbolOf：沪深北与指数前缀', () {
    expect(TencentProvider.symbolOf('510300'), 'sh510300');
    expect(TencentProvider.symbolOf('600036'), 'sh600036');
    expect(TencentProvider.symbolOf('688981'), 'sh688981');
    expect(TencentProvider.symbolOf('000001'), 'sz000001');
    expect(TencentProvider.symbolOf('159915'), 'sz159915');
    expect(TencentProvider.symbolOf('161725'), 'sz161725');
    expect(TencentProvider.symbolOf('830799'), 'bj830799');
    expect(TencentProvider.symbolOf('920002'), 'bj920002');
    expect(TencentProvider.symbolOf('000300', isIndex: true), 'sh000300');
    expect(TencentProvider.symbolOf('399006', isIndex: true), 'sz399006');
  });

  test('腾讯日线：分页拉取（单页 640 上限）+ 行情行字段顺序 [date,open,close,high,low,volume]', () async {
    final days = <String>[];
    var d = DateTime(2020, 1, 1);
    while (days.length < 700) {
      days.add(_d(d));
      d = d.add(const Duration(days: 1));
    }
    final requests = <String>[];
    final client = MockClient((req) async {
      final param = req.url.queryParameters['param'] ?? '';
      requests.add('${req.url.path}?$param');
      final parts = param.split(',');
      final from = parts[2];
      final to = parts[3];
      final inRange = days.where((x) => x.compareTo(from) >= 0 && x.compareTo(to) <= 0).toList();
      // 腾讯接口：返回区间内最后 640 行
      final page = inRange.length > 640 ? inRange.sublist(inRange.length - 640) : inRange;
      final rows = [
        for (final day in page) [day, '10.000', '10.500', '10.800', '9.900', '12345.000'],
      ];
      final body = {
        'code': 0,
        'data': {
          'sh510300': {'day': rows},
        },
      };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final p = TencentProvider(client: client);
    final bars = await p.fetchDailyBars('510300', start: DateTime(2020, 1, 1), end: DateTime(2022, 1, 1));
    expect(bars.length, 700);
    expect(bars.first.date, days.first);
    expect(bars.last.date, days.last);
    expect(bars.first.open, 10.0);
    expect(bars.first.close, 10.5);
    expect(bars.first.high, 10.8);
    expect(bars.first.low, 9.9);
    expect(bars.first.volume, 12345.0);
    // 第 2 天起用前收盘补齐 preClose/changePct/amplitude
    expect(bars[1].preClose, closeTo(10.5, 1e-9));
    expect(bars[1].changePct, closeTo(0, 1e-9));
    // 两页（从后往前）：第 1 页 640 行（days[60..699]），第 2 页 end = days[60] 前一天 → 60 行
    expect(requests.length, 2);
    expect(requests[0], contains('/appstock/app/kline/kline?sh510300,day,2020-01-01,2022-01-01,640'));
    expect(requests[1], contains(',${days[59]},'));

    // 同参数再次请求命中缓存
    final again = await p.fetchDailyBars('510300', start: DateTime(2020, 1, 1), end: DateTime(2022, 1, 1));
    expect(again.length, 700);
    expect(requests.length, 2);
  });

  test('腾讯前复权：qfqday 键缺失时回退 day；qfq 请求走到 fqkline/get', () async {
    final client = MockClient((req) async {
      expect(req.url.path, '/appstock/app/fqkline/get');
      expect(req.url.queryParameters['param'], endsWith(',640,qfq'));
      final body = {
        'data': {
          'sh510300': {
            'day': [
              ['2025-01-02', '3.0', '3.1', '3.2', '2.9', '100'],
            ],
          },
        },
      };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final p = TencentProvider(client: client);
    final bars = await p.fetchQfqBars('510300', start: DateTime(2025, 1, 1), end: DateTime(2025, 2, 1));
    expect(bars.single.close, 3.1);
  });

  test('腾讯行情：未指定 end 时首屏 end 留空，避免收盘后当日 qfq 被日期边界漏掉', () async {
    String? seen;
    final client = MockClient((req) async {
      seen = req.url.queryParameters['param'];
      final body = {
        'data': {
          'sh510300': {
            'qfqday': [
              ['2026-12-22', '3.0', '3.1', '3.2', '2.9', '100'],
            ],
          },
        },
      };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final p = TencentProvider(client: client);
    await p.fetchQfqBars('510300', start: DateTime(2026, 12, 1));
    final parts = seen!.split(',');
    expect(parts[2], '2026-12-01');
    expect(parts[3], '');
    expect(parts[4], '640');
    expect(parts[5], 'qfq');
  });

  test('腾讯 WAF 限流：单域名返回 501 拦截页时冷却并切换镜像域名', () async {
    final visited = <String>[];
    final client = MockClient((req) async {
      visited.add('${req.url.host}${req.url.path}');
      if (req.url.host == 'web.ifzq.gtimg.cn') {
        return http.Response('<html><script>window.location.href="https://waf.tencent.com/501page.html";</script></html>', 501);
      }
      final key = req.url.path.endsWith('fqkline/get') ? 'qfqday' : 'day';
      final body = {
        'data': {
          'sh510300': {
            key: [
              ['2025-01-02', '3.0', '3.1', '3.2', '2.9', '100'],
            ],
          },
        },
      };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final p = TencentProvider(client: client, wafCooldown: const Duration(minutes: 5));
    final bars = await p.fetchQfqBars('510300', start: DateTime(2025, 1, 1), end: DateTime(2025, 2, 1));
    expect(bars.single.close, 3.1);
    // 被拦截的域名只请求 1 次（不重试），随即切到下一个镜像域名成功
    expect(visited, ['web.ifzq.gtimg.cn/appstock/app/fqkline/get', 'ifzq.gtimg.cn/appstock/app/fqkline/get']);
    // 冷却期内后续请求不再碰被拦截域名（另一只标的、另一参数）
    final raw = await p.fetchDailyBars('510300', start: DateTime(2025, 1, 1), end: DateTime(2025, 2, 1));
    expect(raw.single.close, 3.1);
    expect(visited.where((v) => v.startsWith('web.ifzq.gtimg.cn')), hasLength(1));
  });

  test('腾讯 WAF 限流：全部镜像域名都被拦截时给出明确提示，不再无意义重试', () async {
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      return http.Response('<html>waf.tencent.com/501page.html</html>', 501);
    });
    final p = TencentProvider(
      client: client,
      retryPolicy: const RetryPolicy(maxAttempts: 4, baseDelay: Duration(milliseconds: 5), maxDelay: Duration(milliseconds: 5)),
    );
    await expectLater(
      p.fetchDailyBars('510300', start: DateTime(2025, 1, 1), end: DateTime(2025, 2, 1)),
      throwsA(isA<MarketException>().having((e) => e.message, 'message', contains('限流'))),
    );
    expect(calls, 3); // 三个镜像域名各 1 次，不重试
  });

  test('腾讯复权因子：减法前复权价差台阶反推（复用东财算法），取整噪声不产出虚假事件', () {
    // 第 3 天除息 0.5 元：除息日前 diff = raw − qfq = 0.5，除息日起 diff = 0
    final raw = [
      _b('X', '2025-01-02', 10.0),
      _b('X', '2025-01-03', 10.0),
      _b('X', '2025-01-06', 9.5),
      _b('X', '2025-01-07', 9.6),
      _b('X', '2025-01-08', 9.55),
    ];
    final qfq = [
      _b('X', '2025-01-02', 9.501), // 0.001 取整噪声
      _b('X', '2025-01-03', 9.5),
      _b('X', '2025-01-06', 9.5),
      _b('X', '2025-01-07', 9.6),
      _b('X', '2025-01-08', 9.55),
    ];
    final events = TencentProvider.deriveAdjFactors('X', raw, qfq);
    expect(events.length, 1);
    expect(events.single.exDate, '2025-01-06');
    expect(events.single.factor, closeTo(0.95, 1e-9));
    expect(events.single.cashDiv, closeTo(0.5, 1e-9));

    // start 过滤
    final filtered = TencentProvider.deriveAdjFactors('X', raw, qfq, start: DateTime(2025, 2, 1));
    expect(filtered, isEmpty);
  });
}