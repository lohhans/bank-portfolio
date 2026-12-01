import 'package:decimal/decimal.dart';

/// Cotação de `GET /simple/price`.
///
/// O JSON traz números de ponto flutuante: eles existem só aqui, na
/// fronteira, e viram [Decimal] pela representação textual mínima
/// (`toString`), nunca usados em contas.
class QuoteDto {
  const new({
    required this.coinId,
    required this.priceBrl,
    this.change24hPercent,
    this.lastUpdatedAtUtc,
  });

  static QuoteDto? tryParse(String coinId, Object? json) {
    if (json is! Map<String, Object?>) return null;
    final price = _decimal(json['brl']);
    if (price == null || price <= Decimal.zero) return null;
    final updated = json['last_updated_at'];
    return QuoteDto(
      coinId: coinId,
      priceBrl: price,
      change24hPercent: _decimal(json['brl_24h_change']),
      lastUpdatedAtUtc: updated is int
          ? DateTime.fromMillisecondsSinceEpoch(updated * 1000, isUtc: true)
          : null,
    );
  }

  static Decimal? _decimal(Object? value) {
    if (value is! num || value.isNaN || value.isInfinite) return null;
    return Decimal.tryParse(value.toString());
  }

  final String coinId;
  final Decimal priceBrl;
  final Decimal? change24hPercent;
  final DateTime? lastUpdatedAtUtc;
}
