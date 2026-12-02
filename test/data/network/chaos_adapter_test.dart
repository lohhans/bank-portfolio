import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/data/network/chaos_adapter.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';

import '../../helpers/scripted_adapter.dart';

void main() {
  late ScriptedAdapter inner;
  late ChaosController chaos;
  late List<Duration> slept;

  Dio dioWith(ChaosConfig config) {
    chaos = ChaosController(config);
    return Dio(BaseOptions(baseUrl: 'https://api.coingecko.com/api/v3'))
      ..httpClientAdapter = ChaosHttpAdapter(
        inner: inner,
        chaos: chaos,
        random: Random(1),
        sleep: (d) async => slept.add(d),
      );
  }

  setUp(() {
    inner = ScriptedAdapter();
    slept = [];
  });

  test('clean config delegates to the inner adapter', () async {
    inner.enqueue(200, body: [1]);
    final response = await dioWith(ChaosConfig.none).get<Object?>('/x');
    expect(response.data, [1]);
    expect(inner.requests, hasLength(1));
  });

  test('offline throws connectionError without reaching the network', () {
    expect(
      dioWith(const ChaosConfig(offline: true)).get<Object?>('/x'),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionError,
        ),
      ),
    );
    expect(inner.requests, isEmpty);
  });

  test('force429 answers 429 with retry-after 5', () async {
    final dio = dioWith(const ChaosConfig(force429: true));
    try {
      await dio.get<Object?>('/x');
      fail('expected 429');
    } on DioException catch (e) {
      expect(e.response?.statusCode, 429);
      expect(e.response?.headers.value('retry-after'), '5');
    }
    expect(inner.requests, isEmpty);
  });

  test('errorRate 1 answers 503', () async {
    final dio = dioWith(const ChaosConfig(errorRate: 1));
    try {
      await dio.get<Object?>('/x');
      fail('expected 503');
    } on DioException catch (e) {
      expect(e.response?.statusCode, 503);
    }
  });

  test('latency is applied within the configured range', () async {
    inner.enqueue(200, body: [1]);
    await dioWith(
      const ChaosConfig(
        minLatency: Duration(milliseconds: 1500),
        maxLatency: Duration(seconds: 3),
      ),
    ).get<Object?>('/x');
    expect(
      slept.single,
      greaterThanOrEqualTo(const Duration(milliseconds: 1500)),
    );
    expect(slept.single, lessThanOrEqualTo(const Duration(seconds: 3)));
  });

  test('changes to the controller apply to the next request', () async {
    inner.enqueue(200, body: [1]);
    final dio = dioWith(const ChaosConfig(offline: true));
    chaos.config = ChaosConfig.none;
    expect((await dio.get<Object?>('/x')).statusCode, 200);
  });
}
