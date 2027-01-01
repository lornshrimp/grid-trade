// 后台任务取消信号（v1.0 需求 2.4）：只允许在「段边界」与「标的一批边界」检查。

/// 后台任务被用户取消。
///
/// [message] 是给用户看的一句中文提示，说明取消后哪些数据保留、哪些没动：
/// - 流水段：`已取消 · 已入库的流水保留，未重新计算`
/// - 行情段：`已取消 · 已同步的行情保留，未重新计算`
/// - 计算段：`已取消 · 数据仍是上一次计算的结果`
class JobCancelled implements Exception {
  const JobCancelled([this.message = '已取消']);
  final String message;

  @override
  String toString() => message;
}
