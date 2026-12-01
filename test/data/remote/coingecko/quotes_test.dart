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
import 'package:lastro/data/remote/coingecko/coingecko_client.dart';
import 'package:lastro/data/remote/coingecko/fake_coingecko_adapter.dart';
import 'package:lastro/data/remote/coingecko/quote_dto.dart';
import 'package:lastro/data/repositories/quote_repository_impl.dart';

import '../../../helpers/fixed_clock.dart';
import '../../../helpers/scripted_adapter.dart';

/// Responds only when released; honours cancellation.
class _HeldAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final _pending = <Completer<ResponseBody>>[];
  final cancelled = <int>[];

  void release(int index, Map<String, Object?> body) =>
      _pending[index].complete(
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
    unawaited(
      cancelFuture?.then((_) {
        cancelled.add(index);
        if (!c.isCompleted) {
          c.completeError(
            DioException.requestCancelled(requestOptions: options, reason: 'x'),
          );
        }
      }),
    );
    return c.future;
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> price(num brl) => {
  'brl': brl,
  'brl_24h_change': -1.5,
  'last_updated_at': 1764523920,
};

void main() {
  group('QuoteDto', () {
    test('price parsed through its textual form', () {
      expect(
        QuoteDto.tryParse('bitcoin', price(354610.12))!.priceBrl,
        Decimal.parse('354610.12'),
      );
      expect(
        QuoteDto.tryParse('shib', price(1e-7))!.priceBrl,
        Decimal.parse('0.0000001'),
      );
      expect(
        QuoteDto.tryParse('bitcoin', price(354610.12))!.change24hPercent,
        Decimal.parse('-1.5'),
      );
    });

    test('invalid prices are dropped', () {
      for (final v in <Object?>[null, -1, 0, '10', true]) {
        expect(
          QuoteDto.tryParse('x', {'brl': v, 'last_updated_at': 1}),
          isNull,
          reason: '$v',
        );
      }
      expect(QuoteDto.tryParse('x', null), isNull);
    });
  });

  group('CoinGeckoClient', () {
    test('sends ids and BRL params; missing coins are absent', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(
          200,
          body: {
            'bitcoin': price(354610),
            'ethereum': {'brl': null},
          },
        );
      final client = CoinGeckoClient(
        Dio(BaseOptions(baseUrl: AppConfig.coinGeckoBaseUrl))
          ..httpClientAdapter = adapter,
      );
      final quotes = await client.fetchSimplePrices([
        'bitcoin',
        'ethereum',
        'solana',
      ]);
      expect(quotes.map((q) => q.coinId), ['bitcoin']);
      final uri = adapter.requests.single.uri;
      expect(uri.path, '/api/v3/simple/price');
      expect(uri.queryParameters, {
        'ids': 'bitcoin,ethereum,solana',
        'vs_currencies': 'brl',
        'include_24hr_change': 'true',
        'include_last_updated_at': 'true',
      });
    });

    test('fake adapter serves fixed prices', () async {
      final client = CoinGeckoClient(
        Dio(BaseOptions(baseUrl: AppConfig.coinGeckoBaseUrl))
          ..httpClientAdapter = const FakeCoinGeckoAdapter(),
      );
      final quotes = await client.fetchSimplePrices(['solana', 'bitcoin']);
      expect(
        {for (final q in quotes) q.coinId: q.priceBrl},
        {'solana': Decimal.parse('980.25'), 'bitcoin': Decimal.parse('354610')},
      );
    });
  });

  group('QuoteRepositoryImpl', () {
    late AppDatabase db;
    late FixedClock clock;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
    });

    tearDown(() => db.close());

    QuoteRepositoryImpl repoWith(HttpClientAdapter adapter) =>
        QuoteRepositoryImpl(
          client: CoinGeckoClient(
            Dio(BaseOptions(baseUrl: AppConfig.coinGeckoBaseUrl))
              ..httpClientAdapter = adapter,
          ),
          db: db,
          clock: clock,
        );

    test(
      'fresh cache skips the network; force bypasses; stale refetches',
      () async {
        final adapter = ScriptedAdapter();
        for (var i = 0; i < 3; i++) {
          adapter.enqueue(200, body: {'bitcoin': price(354610)});
        }
        final repo = repoWith(adapter);
        await repo.refresh(['bitcoin']);
        clock.advance(const Duration(seconds: 30));
        await repo.refresh(['bitcoin']);
        expect(adapter.requests, hasLength(1));
        await repo.refresh(['bitcoin'], force: true);
        expect(adapter.requests, hasLength(2));
        clock.advance(const Duration(seconds: 61));
        await repo.refresh(['bitcoin']);
        expect(adapter.requests, hasLength(3));
        final quotes = await repo.watchQuotes().first;
        expect(quotes['bitcoin']!.priceBrl, Decimal.parse('354610'));
        expect(quotes['bitcoin']!.quotedAtUtc, clock.nowUtc());
      },
    );

    test('same ids in flight share one request', () async {
      final adapter = _HeldAdapter();
      final repo = repoWith(adapter);
      final a = repo.refresh(['bitcoin']);
      final b = repo.refresh(['bitcoin']);
      await pumpEventQueue();
      adapter.release(0, {'bitcoin': price(1)});
      expect([(await a).isOk, (await b).isOk], [true, true]);
      expect(adapter.requests, hasLength(1));
    });

    test('different ids cancel the superseded request', () async {
      final adapter = _HeldAdapter();
      final repo = repoWith(adapter);
      final first = repo.refresh(['bitcoin']);
      await pumpEventQueue();
      final second = repo.refresh(['bitcoin', 'ethereum']);
      await pumpEventQueue();
      expect(adapter.cancelled, [0]);
      adapter.release(1, {'bitcoin': price(2), 'ethereum': price(3)});
      expect((await first).isOk, isTrue);
      expect((await second).isOk, isTrue);
      final quotes = await repo.watchQuotes().first;
      expect(quotes.keys.toSet(), {'bitcoin', 'ethereum'});
      expect(quotes['bitcoin']!.priceBrl, Decimal.parse('2'));
    });

    test('offline keeps cached quotes', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(200, body: {'bitcoin': price(10)})
        ..enqueueError(DioExceptionType.connectionError);
      final repo = repoWith(adapter);
      await repo.refresh(['bitcoin']);
      final result = await repo.refresh(['bitcoin'], force: true);
      expect(result.failureOrNull, const OfflineFailure());
      expect(
        (await repo.watchQuotes().first)['bitcoin']!.priceBrl,
        Decimal.parse('10'),
      );
    });
  });
}
