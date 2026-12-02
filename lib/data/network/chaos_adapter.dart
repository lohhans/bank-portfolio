import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';

/// Envolve um adapter real e aplica as condições adversas do
/// [ChaosController] antes da chamada (somente no flavor dev): latência,
/// falta de conexão, limite de requisições (429) e falhas 503.
class ChaosHttpAdapter implements HttpClientAdapter {
  new({
    required this._inner,
    required this._chaos,
    Random? random,
    Future<void> Function(Duration)? sleep,
  }) : _random = random ?? Random(),
       _sleep = sleep ?? Future<void>.delayed;

  /// Espera sugerida no 429 simulado, curta o bastante para a demonstração.
  static const retryAfterSeconds = 5;

  final HttpClientAdapter _inner;
  final ChaosController _chaos;
  final Random _random;
  final Future<void> Function(Duration) _sleep;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final chaos = _chaos.config;
    final spread = chaos.maxLatency - chaos.minLatency;
    if (chaos.maxLatency > Duration.zero) {
      await _sleep(chaos.minLatency + spread * _random.nextDouble());
    }
    if (chaos.offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: const SocketException('rede indisponível (simulado)'),
      );
    }
    if (chaos.force429) {
      return _json(
        429,
        {'error': 'rate_limited'},
        {'retry-after': '$retryAfterSeconds'},
      );
    }
    if (chaos.errorRate > 0 && _random.nextDouble() < chaos.errorRate) {
      return _json(503, {'error': 'unavailable'});
    }
    return await _inner.fetch(options, requestStream, cancelFuture);
  }

  static ResponseBody _json(
    int status,
    Object body, [
    Map<String, String> headers = const {},
  ]) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      for (final e in headers.entries) e.key: [e.value],
    },
  );

  @override
  void close({bool force = false}) => _inner.close(force: force);
}
