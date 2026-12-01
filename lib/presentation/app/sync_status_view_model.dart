import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';

/// Estado global da sincronização: alimenta avisos de offline e
/// desatualizado e dispara sincronizações (início, retorno ao app, retry).
class SyncStatusViewModel extends Cubit<SyncStatus> {
  new({
    required WatchSyncStatus watchSyncStatus,
    required SyncLedger syncLedger,
    required this._clock,
  }) : _watch = watchSyncStatus,
       _sync = syncLedger,
       super(const SyncStatus());

  final WatchSyncStatus _watch;
  final SyncLedger _sync;
  final Clock _clock;
  StreamSubscription<SyncStatus>? _subscription;

  void start() {
    _subscription ??= _watch().listen(emit);
    unawaited(_sync());
  }

  Future<void> onAppResumed() async {
    if (state.needsSync(_clock.nowUtc())) await _sync();
  }

  Future<void> retry() async {
    await _sync();
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await super.close();
  }
}
