import 'package:equatable/equatable.dart';
import 'package:lastro/core/failure.dart';

/// Estado da sincronização entre o backend e o banco local.
class SyncStatus extends Equatable {
  const new({this.lastSyncedAtUtc, this.isSyncing = false, this.lastFailure});

  static const staleAfter = Duration(minutes: 5);

  final DateTime? lastSyncedAtUtc;
  final bool isSyncing;

  /// Falha da última tentativa; `null` quando ela deu certo.
  final Failure? lastFailure;

  /// Nunca sincronizou, falhou na última vez ou a última foi há 5 min ou mais.
  bool needsSync(DateTime nowUtc) {
    final last = lastSyncedAtUtc;
    return last == null ||
        lastFailure != null ||
        nowUtc.difference(last) >= staleAfter;
  }

  SyncStatus copyWith({
    DateTime? lastSyncedAtUtc,
    bool? isSyncing,
    Failure? lastFailure,
    bool clearFailure = false,
  }) => SyncStatus(
    lastSyncedAtUtc: lastSyncedAtUtc ?? this.lastSyncedAtUtc,
    isSyncing: isSyncing ?? this.isSyncing,
    lastFailure: clearFailure ? null : lastFailure ?? this.lastFailure,
  );

  @override
  List<Object?> get props => [lastSyncedAtUtc, isSyncing, lastFailure];
}

/// Resumo de uma sincronização concluída.
class SyncReport extends Equatable {
  const new({required this.upserted, required this.discarded});

  final int upserted;

  /// Itens recusados pelo parsing defensivo.
  final int discarded;

  @override
  List<Object?> get props => [upserted, discarded];
}
