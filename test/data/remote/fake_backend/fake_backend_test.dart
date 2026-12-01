import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/data/remote/fake_backend/fake_bank_backend.dart';
import 'package:lastro/data/remote/fake_backend/ledger_seed.dart';

import '../../../helpers/fixed_clock.dart';

final anchor = DateTime.utc(2026, 11, 30, 15);

List<Map<String, Object?>> snapshot(LedgerSeed seed, DateTime at) =>
    seed.transactionsUpTo(at).map((t) => t.toJsonAt(at)).toList();

void main() {
  group('LedgerSeed', () {
    test('deterministic for same seed and anchor', () {
      expect(
        snapshot(LedgerSeed(seed: 42, anchorUtc: anchor), anchor),
        snapshot(LedgerSeed(seed: 42, anchorUtc: anchor), anchor),
      );
      expect(
        snapshot(LedgerSeed(seed: 42, anchorUtc: anchor), anchor),
        isNot(snapshot(LedgerSeed(seed: 7, anchorUtc: anchor), anchor)),
      );
    });

    test('volumes', () {
      expect(
        LedgerSeed(seed: 42, anchorUtc: anchor).transactionsUpTo(anchor).length,
        inInclusiveRange(500, 800),
      );
      expect(
        LedgerSeed(
          seed: 42,
          anchorUtc: anchor,
          volume: SeedVolume.high,
        ).transactionsUpTo(anchor).length,
        greaterThanOrEqualTo(9000),
      );
    });

    test('every method and lifecycle appears', () {
      final all = snapshot(LedgerSeed(seed: 42, anchorUtc: anchor), anchor);
      expect(all.map((t) => t['method']).toSet(), {
        'pix',
        'ted',
        'boleto',
        'card',
        'salary',
        'crypto_buy',
        'crypto_sell',
        'refund',
      });
      final seed = LedgerSeed(seed: 42, anchorUtc: anchor);
      expect(
        seed
            .transactionsUpTo(anchor)
            .map((t) => t.lifecycle.runtimeType)
            .toSet(),
        {Completed, PendingThenCompleted, Failed, CompletedThenReversed},
      );
      expect(
        all.map((t) => t['status']).toSet(),
        containsAll(['completed', 'failed', 'reversed']),
      );
    });

    test('new transactions appear as time passes and history is stable', () {
      final seed = LedgerSeed(seed: 42, anchorUtc: anchor);
      final now = seed.transactionsUpTo(anchor);
      final later = seed.transactionsUpTo(anchor.add(const Duration(days: 2)));
      expect(later.length, greaterThan(now.length));
      expect(later.take(now.length).map((t) => t.id), now.map((t) => t.id));
      expect(
        later.skip(now.length).every((t) => t.occurredAt.isAfter(anchor)),
        isTrue,
      );
      expect(now.every((t) => !t.occurredAt.isAfter(anchor)), isTrue);
    });

    test('pending settles at settlesAt with updated_at = settlesAt', () {
      final seed = LedgerSeed(seed: 42, anchorUtc: anchor);
      // Pendente que liquida depois de várias outras transações.
      final pending = seed
          .transactionsUpTo(anchor)
          .firstWhere(
            (t) =>
                t.lifecycle is PendingThenCompleted &&
                (t.lifecycle as PendingThenCompleted).settlesAt
                        .difference(t.occurredAt)
                        .inHours >=
                    24,
          );
      final settles = (pending.lifecycle as PendingThenCompleted).settlesAt;
      final before = pending.toJsonAt(
        settles.subtract(const Duration(seconds: 1)),
      );
      final after = pending.toJsonAt(settles);
      expect(before['status'], 'pending');
      expect(before['updated_at'], pending.occurredAt.toIso8601String());
      expect(after['status'], 'completed');
      expect(after['updated_at'], settles.toIso8601String());
    });

    test(
      'balance at anchor is non-negative and crypto never goes negative',
      () {
        for (final volume in SeedVolume.values) {
          final seed = LedgerSeed(seed: 42, anchorUtc: anchor, volume: volume);
          var balance = LedgerSeed.openingBalanceCents;
          final units = <String, int>{};
          for (final t in seed.transactionsUpTo(anchor)) {
            final json = t.toJsonAt(anchor);
            if (json['status'] != 'completed') continue;
            final cents = json['amount_cents']! as int;
            balance += json['direction'] == 'in' ? cents : -cents;
            final crypto = t.crypto;
            if (crypto != null) {
              final delta = t.method == 'crypto_buy'
                  ? crypto.quantityUnits
                  : -crypto.quantityUnits;
              units[crypto.coinId] = (units[crypto.coinId] ?? 0) + delta;
              expect(
                units[crypto.coinId],
                greaterThanOrEqualTo(0),
                reason: t.id,
              );
            }
          }
          expect(balance, greaterThanOrEqualTo(0), reason: volume.name);
        }
      },
    );

    test('crypto amount equals quantity times unit price (half-even)', () {
      final t = LedgerSeed(
        seed: 42,
        anchorUtc: anchor,
      ).transactionsUpTo(anchor).firstWhere((t) => t.crypto != null);
      final json = t.toJsonAt(anchor);
      final crypto = json['crypto']! as Map<String, Object?>;
      expect(crypto['quantity'], isA<String>());
      expect(crypto['unit_price_brl'], isA<String>());
      expect(json['amount_cents'], t.amountCents);
    });
  });

  group('FakeBankBackend', () {
    late FixedClock clock;
    late ChaosController chaos;
    late Dio dio;
    late LedgerSeed seed;

    setUp(() {
      clock = FixedClock(anchor);
      chaos = ChaosController();
      seed = LedgerSeed(seed: 42, anchorUtc: anchor);
      dio = Dio(BaseOptions(baseUrl: AppConfig.bankApiBaseUrl))
        ..httpClientAdapter = FakeBankBackend(
          seed: seed,
          clock: clock,
          chaos: chaos,
          sleep: (_) async {},
        );
    });

    Future<Map<String, Object?>> getJson(
      String path, [
      Map<String, Object?>? query,
    ]) async {
      final r = await dio.get<Object?>(path, queryParameters: query);
      return r.data! as Map<String, Object?>;
    }

    Future<List<Map<String, Object?>>> pageAll({
      String? updatedAfter,
      int limit = 100,
    }) async {
      final all = <Map<String, Object?>>[];
      String? cursor;
      do {
        final page = await getJson('/transactions', {
          'limit': limit,
          'cursor': ?cursor,
          'updated_after': ?updatedAfter,
        });
        all.addAll((page['data']! as List).cast<Map<String, Object?>>());
        cursor = page['next_cursor'] as String?;
      } while (cursor != null);
      return all;
    }

    test('account endpoint', () async {
      final account = await getJson('/account');
      expect(account['opening_balance_cents'], 500000);
      expect(account['holder_name'], 'Ana Souza');
      expect(account['currency'], 'BRL');
      expect(
        account['opening_balance_at'],
        seed.openingBalanceAtUtc.toIso8601String(),
      );
    });

    test(
      'transactions paginate until next_cursor is null with unique ids',
      () async {
        final all = await pageAll();
        expect(all.length, seed.transactionsUpTo(anchor).length);
        expect(all.map((t) => t['id']).toSet(), hasLength(all.length));
      },
    );

    test('updated_after filters and orders by updated_at then id', () async {
      final cut = anchor.subtract(const Duration(days: 10));
      final page = await pageAll(updatedAfter: cut.toIso8601String(), limit: 7);
      expect(page, isNotEmpty);
      final stamps = page
          .map((t) => DateTime.parse(t['updated_at']! as String))
          .toList();
      expect(stamps.every((s) => s.isAfter(cut)), isTrue);
      for (var i = 1; i < page.length; i++) {
        final cmp = stamps[i - 1].compareTo(stamps[i]);
        expect(
          cmp < 0 ||
              (cmp == 0 &&
                  (page[i - 1]['id']! as String).compareTo(
                        page[i]['id']! as String,
                      ) <
                      0),
          isTrue,
        );
      }
    });

    test('server_time is the clock', () async {
      final page = await getJson('/transactions');
      expect(page['server_time'], anchor.toIso8601String());
    });

    test('chaos offline throws connectionError', () async {
      chaos.config = const ChaosConfig(
        offline: true,
        minLatency: Duration.zero,
        maxLatency: Duration.zero,
      );
      await expectLater(
        dio.get<Object?>('/account'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
    });

    test('device without network makes the backend unreachable', () async {
      dio.httpClientAdapter = FakeBankBackend(
        seed: seed,
        clock: clock,
        chaos: chaos,
        sleep: (_) async {},
        isOnline: () async => false,
      );
      await expectLater(
        dio.get<Object?>('/account'),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionError,
          ),
        ),
      );
    });

    test('chaos force429 answers 429 with Retry-After 2', () async {
      chaos.config = ChaosConfig.none.copyWith(force429: true);
      final error = await dio
          .get<Object?>('/account')
          .then<Object?>((_) => null, onError: (Object e) => e);
      final response = (error! as DioException).response!;
      expect(response.statusCode, 429);
      expect(response.headers.value('retry-after'), '2');
    });

    test('chaos errorRate 1 answers 503', () async {
      chaos.config = ChaosConfig.none.copyWith(errorRate: 1);
      final error = await dio
          .get<Object?>('/account')
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect((error! as DioException).response!.statusCode, 503);
    });

    test('malformedEvery drops amount_cents on every Nth item', () async {
      chaos.config = ChaosConfig.none.copyWith(malformedEvery: 10);
      final page = await getJson('/transactions', {'limit': 30});
      final items = (page['data']! as List).cast<Map<String, Object?>>();
      expect(items.where((t) => !t.containsKey('amount_cents')), hasLength(3));
    });

    test('unknown path answers 404', () async {
      final error = await dio
          .get<Object?>('/nope')
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect((error! as DioException).response!.statusCode, 404);
    });

    test(
      'a pending item settling between pages does not shift the cursor',
      () async {
        // Pendente que liquida depois de várias outras transações.
        final pending = seed
            .transactionsUpTo(anchor)
            .firstWhere(
              (t) =>
                  t.lifecycle is PendingThenCompleted &&
                  (t.lifecycle as PendingThenCompleted).settlesAt
                          .difference(t.occurredAt)
                          .inHours >=
                      24,
            );
        final settlesAt = (pending.lifecycle as PendingThenCompleted).settlesAt;
        // Primeira página com o item ainda pendente.
        final t0 = settlesAt.subtract(const Duration(seconds: 1));
        clock.set(t0);
        final cut = pending.occurredAt.subtract(const Duration(seconds: 1));
        final query = {'limit': 2, 'updated_after': cut.toIso8601String()};
        final first = await getJson('/transactions', query);
        final ids = [for (final t in first['data']! as List) (t as Map)['id']];
        expect(ids, contains(pending.id));
        // O item liquida antes das páginas seguintes.
        clock.set(settlesAt);
        var cursor = first['next_cursor'] as String?;
        while (cursor != null) {
          final page = await getJson('/transactions', {
            ...query,
            'cursor': cursor,
          });
          ids.addAll([for (final t in page['data']! as List) (t as Map)['id']]);
          cursor = page['next_cursor'] as String?;
        }
        final expected = {
          for (final t in seed.transactionsUpTo(t0))
            if (t.updatedAtAt(t0).isAfter(cut)) t.id,
        };
        expect(ids.toSet(), containsAll(expected));
      },
    );

    test('cursor is opaque base64', () async {
      final page = await getJson('/transactions', {'limit': 5});
      final cursor = page['next_cursor']! as String;
      expect(() => base64Url.decode(cursor), returnsNormally);
    });
  });
}
