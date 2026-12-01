import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/core/text/normalize.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/transactions_dao.dart';
import 'package:lastro/data/mappers/account_mapper.dart';
import 'package:lastro/data/mappers/transaction_mapper.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:rxdart/rxdart.dart';

/// Extrato lido do banco local (fonte única de verdade).
class LedgerRepositoryImpl implements LedgerRepository {
  new({required AppDatabase db, required this._tz}) : _dao = db.transactionsDao;

  final TransactionsDao _dao;
  final TimeZoneConverter _tz;

  @override
  Stream<Ledger> watchLedger() => Rx.combineLatest2(
    _dao.watchAccount(),
    _dao.watchAll(),
    (account, rows) => Ledger(
      account: account == null ? null : AccountMapper.toEntity(account),
      transactions: rows.map(TransactionMapper.toEntity).toList(),
    ),
  );

  @override
  Stream<Transaction?> watchTransaction(String id) => _dao
      .watchById(id)
      .map((row) => row == null ? null : TransactionMapper.toEntity(row));

  @override
  Future<Result<TransactionPage>> fetchTransactions(
    TransactionFilter filter, {
    required DateRange range,
    TransactionCursor? after,
    int limit = 30,
  }) async {
    try {
      TransactionQuery query({
        TransactionCursor? from,
        int? minMs,
        int? take,
      }) => TransactionQuery(
        directions: filter.directions
            .map(TransactionMapper.directionToWire)
            .toSet(),
        statuses: filter.statuses.map(TransactionMapper.statusToWire).toSet(),
        fromMs: range.startUtc.millisecondsSinceEpoch,
        toMsExclusive: range.endUtc.millisecondsSinceEpoch,
        normalizedSearch: normalizeForSearch(filter.query),
        afterOccurredAtMs: from?.occurredAtUtc.millisecondsSinceEpoch,
        afterId: from?.id,
        minOccurredAtMs: minMs,
        limit: take,
      );

      final rows = await _dao.query(query(from: after, take: limit + 1));
      if (rows.length <= limit) {
        return Ok(
          TransactionPage(items: rows.map(TransactionMapper.toEntity).toList()),
        );
      }

      // Completa o dia local da última linha para nunca dividir um dia.
      final page = rows.take(limit).toList();
      final last = TransactionMapper.toEntity(page.last);
      final dayStart = _tz.startOfLocalDayUtc(_tz.localDateOf(last.occurredAt));
      page.addAll(
        await _dao.query(
          query(from: _cursorOf(last), minMs: dayStart.millisecondsSinceEpoch),
        ),
      );
      final items = page.map(TransactionMapper.toEntity).toList();
      final end = _cursorOf(items.last);
      final hasMore = (await _dao.query(query(from: end, take: 1))).isNotEmpty;
      return Ok(TransactionPage(items: items, next: hasMore ? end : null));
    } on Object {
      return const Err(StorageFailure());
    }
  }

  static TransactionCursor _cursorOf(Transaction t) =>
      TransactionCursor(occurredAtUtc: t.occurredAt, id: t.id);
}
