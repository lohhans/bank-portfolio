import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/transaction_filter.dart';

void main() {
  test('sanitizeQuery strips control chars, trims and caps at 100', () {
    expect(
      TransactionFilter.sanitizeQuery('  pix\u0000\n mercado  '),
      'pix mercado',
    );
    expect(TransactionFilter.sanitizeQuery('a' * 150).length, 100);
    expect(TransactionFilter.sanitizeQuery('   '), '');
  });

  test('activeCount', () {
    expect(const TransactionFilter().activeCount, 0);
    expect(
      const TransactionFilter(
        directions: {TransactionDirection.outflow},
        statuses: {TransactionStatus.pending, TransactionStatus.failed},
        period: PresetPeriod(PeriodPreset.last7Days),
      ).activeCount,
      4,
    );
  });

  test('copyWith replaces only given fields', () {
    const f = TransactionFilter(query: 'pix');
    final g = f.copyWith(statuses: {TransactionStatus.pending});
    expect(g.query, 'pix');
    expect(g.statuses, {TransactionStatus.pending});
    expect(g.period, Period.defaultPeriod);
  });
}
