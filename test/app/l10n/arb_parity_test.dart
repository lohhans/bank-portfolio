import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> keys(String lang) => (jsonDecode(
  File('lib/app/l10n/arb/app_$lang.arb').readAsStringSync(),
) as Map<String, Object?>).keys.where((k) => !k.startsWith('@')).toSet();

void main() {
  test('every pt key exists in en and vice versa', () {
    expect(keys('en'), keys('pt'));
  });
}
