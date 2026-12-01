import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';

/// Cotação de uma moeda cripto em BRL.
class Quote extends Equatable {
  const new({
    required this.coinId,
    required this.priceBrl,
    required this.quotedAtUtc,
    this.change24hPercent,
  });

  final String coinId;
  final Decimal priceBrl;
  final Decimal? change24hPercent;
  final DateTime quotedAtUtc;

  @override
  List<Object?> get props => [coinId, priceBrl, change24hPercent, quotedAtUtc];
}
