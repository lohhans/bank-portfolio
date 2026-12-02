import 'package:flutter_test/flutter_test.dart';

import 'layer_rules.dart';

/// Fronteiras entre camadas (ADR 0001 e docs/architecture.md). O domínio e
/// o núcleo são Dart puro; dados e apresentação dependem do domínio, nunca
/// um do outro. Só `lib/app` (a raiz de composição) importa todas.
const rules = [
  LayerRule(
    layer: 'core',
    allowed: ['dart:', 'package:equatable/', 'package:lastro/core/'],
  ),
  LayerRule(
    layer: 'domain',
    allowed: [
      'dart:',
      'package:equatable/',
      'package:decimal/',
      'package:meta/',
      'package:rxdart/',
      'package:lastro/core/',
      'package:lastro/domain/',
    ],
  ),
  LayerRule(
    layer: 'data',
    allowed: [
      'dart:',
      'package:lastro/core/',
      'package:lastro/domain/',
      'package:lastro/data/',
      'package:equatable/',
      'package:decimal/',
      'package:rxdart/',
      'package:dio/',
      'package:drift/',
      'package:path/',
      'package:path_provider/',
      'package:shared_preferences/',
      'package:flutter_secure_storage/',
      'package:local_auth/',
      'package:connectivity_plus/',
    ],
  ),
  LayerRule(
    layer: 'presentation',
    allowed: [
      'dart:',
      'package:lastro/core/',
      'package:lastro/domain/',
      'package:lastro/presentation/',
      'package:flutter/',
      'package:material_ui/',
      'package:flutter_bloc/',
      'package:go_router/',
      'package:equatable/',
      'package:decimal/',
      'package:intl/',
      'package:fl_chart/',
    ],
    exceptions: {
      'package:lastro/app/theme/':
          'Tema e cores da marca: infraestrutura visual montada em app/.',
      'package:lastro/app/l10n/':
          'Traduções geradas pelo gen-l10n, configurado em app/.',
    },
  ),
];

void main() {
  group('importsOf', () {
    test('reads imports and exports, ignoring comments in between', () {
      const source = '''
// import 'package:dio/dio.dart';
import 'dart:async';
import "package:drift/drift.dart" show Value;
export 'package:lastro/domain/money.dart';
import '../local.dart';
''';
      expect(importsOf(source), [
        'dart:async',
        'package:drift/drift.dart',
        'package:lastro/domain/money.dart',
        '../local.dart',
      ]);
    });

    test('a forbidden import is reported; an allowed one is not', () {
      const rule = LayerRule(layer: 'domain', allowed: ['dart:']);
      expect(rule.permits('dart:math'), isTrue);
      expect(rule.permits('package:dio/dio.dart'), isFalse);
    });
  });

  for (final rule in rules) {
    test('lib/${rule.layer} only imports what its layer allows', () {
      expect(violations(rule), isEmpty);
    });
  }
}
