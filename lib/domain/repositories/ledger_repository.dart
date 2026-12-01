import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/transaction_filter.dart';

/// Leitura do extrato a partir da fonte única de verdade (banco local).
abstract interface class LedgerRepository {
  Stream<Ledger> watchLedger();

  /// Página do extrato. Uma página nunca divide um dia local ao meio.
  Future<Result<TransactionPage>> fetchTransactions(
    TransactionFilter filter, {
    required DateRange range,
    TransactionCursor? after,
    int limit = 30,
  });

  Stream<Transaction?> watchTransaction(String id);
}
