import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';

class WatchTransaction {
  new(this._ledger);

  final LedgerRepository _ledger;

  Stream<Transaction?> call(String id) => _ledger.watchTransaction(id);
}
