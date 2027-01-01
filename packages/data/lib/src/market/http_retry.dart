import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

/// 网络请求重试策略：针对瞬时失败（连接被重置/超时/5xx/429）做指数退避 + 抖动。
class RetryPolicy {
  const RetryPolicy({
    this.maxAttempts = 4,
    this.baseDelay = const Duration(milliseconds: 500),
    this.maxDelay = const Duration(seconds: 6),
  });

  /// 总尝试次数（含首次）。
  final int maxAttempts;
  final Duration baseDelay;
  final Duration maxDelay;

  Duration delayFor(int attempt) {
    // attempt 从 1 开始：base, 2*base, 4*base … 截断到 maxDelay，再加 0~40% 抖动
    final rawMs = baseDelay.inMilliseconds * (1 << (attempt - 1).clamp(0, 10));
    final capped = min(rawMs, maxDelay.inMilliseconds);
    final jitter = (Random().nextDouble() * 0.4 * capped).round();
    return Duration(milliseconds: capped + jitter);
  }
}

/// 可重试的 HTTP 状态（5xx / 429）。
class RetryableHttpStatus implements Exception {
  RetryableHttpStatus(this.statusCode, this.uri);
  final int statusCode;
  final Uri uri;
  @override
  String toString() => 'HTTP $statusCode（$uri）';
}

/// 瞬时网络错误判定：连接被关闭/重置、超时、TLS 断连、5xx/429。
bool isTransientNetworkError(Object e) {
  if (e is RetryableHttpStatus) return true;
  if (e is TimeoutException) return true;
  if (e is http.ClientException) return true;
  if (e is IOException) return true;
  return false;
}

/// 执行一次可能瞬时失败的异步请求，失败按 [policy] 重试；不可重试的错误直接抛出。
///
/// [beforeAttempt] 用于在每次尝试前做限速等待（如 minInterval）。
Future<T> withRetry<T>(
  Future<T> Function() action, {
  RetryPolicy policy = const RetryPolicy(),
  Future<void> Function()? beforeAttempt,
  void Function(int attempt, Object error, Duration delay)? onRetry,
}) async {
  Object? firstError;
  StackTrace? firstStack;
  for (var attempt = 1; attempt <= policy.maxAttempts; attempt++) {
    try {
      if (beforeAttempt != null) await beforeAttempt();
      return await action();
    } catch (e, st) {
      firstError ??= e;
      firstStack ??= st;
      if (!isTransientNetworkError(e) || attempt >= policy.maxAttempts) {
        rethrow;
      }
      final delay = policy.delayFor(attempt);
      onRetry?.call(attempt, e, delay);
      await Future<void>.delayed(delay);
    }
  }
  // 理论上不可达
  Error.throwWithStackTrace(firstError!, firstStack!);
}