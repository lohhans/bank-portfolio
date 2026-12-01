import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/repositories/sync_repository.dart';

class WatchSyncStatus {
  new(this._sync);

  final SyncRepository _sync;

  Stream<SyncStatus> call() => _sync.watchStatus();
}
