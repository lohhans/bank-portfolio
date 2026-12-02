import 'package:drift/drift.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/tables.dart';

part 'price_history_dao.g.dart';

@DriftAccessor(tables: [PriceHistories])
class PriceHistoryDao extends DatabaseAccessor<AppDatabase>
    with _$PriceHistoryDaoMixin {
  new(super.attachedDatabase);

  SimpleSelectStatement<$PriceHistoriesTable, PriceHistoryRow> _byKey(
    String coinId,
    int days,
  ) =>
      select(priceHistories)
        ..where((h) => h.coinId.equals(coinId) & h.days.equals(days));

  Stream<PriceHistoryRow?> watch(String coinId, int days) =>
      _byKey(coinId, days).watchSingleOrNull();

  Future<PriceHistoryRow?> get(String coinId, int days) =>
      _byKey(coinId, days).getSingleOrNull();

  Future<void> upsert(PriceHistoriesCompanion row) =>
      into(priceHistories).insertOnConflictUpdate(row);
}
