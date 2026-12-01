import 'package:equatable/equatable.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

/// Transações de um mesmo dia local no extrato.
class DayGroup extends Equatable {
  const new({
    required this.day,
    required this.items,
    required this.netCompleted,
  });

  final LocalDate day;
  final List<Transaction> items;

  /// Líquido das concluídas do dia (cabeçalho do grupo).
  final Money netCompleted;

  @override
  List<Object?> get props => [day, items, netCompleted];
}

abstract final class StatementGrouping {
  /// Agrupa mantendo a ordem recebida (decrescente por data).
  static List<DayGroup> byLocalDay(
    List<Transaction> items,
    TimeZoneConverter tz,
  ) {
    final groups = <DayGroup>[];
    var currentDay = items.isEmpty
        ? null
        : tz.localDateOf(items.first.occurredAt);
    var bucket = <Transaction>[];
    void flush() {
      if (bucket.isEmpty || currentDay == null) return;
      groups.add(
        DayGroup(
          day: currentDay,
          items: List.unmodifiable(bucket),
          netCompleted: LedgerCalculator.netCompleted(bucket),
        ),
      );
    }

    for (final t in items) {
      final day = tz.localDateOf(t.occurredAt);
      if (day != currentDay) {
        flush();
        currentDay = day;
        bucket = <Transaction>[];
      }
      bucket.add(t);
    }
    flush();
    return groups;
  }
}
