import 'dart:io';

import 'package:dio/dio.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/data/network/parsing_exception.dart';
import 'package:lastro/data/network/retry_after.dart';

/// Único ponto que converte exceções em [Failure] tipada.
abstract final class FailureMapper {
  static Failure fromError(Object error) {
    if (error is Failure) return error;
    if (error is ParsingException) return ParsingFailure(error.reason);
    if (error is DioException) return _fromDio(error);
    if (error is SocketException) return const OfflineFailure();
    if (error is HandshakeException || error is TlsException) {
      return const PinningFailure();
    }
    return const UnexpectedFailure();
  }

  static Failure _fromDio(DioException e) {
    final status = e.response?.statusCode;
    if (status == 429) {
      return RateLimitedFailure(
        retryAfter: parseRetryAfter(e.response?.headers.value('retry-after')),
      );
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const TimeoutFailure();
      case DioExceptionType.connectionError:
        return const OfflineFailure();
      case DioExceptionType.badCertificate:
        return const PinningFailure();
      case DioExceptionType.badResponse:
        return status == null
            ? const UnexpectedFailure()
            : ServerFailure(status);
      case DioExceptionType.cancel:
        return const UnexpectedFailure();
      case DioExceptionType.unknown:
        final inner = e.error;
        return inner == null ? const UnexpectedFailure() : fromError(inner);
    }
  }
}
