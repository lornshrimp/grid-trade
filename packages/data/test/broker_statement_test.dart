import 'dart:convert';
import 'dart:typed_data';

import 'package:core_calc/core_calc.dart' show TradeClass;
import 'package:data/data.dart';
import 'package:fast_gbk/fast_gbk.dart';
import 'package:test/test.dart';

const _header = '发生日期\t证券代码\t证券名称\t业务名称\t成交数量\t成交价格\t成交金额\t手续费\t印花税\t过户费\t发生金额\t股东代码\t席位代码\t委托编号\t成交编号\t本次股票余额\t其他费\t买卖标志\t备注';

/// 常见券商文本 .xls：GBK 编码、制表符分隔、单元格 `="…"` 包裹、带 Excel 数字格式。
List<String> _sampleLines() => [
      _header,
      // 949999 闲置资金理财：必须整行剔除
      '20261223\t949999\t示例货币基金\t基金资金拨入\t500.5\t1.000\t0\t0\t0\t0\t500.500\tA123\t990001\t1\t="0"\t500.5\t0\t其他\t[fund_in]',
      '20261223\t949999\t示例货币基金\t基金资金拨出\t-500\t1.000\t0\t0\t0\t0\t-500.000\tA123\t990001\t2\t="0"\t0\t0\t其他\t[fund_out]',
      // 卖出：数量负、发生金额正（资金视角），无其他费
      '20261223\t510998\t示例ETF\t证券卖出\t-600\t1.250\t750.000\t0.250\t0\t0\t749.750\tA123\t 990001\t3\t99000000001\t1000\t0\t卖出\t[normal]',
      // 买入：代码被文本公式包裹、"0.000" 数字格式、带过户费
      '20261223\t="990045"\t示例电器\t证券买入\t="200"\t="10.000"\t="2000.000"\t="5.000"\t="0"\t="0.020"\t="-2005.020"\tA123\t990001\t4\t99000000002\t200\t0\t买入\t[normal]',
      // 股息：买卖标志也写「卖出」，方向必须取「业务名称」
      '20261223\t515999\t示例红利ETF\t股息入帐\t0\t1.200\t96.000\t0\t0\t0\t96.000\tA123\t990001\t5\t="0"\t0\t0\t卖出\t[div]',
      // 红利税：发生金额负
      '20261223\t515999\t示例红利ETF\t红利税扣款\t0\t0\t0\t0\t0\t0\t-10.500\tA123\t990001\t6\t="0"\t0\t0\t卖出\t[tax]',
      // 红股：qty>0、发生金额 0
      '20261223\t990000\t示例银行\t红股入帐\t20\t0\t0\t0\t0\t0\t0\tA123\t990001\t7\t="0"\t20\t0\t卖出\t[bonus]',
      // 合计行：应忽略且不计错误
      '合计\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t',
    ];

Uint8List _gbkBytes(List<String> lines) => Uint8List.fromList(gbk.encode(lines.join('\r\n')));

