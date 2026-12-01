import 'package:drift/drift.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/tables.dart';

part 'sync_state_dao.g.dart';

@DriftAccessor(tables: [SyncStates])
class SyncStateDao extends DatabaseAccessor<AppDatabase>
    with _$SyncStateDaoMixin {
  new(super.attachedDatabase);

  static const _rowId = 1;
  static const _empty = SyncStateRow(id: _rowId);

  SimpleSelectStatement<$SyncStatesTable, SyncStateRow> get _row =>
      select(syncStates)..where((s) => s.id.equals(_rowId));

  Future<SyncStateRow> read() async => await _row.getSingleOrNull() ?? _empty;

  Stream<SyncStateRow> watch() =>
      _row.watchSingleOrNull().map((r) => r ?? _empty);

  /// Grava só as colunas presentes em [changes].
  Future<void> write(SyncStatesCompanion changes) =>
      into(syncStates)
          .insertOnConflictUpdate(changes.copyWith(id: const Value(_rowId)));
}
