import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/logging/app_logger.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/remote/bank_api/bank_api_client.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/data/remote/fake_backend/fake_bank_backend.dart';
import 'package:lastro/data/remote/fake_backend/ledger_seed.dart';
import 'package:lastro/data/repositories/sync_repository_impl.dart';
import 'package:lastro/domain/entities/sync_status.dart';

import '../../helpers/fixed_clock.dart';

/// Delegates to the fake backend, recording requests and optionally failing.
class _Gate implements HttpClientAdapter {
  new(this.inner);

  final HttpClientAdapter inner;
  final requests = <RequestOptions>[];
  bool Function(int transactionsCall)? failWhen;
  int _transactionsCalls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.uri.path.endsWith('/transactions')) {
      _transactionsCalls++;
      if (failWhen?.call(_transactionsCalls) ?? false) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      }
    }
    return await inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) {}
}

class _RecordingLogger implements AppLogger {
  final lines = <String>[];

  @override
  void debug(String message) => lines.add(message);

  @override
  void warning(String message, {Object? error}) => lines.add(message);

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) =>
      lines.add(message);
}

void main() {
  final anchor = DateTime.utc(2026, 11, 30, 15);
  late FixedClock clock;
  late ChaosController chaos;
  late LedgerSeed seed;
  late _Gate gate;
  late AppDatabase db;
  late _RecordingLogger logger;
  late SyncRepositoryImpl repo;

  setUp(() {
    clock = FixedClock(anchor);
    chaos = ChaosController();
    seed = LedgerSeed(seed: 42, anchorUtc: anchor);
    gate = _Gate(
      FakeBankBackend(
        seed: seed,
        clock: clock,
        chaos: chaos,
        sleep: (_) async {},
      ),
    );
    db = AppDatabase(NativeDatabase.memory());
    logger = _RecordingLogger();
    final dio = Dio(BaseOptions(baseUrl: AppConfig.bankApiBaseUrl))
      ..httpClientAdapter = gate;
    repo = SyncRepositoryImpl(
      api: BankApiClient(dio),
      db: db,
      clock: clock,
      logger: logger,
    );
  });

  tearDown(() => db.close());

  Future<List<String>> storedIds() async =>
      (await db.transactionsDao.watchAll().first).map((r) => r.id).toList();

  test('first sync downloads account and all pages', () async {
    final report = (await repo.sync()).valueOrNull!;
    final total = seed.transactionsUpTo(anchor).length;
    expect(report.upserted, total);
    expect(await storedIds(), hasLength(total));
    expect(
      (await db.transactionsDao.watchAccount().first)!.holderName,
      'Ana Souza',
    );
    final status = await repo.watchStatus().first;
    expect(status.lastSyncedAtUtc, anchor);
    expect(status.isSyncing, isFalse);
    expect(status.lastFailure, isNull);
  });

  test('status shows isSyncing while running', () async {
    final states = <SyncStatus>[];
    final sub = repo.watchStatus().listen(states.add);
    await pumpEventQueue();
    await repo.sync();
    await pumpEventQueue();
    await sub.cancel();
    expect(
      states.map((s) => s.isSyncing),
      containsAllInOrder([false, true, false]),
    );
  });

  test('concurrent syncs share one execution', () async {
    await Future.wait([repo.sync(), repo.sync(), repo.sync()]);
    expect(
      gate.requests.where((r) => r.uri.path.endsWith('/account')),
      hasLength(1),
    );
  });

  test('second sync is incremental', () async {
    await repo.sync();
    clock.advance(const Duration(days: 2));
    gate.requests.clear();
    final report = (await repo.sync()).valueOrNull!;
    final first = gate.requests.firstWhere(
      (r) => r.uri.path.endsWith('/transactions'),
    );
    expect(
      first.uri.queryParameters['updated_after'],
      anchor.toIso8601String(),
    );
    final now = clock.nowUtc();
    final changed = seed
        .transactionsUpTo(now)
        .where((t) => t.updatedAtAt(now).isAfter(anchor));
    expect(report.upserted, changed.length);
    expect(await storedIds(), hasLength(seed.transactionsUpTo(now).length));
  });

  test(
    'interrupted pagination keeps written pages and resumes without duplicates',
    () async {
      gate.failWhen = (n) => n >= 3;
      final result = await repo.sync();
      expect(result.failureOrNull, const OfflineFailure());
      expect(await storedIds(), hasLength(200));
      expect((await db.syncStateDao.read()).updatedAfterMs, isNull);
      expect(
        (await repo.watchStatus().first).lastFailure,
        const OfflineFailure(),
      );
      // Sem conta gravada, a interface não exibe um saldo parcial.
      expect(await db.transactionsDao.watchAccount().first, isNull);

      gate.failWhen = null;
      expect((await repo.sync()).isOk, isTrue);
      final ids = await storedIds();
      expect(ids, hasLength(seed.transactionsUpTo(anchor).length));
      expect(ids.toSet(), hasLength(ids.length));
      expect((await repo.watchStatus().first).lastFailure, isNull);
    },
  );

  test('discarded items are counted and logged without content', () async {
    chaos.config = ChaosConfig.none.copyWith(malformedEvery: 10);
    final report = (await repo.sync()).valueOrNull!;
    expect(report.discarded, greaterThan(0));
    expect(logger.lines.any((l) => l.contains('descartados')), isTrue);
    final descriptions = seed
        .transactionsUpTo(anchor)
        .map((t) => t.description)
        .toSet();
    expect(logger.lines.any((l) => descriptions.any(l.contains)), isFalse);
  });

  test(
    'rate limit surfaces RateLimitedFailure and persists the failure',
    () async {
      chaos.config = ChaosConfig.none.copyWith(force429: true);
      final result = await repo.sync();
      expect(
        result.failureOrNull,
        const RateLimitedFailure(retryAfter: Duration(seconds: 2)),
      );
      expect((await db.syncStateDao.read()).lastFailureCode, 'rate_limited');
    },
  );

  test('status survives a restart from the database', () async {
    await repo.sync();
    final dio = Dio(BaseOptions(baseUrl: AppConfig.bankApiBaseUrl))
      ..httpClientAdapter = gate;
    final restarted = SyncRepositoryImpl(
      api: BankApiClient(dio),
      db: db,
      clock: clock,
      logger: logger,
    );
    expect((await restarted.watchStatus().first).lastSyncedAtUtc, anchor);
  });
}
