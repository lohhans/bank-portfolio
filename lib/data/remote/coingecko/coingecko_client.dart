import 'package:dio/dio.dart';
import 'package:lastro/data/network/parsing_exception.dart';
import 'package:lastro/data/remote/coingecko/quote_dto.dart';

/// Cliente mínimo da CoinGecko: uma chamada por atualização de cotações.
class CoinGeckoClient {
  new(this._dio);

  final Dio _dio;

  /// Moedas ausentes ou com preço inválido na resposta são omitidas.
  Future<List<QuoteDto>> fetchSimplePrices(
    List<String> coinIds, {
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<Object?>(
      '/simple/price',
      queryParameters: {
        'ids': coinIds.join(','),
        'vs_currencies': 'brl',
        'include_24hr_change': 'true',
        'include_last_updated_at': 'true',
      },
      cancelToken: cancelToken,
    );
    final body = response.data;
    if (body is! Map<String, Object?>) {
      throw const ParsingException('cotações: objeto esperado');
    }
    return [for (final id in coinIds) ?QuoteDto.tryParse(id, body[id])];
  }
}
