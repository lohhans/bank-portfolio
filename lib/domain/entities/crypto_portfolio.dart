import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/money.dart';

/// Quantidade líquida de uma moeda (compras − vendas concluídas).
class CryptoHolding extends Equatable {
  const new({required this.coinId, required this.quantity});

  final String coinId;
  final Decimal quantity;

  @override
  List<Object?> get props => [coinId, quantity];
}

/// Posição avaliada; [quote] e [value] são `null` sem cotação disponível.
class CryptoPosition extends Equatable {
  const new({
    required this.coinId,
    required this.quantity,
    this.quote,
    this.value,
  });

  final String coinId;
  final Decimal quantity;
  final Quote? quote;
  final Money? value;

  @override
  List<Object?> get props => [coinId, quantity, quote, value];
}

/// Carteira cripto avaliada. Fica separada do saldo disponível.
class CryptoPortfolio extends Equatable {
  const new({this.positions = const [], this.total = Money.zero});

  static const empty = CryptoPortfolio();

  final List<CryptoPosition> positions;

  /// Soma só das posições com cotação.
  final Money total;

  /// Alguma posição ficou sem cotação.
  bool get isPartial => positions.any((p) => p.value == null);

  DateTime? get oldestQuoteAtUtc {
    DateTime? oldest;
    for (final p in positions) {
      final at = p.quote?.quotedAtUtc;
      if (at != null && (oldest == null || at.isBefore(oldest))) oldest = at;
    }
    return oldest;
  }

  @override
  List<Object?> get props => [positions, total];
}
