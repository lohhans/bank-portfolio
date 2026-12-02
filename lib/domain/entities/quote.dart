import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';

/// Cotação de uma moeda cripto em BRL, com os dados de mercado disponíveis.
/// É a única fonte de preço do app (home, carteira e detalhe).
class Quote extends Equatable {
  const new({
    required this.coinId,
    required this.priceBrl,
    required this.quotedAtUtc,
    this.change24hPercent,
    this.symbol,
    this.name,
    this.high24h,
    this.low24h,
    this.marketCap,
    this.volume24h,
    this.sparkline7d = const [],
  });

  final String coinId;
  final Decimal priceBrl;
  final Decimal? change24hPercent;
  final DateTime quotedAtUtc;
  final String? symbol;
  final String? name;
  final Decimal? high24h;
  final Decimal? low24h;
  final Decimal? marketCap;
  final Decimal? volume24h;

  /// Preços dos últimos 7 dias, do mais antigo ao mais recente.
  final List<Decimal> sparkline7d;

  @override
  List<Object?> get props => [
    coinId,
    priceBrl,
    change24hPercent,
    quotedAtUtc,
    symbol,
    name,
    high24h,
    low24h,
    marketCap,
    volume24h,
    sparkline7d,
  ];
}
