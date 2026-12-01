import 'package:equatable/equatable.dart';

/// Intervalo semiaberto `[startUtc, endUtc)` em UTC.
final class DateRange extends Equatable {
  const new(this.startUtc, this.endUtc);

  final DateTime startUtc;
  final DateTime endUtc;

  bool contains(DateTime utc) =>
      !utc.isBefore(startUtc) && utc.isBefore(endUtc);

  @override
  List<Object?> get props => [startUtc, endUtc];
}
