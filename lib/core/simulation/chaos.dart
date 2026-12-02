import 'dart:async';

import 'package:equatable/equatable.dart';

/// Condições adversas de rede simuladas no flavor dev (painel de Ajustes):
/// usadas pelo backend bancário simulado e pelo adapter da CoinGecko.
class ChaosConfig extends Equatable {
  const new({
    this.minLatency = const Duration(milliseconds: 150),
    this.maxLatency = const Duration(milliseconds: 600),
    this.errorRate = 0,
    this.force429 = false,
    this.offline = false,
    this.malformedEvery = 0,
  });

  /// Sem latência nem falhas (prod e testes).
  static const none = ChaosConfig(
    minLatency: Duration.zero,
    maxLatency: Duration.zero,
  );

  final Duration minLatency;
  final Duration maxLatency;

  /// Probabilidade (0 a 1) de responder 503.
  final double errorRate;
  final bool force429;
  final bool offline;

  /// Remove `amount_cents` de cada n-ésimo item (0 desliga).
  final int malformedEvery;

  ChaosConfig copyWith({
    Duration? minLatency,
    Duration? maxLatency,
    double? errorRate,
    bool? force429,
    bool? offline,
    int? malformedEvery,
  }) => ChaosConfig(
    minLatency: minLatency ?? this.minLatency,
    maxLatency: maxLatency ?? this.maxLatency,
    errorRate: errorRate ?? this.errorRate,
    force429: force429 ?? this.force429,
    offline: offline ?? this.offline,
    malformedEvery: malformedEvery ?? this.malformedEvery,
  );

  @override
  List<Object?> get props => [
    minLatency,
    maxLatency,
    errorRate,
    force429,
    offline,
    malformedEvery,
  ];
}

/// Guarda a configuração de caos atual e avisa mudanças.
class ChaosController {
  new([ChaosConfig initial = ChaosConfig.none]) : _config = initial;

  final _changes = StreamController<ChaosConfig>.broadcast();
  ChaosConfig _config;

  ChaosConfig get config => _config;

  set config(ChaosConfig value) {
    _config = value;
    _changes.add(value);
  }

  Stream<ChaosConfig> get changes => _changes.stream;
}
