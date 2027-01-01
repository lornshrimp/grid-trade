// 键盘可达性（v1.0 Wave 5，需求 4.4 / 9.2）。
//
// 目标：不离开键盘也能走到常用位置 ——
//   `Ctrl+1..6` 切一级页（见 `main.dart` 的 `CallbackShortcuts`）
//   `F5` 同步行情并计算（执行中忽略）
//   `Ctrl+F` 聚焦当前页的搜索框（页面自己注册，没注册就不响应）
//   `Esc` 关掉最上层弹窗 / 抽屉
//
// 搜索框为什么用登记表：一级页各自持有 `TextEditingController`，把 `FocusNode`
// 提到外壳会让六个页面互相耦合；改成页面 initState 里登记、dispose 里注销，
// 外壳只按「当前页号」问一句「有没有搜索框」，没有就当快捷键无效。

import 'package:material_ui/material_ui.dart';

/// 一级页 → 该页当前的搜索框 `FocusNode`（每页最多一个）。
abstract final class SearchFocusRegistry {
  static final Map<int, FocusNode> _nodes = <int, FocusNode>{};

  /// 页面挂载时登记自己那一页的搜索框。
  static void register(int page, FocusNode node) => _nodes[page] = node;

  /// 页面卸载时注销（只注销自己那一个，避免把后来者的登记冲掉）。
  static void unregister(int page, FocusNode node) {
    if (identical(_nodes[page], node)) _nodes.remove(page);
  }

  /// 让当前页的搜索框获得焦点；该页没有搜索框返回 false（快捷键当没按）。
  static bool focus(int page) {
    final node = _nodes[page];
    if (node == null) return false;
    if (!node.canRequestFocus) return false;
    node.requestFocus();
    return true;
  }

  /// 仅测试用：清空登记，避免用例之间串味。
  @visibleForTesting
  static void clear() => _nodes.clear();
}
