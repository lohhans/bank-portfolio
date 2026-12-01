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
}
