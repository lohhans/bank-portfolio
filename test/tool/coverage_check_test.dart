import 'package:flutter_test/flutter_test.dart';

import '../../tool/coverage_check.dart';

const _lcov =
    'SF:lib/domain/a.dart\nLF:10\nLH:8\nend_of_record\n'
    'SF:lib/data/b.dart\nLF:10\nLH:0\nend_of_record\n';

bool _domainOnly(String path) => path.startsWith('lib/domain/');

void main() {
  test('sums only included files', () {
    final s = summarize(
      _lcov,
      include: _domainOnly,
      expectedFiles: ['lib/domain/a.dart'],
    );
    expect((s.linesFound, s.linesHit, s.percent), (10, 8, 80.0));
  });

  test('lists expected files absent from lcov', () {
    final s = summarize(
      _lcov,
      include: _domainOnly,
      expectedFiles: ['lib/domain/a.dart', 'lib/domain/z.dart'],
    );
    expect(s.missingFiles, ['lib/domain/z.dart']);
  });

  test('no included files counts as 100 percent', () {
    final s = summarize('', include: _domainOnly, expectedFiles: const []);
    expect(s.percent, 100);
  });

  test('only files with executable code are expected', () {
    expect(
      hasExecutableCode(
        'abstract interface class A {\n  Stream<int> watch();\n}\n'
        'enum B { x, y }\n',
      ),
      isFalse,
    );
    expect(hasExecutableCode('int f() => 1;'), isTrue);
    expect(hasExecutableCode('class C {\n  void g() {\n  }\n}'), isTrue);
    expect(
      hasExecutableCode('enum D {\n  a(1);\n  new(this.v);\n  final int v;\n}'),
      isFalse,
    );
  });
}
