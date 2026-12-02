import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/network/parsing_exception.dart';
import 'package:lastro/data/remote/coingecko/coingecko_client.dart';
import 'package:lastro/data/remote/coingecko/fake_coingecko_adapter.dart';
import 'package:lastro/data/remote/coingecko/price_history_dto.dart';
import 'package:lastro/data/repositories/price_history_repository_impl.dart';
import 'package:lastro/domain/crypto_range.dart';

import '../../../helpers/fixed_clock.dart';
import '../../../helpers/scripted_adapter.dart';

Map<String, Object?> chart(List<List<num>> prices) => {
  'prices': prices,
  'market_caps': <Object>[],
  'total_volumes': <Object>[],
};

/// Responde só quando liberado; respeita o cancelamento.
class _HeldAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final _pending = <Completer<ResponseBody>>[];
  final cancelled = <int>[];

  void release(int index, Object body) => _pending[index].complete(
    ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    ),
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    final index = _pending.length;
    final c = Completer<ResponseBody>();
    _pending.add(c);
    unawaited(cancelFuture?.then((_) => cancelled.add(index)));
    return c.future;
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  CoinGeckoClient clientWith(HttpClientAdapter adapter) => CoinGeckoClient(
    Dio(BaseOptions(baseUrl: AppConfig.coinGeckoBaseUrl))
      ..httpClientAdapter = adapter,
  );

  group('PriceHistoryDto', () {
    test('drops invalid points and sorts by time', () {
      final points = PriceHistoryDto.parse({
        'prices': [
          [3000, 30.5],
          [1000, 10],
          [2000, null],
          ['x', 5],
          [4000, -1],
          [5000],
          'bad',
          [2500, 25],
        ],
      });
      expect(points.map((p) => p.atUtc.millisecondsSinceEpoch), [
        1000,
        2500,
        3000,
      ]);
      expect(points.first.atUtc.isUtc, isTrue);
      expect(points.last.priceBrl, Decimal.parse('30.5'));
    });

    test('no valid point throws ParsingException', () {
      for (final body in <Object?>[
        null,
        <String, Object?>{},
        chart([]),
        {
          'prices': [
            [1, null],
          ],
        },
      ]) {
        expect(
          () => PriceHistoryDto.parse(body),
          throwsA(isA<ParsingException>()),
          reason: '$body',
        );
      }
    });
  });

  group('CoinGeckoClient.fetchMarketChart', () {
    test('sends coin, currency and days', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(
          200,
          body: chart([
            [1000, 1],
          ]),
        );
      final points = await clientWith(adapter).fetchMarketChart('bitcoin', 30);
      expect(points, hasLength(1));
      final uri = adapter.requests.single.uri;
      expect(uri.path, '/api/v3/coins/bitcoin/market_chart');
      expect(uri.queryParameters, {'vs_currency': 'brl', 'days': '30'});
    });

    test('rejects coin id with slash without calling the network', () async {
      final adapter = ScriptedAdapter();
      await expectLater(
        clientWith(adapter).fetchMarketChart('../coins', 7),
        throwsA(isA<ParsingException>()),
      );
      expect(adapter.requests, isEmpty);
    });

    test('fake adapter serves deterministic hourly points', () async {
      final client = clientWith(const FakeCoinGeckoAdapter());
      expect(await client.fetchMarketChart('bitcoin', 1), hasLength(288));
      expect(await client.fetchMarketChart('bitcoin', 7), hasLength(168));
      expect(
        await client.fetchMarketChart('bitcoin', 7),
        await client.fetchMarketChart('bitcoin', 7),
      );
    });
  });

  group('PriceHistoryRepositoryImpl', () {
    late AppDatabase db;
    late FixedClock clock;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
    });
    tearDown(() => db.close());

    PriceHistoryRepositoryImpl repoWith(HttpClientAdapter adapter) =>
        PriceHistoryRepositoryImpl(
          client: clientWith(adapter),
          db: db,
          clock: clock,
        );

    test('fresh cache skips the network; force and expiry refetch', () async {
      final adapter = ScriptedAdapter();
      for (var i = 0; i < 3; i++) {
        adapter.enqueue(
          200,
          body: chart([
            [1000, 1 + i],
          ]),
        );
      }
      final repo = repoWith(adapter);
      await repo.refresh('bitcoin', CryptoRange.day);
      clock.advance(const Duration(minutes: 4));
      await repo.refresh('bitcoin', CryptoRange.day);
      expect(adapter.requests, hasLength(1));
      await repo.refresh('bitcoin', CryptoRange.day, force: true);
      expect(adapter.requests, hasLength(2));
      clock.advance(const Duration(minutes: 6));
      await repo.refresh('bitcoin', CryptoRange.day);
      expect(adapter.requests, hasLength(3));
      final h = await repo.watch('bitcoin', CryptoRange.day).first;
      expect(h!.points.single.priceBrl, Decimal.parse('3'));
      expect(h.fetchedAtUtc, clock.nowUtc());
      expect(h.range, CryptoRange.day);
    });

    test('ranges are cached separately', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(
          200,
          body: chart([
            [1, 1],
          ]),
        )
        ..enqueue(
          200,
          body: chart([
            [1, 2],
          ]),
        );
      final repo = repoWith(adapter);
      await repo.refresh('bitcoin', CryptoRange.week);
      await repo.refresh('bitcoin', CryptoRange.month);
      expect(adapter.requests, hasLength(2));
      expect(await repo.watch('bitcoin', CryptoRange.year).first, isNull);
    });

    test('same key in flight shares one request', () async {
      final adapter = _HeldAdapter();
      final repo = repoWith(adapter);
      final a = repo.refresh('bitcoin', CryptoRange.week);
      final b = repo.refresh('bitcoin', CryptoRange.week);
      await pumpEventQueue();
      adapter.release(
        0,
        chart([
          [1, 1],
        ]),
      );
      expect([(await a).isOk, (await b).isOk], [true, true]);
      expect(adapter.requests, hasLength(1));
    });

    test('switching range cancels the previous call and its late answer is '
        'not stored', () async {
      final adapter = _HeldAdapter();
      final repo = repoWith(adapter);
      final first = repo.refresh('bitcoin', CryptoRange.day);
      await pumpEventQueue();
      final second = repo.refresh('bitcoin', CryptoRange.year);
      await pumpEventQueue();
      expect(adapter.cancelled, [0]);
      adapter
        ..release(
          1,
          chart([
            [1, 365],
          ]),
        )
        // The superseded request answers anyway, after the newer one.
        ..release(
          0,
          chart([
            [1, 1],
          ]),
        );
      expect((await second).isOk, isTrue);
      expect((await first).isOk, isTrue);
      await pumpEventQueue();
      expect(await repo.watch('bitcoin', CryptoRange.day).first, isNull);
      final year = await repo.watch('bitcoin', CryptoRange.year).first;
      expect(year!.points.single.priceBrl, Decimal.parse('365'));
    });

    test(
      'quick back-and-forth keeps only the newest range in flight',
      () async {
        final adapter = _HeldAdapter();
        final repo = repoWith(adapter);
        final week = repo.refresh('bitcoin', CryptoRange.week);
        await pumpEventQueue();
        // Month and week again, before either freshness check finishes.
        final month = repo.refresh('bitcoin', CryptoRange.month);
        final weekAgain = repo.refresh('bitcoin', CryptoRange.week);
        await pumpEventQueue();
        expect(adapter.cancelled, isEmpty);
        final last = adapter.requests.last.uri.queryParameters['days'];
        expect(last, '7');
        adapter.release(
          adapter.requests.length - 1,
          chart([
            [1, 7],
          ]),
        );
        expect((await weekAgain).isOk, isTrue);
        expect((await month).isOk, isTrue);
        await pumpEventQueue();
        final h = await repo.watch('bitcoin', CryptoRange.week).first;
        expect(h!.points.single.priceBrl, Decimal.parse('7'));
        if (adapter.requests.length == 1) expect((await week).isOk, isTrue);
      },
    );

    test('failure keeps the cached history', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(
          200,
          body: chart([
            [1, 7],
          ]),
        )
        ..enqueueError(DioExceptionType.connectionError);
      final repo = repoWith(adapter);
      await repo.refresh('bitcoin', CryptoRange.week);
      final result = await repo.refresh(
        'bitcoin',
        CryptoRange.week,
        force: true,
      );
      expect(result.failureOrNull, const OfflineFailure());
      final h = await repo.watch('bitcoin', CryptoRange.week).first;
      expect(h!.points.single.priceBrl, Decimal.parse('7'));
    });

    test('empty chart is a parsing failure', () async {
      final adapter = ScriptedAdapter()..enqueue(200, body: chart([]));
      final result = await repoWith(adapter)
          .refresh('bitcoin', CryptoRange.week);
      expect(result.failureOrNull, isA<ParsingFailure>());
    });
  });
}
