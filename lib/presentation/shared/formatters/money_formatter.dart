import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';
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

  /// Valor mascarado quando o saldo está oculto.
  String get masked => 'R\$$_nbsp••••••';
}
