import 'package:equatable/equatable.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

/// Granularidade da série do gráfico.
enum BucketSize { day, week }

enum PeriodPreset {
  last7Days(7),
  last30Days(30),
  last90Days(90);

  new(this.days);

  final int days;
}

/// Período de consulta em dias locais, resolvido para UTC no momento do uso.
sealed class Period extends Equatable {
  const new();

  static const defaultPeriod = PresetPeriod(PeriodPreset.last30Days);

  LocalDate firstDay(LocalDate today);

  LocalDate lastDay(LocalDate today);

  DateRange resolve({
    required LocalDate today,
    required TimeZoneConverter tz,
  }) => DateRange(
    tz.startOfLocalDayUtc(firstDay(today)),
    tz.startOfLocalDayUtc(lastDay(today).addDays(1)),
  );

  BucketSize bucketSize(LocalDate today) =>
      firstDay(today).inclusiveDaysTo(lastDay(today)) <= 31
      ? BucketSize.day
      : BucketSize.week;
}

final class PresetPeriod extends Period {
  const new(this.preset);

  final PeriodPreset preset;

  @override
  LocalDate firstDay(LocalDate today) => today.addDays(-(preset.days - 1));

  @override
  LocalDate lastDay(LocalDate today) => today;

  @override
  List<Object?> get props => [preset];
}

final class CustomPeriod extends Period {
  const new _(this.start, this.end);

  static const maxDays = 366;

  final LocalDate start;
  final LocalDate end;

  /// Valida o intervalo escolhido pelo usuário.
  static Result<CustomPeriod> create({
    required LocalDate start,
    required LocalDate end,
    required LocalDate today,
  }) {
    if (start.isAfter(end)) {
      return const Err(ValidationFailure(ValidationCode.periodStartAfterEnd));
    }
    if (end.isAfter(today)) {
      return const Err(ValidationFailure(ValidationCode.periodEndInFuture));
    }
    if (start.inclusiveDaysTo(end) > maxDays) {
      return const Err(ValidationFailure(ValidationCode.periodTooLong));
    }
    return Ok(CustomPeriod._(start, end));
  }

  @override
  LocalDate firstDay(LocalDate today) => start;

  @override
  LocalDate lastDay(LocalDate today) => end;

  @override
  List<Object?> get props => [start, end];
}