void main() {
  test('normalizeDateText 支持券商交割单的 yyyyMMdd，非法日期仍返回 null', () {
    expect(normalizeDateText('20261223'), '2026-12-23');
    expect(normalizeDateText('20261223.0'), '2026-12-23');
    expect(normalizeDateText('2026-12-23'), '2026-12-23');
    expect(normalizeDateText('20261399'), isNull);
    expect(normalizeDateText('46385'), '2026-12-29');
  });

  test('解析 GBK 文本交割单：剔除 949999、解包文本公式、按业务名称定方向、符号归一为入库口径', () {
    final r = BrokerStatementParser.parseBytes(_gbkBytes(_sampleLines()), fileName: '20261223 交割单.xls');
    expect(r.errors, isEmpty);
    expect(r.encoding, 'gbk');
    expect(r.excludedRows, 2);
    expect(r.rows, hasLength(5));
    expect(r.totalDataRows, 8); // 2 剔 + 5 正常 + 1 合计

    // 卖出
    final sell = r.rows[0];
    expect(sell.date, '2026-12-23');
    expect(sell.code, '510998');
    expect(sell.tradeClass, TradeClass.sell);
    expect(sell.qty, -600);
    expect(sell.price, closeTo(1.25, 1e-9));
    expect(sell.amount, closeTo(749.75, 1e-9));
    expect(sell.fee, closeTo(0.25, 1e-9));
    expect(sell.holder, '我');
    expect(sell.channel, '示例券商');
    expect(sell.remark, contains('证券卖出'));

    // 买入（代码 / 数量 / 价格 / 金额都来自 ="…" 包裹）
    final buy = r.rows[1];
    expect(buy.code, '990045');
    expect(buy.tradeClass, TradeClass.buy);
    expect(buy.qty, 200);
    expect(buy.price, closeTo(10.0, 1e-9));
    expect(buy.amount, closeTo(-2005.02, 1e-9));
    expect(buy.fee, closeTo(5.0, 1e-9));
    expect(buy.transferFee, closeTo(0.02, 1e-9));

    // 股息
    final div = r.rows[2];
    expect(div.code, '515999');
    expect(div.tradeClass, TradeClass.cashDividend);
    expect(div.qty, 0);
    expect(div.amount, closeTo(96.0, 1e-9));

    // 红利税
    final tax = r.rows[3];
    expect(tax.tradeClass, TradeClass.dividendTax);
    expect(tax.qty, 0);
    expect(tax.amount, closeTo(-10.5, 1e-9));

    // 红股
    final bonus = r.rows[4];
    expect(bonus.tradeClass, TradeClass.shareBonus);
    expect(bonus.qty, 20);
    expect(bonus.amount, 0);

    // 任何一行都不包含 949999
    expect(r.rows.any((d) => d.code == '949999'), isFalse);
  });

  test('dedupKey 与文件内容/位置无关：同一份字节重复解析键一致；成交编号不同键不同', () {
    final a = BrokerStatementParser.parseBytes(_gbkBytes(_sampleLines()));
    final b = BrokerStatementParser.parseBytes(_gbkBytes(_sampleLines()));
    expect(a.rows.map((e) => e.dedupKey).toList(), b.rows.map((e) => e.dedupKey).toList());
    expect(a.rows.map((e) => e.dedupKey).toSet(), hasLength(a.rows.length));

    // 改成交编号 → 键变化
    final lines2 = _sampleLines();
    lines2[3] = lines2[3].replaceAll('99000000001', '99000000009');
    final c = BrokerStatementParser.parseBytes(_gbkBytes(lines2));
    expect(c.rows[0].dedupKey, isNot(a.rows[0].dedupKey));
  });

  test('忽略代码可配置：excludedCodes 为空时 949999 正常保留；自定义列表按大写匹配', () {
    final none = BrokerStatementParser.parseBytes(_gbkBytes(_sampleLines()), excludedCodes: const {});
    expect(none.excludedRows, 0);
    expect(none.rows.where((d) => d.code == '949999'), hasLength(2));

    final custom = BrokerStatementParser.parseBytes(_gbkBytes(_sampleLines()), excludedCodes: const {'510998', '990000'});
    // 510998 证券卖出 1 行 + 990000 红股入帐 1 行 = 2
    expect(custom.excludedRows, 2);
    expect(custom.rows.any((d) => d.code == '510998'), isFalse);
    expect(custom.rows.any((d) => d.code == '990000'), isFalse);
  });

  test('UTF-8（含 BOM）同样可解析', () {
    final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(_sampleLines().join('\n'))]);
    final r = BrokerStatementParser.parseBytes(bytes);
    expect(r.errors, isEmpty);
    expect(r.encoding, 'utf-8');
    expect(r.rows, hasLength(5));
    expect(r.excludedRows, 2);
  });

  test('不是文本交割单（如 xlsx/二进制）返回文件级错误而不是抛异常', () {
    final zip = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, ...List.filled(40, 0x20)]);
    final r = BrokerStatementParser.parseBytes(zip, fileName: '坏文件.xls');
    expect(r.rows, isEmpty);
    expect(r.errors, hasLength(1));
    expect(r.errors.single.message, contains('坏文件.xls'));
  });

  test('缺少必需列（没有业务名称/买卖标志，或没有数量/金额）给出明确提示', () {
    final lines = ['发生日期\t证券代码\t证券名称', '20261223\t510300\t沪深300ETF'];
    final r = BrokerStatementParser.parseBytes(_gbkBytes(lines));
    expect(r.rows, isEmpty);
    expect(r.errors, hasLength(1));
    final msg = r.errors.single.message;
    expect(msg, contains('业务名称'));
    expect(msg, contains('成交数量'));
  });

  test('行级错误：日期无法识别 / 代码为空只丢该行，其它行照常解析', () {
    final lines = [
      _header,
      'abc\t510300\t沪深300ETF\t证券买入\t100\t3.85\t385\t0\t0\t0\t-385\tA\tB\t1\t1\t100\t0\t买入\t',
      '20261223\t\t空代码\t证券买入\t100\t3.85\t385\t0\t0\t0\t-385\tA\tB\t2\t2\t100\t0\t买入\t',
      '20261223\t510300\t沪深300ETF\t证券买入\t100\t3.85\t385\t0\t0\t0\t-385\tA\tB\t3\t3\t100\t0\t买入\t',
    ];
    final r = BrokerStatementParser.parseBytes(_gbkBytes(lines));
    expect(r.rows, hasLength(1));
    expect(r.errors, hasLength(2));
    expect(r.errors.first.message, contains('日期无法识别'));
    expect(r.errors.last.message, contains('证券代码为空'));
  });

  test('defaultHolder / defaultChannel 可自定义（留给其它用户的开箱配置）', () {
    final r = BrokerStatementParser.parseBytes(_gbkBytes(_sampleLines()), defaultHolder: '张三', defaultChannel: '某券商');
    expect(r.rows.first.holder, '张三');
    expect(r.rows.first.channel, '某券商');
  });
}