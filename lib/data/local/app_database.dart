import 'package:drift/drift.dart';
import 'package:lastro/data/local/price_history_dao.dart';
import 'package:lastro/data/local/quotes_dao.dart';
import 'package:lastro/data/local/sync_state_dao.dart';
import 'package:lastro/data/local/tables.dart';
import 'package:lastro/data/local/transactions_dao.dart';

part 'app_database.g.dart';

/// Banco local: fonte única de verdade do app.
@DriftDatabase(
  tables: [Accounts, Transactions, SyncStates, Quotes, PriceHistories],
  daos: [TransactionsDao, SyncStateDao, QuotesDao, PriceHistoryDao],
)
class AppDatabase extends _$AppDatabase {
  new(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // 2: cotação passa a vir de /coins/markets (dados de mercado) e o
      // histórico de preço ganha tabela própria.
      if (from < 2) {
        for (final column in [
          quotes.symbol,
          quotes.name,
          quotes.high24h,
          quotes.low24h,
          quotes.marketCap,
          quotes.volume24h,
          quotes.sparkline,
        ]) {
          await m.addColumn(quotes, column);
        }
        await m.createTable(priceHistories);
      }
    },
  );
}
