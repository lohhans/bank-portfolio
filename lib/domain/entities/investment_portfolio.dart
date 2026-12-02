import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';
import 'package:lastro/domain/decimal_rounding.dart';
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/domain/money.dart';

/// Carteira de investimentos: posições abertas (ordenadas por valor) e
/// encerradas (vendidas por inteiro), com os totais.
class InvestmentPortfolio extends Equatable {
  const new({this.open = const [], this.closed = const []});

  static const empty = InvestmentPortfolio();

  final List<CoinPosition> open;
  final List<CoinPosition> closed;

  bool get isEmpty => open.isEmpty && closed.isEmpty;

  /// Soma das posições abertas com cotação.
  Money get value => _sum(open, (p) => p.value);

  /// Custo de todas as posições abertas, com ou sem cotação.
  Money get cost => _sum(open, (p) => p.cost);

  /// Resultado não realizado das posições abertas com cotação.
  Money get unrealized => _sum(open, (p) => p.unrealized);

  /// Resultado realizado de todas as moedas, abertas e encerradas.
  Money get realized => _sum([...open, ...closed], (p) => p.realized);

  /// Resultado sobre o custo das posições com cotação.
  Decimal? get unrealizedPercent => percentOf(
    unrealized.asDecimalBrl,
    _sum(open, (p) => p.value == null ? null : p.cost).asDecimalBrl,
  );

  bool get isPartial => open.any((p) => p.quote == null);

  DateTime? get oldestQuoteAtUtc {
    DateTime? oldest;
    for (final p in [...open, ...closed]) {
      final at = p.quote?.quotedAtUtc;
      if (at != null && (oldest == null || at.isBefore(oldest))) oldest = at;
    }
    return oldest;
  }

  /// Participação de cada posição aberta com valor, em pontos-base (1/100
  /// de %). Soma exatamente 10000; a sobra do arredondamento vai para a
  /// maior posição.
  Map<String, int> get allocationBasisPoints {
    final valued = [
      for (final p in open)
        if (p.value case final v? when v.cents > 0) (p.coinId, v.cents),
    ];
    final total = valued.fold<int>(0, (sum, e) => sum + e.$2);
    if (total == 0) return const {};
    final result = {
      for (final (id, cents) in valued) id: cents * 10000 ~/ total,
    };
    final remainder = 10000 - result.values.fold<int>(0, (a, b) => a + b);
    final largest = valued.reduce((a, b) => b.$2 > a.$2 ? b : a).$1;
    result[largest] = result[largest]! + remainder;
    return result;
  }

  static Money _sum(
    Iterable<CoinPosition> positions,
    Money? Function(CoinPosition) pick,
  ) => positions.fold(Money.zero, (sum, p) => sum + (pick(p) ?? Money.zero));

  @override
  List<Object?> get props => [open, closed];
}
