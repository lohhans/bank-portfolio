import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/text/normalize.dart';

void main() {
  test('normalizeForSearch strips accents and case', () {
    expect(normalizeForSearch('  João ÁÉÍÓÚ ç  '), 'joao aeiou c');
    expect(normalizeForSearch('PIX Ñandú Ü'), 'pix nandu u');
    expect(normalizeForSearch('ãõâêô àèìòù'), 'aoaeo aeiou');
  });
}
