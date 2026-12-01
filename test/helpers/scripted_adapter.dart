import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Adapter HTTP de teste: responde em ordem o que foi enfileirado e registra
/// as requisições recebidas.
class ScriptedAdapter implements HttpClientAdapter {
  final _queue = <Object>[];
  final requests = <RequestOptions>[];

  void enqueue(
    int status, {
    Object? body,
    Map<String, String> headers = const {},
  }) => _queue.add(_Scripted(status, body, headers));

  void enqueueError(DioExceptionType type, {Object? error}) =>
      _queue.add(_ScriptedError(type, error));

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (_queue.isEmpty) throw StateError('ScriptedAdapter sem resposta');
    final next = _queue.removeAt(0);
    if (next is _ScriptedError) {
      throw DioException(
        requestOptions: options,
        type: next.type,
        error: next.error,
      );
    }
    final r = next as _Scripted;
    return ResponseBody.fromString(
      r.body == null ? '' : jsonEncode(r.body),
      r.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        for (final e in r.headers.entries) e.key: [e.value],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Scripted {
  new(this.status, this.body, this.headers);

  final int status;
  final Object? body;
  final Map<String, String> headers;
}

class _ScriptedError {
  new(this.type, this.error);

  final DioExceptionType type;
  final Object? error;
}
