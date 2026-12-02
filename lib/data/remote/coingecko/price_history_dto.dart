import 'package:decimal/decimal.dart';
import 'package:lastro/data/network/parsing_exception.dart';
import 'package:lastro/domain/entities/price_history.dart';

/// Resposta de `GET /coins/{id}/market_chart`: só `prices` é usado.
abstract final class PriceHistoryDto {
  /// Pontos válidos (`[ms inteiro, preço > 0]`) em ordem de tempo. Sem
  /// nenhum ponto válido, a resposta inteira é inválida.
  static List<PricePoint> parse(Object? json) {
    final prices = json is Map<String, Object?> ? json['prices'] : null;
    final points = <PricePoint>[
      if (prices is List<Object?>)
        for (final entry in prices) ?_point(entry),
    ]..sort((a, b) => a.atUtc.compareTo(b.atUtc));
    if (points.isEmpty) {
      throw const ParsingException('histórico: nenhum ponto válido');
    }
    return points;
  }

  static PricePoint? _point(Object? entry) {
    if (entry is! List<Object?> || entry.length < 2) return null;
    final [ms, price, ...] = entry;
    if (ms is! int || price is! num || price.isNaN || price.isInfinite) {
      return null;
    }
    final value = Decimal.tryParse(price.toString());
    if (value == null || value <= Decimal.zero) return null;
    return PricePoint(
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      value,
    );
  }
}
