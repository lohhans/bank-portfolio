import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/core/async/debouncer.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/services/statement_grouping.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:lastro/domain/use_cases/fetch_statement_page.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/statement/view_model/statement_state.dart';

/// ViewModel do extrato: filtros, busca com debounce, paginação e descarte
/// de respostas superadas (cada recarga ganha uma geração nova).
class StatementViewModel extends Cubit<StatementState> {
  new({
    required this._fetchPage,
    required WatchSyncStatus watchSyncStatus,
    required SyncLedger syncLedger,
    required this._tz,
    Debouncer? debouncer,
  }) : _watchSync = watchSyncStatus,
       _sync = syncLedger,
       _debouncer = debouncer ?? Debouncer(),
       super(const StatementState());

  static const pageSize = 30;

  final FetchStatementPage _fetchPage;
  final WatchSyncStatus _watchSync;
  final SyncLedger _sync;
  final TimeZoneConverter _tz;
  final Debouncer _debouncer;

  StreamSubscription<SyncStatus>? _syncSub;
  DateTime? _lastSyncedAt;
  bool _syncSeen = false;
  int _generation = 0;
  Future<void>? _loadingMore;

  Future<void> start({Period? initialPeriod}) async {
    _syncSub ??= _watchSync().listen(_onSyncStatus);
    await applyFilter(
      TransactionFilter(period: initialPeriod ?? Period.defaultPeriod),
    );
  }

  void onSearchChanged(String raw) {
    emit(state.copyWith(searchText: raw));
    _debouncer.run(() {
      final query = TransactionFilter.sanitizeQuery(raw);
      if (query == state.filter.query) return;
      unawaited(applyFilter(state.filter.copyWith(query: query)));
    });
  }

  Future<void> applyFilter(TransactionFilter filter) =>
      _reload(filter: filter, limit: pageSize);

  Future<void> clearFilters() {
    _debouncer.cancel();
    emit(state.copyWith(searchText: ''));
    return applyFilter(const TransactionFilter());
  }

  Future<void> retry() => _reload(filter: state.filter, limit: pageSize);

  Future<void> refresh() async {
    emit(state.copyWith(isRefreshing: true));
    await _sync();
    if (!isClosed) emit(state.copyWith(isRefreshing: false));
  }

  /// Ignora chamadas enquanto outra está em andamento ou sem próxima página.
  Future<void> loadMore() {
    final running = _loadingMore;
    if (running != null) return running;
    final next = state.next;
    if (next == null || state.status != ViewStatus.ready) return Future.value();
    final future = _loadMore(next).whenComplete(() => _loadingMore = null);
    _loadingMore = future;
    return future;
  }

  Future<void> _loadMore(TransactionCursor after) async {
    final generation = _generation;
    emit(state.copyWith(isLoadingMore: true, loadMoreFailure: null));
    final result = await _fetchPage(state.filter, after: after);
    if (isClosed || generation != _generation) return;
    result.when(
      ok: (page) {
        final items = [...state.items, ...page.items];
        emit(
          state.copyWith(
            items: items,
            groups: StatementGrouping.byLocalDay(items, _tz),
            next: page.next,
            isLoadingMore: false,
          ),
        );
      },
      err: (failure) =>
          emit(state.copyWith(isLoadingMore: false, loadMoreFailure: failure)),
    );
  }

  Future<void> _reload({
    required TransactionFilter filter,
    required int limit,
  }) async {
    final generation = ++_generation;
    _loadingMore = null;
    emit(
      state.copyWith(
        filter: filter,
        status: state.items.isEmpty ? ViewStatus.loading : state.status,
        isLoadingMore: false,
        loadMoreFailure: null,
      ),
    );
    final result = await _fetchPage(filter, limit: limit);
    if (isClosed || generation != _generation) return;
    result.when(
      ok: (page) => emit(
        state.copyWith(
          status: ViewStatus.ready,
          items: page.items,
          groups: StatementGrouping.byLocalDay(page.items, _tz),
          next: page.next,
          failure: null,
        ),
      ),
      err: (failure) => emit(
        state.items.isEmpty
            ? state.copyWith(status: ViewStatus.failure, failure: failure)
            : state.copyWith(loadMoreFailure: failure),
      ),
    );
  }

  /// Recarrega quando uma sincronização termina, mantendo a quantidade de
  /// itens carregados (e, com isso, a posição de rolagem).
  void _onSyncStatus(SyncStatus status) {
    final last = status.lastSyncedAtUtc;
    final changed = last != _lastSyncedAt;
    _lastSyncedAt = last;
    if (!_syncSeen) {
      _syncSeen = true;
      return;
    }
    if (changed && last != null && state.status != ViewStatus.initial) {
      unawaited(
        _reload(filter: state.filter, limit: max(state.items.length, pageSize)),
      );
    }
  }

  @override
  Future<void> close() async {
    _debouncer.dispose();
    await _syncSub?.cancel();
    await super.close();
  }
}
