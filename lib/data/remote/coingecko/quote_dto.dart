import 'package:decimal/decimal.dart';

/// Item de `GET /coins/markets`: cotação e dados de mercado de uma moeda.
///
/// O JSON traz números de ponto flutuante: eles existem só aqui, na
/// fronteira, e viram [Decimal] pela representação textual mínima
/// (`toString`), nunca usados em contas. Sem `id` ou `current_price`
/// válidos o item é descartado; os demais campos são opcionais.
class MarketQuoteDto {
  const new({
    required this.coinId,
    required this.priceBrl,
    this.symbol,
    this.name,
    this.change24hPercent,
    this.high24h,
    this.low24h,
    this.marketCap,
    this.volume24h,
    this.sparkline7d = const [],
  });

  static MarketQuoteDto? tryParse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    if (id is! String || id.trim().isEmpty) return null;
    final price = _positive(json['current_price']);
    if (price == null) return null;
    final sparkline = json['sparkline_in_7d'];
    final points = sparkline is Map<String, Object?>
        ? sparkline['price']
        : null;
    return MarketQuoteDto(
      coinId: id,
      priceBrl: price,
      symbol: _text(json['symbol']),
      name: _text(json['name']),
      change24hPercent: _decimal(json['price_change_percentage_24h']),
      high24h: _positive(json['high_24h']),
      low24h: _positive(json['low_24h']),
      marketCap: _nonNegative(json['market_cap']),
      volume24h: _nonNegative(json['total_volume']),
      sparkline7d: points is List<Object?>
          ? [for (final p in points) ?_positive(p)]
          : const [],
    );
  }

  static Decimal? _decimal(Object? value) {
    if (value is! num || value.isNaN || value.isInfinite) return null;
    return Decimal.tryParse(value.toString());
  }

  static Decimal? _positive(Object? value) {
    final d = _decimal(value);
    return d != null && d > Decimal.zero ? d : null;
  }

  static Decimal? _nonNegative(Object? value) {
    final d = _decimal(value);
    return d != null && d >= Decimal.zero ? d : null;
  }

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  final String coinId;
  final Decimal priceBrl;
  final String? symbol;
  final String? name;
  final Decimal? change24hPercent;
  final Decimal? high24h;
  final Decimal? low24h;
  final Decimal? marketCap;
  final Decimal? volume24h;
  final List<Decimal> sparkline7d;
}
