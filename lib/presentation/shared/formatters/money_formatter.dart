import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';
import 'package:lastro/domain/decimal_rounding.dart';
import 'package:lastro/domain/money.dart';

/// Formata [Money] em BRL sem passar por `double`: a parte inteira é
/// formatada como inteiro e os centavos são concatenados.
class MoneyFormatter {
  new(this.locale)
    : _integer = NumberFormat.decimalPattern(locale),
      _decimalSeparator = NumberFormat.decimalPattern(locale)
          .symbols
          .DECIMAL_SEP;

  static const _nbsp = '\u00a0';
  static const _minus = '\u2212';

  final String locale;
  final NumberFormat _integer;
  final String _decimalSeparator;

  String format(Money money, {bool signed = false}) {
    final abs = money.cents.abs();
    final reais = _integer.format(abs ~/ 100);
    final cents = (abs % 100).toString().padLeft(2, '0');
    final sign = money.isNegative
        ? _minus
        : (signed && money.isPositive ? '+' : '');
    return '${sign}R\$$_nbsp$reais$_decimalSeparator$cents';
  }

  /// Quantidade de cripto com o separador decimal do idioma, sem arredondar.
  String quantity(Decimal value) =>
      value.toString().replaceFirst('.', _decimalSeparator);

  /// Percentual com 2 casas (half-even) e, com [signed], sinal explícito.
  String percent(Decimal value, {bool signed = false}) {
    final rounded = value.roundHalfEven(2);
    final digits = rounded
        .abs()
        .toStringAsFixed(2)
        .replaceFirst('.', _decimalSeparator);
    final sign = rounded < Decimal.zero
        ? _minus
        : (signed && rounded > Decimal.zero ? '+' : '');
    return '$sign$digits%';
  }

  static final _units = <(int, String, String)>[
    (12, 'tri', 'T'),
    (9, 'bi', 'B'),
    (6, 'mi', 'M'),
    (3, 'mil', 'K'),
  ];

  /// Valor grande em BRL de forma compacta ("R$ 1,9 tri"), sem `double`.
  String compact(Decimal brl) {
    final isPt = locale.startsWith('pt');
    for (final (power, pt, en) in _units) {
      final unit = Decimal.ten.pow(power).toDecimal();
      if (brl.abs() >= unit) {
        final scaled = (brl / unit)
            .toDecimal(scaleOnInfinitePrecision: 12)
            .roundHalfEven(1);
        var number = scaled.toStringAsFixed(1);
        if (number.endsWith('.0')) {
          number = number.substring(0, number.length - 2);
        }
        number = number.replaceFirst('.', _decimalSeparator);
        return isPt ? 'R\$$_nbsp$number$_nbsp$pt' : 'R\$$_nbsp$number$en';
      }
    }
    final whole = brl.roundHalfEven(0).toBigInt().toInt();
    return 'R\$$_nbsp${_integer.format(whole)}';
  }

  /// Valor mascarado quando o saldo está oculto.
  String get masked => 'R\$$_nbsp••••••';
}
