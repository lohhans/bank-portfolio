import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));
const today = LocalDate(2026, 11, 30);

ValidationCode? code(LocalDate s, LocalDate e) =>
    (CustomPeriod.create(start: s, end: e, today: today).failureOrNull
            as ValidationFailure?)
        ?.code;

void main() {
  test('last7Days resolves to seven local days ending today', () {
    final r = const PresetPeriod(PeriodPreset.last7Days)
        .resolve(today: today, tz: brt);
    expect(
      r,
      DateRange(DateTime.utc(2026, 11, 24, 3), DateTime.utc(2026, 12, 1, 3)),
    );
  });

  test('first and last day', () {
    const p = PresetPeriod(PeriodPreset.last30Days);
    expect(p.firstDay(today), const LocalDate(2026, 11, 1));
    expect(p.lastDay(today), today);
  });

  test('bucket size is day up to 31 days and week above', () {
    expect(
      const PresetPeriod(PeriodPreset.last30Days).bucketSize(today),
      BucketSize.day,
    );
    expect(
      const PresetPeriod(PeriodPreset.last90Days).bucketSize(today),
      BucketSize.week,
    );
  });

  test('custom period validation', () {
    expect(
      code(const LocalDate(2026, 11, 10), const LocalDate(2026, 11, 1)),
      ValidationCode.periodStartAfterEnd,
    );
    expect(
      code(const LocalDate(2026, 11, 1), const LocalDate(2026, 12, 1)),
      ValidationCode.periodEndInFuture,
    );
    expect(
      code(const LocalDate(2025, 11, 29), today),
      ValidationCode.periodTooLong,
    );
    expect(
      CustomPeriod.create(
        start: const LocalDate(2025, 11, 30),
        end: today,
        today: today,
      ).isOk,
      isTrue,
    );
  });

  test('custom period resolves its own days', () {
    final p = CustomPeriod.create(
      start: const LocalDate(2026, 11, 1),
      end: const LocalDate(2026, 11, 2),
      today: today,
    ).valueOrNull!;
    expect(p.firstDay(today), const LocalDate(2026, 11, 1));
    expect(
      p.resolve(today: today, tz: brt),
      DateRange(DateTime.utc(2026, 11, 1, 3), DateTime.utc(2026, 11, 3, 3)),
    );
    expect(p.bucketSize(today), BucketSize.day);
  });

  test('default period is last 30 days', () {
    expect(Period.defaultPeriod, const PresetPeriod(PeriodPreset.last30Days));
  });
}
