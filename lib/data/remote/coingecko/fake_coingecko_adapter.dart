import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// CoinGecko simulada com preços fixos (testes de integração e modo offline
/// de desenvolvimento).
class FakeCoinGeckoAdapter implements HttpClientAdapter {
  const new();

  static const prices = <String, num>{
    'bitcoin': 354610.00,
    'ethereum': 18250.50,
    'solana': 980.25,
  };

  static const _names = <String, (String, String)>{
    'bitcoin': ('btc', 'Bitcoin'),
    'ethereum': ('eth', 'Ethereum'),
    'solana': ('sol', 'Solana'),
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.endsWith('/coins/markets')) {
      final ids = (options.uri.queryParameters['ids'] ?? '').split(',');
      return _json(200, [
        for (final id in ids)
          if (prices[id] case final price?) _market(id, price),
      ]);
    }
    final chart = RegExp(r'/coins/([a-z0-9-]+)/market_chart$').firstMatch(path);
    if (chart != null && prices.containsKey(chart.group(1))) {
      final days = int.tryParse(options.uri.queryParameters['days'] ?? '') ?? 1;
      return _json(200, {'prices': _chart(prices[chart.group(1)]!, days)});
    }
    return _json(404, {'error': 'not_found'});
  }

  static Map<String, Object?> _market(String id, num price) {
    final (symbol, name) = _names[id]!;
    return {
      'id': id,
      'symbol': symbol,
      'name': name,
      'current_price': price,
      'price_change_percentage_24h': 0.5,
      'high_24h': price * 1.02,
      'low_24h': price * 0.98,
      'market_cap': price * 19000000,
      'total_volume': price * 250000,
      'sparkline_in_7d': {
        'price': [for (var i = 0; i < 7; i++) price * (0.97 + i * 0.005)],
      },
    };
  }

  /// Pontos de 5 em 5 min para 1 dia e horários acima disso, oscilando
  /// em torno do preço fixo e terminando nele.
  static List<List<num>> _chart(num price, int days) {
    const end = 1764523920000;
    final count = days == 1 ? 288 : days * 24;
    final step = days == 1 ? 300000 : 3600000;
    return [
      for (var i = 0; i < count; i++)
        [
          end - (count - 1 - i) * step,
          price *
              (1 + 0.03 * math.sin(i / 12) - 0.03 * math.sin((count - 1) / 12)),
        ],
    ];
  }

  static ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}
