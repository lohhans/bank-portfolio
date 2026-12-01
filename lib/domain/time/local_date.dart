import 'package:equatable/equatable.dart';

/// Data de calendário no fuso local (sem hora).
final class LocalDate extends Equatable implements Comparable<LocalDate> {
  const new(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  DateTime get _utcMidnight => DateTime.utc(year, month, day);

  LocalDate addDays(int days) {
    final d = _utcMidnight.add(Duration(days: days));
    return LocalDate(d.year, d.month, d.day);
  }

  /// Quantidade de dias de `this` até [end], contando os dois extremos.
  int inclusiveDaysTo(LocalDate end) =>
      end._utcMidnight.difference(_utcMidnight).inDays + 1;

  bool isAfter(LocalDate other) => compareTo(other) > 0;

  bool isBefore(LocalDate other) => compareTo(other) < 0;

  @override
  int compareTo(LocalDate other) => _utcMidnight.compareTo(other._utcMidnight);

  @override
  List<Object?> get props => [year, month, day];

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}
