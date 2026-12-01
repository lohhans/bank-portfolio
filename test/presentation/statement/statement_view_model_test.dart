import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:lastro/domain/use_cases/fetch_statement_page.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/statement/view_model/statement_view_model.dart';

import '../../helpers/builders.dart';
import '../../helpers/fakes.dart';
import '../../helpers/fixed_clock.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));

List<Transaction> txs(String prefix, int n, {int startHour = 23}) => [
  for (var i = 0; i < n; i++)
    buildTransaction(
      id: '$prefix${i.toString().padLeft(3, '0')}',
      occurredAt: DateTime.utc(
        2026,
        11,
        30,
        startHour,
      ).subtract(Duration(hours: i)),
    ),
];

void main() {
  late FakeLedgerRepository ledger;
  late FakeSyncRepository sync;

  setUp(() {
    ledger = FakeLedgerRepository();
    sync = FakeSyncRepository();
  });

  StatementViewModel build() => StatementViewModel(
    fetchPage: FetchStatementPage(
      ledger: ledger,
      clock: FixedClock(DateTime.utc(2026, 11, 30, 23, 30)),
      tz: brt,
    ),
    watchSyncStatus: WatchSyncStatus(sync),
    syncLedger: SyncLedger(sync),
    tz: brt,
  );

  test(
    'start loads first page with the initial period and groups by day',
    () async {
      ledger.onFetch = (_) =>
          Ok(TransactionPage(items: txs('a', 5, startHour: 4)));
      final vm = build();
      await vm.start(initialPeriod: const PresetPeriod(PeriodPreset.last7Days));
      expect(vm.state.status, ViewStatus.ready);
      expect(
        vm.state.filter.period,
        const PresetPeriod(PeriodPreset.last7Days),
      );
      expect(vm.state.items, hasLength(5));
      expect(vm.state.groups.length, 2);
      expect(ledger.fetchCalls.single.limit, 30);
      await vm.close();
    },
  );

  test('typing quickly fetches once after 300ms with the sanitized query', () {
    fakeAsync((async) {
      final vm = build();
      unawaited(vm.start());
      async.flushMicrotasks();
      ledger.fetchCalls.clear();
      vm
        ..onSearchChanged('p')
        ..onSearchChanged('pi')
        ..onSearchChanged('  pix\u0000 ');
      async.elapse(const Duration(milliseconds: 299));
      expect(ledger.fetchCalls, isEmpty);
      expect(vm.state.searchText, '  pix\u0000 ');
      async
        ..elapse(const Duration(milliseconds: 1))
        ..flushMicrotasks();
      expect(ledger.fetchCalls.map((c) => c.filter.query), ['pix']);
      unawaited(vm.close());
    });
  });

  test('stale response is discarded', () async {
    final first = Completer<Result<TransactionPage>>();
    final second = Completer<Result<TransactionPage>>();
    final responses = [first, second];
    var call = 0;
    final vm = StatementViewModel(
      fetchPage: _ControlledFetch(ledger, () => responses[call++].future),
      watchSyncStatus: WatchSyncStatus(sync),
      syncLedger: SyncLedger(sync),
      tz: brt,
    );
    final a = vm.applyFilter(
      const TransactionFilter(directions: {TransactionDirection.inflow}),
    );
    final b = vm.applyFilter(
      const TransactionFilter(directions: {TransactionDirection.outflow}),
    );
    second.complete(Ok(TransactionPage(items: txs('b', 2))));
    await b;
    first.complete(Ok(TransactionPage(items: txs('a', 7))));
    await a;
    expect(vm.state.items.map((t) => t.id), ['b000', 'b001']);
    expect(vm.state.filter.directions, {TransactionDirection.outflow});
    await vm.close();
  });

  test(
    'concurrent loadMore fetches once; no fetch when next is null',
    () async {
      final page1 = txs('p', 30);
      final gate = Completer<Result<TransactionPage>>();
      var calls = 0;
      final vm = StatementViewModel(
        fetchPage: _ControlledFetch(ledger, () {
          calls++;
          return calls == 1
              ? Future.value(
                  Ok(
                    TransactionPage(
                      items: page1,
                      next: TransactionCursor(
                        occurredAtUtc: page1.last.occurredAt,
                        id: page1.last.id,
                      ),
                    ),
                  ),
                )
              : gate.future;
        }),
        watchSyncStatus: WatchSyncStatus(sync),
        syncLedger: SyncLedger(sync),
        tz: brt,
      );
      await vm.start();
      final m1 = vm.loadMore();
      final m2 = vm.loadMore();
      gate.complete(Ok(TransactionPage(items: txs('q', 3, startHour: 1))));
      await Future.wait([m1, m2]);
      expect(calls, 2);
      expect(vm.state.items, hasLength(33));
      await vm.loadMore();
      expect(calls, 2);
      await vm.close();
    },
  );

  test('loadMore failure keeps items and sets loadMoreFailure', () async {
    final page1 = txs('p', 30);
    var calls = 0;
    final vm = StatementViewModel(
      fetchPage: _ControlledFetch(ledger, () async {
        calls++;
        return calls == 1
            ? Ok(
                TransactionPage(
                  items: page1,
                  next: TransactionCursor(
                    occurredAtUtc: page1.last.occurredAt,
                    id: page1.last.id,
                  ),
                ),
              )
            : const Err<TransactionPage>(StorageFailure());
      }),
      watchSyncStatus: WatchSyncStatus(sync),
      syncLedger: SyncLedger(sync),
      tz: brt,
    );
    await vm.start();
    await vm.loadMore();
    expect(vm.state.status, ViewStatus.ready);
    expect(vm.state.items, hasLength(30));
    expect(vm.state.loadMoreFailure, const StorageFailure());
    await vm.close();
  });

  test('sync completion reloads keeping the loaded count', () async {
    ledger.onFetch = (c) =>
        Ok(TransactionPage(items: txs('s', c.limit > 30 ? 40 : 30)));
    final vm = build();
    await vm.start();
    await pumpEventQueue();
    ledger.fetchCalls.clear();
    sync.emit(SyncStatus(lastSyncedAtUtc: DateTime.utc(2026, 11, 30, 23)));
    await pumpEventQueue();
    expect(ledger.fetchCalls.single.limit, 30);
    await vm.close();
  });

  test(
    'applyFilter resets pagination; clearFilters resets filter and search',
    () async {
      ledger.onFetch = (_) => Ok(TransactionPage(items: txs('x', 2)));
      final vm = build();
      await vm.start();
      await vm.applyFilter(
        const TransactionFilter(statuses: {TransactionStatus.pending}),
      );
      expect(ledger.fetchCalls.last.after, isNull);
      expect(vm.state.filter.statuses, {TransactionStatus.pending});
      vm.onSearchChanged('abc');
      await vm.clearFilters();
      expect(vm.state.filter, const TransactionFilter());
      expect(vm.state.searchText, '');
      await vm.close();
    },
  );

  test(
    'first page failure with no items is a failure; retry reloads',
    () async {
      ledger.onFetch = (_) => const Err(StorageFailure());
      final vm = build();
      await vm.start();
      expect(vm.state.status, ViewStatus.failure);
      expect(vm.state.failure, const StorageFailure());
      ledger.onFetch = (_) => Ok(TransactionPage(items: txs('r', 1)));
      await vm.retry();
      expect(vm.state.status, ViewStatus.ready);
      await vm.close();
    },
  );

  test('refresh syncs and toggles isRefreshing', () async {
    final vm = build();
    await vm.start();
    final seen = <bool>[];
    final sub = vm.stream.listen((s) => seen.add(s.isRefreshing));
    await vm.refresh();
    await pumpEventQueue();
    await sub.cancel();
    expect(sync.calls, 1);
    expect(seen, containsAllInOrder([true, false]));
    await vm.close();
  });
}

/// FetchStatementPage whose responses come from [next].
class _ControlledFetch extends FetchStatementPage {
  new(FakeLedgerRepository ledger, this.next)
    : super(
        ledger: ledger,
        clock: FixedClock(DateTime.utc(2026, 11, 30, 23)),
        tz: brt,
      );

  final Future<Result<TransactionPage>> Function() next;

  @override
  Future<Result<TransactionPage>> call(
    TransactionFilter filter, {
    TransactionCursor? after,
    int limit = 30,
  }) => next();
}
