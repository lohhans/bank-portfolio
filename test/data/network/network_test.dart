import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/logging/app_logger.dart';
import 'package:lastro/data/network/coingecko_key_interceptor.dart';
import 'package:lastro/data/network/dio_factory.dart';
import 'package:lastro/data/network/failure_mapper.dart';
import 'package:lastro/data/network/parsing_exception.dart';
import 'package:lastro/data/network/retry_interceptor.dart';
import 'package:lastro/data/network/sanitized_log_interceptor.dart';

import '../../helpers/scripted_adapter.dart';

class _HalfRandom implements Random {
  @override
  double nextDouble() => 0.5;

  @override
  bool nextBool() => true;

  @override
  int nextInt(int max) => 0;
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
  late ScriptedAdapter adapter;
  late Dio dio;
  late List<Duration> sleeps;

  setUp(() {
    adapter = ScriptedAdapter();
    sleeps = [];
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      RetryInterceptor(
        dio: dio,
        random: _HalfRandom(),
        sleep: (d) async => sleeps.add(d),
      ),
    );
  });

  Future<Object> failureOf(Future<Object?> request) => request.then<Object>(
    (_) => fail('deveria falhar'),
    onError: (Object e) => e,
  );

  group('RetryInterceptor', () {
    test('retries 429 twice then succeeds', () async {
      adapter
        ..enqueue(429)
        ..enqueue(429)
        ..enqueue(200, body: {'ok': true});
      expect((await dio.get<Object?>('/x')).statusCode, 200);
      expect(adapter.requests, hasLength(3));
      expect(sleeps, hasLength(2));
    });

    test('gives up after 3 attempts and maps to RateLimitedFailure', () async {
      for (var i = 0; i < 3; i++) {
        adapter.enqueue(429, headers: {'retry-after': '2'});
      }
      final error = await failureOf(dio.get<Object?>('/x'));
      expect(
        FailureMapper.fromError(error),
        const RateLimitedFailure(retryAfter: Duration(seconds: 2)),
      );
      expect(adapter.requests, hasLength(3));
    });

    test('Retry-After is capped at 30s', () async {
      adapter
        ..enqueue(429, headers: {'retry-after': '120'})
        ..enqueue(200);
      await dio.get<Object?>('/x');
      expect(sleeps, [const Duration(seconds: 30)]);
    });

    test('backoff without Retry-After uses full jitter', () async {
      adapter
        ..enqueue(503)
        ..enqueue(503)
        ..enqueue(200);
      await dio.get<Object?>('/x');
      expect(sleeps, [
        const Duration(milliseconds: 250),
        const Duration(milliseconds: 500),
      ]);
    });

    test('retries connection errors and timeouts', () async {
      adapter
        ..enqueueError(DioExceptionType.connectionError)
        ..enqueueError(DioExceptionType.receiveTimeout)
        ..enqueue(200);
      expect((await dio.get<Object?>('/x')).statusCode, 200);
    });

    test('does not retry POST nor 400', () async {
      adapter.enqueue(429);
      await failureOf(dio.post<Object?>('/x'));
      adapter.enqueue(400);
      await failureOf(dio.get<Object?>('/y'));
      expect(adapter.requests, hasLength(2));
    });
  });

  test('failure mapping', () {
    final ro = RequestOptions(path: '/x');
    DioException err(DioExceptionType t, {int? status, Object? error}) =>
        DioException(
          requestOptions: ro,
          type: t,
          error: error,
          response: status == null
              ? null
              : Response<Object?>(requestOptions: ro, statusCode: status),
        );
    expect(
      FailureMapper.fromError(err(DioExceptionType.connectionError)),
      const OfflineFailure(),
    );
    expect(
      FailureMapper.fromError(err(DioExceptionType.receiveTimeout)),
      const TimeoutFailure(),
    );
    expect(
      FailureMapper.fromError(err(DioExceptionType.connectionTimeout)),
      const TimeoutFailure(),
    );
    expect(
      FailureMapper.fromError(err(DioExceptionType.badResponse, status: 500)),
      const ServerFailure(500),
    );
    expect(
      FailureMapper.fromError(
        err(DioExceptionType.unknown, error: const HandshakeException('x')),
      ),
      const PinningFailure(),
    );
    expect(
      FailureMapper.fromError(
        err(DioExceptionType.unknown, error: const SocketException('x')),
      ),
      const OfflineFailure(),
    );
    expect(
      FailureMapper.fromError(const ParsingException('data')),
      const ParsingFailure('data'),
    );
    expect(FailureMapper.fromError(StateError('x')), const UnexpectedFailure());
  });

  test('log never contains secrets, query values or bodies', () async {
    final logger = _RecordingLogger();
    final logged = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = (ScriptedAdapter()
        ..enqueue(200, body: {'description': 'PIX Maria'}))
      ..interceptors.add(SanitizedLogInterceptor(logger));
    await logged.get<Object?>(
      '/v1/transactions',
      queryParameters: {'cursor': 'abc'},
      options: Options(headers: {'x-cg-demo-api-key': 'secret'}),
    );
    expect(logger.lines.single, contains('GET /v1/transactions'));
    expect(logger.lines.single, contains('200'));
    expect(
      logger.lines.join(),
      isNot(anyOf(contains('secret'), contains('abc'), contains('Maria'))),
    );
  });

  test('key interceptor only adds header for non-empty key', () async {
    Future<String?> headerWith(String? key) async {
      final a = ScriptedAdapter()..enqueue(200);
      final d = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = a
        ..interceptors.add(CoinGeckoKeyInterceptor(key));
      await d.get<Object?>('/ping');
      return a.requests.single.headers[CoinGeckoKeyInterceptor.header]
          as String?;
    }

    expect(await headerWith(null), isNull);
    expect(await headerWith(''), isNull);
    expect(await headerWith('k'), 'k');
  });

  test('createDio rejects http and sets timeouts', () {
    expect(
      () => createDio(
        baseUrl: 'http://x',
        logger: const NoopLogger(),
        logRequests: false,
      ),
      throwsArgumentError,
    );
    final d = createDio(
      baseUrl: 'https://x',
      logger: const NoopLogger(),
      logRequests: false,
    );
    expect(d.options.connectTimeout, const Duration(seconds: 10));
    expect(d.options.receiveTimeout, const Duration(seconds: 15));
    expect(d.interceptors.whereType<RetryInterceptor>(), hasLength(1));
  });
}
