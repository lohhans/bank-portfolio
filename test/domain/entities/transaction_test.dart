import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';

import '../../helpers/builders.dart';

void main() {
  test('signedAmount is negative for outflow and positive for inflow', () {
    expect(
      buildTransaction(
        cents: 500,
        direction: TransactionDirection.outflow,
      ).signedAmount,
      const Money.cents(-500),
    );
    expect(buildTransaction(cents: 500).signedAmount, const Money.cents(500));
  });

  test('only completed counts toward balance', () {
    for (final s in TransactionStatus.values) {
      expect(
        buildTransaction(status: s).countsTowardBalance,
        s == TransactionStatus.completed,
      );
    }
  });

  test('transactions compare by value', () {
    expect(buildTransaction(), buildTransaction());
    expect(buildTransaction(), isNot(buildTransaction(id: 'tx_2')));
  });
}
