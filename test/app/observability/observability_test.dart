// `extra` está descontinuado no Sentry, mas o scrubber ainda o limpa.
// ignore_for_file: deprecated_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/observability/event_scrubber.dart';
import 'package:lastro/app/observability/sentry_setup.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

void main() {
  test('scrubber removes request, user and sensitive data', () {
    final event = SentryEvent(
      message: SentryMessage('sync: falhou (offline)'),
      request: SentryRequest(
        url: 'https://api.lastro.example/v1/transactions?cursor=abc',
      ),
      user: SentryUser(id: 'acc_ana'),
      extra: {'amount_cents': 100, 'flavor': 'prod'},
      breadcrumbs: [
        Breadcrumb(
          message: 'GET /v1/transactions → 200',
          data: {
            'amount_cents': 100,
            'path': '/v1/transactions',
            'cursor': 'abc',
            'url': 'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&x_cg_demo_api_key=secret',
            'status_code': 200,
          },
        ),
      ],
    );
    final scrubbed = scrubEvent(event, Hint())!;
    expect(scrubbed.request, isNull);
    expect(scrubbed.user, isNull);
    expect(scrubbed.extra, {'flavor': 'prod'});
    final data = scrubbed.breadcrumbs!.single.data!;
    expect(data.keys.toSet(), {'path', 'url', 'status_code'});
    expect(data['url'], 'https://api.coingecko.com/api/v3/simple/price');
    expect(scrubbed.message!.formatted, 'sync: falhou (offline)');
  });

  test('breadcrumb scrubber strips query strings and sensitive keys', () {
    final crumb = scrubBreadcrumb(
      Breadcrumb(
        data: {'url': 'https://x.test/a?token=1', 'description': 'PIX'},
      ),
      Hint(),
    )!;
    expect(crumb.data, {'url': 'https://x.test/a'});
    expect(scrubBreadcrumb(null, Hint()), isNull);
  });

  test('without DSN the app runs without initialising Sentry', () async {
    var ran = false;
    var initialised = false;
    await runWithObservability(
      const AppConfig(flavor: Flavor.prod),
      () async => ran = true,
      init: (_, {required appRunner}) async => initialised = true,
    );
    expect((ran, initialised), (true, false));
  });

  test(
    'with DSN Sentry is configured without PII and with scrubbers',
    () async {
      SentryFlutterOptions? captured;
      await runWithObservability(
        const AppConfig(
          flavor: Flavor.prod,
          sentryDsn: 'https://k@o.ingest.sentry.io/1',
        ),
        () async {},
        init: (configure, {required appRunner}) async {
          final options = SentryFlutterOptions();
          await configure(options);
          captured = options;
          await appRunner();
        },
      );
      expect(captured!.dsn, 'https://k@o.ingest.sentry.io/1');
      expect(captured!.sendDefaultPii, isFalse);
      expect(captured!.environment, 'prod');
      expect(captured!.tracesSampleRate, 0.2);
      expect(captured!.beforeSend, isNotNull);
      expect(captured!.beforeBreadcrumb, isNotNull);
      expect(captured!.beforeSendTransaction, isNotNull);
    },
  );

  test('span data loses query strings and sensitive keys', () {
    final changes = sanitizeSpanData({
      'url.full': 'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin',
      'http.query': 'ids=bitcoin',
      'http.method': 'GET',
      'amount_cents': 10,
    });
    expect(changes, {
      'url.full': 'https://api.coingecko.com/api/v3/simple/price',
      'http.query': null,
      'amount_cents': null,
    });
  });
}
