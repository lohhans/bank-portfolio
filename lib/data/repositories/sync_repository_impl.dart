import 'package:drift/drift.dart';
import 'package:lastro/core/async/single_flight.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/logging/app_logger.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/mappers/account_mapper.dart';
import 'package:lastro/data/mappers/transaction_mapper.dart';
import 'package:lastro/data/network/failure_mapper.dart';
import 'package:lastro/data/remote/bank_api/bank_api_client.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/repositories/sync_repository.dart';
import 'package:rxdart/rxdart.dart';

/// Sincronização incremental do backend para o banco local.
///
/// - Chamadas concorrentes compartilham a mesma execução (single-flight).
/// - Cada página é gravada numa transação do banco.
/// - O marcador `updated_after` só avança depois de todas as páginas: uma
///   interrupção mantém o que foi gravado e a próxima rodada recomeça do
///   mesmo ponto, sem duplicar (upsert por id).
class SyncRepositoryImpl implements SyncRepository {
  new({
    required this._api,
    required this._db,
    required this._clock,
    required this._logger,
  });

  final BankApiClient _api;
  final AppDatabase _db;
  final Clock _clock;
  final AppLogger _logger;
  final _flight = SingleFlight<Result<SyncReport>>();
  final _status = BehaviorSubject<SyncStatus>();
  Future<void>? _loaded;

  Future<void> _ensureLoaded() => _loaded ??= () async {
    final row = await _db.syncStateDao.read();
    if (_status.hasValue) return;
    final last = row.lastSyncedAtMs;
    _status.add(
      SyncStatus(
        lastSyncedAtUtc: last == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(last, isUtc: true),
        lastFailure: failureFromCode(row.lastFailureCode),
      ),
    );
  }();

  SyncStatus get _current => _status.valueOrNull ?? const SyncStatus();

  @override
  Stream<SyncStatus> watchStatus() async* {
    await _ensureLoaded();
    yield* _status.stream;
  }

  @override
  Future<Result<SyncReport>> sync() => _flight.run(_run);

  Future<Result<SyncReport>> _run() async {
    await _ensureLoaded();
    _status.add(_current.copyWith(isSyncing: true));
    try {
      final account = await _api.fetchAccount();

      final state = await _db.syncStateDao.read();
      final afterMs = state.updatedAfterMs;
      final updatedAfter = afterMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(afterMs, isUtc: true);

      String? cursor;
      DateTime? firstServerTime;
      var upserted = 0;
      var discarded = 0;
      do {
        final page = await _api.fetchTransactions(
          updatedAfter: updatedAfter,
          cursor: cursor,
        );
        firstServerTime ??= page.serverTimeUtc;
        await _db.transaction(
          () => _db.transactionsDao.upsertAll(
            page.items.map(TransactionMapper.toCompanion).toList(),
          ),
        );
        upserted += page.items.length;
        discarded += page.discarded;
        cursor = page.nextCursor;
      } while (cursor != null);

      // A conta só é gravada no fim, junto com o marcador: antes disso a
      // interface não mostra um saldo calculado sobre um extrato incompleto.
      final now = _clock.nowUtc();
      final serverTime = firstServerTime;
      await _db.transaction(() async {
        await _db.transactionsDao.upsertAccount(
          AccountMapper.toCompanion(account),
        );
        await _db.syncStateDao.write(
          SyncStatesCompanion(
            updatedAfterMs: Value(serverTime.millisecondsSinceEpoch),
            lastSyncedAtMs: Value(now.millisecondsSinceEpoch),
            lastFailureCode: const Value(null),
          ),
        );
      });
      if (discarded > 0) {
        _logger.warning(
          'sync: $discarded itens descartados (formato inválido)',
        );
      }
      _status.add(SyncStatus(lastSyncedAtUtc: now));
      return Ok(SyncReport(upserted: upserted, discarded: discarded));
    } on Object catch (error) {
      final failure = FailureMapper.fromError(error);
      _logger.warning('sync: falhou (${codeOf(failure)})');
      await _db.syncStateDao.write(
        SyncStatesCompanion(lastFailureCode: Value(codeOf(failure))),
      );
      _status.add(_current.copyWith(isSyncing: false, lastFailure: failure));
      return Err(failure);
    }
  }

  static String codeOf(Failure failure) => switch (failure) {
    OfflineFailure() => 'offline',
    TimeoutFailure() => 'timeout',
    RateLimitedFailure() => 'rate_limited',
    ServerFailure(:final statusCode) => 'server:$statusCode',
    ParsingFailure() => 'parsing',
    StorageFailure() => 'storage',
    PinningFailure() => 'pinning',
    _ => 'unexpected',
  };

  static Failure? failureFromCode(String? code) {
    if (code == null) return null;
    if (code.startsWith('server:')) {
      return ServerFailure(int.tryParse(code.substring(7)) ?? 0);
    }
    return switch (code) {
      'offline' => const OfflineFailure(),
      'timeout' => const TimeoutFailure(),
      'rate_limited' => const RateLimitedFailure(),
      'parsing' => const ParsingFailure('última sincronização'),
      'storage' => const StorageFailure(),
      'pinning' => const PinningFailure(),
      _ => const UnexpectedFailure(),
    };
  }
}
