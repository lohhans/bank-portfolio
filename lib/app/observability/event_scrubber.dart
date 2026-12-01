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

final _queryKey = RegExp('query', caseSensitive: false);

/// Mudanças a aplicar nos dados de um span: `null` remove a chave e um texto
/// substitui o valor (URL sem query string).
Map<String, String?> sanitizeSpanData(Map<String, dynamic> data) => {
  for (final e in data.entries)
    if (_isSensitive(e.key, e.value) || _queryKey.hasMatch(e.key))
      e.key: null
    else if (e.value is String && (e.value as String).contains('?'))
      e.key: _withoutQuery(e.value as String),
};

/// Transações de performance passam pelo mesmo saneamento dos eventos e
/// ainda limpam os dados de cada span (sentry_dio grava URL e query).
SentryTransaction? scrubTransaction(SentryTransaction transaction, Hint hint) {
  scrubEvent(transaction, hint);
  for (final span in transaction.spans) {
    sanitizeSpanData(span.data).forEach((key, value) {
      if (value == null) {
        span.removeData(key);
      } else {
        span.setData(key, value);
      }
    });
  }
  return transaction;
}
