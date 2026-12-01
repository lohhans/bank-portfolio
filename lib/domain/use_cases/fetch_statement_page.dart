import 'package:lastro/core/result.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/transaction_filter.dart';

/// Busca uma página do extrato resolvendo o período para UTC agora.
class FetchStatementPage {
  new({required this._ledger, required this._clock, required this._tz});

  final LedgerRepository _ledger;
  final Clock _clock;
  final TimeZoneConverter _tz;

  Future<Result<TransactionPage>> call(
    TransactionFilter filter, {
    TransactionCursor? after,
    int limit = 30,
  }) {
    final today = _tz.localDateOf(_clock.nowUtc());
    return _ledger.fetchTransactions(
      filter,
      range: filter.period.resolve(today: today, tz: _tz),
      after: after,
      limit: limit,
    );
  }
}
