import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/services/statement_grouping.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

import '../../helpers/builders.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));

void main() {
  test('grouping by local day with net of completed only', () {
    final g = StatementGrouping.byLocalDay([
      buildTransaction(
        id: 'a',
        cents: 650000,
        occurredAt: DateTime.utc(2026, 11, 30, 12, 12),
      ),
      buildTransaction(
        id: 'b',
        cents: 12000,
        direction: TransactionDirection.outflow,
        status: TransactionStatus.pending,
        occurredAt: DateTime.utc(2026, 11, 30, 2, 40),
      ),
      buildTransaction(
        id: 'c',
        cents: 23140,
        direction: TransactionDirection.outflow,
        status: TransactionStatus.failed,
        occurredAt: DateTime.utc(2026, 11, 29, 14, 3),
      ),
    ], brt);
    expect(g.map((d) => d.day), [
      const LocalDate(2026, 11, 30),
      const LocalDate(2026, 11, 29),
    ]);
    expect(g.first.netCompleted, const Money.cents(650000));
    expect(g.last.items.map((t) => t.id), ['b', 'c']);
    expect(g.last.netCompleted, Money.zero);
  });

  test('empty list has no groups', () {
    expect(StatementGrouping.byLocalDay(const [], brt), isEmpty);
  });
}
