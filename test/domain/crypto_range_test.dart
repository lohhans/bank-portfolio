import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/price_history.dart';

PricePoint pt(int ms, String price) => PricePoint(
  DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
  Decimal.parse(price),
);

void main() {
  test('days per range', () {
    expect(CryptoRange.values.map((r) => r.days), [1, 7, 30, 90, 365]);
  });

  test('ttl per range', () {
    expect(CryptoRange.day.ttl, const Duration(minutes: 5));
    expect(CryptoRange.week.ttl, const Duration(hours: 1));
    expect(CryptoRange.month.ttl, const Duration(hours: 1));
    expect(CryptoRange.quarter.ttl, const Duration(hours: 6));
    expect(CryptoRange.year.ttl, const Duration(hours: 6));
  });

  test('history stats and change percent', () {
    final h = PriceHistory(
      coinId: 'bitcoin',
      range: CryptoRange.week,
      points: [pt(1, '100'), pt(2, '90'), pt(3, '130'), pt(4, '110')],
      fetchedAtUtc: DateTime.utc(2026),
    );
    expect(h.first, Decimal.parse('100'));
    expect(h.last, Decimal.parse('110'));
    expect(h.min, Decimal.parse('90'));
    expect(h.max, Decimal.parse('130'));
    expect(h.changePercent, Decimal.parse('10'));
  });

  test('change percent rounds half-even to 2 places', () {
    final h = PriceHistory(
      coinId: 'x',
      range: CryptoRange.day,
      points: [pt(1, '3'), pt(2, '4')],
      fetchedAtUtc: DateTime.utc(2026),
    );
    expect(h.changePercent, Decimal.parse('33.33'));
  });

  test('change percent is null with fewer than 2 points', () {
    final h = PriceHistory(
      coinId: 'x',
      range: CryptoRange.day,
      points: [pt(1, '3')],
      fetchedAtUtc: DateTime.utc(2026),
    );
    expect(h.changePercent, isNull);
  });
}
