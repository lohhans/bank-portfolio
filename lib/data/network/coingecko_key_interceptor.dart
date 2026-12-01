import 'package:dio/dio.dart';

/// Envia a chave do plano Demo da CoinGecko quando configurada.
class CoinGeckoKeyInterceptor extends Interceptor {
  new(String? apiKey)
    : _apiKey = (apiKey == null || apiKey.trim().isEmpty) ? null : apiKey;

  static const header = 'x-cg-demo-api-key';

  final String? _apiKey;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final key = _apiKey;
    if (key != null) options.headers[header] = key;
    handler.next(options);
  }
}
