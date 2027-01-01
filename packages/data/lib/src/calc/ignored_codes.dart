// 「忽略的证券代码」——唯一的一份排除清单（数据管理 → 自动同步交易流水的设置里那一栏）。
//
// 为什么只有一份：取行情范围 = 有交易流水的证券 ∪ 手动添加的证券 ∪ 关联指数。
// 导出交割单时就被忽略的代码，既不会进账本，也就不会有持仓、不会被追踪，自然不取行情；
// 已经进了账本的代码（历史上导入过、后来才想排除），也按这份清单从追踪范围里减掉，
// 于是同样不取行情、不算指标与决策——不再需要第二份「不取行情」清单。
// 手动添加优先：用户主动在追踪页加进来的代码，即使列在忽略清单里，也照常取行情。
//
// 存储复用 `app_meta.trade_autosync.settings`（见 TradeAutoSyncSettings），不改表结构。
// 语义边界：忽略只影响「取行情 / 算指标决策」这一侧；账本（L2/L3）与持仓市值口径不变。

import '../database.dart';
import '../importers/trade_auto_sync.dart';

class IgnoredCodesService {
  IgnoredCodesService(this.db);

  final AppDatabase db;

  /// 忽略清单（大写）。从未保存过设置 → 用默认值（`949999`）。
  Future<Set<String>> codes() async {
    final s = await TradeAutoSyncService(db).loadSettings(const TradeAutoSyncSettings());
    return {
      for (final c in s.excludedCodes)
        if (c.trim().isNotEmpty) c.trim().toUpperCase(),
    };
  }
}
