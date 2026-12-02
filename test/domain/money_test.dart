import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/money.dart';

void main() {
  test('arithmetic in cents', () {
    expect(
      const Money.cents(150) + const Money.cents(-50) - const Money.cents(25),
      const Money.cents(75),
    );
    expect(-const Money.cents(10), const Money.cents(-10));
    expect(Money.zero.isZero, isTrue);
    expect(const Money.cents(-1).isNegative, isTrue);
    expect(const Money.cents(1).isPositive, isTrue);
    expect(const Money.cents(-7).abs(), const Money.cents(7));
  });

  test('fromDecimalBrl rounds half-even', () {
    Money m(String s) => Money.fromDecimalBrl(Decimal.parse(s));
    expect(m('0.005'), Money.zero);
    expect(m('0.015'), const Money.cents(2));
    expect(m('0.025'), const Money.cents(2));
    expect(m('1.005'), const Money.cents(100));
    expect(m('-0.015'), const Money.cents(-2));
    expect(m('-0.025'), const Money.cents(-2));
    expect(m('354610.123456789'), const Money.cents(35461012));
    expect(m('0.0149'), const Money.cents(1));
  });

  test('10k large values sum exactly', () {
    final total = List.filled(
      10000,
      const Money.cents(99999999),
    ).fold(Money.zero, (a, b) => a + b);
    expect(total.cents, 999999990000);
  });

  test('orders by cents', () {
    expect([const Money.cents(5), const Money.cents(-1)]..sort(), [
      const Money.cents(-1),
      const Money.cents(5),
    ]);
  });

  test('asDecimalBrl is the exact value in reais', () {
    expect(const Money.cents(123456).asDecimalBrl, Decimal.parse('1234.56'));
    expect(const Money.cents(-5).asDecimalBrl, Decimal.parse('-0.05'));
    expect(Money.zero.asDecimalBrl, Decimal.zero);
  });
}
