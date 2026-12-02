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
import 'package:lastro/data/remote/coingecko/quote_dto.dart';
import 'package:lastro/data/repositories/quote_repository_impl.dart';
import 'package:lastro/domain/entities/failure_event.dart';

import '../../../helpers/fixed_clock.dart';
import '../../../helpers/scripted_adapter.dart';

/// Responds only when released; honours cancellation.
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

/// Item de `/coins/markets` com todos os campos usados pelo app.
Map<String, Object?> market(
  String id,
  Object? currentPrice, {
  Map<String, Object?> overrides = const {},
}) => {
  'id': id,
  'symbol': id.length < 3 ? id : id.substring(0, 3),
  'name': id.isEmpty ? '' : id[0].toUpperCase() + id.substring(1),
  'current_price': currentPrice,
  'price_change_percentage_24h': -1.5,
  'high_24h': 360000.5,
  'low_24h': 350000,
  'market_cap': 7012345678901,
  'total_volume': 98765432.1,
  'sparkline_in_7d': {
    'price': [350000.1, 352000, 354610.12],
  },
  ...overrides,
};

void main() {
  group('MarketQuoteDto', () {
    test('parses a full markets item', () {
      final dto = MarketQuoteDto.tryParse(market('bitcoin', 354610.12))!;
      expect(dto.coinId, 'bitcoin');
      expect(dto.symbol, 'bit');
      expect(dto.name, 'Bitcoin');
      expect(dto.priceBrl, Decimal.parse('354610.12'));
      expect(dto.change24hPercent, Decimal.parse('-1.5'));
      expect(dto.high24h, Decimal.parse('360000.5'));
      expect(dto.low24h, Decimal.parse('350000'));
      expect(dto.marketCap, Decimal.parse('7012345678901'));
      expect(dto.volume24h, Decimal.parse('98765432.1'));
      expect(dto.sparkline7d, [
        Decimal.parse('350000.1'),
        Decimal.parse('352000'),
        Decimal.parse('354610.12'),
      ]);
    });

    test('price parsed through its textual form', () {
      expect(
        MarketQuoteDto.tryParse(market('shib', 1e-7))!.priceBrl,
        Decimal.parse('0.0000001'),
      );
    });

    test('drops item without positive current_price', () {
      for (final v in <Object?>[null, -1, 0, '10', true, double.nan]) {
        expect(MarketQuoteDto.tryParse(market('x', v)), isNull, reason: '$v');
      }
      expect(MarketQuoteDto.tryParse(null), isNull);
      expect(MarketQuoteDto.tryParse(market('', 10)), isNull);
      expect(
        MarketQuoteDto.tryParse(market('x', 10, overrides: {'id': 3})),
        isNull,
      );
    });

    test('optional fields tolerate wrong types', () {
      final dto = MarketQuoteDto.tryParse(
        market(
          'bitcoin',
          10,
          overrides: {
            'high_24h': 'x',
            'low_24h': -1,
            'market_cap': null,
            'total_volume': -5,
            'price_change_percentage_24h': 'up',
            'sparkline_in_7d': 'nope',
          },
        ),
      )!;
      expect(dto.high24h, isNull);
      expect(dto.low24h, isNull);
      expect(dto.marketCap, isNull);
      expect(dto.volume24h, isNull);
      expect(dto.change24hPercent, isNull);
      expect(dto.sparkline7d, isEmpty);
    });

    test('zero market cap and volume are kept', () {
      final dto = MarketQuoteDto.tryParse(
        market('x', 1, overrides: {'market_cap': 0, 'total_volume': 0}),
      )!;
      expect(dto.marketCap, Decimal.zero);
      expect(dto.volume24h, Decimal.zero);
    });

    test('sparkline drops invalid entries', () {
      final dto = MarketQuoteDto.tryParse(
        market(
          'x',
          1,
          overrides: {
            'sparkline_in_7d': {
              'price': [1.5, null, 'a', -2, 2],
            },
          },
        ),
      )!;
      expect(dto.sparkline7d, [Decimal.parse('1.5'), Decimal.parse('2')]);
    });

    test('empty symbol or name becomes null', () {
      final dto = MarketQuoteDto.tryParse(
        market('x', 1, overrides: {'symbol': ' ', 'name': 7}),
      )!;
      expect(dto.symbol, isNull);
      expect(dto.name, isNull);
    });
  });

  group('CoinGeckoClient', () {
    CoinGeckoClient clientWith(HttpClientAdapter adapter) => CoinGeckoClient(
      Dio(BaseOptions(baseUrl: AppConfig.coinGeckoBaseUrl))
        ..httpClientAdapter = adapter,
    );

    test('markets sends ids and BRL params; unrequested ids ignored', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(
          200,
          body: [
            market('bitcoin', 354610),
            market('ethereum', null),
            market('dogecoin', 1),
          ],
        );
      final quotes = await clientWith(adapter)
          .fetchMarkets(['bitcoin', 'ethereum', 'solana']);
      expect(quotes.map((q) => q.coinId), ['bitcoin']);
      final uri = adapter.requests.single.uri;
      expect(uri.path, '/api/v3/coins/markets');
      expect(uri.queryParameters, {
        'vs_currency': 'brl',
        'ids': 'bitcoin,ethereum,solana',
        'sparkline': 'true',
        'price_change_percentage': '24h',
      });
    });

    test('markets body that is not a list is a parsing error', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(200, body: {'bitcoin': price(1)});
      await expectLater(
        clientWith(adapter).fetchMarkets(['bitcoin']),
        throwsA(isA<ParsingException>()),
      );
    });

    test('fake adapter serves fixed prices', () async {
      final quotes = await clientWith(const FakeCoinGeckoAdapter())
          .fetchMarkets(['solana', 'bitcoin']);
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
          adapter.enqueue(200, body: [market('bitcoin', 354610)]);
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
      adapter.release(0, [market('bitcoin', 1)]);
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
      adapter.release(1, [market('bitcoin', 2), market('ethereum', 3)]);
      expect((await first).isOk, isTrue);
      expect((await second).isOk, isTrue);
      final quotes = await repo.watchQuotes().first;
      expect(quotes.keys.toSet(), {'bitcoin', 'ethereum'});
      expect(quotes['bitcoin']!.priceBrl, Decimal.parse('2'));
    });

    test('refresh stores every market field', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(200, body: [market('bitcoin', 354610.12)]);
      final repo = repoWith(adapter);
      await repo.refresh(['bitcoin']);
      final q = (await repo.watchQuotes().first)['bitcoin']!;
      expect(q.symbol, 'bit');
      expect(q.name, 'Bitcoin');
      expect(q.priceBrl, Decimal.parse('354610.12'));
      expect(q.change24hPercent, Decimal.parse('-1.5'));
      expect(q.high24h, Decimal.parse('360000.5'));
      expect(q.low24h, Decimal.parse('350000'));
      expect(q.marketCap, Decimal.parse('7012345678901'));
      expect(q.volume24h, Decimal.parse('98765432.1'));
      expect(q.sparkline7d, [
        Decimal.parse('350000.1'),
        Decimal.parse('352000'),
        Decimal.parse('354610.12'),
      ]);
    });

    test('watchLastFailure reports 429 then clears after success', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(429, body: {'error': 'x'}, headers: {'retry-after': '7'})
        ..enqueue(200, body: [market('bitcoin', 1)]);
      final repo = repoWith(adapter);
      final events = <FailureEvent?>[];
      final sub = repo.watchLastFailure().listen(events.add);
      addTearDown(sub.cancel);
      await repo.refresh(['bitcoin']);
      await pumpEventQueue();
      expect(
        events.last!.failure,
        const RateLimitedFailure(retryAfter: Duration(seconds: 7)),
      );
      expect(events.last!.atUtc, clock.nowUtc());
      await repo.refresh(['bitcoin']);
      await pumpEventQueue();
      expect(events.last, isNull);
      // Late subscribers see the latest value.
      expect(await repo.watchLastFailure().first, isNull);
    });

    test('cancelled refresh reports no failure', () async {
      final adapter = _HeldAdapter();
      final repo = repoWith(adapter);
      final events = <FailureEvent?>[];
      final sub = repo.watchLastFailure().listen(events.add);
      addTearDown(sub.cancel);
      final first = repo.refresh(['bitcoin']);
      await pumpEventQueue();
      final second = repo.refresh(['bitcoin', 'ethereum']);
      await pumpEventQueue();
      adapter.release(1, [market('bitcoin', 2)]);
      await first;
      await second;
      await pumpEventQueue();
      expect(events.whereType<FailureEvent>(), isEmpty);
    });

    test('offline keeps cached quotes', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(200, body: [market('bitcoin', 10)])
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
