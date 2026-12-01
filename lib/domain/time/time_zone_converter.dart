import 'package:lastro/domain/time/local_date.dart';

/// Converte instantes UTC para o calendário local e vice-versa.
///
/// Injetado para que a virada de dia por fuso seja testável.
abstract interface class TimeZoneConverter {
  LocalDate localDateOf(DateTime utc);

  /// Instante UTC da meia-noite local que inicia [date].
  DateTime startOfLocalDayUtc(LocalDate date);

  /// Data e hora com os campos do relógio de parede local.
  DateTime toLocalDateTime(DateTime utc);
}

/// Usa o fuso configurado no aparelho.
final class DeviceTimeZoneConverter implements TimeZoneConverter {
  const new();

  @override
  LocalDate localDateOf(DateTime utc) {
    final local = utc.toLocal();
    return LocalDate(local.year, local.month, local.day);
  }

  @override
  DateTime startOfLocalDayUtc(LocalDate date) =>
      DateTime(date.year, date.month, date.day).toUtc();

  @override
  DateTime toLocalDateTime(DateTime utc) => utc.toLocal();
}

/// Deslocamento fixo em relação ao UTC (testes e cálculos determinísticos).
final class FixedOffsetTimeZoneConverter implements TimeZoneConverter {
  const new(this.offset);

  final Duration offset;

  @override
  LocalDate localDateOf(DateTime utc) {
    final wall = toLocalDateTime(utc);
    return LocalDate(wall.year, wall.month, wall.day);
  }

  @override
  DateTime startOfLocalDayUtc(LocalDate date) =>
      DateTime.utc(date.year, date.month, date.day).subtract(offset);

  @override
  DateTime toLocalDateTime(DateTime utc) => utc.toUtc().add(offset);
}
