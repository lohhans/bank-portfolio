import 'dart:async';

import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/observability/event_scrubber.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

typedef SentryInit = Future<void> Function(
  FlutterOptionsConfiguration configure, {
  required AppRunner appRunner,
});

Future<void> _defaultInit(
  FlutterOptionsConfiguration configure, {
  required AppRunner appRunner,
}) => SentryFlutter.init(configure, appRunner: appRunner);

/// Inicia o Sentry só quando há DSN; sem DSN o app roda normalmente.
Future<void> runWithObservability(
  AppConfig config,
  FutureOr<void> Function() appRunner, {
  SentryInit init = _defaultInit,
}) async {
  final dsn = config.sentryDsn;
  if (dsn == null) {
    await appRunner();
    return;
  }
  await init((options) {
    options
      ..dsn = dsn
      ..environment = config.flavor.name
      ..sendDefaultPii = false
      ..tracesSampleRate = config.flavor == Flavor.dev ? 1.0 : 0.2
      ..beforeSend = scrubEvent
      ..beforeBreadcrumb = scrubBreadcrumb
      ..beforeSendTransaction = scrubTransaction;
  }, appRunner: appRunner);
}
