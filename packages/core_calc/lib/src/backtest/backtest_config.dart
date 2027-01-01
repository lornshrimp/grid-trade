/// 回测配置与校验。
library;

import 'dart:convert';

import 'package:core_models/core_models.dart';

enum BacktestFillPrice { nextOpen, close }

enum BacktestAnchor { lastFill, lastAdviceClose }

/// 回测阶段：用于界面展示“加载数据 → 计算指标 → 逐日模拟 x/y → 保存结果”的阶段进度。
enum BacktestStage { load, indicators, simulate, save }

extension BacktestStageLabel on BacktestStage {
  String get label => switch (this) {
        BacktestStage.load => '加载数据',
        BacktestStage.indicators => '计算指标',
        BacktestStage.simulate => '逐日模拟',
        BacktestStage.save => '保存结果',
      };
}

class BacktestConfigException implements Exception {
  BacktestConfigException(this.message);
  final String message;
  @override
  String toString() => message;
}

class BacktestCancelledException implements Exception {
  BacktestCancelledException([this.message = '回测已取消']);
  final String message;
  @override
  String toString() => message;
}

class BacktestConfig {
  const BacktestConfig({
    required this.startDate,
    required this.endDate,
    required this.codes,
    this.params = const CalcParams(),
    this.mode = CalcMode.v2,
    this.fillPrice = BacktestFillPrice.nextOpen,
    this.anchor = BacktestAnchor.lastFill,
    this.initialCapital = 200000,
    this.buyFeeRate = 0.0003,
    this.sellFeeRate = 0.0013,
    this.paramSetName,
    this.paramSetVersion,
  });

  final String startDate;
  final String endDate;
  final List<String> codes;
  final CalcParams params;
  final CalcMode mode;
  final BacktestFillPrice fillPrice;
  final BacktestAnchor anchor;
  final double initialCapital;
  final double buyFeeRate;
  final double sellFeeRate;
  final String? paramSetName;
  final int? paramSetVersion;

  Map<String, dynamic> toJson() => {
        'startDate': startDate,
        'endDate': endDate,
        'codes': codes,
        'params': params.toJson(),
        'mode': mode.name,
        'fillPrice': fillPrice.name,
        'anchor': anchor.name,
        'initialCapital': initialCapital,
        'buyFeeRate': buyFeeRate,
        'sellFeeRate': sellFeeRate,
        if (paramSetName != null) 'paramSetName': paramSetName,
        if (paramSetVersion != null) 'paramSetVersion': paramSetVersion,
      };

  factory BacktestConfig.fromJson(Map<String, dynamic> m) {
    final modeStr = m['mode']?.toString() ?? 'v2';
    final fillStr = m['fillPrice']?.toString() ?? 'nextOpen';
    final anchorStr = m['anchor']?.toString() ?? 'lastFill';
    return BacktestConfig(
      startDate: (m['startDate'] ?? '').toString(),
      endDate: (m['endDate'] ?? '').toString(),
      codes: [for (final c in (m['codes'] as List? ?? const [])) c.toString()],
      params: m['params'] is Map
          ? CalcParams.fromJson(Map<String, dynamic>.from(m['params'] as Map))
          : const CalcParams(),
      mode: modeStr == 'compat' ? CalcMode.compat : CalcMode.v2,
      fillPrice: fillStr == 'close' ? BacktestFillPrice.close : BacktestFillPrice.nextOpen,
      anchor: anchorStr == 'lastAdviceClose' ? BacktestAnchor.lastAdviceClose : BacktestAnchor.lastFill,
      initialCapital: (m['initialCapital'] as num?)?.toDouble() ?? 200000,
      buyFeeRate: (m['buyFeeRate'] as num?)?.toDouble() ?? 0.0003,
      sellFeeRate: (m['sellFeeRate'] as num?)?.toDouble() ?? 0.0013,
      paramSetName: m['paramSetName']?.toString(),
      paramSetVersion: (m['paramSetVersion'] as num?)?.toInt(),
    );
  }

  String encode() => jsonEncode(toJson());

  /// 校验配置；不合法抛 [BacktestConfigException]。
  void validate({required Set<String> availableCodes, Map<String, List<String>>? datesByCode}) {
    if (startDate.isEmpty || endDate.isEmpty) {
      throw BacktestConfigException('请选择回测起止日期');
    }
    if (startDate.compareTo(endDate) > 0) {
      throw BacktestConfigException('开始日期不能晚于结束日期');
    }
    if (codes.isEmpty) throw BacktestConfigException('请至少选择一只标的');
    final missing = codes.where((c) => !availableCodes.contains(c)).toList();
    if (missing.isNotEmpty) {
      throw BacktestConfigException('标的不在追踪范围：${missing.join('、')}');
    }
    if (initialCapital <= 0) throw BacktestConfigException('初始资金必须大于 0');
    if (buyFeeRate < 0 || sellFeeRate < 0 || buyFeeRate > 0.05 || sellFeeRate > 0.05) {
      throw BacktestConfigException('费率必须在 0～5% 之间');
    }
    if (datesByCode != null) {
      for (final c in codes) {
        final dates = datesByCode[c] ?? const [];
        final inRange = dates.where((d) => d.compareTo(startDate) >= 0 && d.compareTo(endDate) <= 0).length;
        if (inRange < 2) {
          throw BacktestConfigException('$c 在回测区间内行情不足（少于 2 个交易日）');
        }
      }
    }
  }
}