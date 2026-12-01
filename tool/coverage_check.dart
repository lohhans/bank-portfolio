// Verifica a cobertura de domínio e ViewModels a partir do lcov.
//
// Uso: dart run tool/coverage_check.dart coverage/lcov.info --min 70
// ignore_for_file: avoid_print
import 'dart:io';

/// Resultado agregado da cobertura dos arquivos incluídos.
class CoverageSummary {
  const new({
    required this.linesFound,
    required this.linesHit,
    required this.missingFiles,
  });

  final int linesFound;
  final int linesHit;

  /// Arquivos esperados que não aparecem no lcov (nenhum teste os carregou).
  final List<String> missingFiles;

  /// Percentual de linhas cobertas; sem linhas incluídas conta como 100.
  double get percent => linesFound == 0 ? 100 : linesHit * 100 / linesFound;
}

CoverageSummary summarize(
  String lcov, {
  required bool Function(String path) include,
  required Iterable<String> expectedFiles,
}) {
  var found = 0;
  var hit = 0;
  final seen = <String>{};
  String? current;
  for (final line in lcov.split('\n')) {
    if (line.startsWith('SF:')) {
      final path = line.substring(3).trim();
      current = include(path) ? path : null;
      if (current != null) seen.add(current);
    } else if (current != null && line.startsWith('LF:')) {
      found += int.parse(line.substring(3).trim());
    } else if (current != null && line.startsWith('LH:')) {
      hit += int.parse(line.substring(3).trim());
    } else if (line.startsWith('end_of_record')) {
      current = null;
    }
  }
  return CoverageSummary(
    linesFound: found,
    linesHit: hit,
    missingFiles: [
      for (final f in expectedFiles)
        if (!seen.contains(f)) f,
    ],
  );
}

final _body = RegExp(r'\)\s*(async\s*\*?\s*|sync\s*\*\s*)?(\{|=>)');

/// Arquivos só com interfaces, enums e declarações não têm linhas
/// executáveis e nunca aparecem no lcov; não devem ser cobrados.
bool hasExecutableCode(String source) => _body.hasMatch(source);

bool _isTracked(String path) =>
    path.startsWith('lib/domain/') || path.contains('/view_model/');

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('uso: coverage_check.dart <lcov> [--min 70]');
    exit(2);
  }
  final minIndex = args.indexOf('--min');
  final min = minIndex >= 0 ? double.parse(args[minIndex + 1]) : 70.0;
  final lcov = await File(args.first).readAsString();
  final expected =
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path.replaceAll(r'\', '/'))
          .where((p) => p.endsWith('.dart') && !p.endsWith('.g.dart'))
          .where(_isTracked)
          .where((p) => hasExecutableCode(File(p).readAsStringSync()))
          .toList()
        ..sort();
  final s = summarize(lcov, include: _isTracked, expectedFiles: expected);
  print(
    'Cobertura domínio + ViewModels: ${s.percent.toStringAsFixed(1)}% '
    '(${s.linesHit}/${s.linesFound} linhas, mínimo $min%)',
  );
  for (final f in s.missingFiles) {
    print('Sem cobertura (nenhum teste carrega): $f');
  }
  if (s.percent < min || s.missingFiles.isNotEmpty) exit(1);
}
