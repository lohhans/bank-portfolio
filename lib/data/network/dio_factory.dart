import 'package:dio/dio.dart';
import 'package:lastro/core/logging/app_logger.dart';
import 'package:lastro/data/network/retry_interceptor.dart';
import 'package:lastro/data/network/sanitized_log_interceptor.dart';

/// Cria um cliente HTTP só-HTTPS com retentativa e log sanitizado opcional.
Dio createDio({
  required String baseUrl,
  required AppLogger logger,
  required bool logRequests,
  HttpClientAdapter? adapter,
  List<Interceptor> extra = const [],
}) {
  if (!baseUrl.startsWith('https://')) {
    throw ArgumentError.value(baseUrl, 'baseUrl', 'somente HTTPS');
  }
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );
  if (adapter != null) dio.httpClientAdapter = adapter;
  dio.interceptors.addAll([
    ...extra,
    if (logRequests) SanitizedLogInterceptor(logger),
    RetryInterceptor(dio: dio),
  ]);
  return dio;
}
