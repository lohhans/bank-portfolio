import 'package:decimal/decimal.dart';

/// Arredondamento half-even (metade vai para o par) em [scale] casas.
/// `Decimal.round()` não serve: arredonda metade para longe do zero.
extension DecimalRounding on Decimal {
  Decimal roundHalfEven(int scale) {
    final factor = Decimal.ten.pow(scale).toDecimal();
    final scaled = this * factor;
    final floor = scaled.floor();
    final diff = scaled - floor;
    final half = Decimal.parse('0.5');
    final Decimal rounded;
    if (diff > half) {
      rounded = floor + Decimal.one;
    } else if (diff < half) {
      rounded = floor;
    } else {
      rounded = floor.toBigInt().isEven ? floor : floor + Decimal.one;
    }
    return (rounded / factor).toDecimal();
  }
}

/// [part] ÷ [whole] × 100 com 2 casas (half-even); `null` se [whole] é zero.
Decimal? percentOf(Decimal part, Decimal whole) {
  if (whole == Decimal.zero) return null;
  return (part * Decimal.fromInt(100) / whole)
      .toDecimal(scaleOnInfinitePrecision: 12)
      .roundHalfEven(2);
}
