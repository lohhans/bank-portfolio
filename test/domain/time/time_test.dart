import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));

void main() {
  test('23h30 in UTC-3 belongs to the previous local day', () {
    expect(
      brt.localDateOf(DateTime.utc(2026, 11, 30, 2, 30)),
      const LocalDate(2026, 11, 29),
    );
  });

  test('local midnight in UTC-3 is 03:00Z', () {
    expect(
      brt.startOfLocalDayUtc(const LocalDate(2026, 11, 30)),
      DateTime.utc(2026, 11, 30, 3),
    );
  });

  test('toLocalDateTime shows wall-clock fields', () {
    final local = brt.toLocalDateTime(DateTime.utc(2026, 11, 28, 13, 5));
    expect((local.hour, local.minute), (10, 5));
  });

  test('device converter round-trips a local day', () {
    const tz = DeviceTimeZoneConverter();
    const day = LocalDate(2026, 11, 30);
    expect(tz.localDateOf(tz.startOfLocalDayUtc(day)), day);
    expect(tz.startOfLocalDayUtc(day).isUtc, isTrue);
  });

  test('addDays crosses month and year', () {
    expect(
      const LocalDate(2026, 12, 31).addDays(1),
      const LocalDate(2027, 1, 1),
    );
    expect(
      const LocalDate(2026, 3, 1).addDays(-1),
      const LocalDate(2026, 2, 28),
    );
  });

  test('inclusiveDaysTo and comparisons', () {
    const a = LocalDate(2026, 11, 30);
    expect(a.inclusiveDaysTo(a), 1);
    expect(const LocalDate(2025, 11, 30).inclusiveDaysTo(a), 366);
    expect(a.isAfter(const LocalDate(2026, 11, 29)), isTrue);
    expect(a.isBefore(const LocalDate(2026, 11, 29)), isFalse);
    expect([a, const LocalDate(2026, 1, 1)]..sort(), [
      const LocalDate(2026, 1, 1),
      a,
    ]);
  });

  test('date range is half-open', () {
    final r = DateRange(
      DateTime.utc(2026, 11, 24, 3),
      DateTime.utc(2026, 12, 1, 3),
    );
    expect(r.contains(DateTime.utc(2026, 11, 24, 3)), isTrue);
    expect(r.contains(DateTime.utc(2026, 12, 1, 3)), isFalse);
    expect(r.contains(DateTime.utc(2026, 12, 1, 2, 59, 59)), isTrue);
  });
}
