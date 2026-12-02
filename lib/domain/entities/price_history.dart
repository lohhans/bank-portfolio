import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/decimal_rounding.dart';

/// Preço de uma moeda num instante.
class PricePoint extends Equatable {
  const new(this.atUtc, this.priceBrl);

  final DateTime atUtc;
  final Decimal priceBrl;

  @override
  List<Object?> get props => [atUtc, priceBrl];
}

/// Histórico de preço de uma moeda num período, em ordem de tempo.
/// Sempre tem ao menos um ponto.
class PriceHistory extends Equatable {
  const new({
    required this.coinId,
    required this.range,
    required this.points,
    required this.fetchedAtUtc,
  });

  final String coinId;
  final CryptoRange range;
  final List<PricePoint> points;
  final DateTime fetchedAtUtc;

  Decimal get first => points.first.priceBrl;
  Decimal get last => points.last.priceBrl;
  Decimal get min =>
      points.map((p) => p.priceBrl).reduce((a, b) => a < b ? a : b);
  Decimal get max =>
      points.map((p) => p.priceBrl).reduce((a, b) => a > b ? a : b);

  /// Variação do primeiro ao último ponto, em %, com 2 casas (half-even).
  Decimal? get changePercent {
    if (points.length < 2) return null;
    return percentOf(last - first, first);
  }

  @override
  List<Object?> get props => [coinId, range, points, fetchedAtUtc];
}
