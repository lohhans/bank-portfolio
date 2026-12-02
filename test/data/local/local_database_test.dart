import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/database_key_store.dart';
import 'package:lastro/data/local/database_opener.dart';
import 'package:lastro/data/local/like_escape.dart';
import 'package:lastro/data/local/transactions_dao.dart';
import 'package:mocktail/mocktail.dart';

class _MockStorage extends Mock implements FlutterSecureStorage;

TransactionsCompanion row({
  required String id,
  int occurredAtMs = 1000,
  String direction = 'in',
  String status = 'completed',
  String normalized = 'pix',
  int cents = 100,
}) => TransactionsCompanion.insert(
  id: id,
  description: normalized,
  descriptionNormalized: normalized,
  amountCents: cents,
  direction: direction,
  status: status,
  method: 'pix',
  occurredAtMs: occurredAtMs,
  updatedAtMs: occurredAtMs,
);

TransactionQuery q({
  Set<String> directions = const {},
  Set<String> statuses = const {},
  String search = '',
  int fromMs = 0,
  int toMsExclusive = 1 << 40,
  int? afterOccurredAtMs,
  String? afterId,
  int? limit,
}) => TransactionQuery(
  directions: directions,
  statuses: statuses,
  fromMs: fromMs,
  toMsExclusive: toMsExclusive,
  normalizedSearch: search,
  afterOccurredAtMs: afterOccurredAtMs,
  afterId: afterId,
  limit: limit,
);

