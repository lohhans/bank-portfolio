import 'dart:io';

/// Imports e exports de um arquivo Dart (o alvo entre aspas).
List<String> importsOf(String source) => [
  for (final m in RegExp(
    r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  ).allMatches(source))
    m.group(1)!,
];

/// Regra de uma camada: o que ela pode importar.
class LayerRule {
  const new({
    required this.layer,
    required this.allowed,
    this.exceptions = const {},
  });

  /// Pasta dentro de `lib/`.
  final String layer;

  /// Prefixos permitidos (`dart:`, `package:x/`, `package:lastro/y/`).
  final List<String> allowed;

  /// Prefixos permitidos fora da regra, com o motivo.
  final Map<String, String> exceptions;

  bool permits(String target) =>
      allowed.any(target.startsWith) || exceptions.keys.any(target.startsWith);
}

/// `arquivo: import` para cada import que a regra não permite.
List<String> violations(LayerRule rule, {String root = 'lib'}) {
  final dir = Directory('$root/${rule.layer}');
  final found = <String>[];
  final files =
      dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    for (final target in importsOf(file.readAsStringSync())) {
      final relative = !target.contains(':');
      if (relative || rule.permits(target)) continue;
      found.add('${file.path}: $target');
    }
  }
  return found;
}
