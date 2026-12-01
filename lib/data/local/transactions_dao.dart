import 'package:drift/drift.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/like_escape.dart';
import 'package:lastro/data/local/tables.dart';

part 'transactions_dao.g.dart';

/// Consulta do extrato com valores no formato de rede.
class TransactionQuery {
  const new({
    required this.fromMs,
    required this.toMsExclusive,
    this.directions = const {},
    this.statuses = const {},
    this.normalizedSearch = '',
    this.afterOccurredAtMs,
    this.afterId,
    this.minOccurredAtMs,
    this.limit,
  });

  final Set<String> directions;
  final Set<String> statuses;
  final int fromMs;
  final int toMsExclusive;
  final String normalizedSearch;
  final int? afterOccurredAtMs;
  final String? afterId;
  final int? minOccurredAtMs;
  final int? limit;
}

@DriftAccessor(tables: [Transactions, Accounts])
class TransactionsDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionsDaoMixin {
  new(super.attachedDatabase);

  void _ordered(SimpleSelectStatement<$TransactionsTable, TransactionRow> s) =>
      s.orderBy([
        (t) => OrderingTerm.desc(t.occurredAtMs),
        (t) => OrderingTerm.desc(t.id),
      ]);

  Stream<List<TransactionRow>> watchAll() {
    final s = select(transactions);
    _ordered(s);
    return s.watch();
  }

  Stream<TransactionRow?> watchById(String id) =>
      (select(transactions)..where((t) => t.id.equals(id))).watchSingleOrNull();

  Future<List<TransactionRow>> query(TransactionQuery q) {
    final s = select(transactions)
      ..where((t) {
        var e =
            t.occurredAtMs.isBiggerOrEqualValue(q.fromMs) &
            t.occurredAtMs.isSmallerThanValue(q.toMsExclusive);
        if (q.directions.isNotEmpty) e = e & t.direction.isIn(q.directions);
        if (q.statuses.isNotEmpty) e = e & t.status.isIn(q.statuses);
        if (q.normalizedSearch.isNotEmpty) {
          e =
              e &
              t.descriptionNormalized.like(
                '%${escapeLike(q.normalizedSearch)}%',
                escapeChar: r'\',
              );
        }
        final afterMs = q.afterOccurredAtMs;
        final afterId = q.afterId;
        if (afterMs != null && afterId != null) {
          e =
              e &
              (t.occurredAtMs.isSmallerThanValue(afterMs) |
                  (t.occurredAtMs.equals(afterMs) &
                      t.id.isSmallerThanValue(afterId)));
        }
        final minMs = q.minOccurredAtMs;
        if (minMs != null) e = e & t.occurredAtMs.isBiggerOrEqualValue(minMs);
        return e;
      });
    _ordered(s);
    final limit = q.limit;
    if (limit != null) s.limit(limit);
    return s.get();
  }

  Future<void> upsertAll(List<TransactionsCompanion> rows) =>
      batch((b) => b.insertAllOnConflictUpdate(transactions, rows));

  Stream<AccountRow?> watchAccount() =>
      (select(accounts)..limit(1)).watchSingleOrNull();

  Future<void> upsertAccount(AccountsCompanion row) =>
      into(accounts).insertOnConflictUpdate(row);
}