void main() {
  late AppDatabase db;
  late TransactionsDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = db.transactionsDao;
  });

  tearDown(() => db.close());

  test(
    'upsert replaces by id and watchAll orders by occurred desc, id desc',
    () async {
      await dao.upsertAll([
        row(id: 'a', occurredAtMs: 10),
        row(id: 'c', occurredAtMs: 20),
        row(id: 'b', occurredAtMs: 20),
      ]);
      await dao.upsertAll([row(id: 'a', occurredAtMs: 10, status: 'failed')]);
      final all = await dao.watchAll().first;
      expect(all.map((r) => r.id), ['c', 'b', 'a']);
      expect(all.last.status, 'failed');
    },
  );

  test('query filters directions, statuses and half-open range', () async {
    await dao.upsertAll([
      row(id: 'a', occurredAtMs: 10),
      row(id: 'b', occurredAtMs: 20, direction: 'out', status: 'pending'),
      row(id: 'c', occurredAtMs: 30, direction: 'out'),
    ]);
    expect((await dao.query(q(directions: {'out'}))).map((r) => r.id), [
      'c',
      'b',
    ]);
    expect((await dao.query(q(statuses: {'pending'}))).map((r) => r.id), ['b']);
    expect(
      (await dao.query(q(fromMs: 20, toMsExclusive: 30))).map((r) => r.id),
      ['b'],
    );
  });

  test('search escapes % and _', () async {
    await dao.upsertAll([
      row(id: 'a', normalized: 'taxa 100%'),
      row(id: 'b', normalized: '100 reais'),
      row(id: 'c', normalized: 'a_b'),
      row(id: 'd', normalized: 'axb'),
    ]);
    expect((await dao.query(q(search: '100%'))).map((r) => r.id), ['a']);
    expect((await dao.query(q(search: 'a_b'))).map((r) => r.id), ['c']);
    expect(escapeLike(r'a\b%_'), r'a\\b\%\_');
  });

  test('keyset after (occurred, id) with limit', () async {
    await dao.upsertAll([
      for (var i = 0; i < 9; i++) row(id: 'x$i', occurredAtMs: 100 + (i ~/ 3)),
    ]);
    final first = await dao.query(q(limit: 4));
    final last = first.last;
    final second = await dao.query(
      q(afterOccurredAtMs: last.occurredAtMs, afterId: last.id),
    );
    expect([...first, ...second].map((r) => r.id).toSet(), hasLength(9));
    expect(first.length + second.length, 9);
  });

  test('watchById emits null then the row', () async {
    expect(await dao.watchById('z').first, isNull);
    await dao.upsertAll([row(id: 'z')]);
    expect((await dao.watchById('z').first)!.id, 'z');
  });

  test('account and sync state round-trip', () async {
    expect(await dao.watchAccount().first, isNull);
    await dao.upsertAccount(
      AccountsCompanion.insert(
        id: 'acc_ana',
        holderName: 'Ana Souza',
        openingBalanceCents: 500000,
        openingBalanceAtMs: 1,
      ),
    );
    expect((await dao.watchAccount().first)!.holderName, 'Ana Souza');

    final sync = db.syncStateDao;
    expect((await sync.read()).updatedAfterMs, isNull);
    await sync.write(const SyncStatesCompanion(updatedAfterMs: Value(5)));
    await sync.write(
      const SyncStatesCompanion(lastFailureCode: Value('offline')),
    );
    final state = await sync.read();
    expect((state.updatedAfterMs, state.lastFailureCode), (5, 'offline'));
  });

  test('quotes round-trip', () async {
    await db.quotesDao.upsertAll([
      QuotesCompanion.insert(
        coinId: 'bitcoin',
        priceBrl: '354610.12',
        quotedAtMs: 1,
      ),
    ]);
    expect(
      (await db.quotesDao.byIds(['bitcoin', 'x'])).single.priceBrl,
      '354610.12',
    );
    expect(await db.quotesDao.watchAll().first, hasLength(1));
  });

  test(
    'upgrading a v1 database keeps quotes and adds market columns',
    () async {
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw
              ..execute(
                'CREATE TABLE quotes (coin_id TEXT NOT NULL PRIMARY KEY, '
                'price_brl TEXT NOT NULL, change24h TEXT NULL, '
                'quoted_at_ms INTEGER NOT NULL)',
              )
              ..execute(
                "INSERT INTO quotes VALUES ('bitcoin', '354610', '-1.5', 1000)",
              )
              ..execute('PRAGMA user_version = 1');
          },
        ),
      );
      addTearDown(db.close);
      final rows = await db.quotesDao.byIds(['bitcoin']);
      expect(rows.single.priceBrl, '354610');
      expect(rows.single.symbol, isNull);
      expect(rows.single.sparkline, isNull);
      expect(await db.priceHistoryDao.get('bitcoin', 30), isNull);
      expect(db.schemaVersion, 2);
    },
  );

  test('upgrade resumes a migration interrupted after some columns', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw
            ..execute(
              'CREATE TABLE quotes (coin_id TEXT NOT NULL PRIMARY KEY, '
              'price_brl TEXT NOT NULL, change24h TEXT NULL, '
              'quoted_at_ms INTEGER NOT NULL, symbol TEXT NULL, '
              'name TEXT NULL)',
            )
            ..execute(
              'INSERT INTO quotes (coin_id, price_brl, quoted_at_ms) '
              "VALUES ('bitcoin', '1', 1)",
            )
            ..execute('PRAGMA user_version = 1');
        },
      ),
    );
    addTearDown(db.close);
    final rows = await db.quotesDao.byIds(['bitcoin']);
    expect(rows.single.marketCap, isNull);
    expect(await db.priceHistoryDao.get('bitcoin', 7), isNull);
  });

  test('price history upsert and watch by coin and days', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final watched = db.priceHistoryDao.watch('bitcoin', 7);
    expect(await watched.first, isNull);
    await db.priceHistoryDao.upsert(
      PriceHistoriesCompanion.insert(
        coinId: 'bitcoin',
        days: 7,
        points: '[[1,"2"]]',
        fetchedAtMs: 5,
      ),
    );
    await db.priceHistoryDao.upsert(
      PriceHistoriesCompanion.insert(
        coinId: 'bitcoin',
        days: 7,
        points: '[[1,"3"]]',
        fetchedAtMs: 6,
      ),
    );
    final row = await db.priceHistoryDao.get('bitcoin', 7);
    expect(row!.points, '[[1,"3"]]');
    expect(await db.priceHistoryDao.get('bitcoin', 30), isNull);
  });

  group('DatabaseKeyStore', () {
    test('creates 64 hex chars once and reuses', () async {
      final storage = _MockStorage();
      String? stored;
      when(() => storage.read(key: DatabaseKeyStore.storageKey))
          .thenAnswer((_) async => stored);
      when(
        () => storage.write(
          key: DatabaseKeyStore.storageKey,
          value: any(named: 'value'),
        ),
      ).thenAnswer((i) async => stored = i.namedArguments[#value] as String);
      final store = DatabaseKeyStore(storage);
      final first = await store.readOrCreateHexKey();
      final second = await store.readOrCreateHexKey();
      expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(second, first);
      verify(
        () => storage.write(
          key: DatabaseKeyStore.storageKey,
          value: any(named: 'value'),
        ),
      ).called(1);
    });
  });

  test(
    'encrypted file is unreadable as plain SQLite and reopens with the key',
    () async {
      final dir = await Directory.systemTemp.createTemp('lastro_db');
      final file = File('${dir.path}/enc.sqlite');
      const key =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      var enc = AppDatabase(encryptedExecutor(file, key));
      await enc.transactionsDao.upsertAll([row(id: 'secret')]);
      await enc.close();
      final header = String.fromCharCodes(file.readAsBytesSync().take(16));
      expect(header, isNot('SQLite format 3\u0000'));
      enc = AppDatabase(encryptedExecutor(file, key));
      expect((await enc.transactionsDao.watchAll().first).single.id, 'secret');
      await enc.close();
      await dir.delete(recursive: true);
    },
  );

  test('rejects a non-hex key', () {
    expect(
      () => encryptedExecutor(File('x'), "abc'; DROP"),
      throwsArgumentError,
    );
  });

  test('unreadable database is wiped and recreated with a new key', () async {
    final dir = await Directory.systemTemp.createTemp('lastro_recover');
    final file = File('${dir.path}/db.sqlite');
    const oldKey =
        '1111111111111111111111111111111111111111111111111111111111111111';
    final old = AppDatabase(encryptedExecutor(file, oldKey));
    await old.transactionsDao.upsertAll([row(id: 'old')]);
    await old.close();

    // O Keystore não acompanhou o arquivo (ex.: troca de aparelho).
    final storage = _MockStorage();
    String? stored =
        '2222222222222222222222222222222222222222222222222222222222222222';
    when(() => storage.read(key: DatabaseKeyStore.storageKey))
        .thenAnswer((_) async => stored);
    when(
      () => storage.write(
        key: DatabaseKeyStore.storageKey,
        value: any(named: 'value'),
      ),
    ).thenAnswer((i) async => stored = i.namedArguments[#value] as String);
    when(() => storage.delete(key: DatabaseKeyStore.storageKey))
        .thenAnswer((_) async => stored = null);

    final db = await openWithRecovery(file, DatabaseKeyStore(storage));
    expect(await db.transactionsDao.watchAll().first, isEmpty);
    await db.transactionsDao.upsertAll([row(id: 'new')]);
    expect((await db.transactionsDao.watchAll().first).single.id, 'new');
    verify(() => storage.delete(key: DatabaseKeyStore.storageKey)).called(1);
    await db.close();
    await dir.delete(recursive: true);
  });
}
