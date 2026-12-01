import 'package:drift/drift.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/tables.dart';

part 'quotes_dao.g.dart';

@DriftAccessor(tables: [Quotes])
class QuotesDao extends DatabaseAccessor<AppDatabase> with _$QuotesDaoMixin {
  new(super.attachedDatabase);

  Stream<List<QuoteRow>> watchAll() => select(quotes).watch();

  Future<List<QuoteRow>> byIds(List<String> ids) =>
      (select(quotes)..where((q) => q.coinId.isIn(ids))).get();

  Future<void> upsertAll(List<QuotesCompanion> rows) =>
      batch((b) => b.insertAllOnConflictUpdate(quotes, rows));
}
