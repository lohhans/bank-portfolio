import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// CoinGecko simulada com preços fixos (testes de integração e modo offline
/// de desenvolvimento).
class FakeCoinGeckoAdapter implements HttpClientAdapter {
  const new({this.lastUpdatedAt = 1764523920});

  static const prices = <String, num>{
    'bitcoin': 354610.00,
    'ethereum': 18250.50,
    'solana': 980.25,
  };

  final int lastUpdatedAt;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final ids = (options.uri.queryParameters['ids'] ?? '').split(',');
    final body = {
      for (final id in ids)
        if (prices.containsKey(id))
          id: {
            'brl': prices[id],
            'brl_24h_change': 0.5,
            'last_updated_at': lastUpdatedAt,
          },
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
