import 'dart:io';

/// Interpreta o cabeçalho `Retry-After` (segundos ou data HTTP).
Duration? parseRetryAfter(String? value, {DateTime? nowUtc}) {
  if (value == null || value.trim().isEmpty) return null;
  final seconds = int.tryParse(value.trim());
  if (seconds != null) return seconds < 0 ? null : Duration(seconds: seconds);
  try {
    final at = HttpDate.parse(value.trim());
    final diff = at.difference(nowUtc ?? DateTime.now().toUtc());
    return diff.isNegative ? Duration.zero : diff;
  } on FormatException {
    return null;
  }
}
