import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';

/// Valor monetário em BRL, guardado em centavos inteiros.
///
/// Nunca usa `double`: conversões de valores decimais passam por
/// [Money.fromDecimalBrl] com arredondamento half-even explícito.
final class Money extends Equatable implements Comparable<Money> {
  const new cents(this.cents);

  /// Converte reais em [Decimal] para centavos, arredondando metade para o
  /// par (half-even). `Decimal.round()` não serve: arredonda metade para longe
  /// do zero.
  factory fromDecimalBrl(Decimal brl) {
    final scaled = brl * Decimal.fromInt(100);
    final floor = scaled.floor();
    final diff = scaled - floor;
    final half = Decimal.parse('0.5');
    final base = floor.toBigInt().toInt();
    if (diff > half) return Money.cents(base + 1);
    if (diff < half) return Money.cents(base);
    return Money.cents(base.isEven ? base : base + 1);
  }

  static const zero = Money.cents(0);

  final int cents;

  /// Valor exato em reais.
  Decimal get asDecimalBrl =>
      (Decimal.fromInt(cents) / Decimal.fromInt(100)).toDecimal();

  Money operator +(Money other) => Money.cents(cents + other.cents);

  Money operator -(Money other) => Money.cents(cents - other.cents);

  Money operator -() => Money.cents(-cents);

  bool get isZero => cents == 0;

  bool get isNegative => cents < 0;

  bool get isPositive => cents > 0;

  Money abs() => Money.cents(cents.abs());

  @override
  int compareTo(Money other) => cents.compareTo(other.cents);

  @override
  List<Object?> get props => [cents];

  @override
  String toString() => 'Money($cents)';
}
