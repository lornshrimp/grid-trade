/// 盘后网格 · 计算内核（纯 Dart，不依赖 Flutter / 数据库）。
///
/// M2 已实现：calendar（交易日历/窗口）→ ledger（账本 L2/L3）→ indicators（指标 L4）
/// → thresholds（估值合成与阈值）→ decision（资金与决策 L5/L6）。
library;

export 'package:core_models/core_models.dart';

export 'src/calendar.dart';
export 'src/backtest/backtest_config.dart';
export 'src/backtest/backtest_models.dart';
export 'src/backtest/backtest_engine.dart';
export 'src/brief/action_kind.dart';
export 'src/brief/order_price.dart';
export 'src/decision.dart';
export 'src/indicators.dart';
export 'src/kline_patterns.dart';
export 'src/ledger.dart';
export 'src/thresholds.dart';
export 'src/valuation_algo.dart';
export 'src/valuation_percentile.dart';

/// 内核版本号（写入对拍报告便于追溯）。
const String kCoreCalcVersion = '0.1.0-m3';