import 'package:dio/dio.dart';
import 'package:lastro/core/logging/app_logger.dart';

/// Registra só método, caminho, status e duração. Nunca cabeçalhos, query,
/// corpo ou valores.
class SanitizedLogInterceptor extends Interceptor {
  new(this._logger);

  static const _startKey = 'log_start_us';

  final AppLogger _logger;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now().microsecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _logger.debug(_line(response.requestOptions, '${response.statusCode}'));
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final status = err.response?.statusCode;
    _logger.warning(
      _line(err.requestOptions, status?.toString() ?? err.type.name),
    );
    handler.next(err);
  }

  String _line(RequestOptions o, String outcome) {
    final start = o.extra[_startKey] as int?;
    final ms = start == null
        ? '?'
        : ((DateTime.now().microsecondsSinceEpoch - start) ~/ 1000).toString();
    return '${o.method} ${o.uri.path} → $outcome ($ms ms)';
  }
}
