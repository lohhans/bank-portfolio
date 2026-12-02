import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/services/network_status.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';

/// Estado global da sincronização: alimenta avisos de offline e
/// desatualizado e dispara sincronizações (início, retorno ao app, retry).
class SyncStatusViewModel extends Cubit<SyncStatus> {
  new({
    required WatchSyncStatus watchSyncStatus,
    required SyncLedger syncLedger,
    required this._clock,
    required NetworkStatus networkStatus,
  }) : _network = networkStatus,
       _watch = watchSyncStatus,
       _sync = syncLedger,
       super(const SyncStatus());

  final WatchSyncStatus _watch;
  final SyncLedger _sync;
  final Clock _clock;
  final NetworkStatus _network;
  StreamSubscription<SyncStatus>? _subscription;
  StreamSubscription<bool>? _networkSubscription;

  void start() {
    _subscription ??= _watch().listen(emit);
    // Mudou a conexão: sem rede, a tentativa falha como offline e o aviso
    // aparece; com a rede de volta, sincroniza e o aviso some.
    _networkSubscription ??= _network.onChange.distinct().listen(
      (_) => unawaited(_sync()),
    );
    unawaited(_sync());
  }

  Future<void> onAppResumed() async {
    if (state.needsSync(_clock.nowUtc())) await _sync();
  }

  /// Nova tentativa pedida pelo usuário; devolve a falha, se houver.
  Future<Failure?> retry() async => (await _sync()).failureOrNull;

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _networkSubscription?.cancel();
    await super.close();
  }
}
