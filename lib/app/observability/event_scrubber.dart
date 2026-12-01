import 'package:sentry_flutter/sentry_flutter.dart';

/// Chaves que podem carregar dados financeiros ou segredos.
final _sensitive = RegExp(
  'amount|description|document|key|token|cursor|query|body|header|cookie',
  caseSensitive: false,
);

bool _isSensitive(String key, Object? _) => _sensitive.hasMatch(key);

String _withoutQuery(String url) => url.split('?').first.split('#').first;

void _scrubData(Map<String, dynamic>? data) {
  if (data == null) return;
  data.removeWhere(_isSensitive);
  final url = data['url'];
  if (url is String) data['url'] = _withoutQuery(url);
}

/// Remove dados pessoais e financeiros antes do envio ao Sentry.
SentryEvent? scrubEvent(SentryEvent event, Hint hint) {
  event
    ..request = null
    ..user = null;
  // `extra` está descontinuado, mas integrações ainda podem preenchê-lo.
  // ignore: deprecated_member_use
  event.extra?.removeWhere(_isSensitive);
  for (final crumb in event.breadcrumbs ?? const <Breadcrumb>[]) {
    _scrubData(crumb.data);
  }
  return event;
}

Breadcrumb? scrubBreadcrumb(Breadcrumb? breadcrumb, Hint hint) {
  _scrubData(breadcrumb?.data);
  return breadcrumb;
}
