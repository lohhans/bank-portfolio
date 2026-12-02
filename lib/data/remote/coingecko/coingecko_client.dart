import 'package:dio/dio.dart';
import 'package:lastro/data/network/parsing_exception.dart';
import 'package:lastro/data/remote/coingecko/quote_dto.dart';

/// Cliente da CoinGecko.
class CoinGeckoClient {
  new(this._dio);

  final Dio _dio;

  /// Cotação e dados de mercado das moedas pedidas, numa chamada só.
  /// Itens inválidos ou de moedas não pedidas são omitidos.
  Future<List<MarketQuoteDto>> fetchMarkets(
    List<String> coinIds, {
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<Object?>(
      '/coins/markets',
      queryParameters: {
        'vs_currency': 'brl',
        'ids': coinIds.join(','),
        'sparkline': 'true',
        'price_change_percentage': '24h',
      },
      cancelToken: cancelToken,
    );
    final body = response.data;
    if (body is! List<Object?>) {
      throw const ParsingException('mercado: lista esperada');
    }
    final requested = coinIds.toSet();
    return [
      for (final item in body)
        if (MarketQuoteDto.tryParse(item) case final dto?
            when requested.contains(dto.coinId))
          dto,
    ];
  }
}
