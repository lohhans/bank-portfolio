import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/data/remote/fake_backend/ledger_seed.dart';

/// Backend bancário simulado, embutido como adapter HTTP do dio.
///
/// Toda a pilha de rede (interceptors, retentativa, parsing) é a mesma usada
/// contra um servidor real; trocar de backend é trocar este adapter.
class FakeBankBackend implements HttpClientAdapter {
  new({
    required this._seed,
    required this._clock,
    required this._chaos,
    Random? random,
    Future<void> Function(Duration)? sleep,
    this._isOnline,
  }) : _random = random ?? Random(),
       _sleep = sleep ?? Future<void>.delayed;

  static const _maxLimit = 200;

  final LedgerSeed _seed;
  final Clock _clock;
  final ChaosController _chaos;
  final Random _random;
  final Future<void> Function(Duration) _sleep;

  /// Conectividade real do aparelho: sem rede, o servidor simulado fica
  /// inalcançável como um servidor de verdade ficaria.
  final Future<bool> Function()? _isOnline;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final chaos = _chaos.config;
    final spread = chaos.maxLatency - chaos.minLatency;
    await _sleep(chaos.minLatency + spread * _random.nextDouble());
    final isOnline = _isOnline;
    if (chaos.offline || (isOnline != null && !await isOnline())) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        error: const SocketException('rede indisponível (simulado)'),
      );
    }
    if (chaos.force429) {
      return _json(429, {'error': 'rate_limited'}, {'retry-after': '2'});
    }
    if (chaos.errorRate > 0 && _random.nextDouble() < chaos.errorRate) {
      return _json(503, {'error': 'unavailable'});
    }
    final path = options.uri.path;
    if (options.method.toUpperCase() != 'GET') {
      return _json(405, {'error': 'method_not_allowed'});
    }
    if (path.endsWith('/v1/account')) return _json(200, _account());
    if (path.endsWith('/v1/transactions')) {
      return _json(200, _transactions(options.uri.queryParameters, chaos));
    }
    return _json(404, {'error': 'not_found'});
  }

  Map<String, Object?> _account() => {
    'id': LedgerSeed.accountId,
    'holder_name': LedgerSeed.holderName,
    'currency': 'BRL',
    'opening_balance_cents': LedgerSeed.openingBalanceCents,
    'opening_balance_at': _seed.openingBalanceAtUtc.toIso8601String(),
  };

  Map<String, Object?> _transactions(
    Map<String, String> query,
    ChaosConfig chaos,
  ) {
    final after = DateTime.tryParse(query['updated_after'] ?? '')?.toUtc();
    final limit = (int.tryParse(query['limit'] ?? '') ?? 100).clamp(
      1,
      _maxLimit,
    );
    // O cursor congela o instante da primeira página: se um item mudar de
    // estado no meio da paginação, a ordem não se desloca e nada é pulado.
    final (offset, frozenAt) = _decodeCursor(query['cursor']);
    final now = frozenAt ?? _clock.nowUtc();

    final changed =
        _seed
            .transactionsUpTo(now)
            .where((t) => after == null || t.updatedAtAt(now).isAfter(after))
            .toList()
          ..sort((a, b) {
            final byTime = a.updatedAtAt(now).compareTo(b.updatedAtAt(now));
            return byTime != 0 ? byTime : a.id.compareTo(b.id);
          });

    final end = min(offset + limit, changed.length);
    final page = offset >= changed.length
        ? const <SeedTransaction>[]
        : changed.sublist(offset, end);
    final data = <Map<String, Object?>>[];
    for (var i = 0; i < page.length; i++) {
      final json = page[i].toJsonAt(now);
      if (chaos.malformedEvery > 0 && (i + 1) % chaos.malformedEvery == 0) {
        json.remove('amount_cents');
      }
      data.add(json);
    }
    return {
      'data': data,
      'next_cursor': end < changed.length ? _encodeCursor(end, now) : null,
      'server_time': now.toIso8601String(),
    };
  }

  static String _encodeCursor(int offset, DateTime now) =>
      base64Url.encode(utf8.encode('o:$offset:${now.millisecondsSinceEpoch}'));

  static (int, DateTime?) _decodeCursor(String? cursor) {
    if (cursor == null || cursor.isEmpty) return (0, null);
    try {
      final parts = utf8.decode(base64Url.decode(cursor)).split(':');
      if (parts.length != 3 || parts.first != 'o') return (0, null);
      return (
        int.parse(parts[1]),
        DateTime.fromMillisecondsSinceEpoch(int.parse(parts[2]), isUtc: true),
      );
    } on FormatException {
      return (0, null);
    }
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
  void close({bool force = false}) {}
}
