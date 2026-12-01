import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/sync_status.dart';

/// Sincroniza o backend com o banco local.
abstract interface class SyncRepository {
  Stream<SyncStatus> watchStatus();

  /// Chamadas concorrentes compartilham a mesma execução.
  Future<Result<SyncReport>> sync();
}
