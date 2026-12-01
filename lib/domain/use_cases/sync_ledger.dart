import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/repositories/sync_repository.dart';

class SyncLedger {
  new(this._sync);

  final SyncRepository _sync;

  Future<Result<SyncReport>> call() => _sync.sync();
}
