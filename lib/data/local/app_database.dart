import 'package:drift/drift.dart';
import 'package:lastro/data/local/quotes_dao.dart';
import 'package:lastro/data/local/sync_state_dao.dart';
import 'package:lastro/data/local/tables.dart';
import 'package:lastro/data/local/transactions_dao.dart';

part 'app_database.g.dart';

/// Banco local: fonte única de verdade do app.
@DriftDatabase(
  tables: [Accounts, Transactions, SyncStates, Quotes],
  daos: [TransactionsDao, SyncStateDao, QuotesDao],
)
class AppDatabase extends _$AppDatabase {
  new(super.e);

  @override
  int get schemaVersion => 1;
}
