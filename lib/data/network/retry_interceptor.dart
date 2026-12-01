import 'dart:math';

import 'package:dio/dio.dart';
import 'package:lastro/data/network/retry_after.dart';

/// Retentativa com backoff exponencial e jitter total para GETs.
///
/// Repete em 429, 503, timeouts e erro de conexão, até [maxAttempts]
/// tentativas no total. Respeita `Retry-After`, limitado a [maxRetryAfter].
class RetryInterceptor extends Interceptor {
  new({
    required this._dio,
    this.maxAttempts = 3,
    this.baseDelay = const Duration(milliseconds: 500),
    this.maxRetryAfter = const Duration(seconds: 30),
    Random? random,
    Future<void> Function(Duration)? sleep,
  }) : _random = random ?? Random(),
       _sleep = sleep ?? Future<void>.delayed;

  static const _attemptKey = 'retry_attempt';
  static const _retryStatuses = {429, 503};
  static const Set<DioExceptionType> _retryTypes = {
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
    DioExceptionType.connectionError,
  };

  final Dio _dio;
  final int maxAttempts;
  final Duration baseDelay;
  final Duration maxRetryAfter;
  final Random _random;
  final Future<void> Function(Duration) _sleep;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = (options.extra[_attemptKey] as int?) ?? 1;
    if (!_shouldRetry(err) || attempt >= maxAttempts) {
      return handler.next(err);
    }
    await _sleep(_delayFor(err, attempt));
    options.extra[_attemptKey] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<Object?>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  bool _shouldRetry(DioException err) {
    if (err.requestOptions.method.toUpperCase() != 'GET') return false;
    if (err.type == DioExceptionType.cancel) return false;
    final status = err.response?.statusCode;
    if (status != null) return _retryStatuses.contains(status);
    return _retryTypes.contains(err.type);
  }

  Duration _delayFor(DioException err, int attempt) {
    final retryAfter = parseRetryAfter(
      err.response?.headers.value('retry-after'),
    );
    if (retryAfter != null) {
      return retryAfter > maxRetryAfter ? maxRetryAfter : retryAfter;
    }
    final ceilingMs = baseDelay.inMilliseconds * (1 << (attempt - 1));
    return Duration(milliseconds: (_random.nextDouble() * ceilingMs).round());
  }
}
