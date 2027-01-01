// 主导航页索引（唯一来源）。
//
// 页面间跳转一律引用这里的常量，不要再传裸数字：v0.9 把「投资组合」插到 0 号位，
// 原来散落在 dashboard_page / brief_page 里的 1 / 3 / 7 全部顺延，靠常量才不会漏改。

/// 侧边栏 / 底部导航的页序号（与 `main.dart` 的 `_destinations`、`_pages` 顺序一一对应）。
abstract final class NavPage {
  static const int portfolio = 0;
  static const int dashboard = 1;
  static const int brief = 2;
  static const int review = 3;
  static const int data = 4;
  static const int suggestions = 5;
  static const int params = 6;
  static const int backtest = 7;
  static const int help = 8;
}
