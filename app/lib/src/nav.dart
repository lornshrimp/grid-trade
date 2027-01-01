// 主导航页索引（唯一来源）。
//
// 页面间跳转一律引用这里的常量，不要再传裸数字：v0.9 把「投资组合」插到 0 号位，
// 原来散落在 dashboard_page / brief_page 里的 1 / 3 / 7 全部顺延，靠常量才不会漏改。
//
// v1.0 Wave 5：一级导航从 9 个收敛到 6 个（需求 4.1）。原来的
// 「决策台 + 盘后简报」合成一个「决策」页（页内 Tab），
// 「历史网格 / 回测 / 帮助 / 关于」收进「更多」页（页内卡片 push 子页）。
// 旧常量（dashboard / brief / suggestions / backtest / help）已删除，改名后 analyze 兜底。

import 'package:material_ui/material_ui.dart';

/// 侧边栏 / 底部导航的页序号（与 `main.dart` 的 `_destinations`、`_pages` 顺序一一对应）。
abstract final class NavPage {
  static const int portfolio = 0;
  static const int decision = 1;
  static const int review = 2;
  static const int data = 3;
  static const int params = 4;
  static const int more = 5;

  /// 一级导航总数（快捷键 `Ctrl+1..6` 与自动化测试都用它，避免再写死 6）。
  static const int count = 6;
}

/// 「决策」页内的两个 Tab（`DecisionPage` 用）。
abstract final class DecisionTab {
  static const int today = 0; // 今天做什么 = 原「盘后简报」
  static const int detail = 1; // 明细 = 原「决策台」
}

/// 跨页请求「打开决策页的某个 Tab」。
///
/// 组合页点「去决策台看这只」、明细页点「看今天做什么」时先写这里再跳页；
/// `DecisionPage` 监听后切 Tab 并清空（取一次即失效，避免下次进入被带到别处）。
/// 与 `kHelpFocus`（帮助页高亮）同一套做法，不新增路由库。
final ValueNotifier<int?> kDecisionTabRequest = ValueNotifier<int?>(null);
