import 'package:intl/intl.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

/// Datas exibidas sempre no fuso local, a partir de instantes UTC.
class DateFormatter {
  new(this.locale);

  final String locale;

  /// Cabeçalho de grupo do extrato: "Hoje, 30 nov", "Ontem, 29 nov" ou
  /// "sex., 28 nov".
  String dayHeader(
    LocalDate day, {
    required LocalDate today,
    required String todayLabel,
    required String yesterdayLabel,
  }) {
    final date = DateTime(day.year, day.month, day.day);
    final dayMonth = DateFormat('d MMM', locale).format(date);
    if (day == today) return '$todayLabel, $dayMonth';
    if (day == today.addDays(-1)) return '$yesterdayLabel, $dayMonth';
    return DateFormat('EEE, d MMM', locale).format(date);
  }

  String time(DateTime utc, TimeZoneConverter tz) =>
      DateFormat('HH:mm', locale).format(tz.toLocalDateTime(utc));

  String dateTime(DateTime utc, TimeZoneConverter tz) {
    final local = tz.toLocalDateTime(utc);
    return '${DateFormat.yMd(locale).format(local)} · '
        '${DateFormat('HH:mm', locale).format(local)}';
  }

  /// "01/11" (pt) ou "11/01" (en) para eixos e chips.
  String shortDate(LocalDate day) =>
      DateFormat.Md(locale).format(DateTime(day.year, day.month, day.day));

  String fullDate(LocalDate day) =>
      DateFormat.yMd(locale).format(DateTime(day.year, day.month, day.day));
}
