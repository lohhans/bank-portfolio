import 'dart:async';

import 'package:lastro/core/logging/app_logger.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Logger de produção: mensagens viram breadcrumbs e erros viram eventos.
/// As mensagens já chegam sem dados sensíveis (contrato do [AppLogger]).
final class SentryLogger implements AppLogger {
  const new();

  @override
  void debug(String message) =>
      unawaited(Sentry.addBreadcrumb(Breadcrumb(message: message)));

  @override
  void warning(String message, {Object? error}) => unawaited(
    Sentry.addBreadcrumb(
      Breadcrumb(message: message, level: SentryLevel.warning),
    ),
  );

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) {
    unawaited(
      error == null
          ? Sentry.captureMessage(message, level: SentryLevel.error)
          : Sentry.captureException(error, stackTrace: stackTrace),
    );
  }
}
