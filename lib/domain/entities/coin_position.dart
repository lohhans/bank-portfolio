import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';
import 'package:lastro/domain/decimal_rounding.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/money.dart';

/// Posição de uma moeda pelo custo médio: quanto se tem, quanto custou e
/// quanto já se ganhou ou perdeu em vendas. [quote] é `null` sem cotação.
class CoinPosition extends Equatable {
  const new({
    required this.coinId,
    required this.quantity,
    required this.cost,
    required this.realized,
    required this.skippedSells,
    this.quote,
  });

  final String coinId;
  final Decimal quantity;

  /// Custo da quantidade atual (custo médio × quantidade).
  final Money cost;

  /// Resultado das vendas concluídas (valor recebido − custo baixado).
  final Money realized;

  /// Vendas ignoradas por serem maiores que a posição (dado inconsistente).
  final int skippedSells;
  final Quote? quote;

  bool get isOpen => quantity > Decimal.zero;

  /// Preço médio por unidade em BRL, com 2 casas; `null` sem posição.
  Decimal? get averagePrice => isOpen
      ? (cost.asDecimalBrl / quantity)
            .toDecimal(scaleOnInfinitePrecision: 12)
            .roundHalfEven(2)
      : null;

  Money? get value {
    final q = quote;
    return q == null ? null : Money.fromDecimalBrl(quantity * q.priceBrl);
  }

  Money? get unrealized {
    final v = value;
    return v == null ? null : v - cost;
  }

  Decimal? get unrealizedPercent {
    final u = unrealized;
    return u == null ? null : percentOf(u.asDecimalBrl, cost.asDecimalBrl);
  }

  CoinPosition withQuote(Quote? quote) => CoinPosition(
    coinId: coinId,
    quantity: quantity,
    cost: cost,
    realized: realized,
    skippedSells: skippedSells,
    quote: quote,
  );

  @override
  List<Object?> get props => [
    coinId,
    quantity,
    cost,
    realized,
    skippedSells,
    quote,
  ];
}
