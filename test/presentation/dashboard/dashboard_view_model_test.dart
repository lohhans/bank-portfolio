import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_crypto_portfolio.dart';
import 'package:lastro/domain/use_cases/watch_dashboard_summary.dart';
import 'package:lastro/domain/use_cases/watch_quote_failure.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_state.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_view_model.dart';
import 'package:lastro/presentation/shared/view_status.dart';

import '../../helpers/builders.dart';
import '../../helpers/fakes.dart';
import '../../helpers/fixed_clock.dart';

void main() {
  late FakeLedgerRepository ledger;
  late FakeSyncRepository sync;
  late FakeQuoteRepository quotes;
  late FixedClock clock;

  setUp(() {
    ledger = FakeLedgerRepository();
    sync = FakeSyncRepository();
    quotes = FakeQuoteRepository();
    clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
  });

  DashboardViewModel build() => DashboardViewModel(
    watchSummary: WatchDashboardSummary(
      ledger: ledger,
      clock: clock,
      tz: const FixedOffsetTimeZoneConverter(Duration(hours: -3)),
    ),
    watchPortfolio: WatchCryptoPortfolio(ledger: ledger, quotes: quotes),
    watchSyncStatus: WatchSyncStatus(sync),
    syncLedger: SyncLedger(sync),
    refreshQuotes: RefreshQuotes(ledger: ledger, quotes: quotes),
    watchQuoteFailure: WatchQuoteFailure(quotes),
  );

  final btcBuy = buildTransaction(
    id: 'c',
    direction: TransactionDirection.outflow,
    method: TransactionMethod.cryptoBuy,
    occurredAt: DateTime.utc(2026, 11, 29),
    crypto: CryptoTrade(
      coinId: 'bitcoin',
      quantity: Decimal.parse('0.01'),
      unitPriceBrl: Decimal.parse('100000'),
    ),
  );

  Ledger withAccount([List<Transaction> txs = const []]) =>
      Ledger(account: buildAccount(openingCents: 100000), transactions: txs);

  test('quote failure reaches the state; retryQuotes reports it', () async {
    ledger.emit(Ledger(account: buildAccount()));
    final vm = build()..start();
    final event = FailureEvent(const OfflineFailure(), clock.nowUtc());
    quotes.emitFailure(event);
    await pumpEventQueue();
    expect(vm.state.quoteFailure, event);
    quotes.result = const Err(TimeoutFailure());
    ledger.emit(
      Ledger(
        account: buildAccount(),
        transactions: [
          buildTransaction(
            id: 'c',
            direction: TransactionDirection.outflow,
            method: TransactionMethod.cryptoBuy,
            crypto: CryptoTrade(
              coinId: 'bitcoin',
              quantity: Decimal.one,
              unitPriceBrl: Decimal.one,
            ),
          ),
        ],
      ),
    );
    expect(await vm.retryQuotes(), const TimeoutFailure());
    expect(quotes.forced, contains(true));
    await vm.close();
  });

  test('loading then ready when the ledger has an account', () async {
    final vm = build()..start();
    expect(vm.state.status, ViewStatus.loading);
    ledger.emit(withAccount([buildTransaction()]));
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.ready);
    expect(vm.state.summary!.availableBalance, const Money.cents(101000));
    await vm.close();
  });

  test('fresh install offline shows failure, not endless loading', () async {
    final vm = build()..start();
    ledger.emit(const Ledger());
    sync.emit(const SyncStatus(lastFailure: OfflineFailure()));
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.failure);
    expect(vm.state.failure, const OfflineFailure());
    await vm.close();
  });

  test('without account and without failure stays loading', () async {
    final vm = build()..start();
    ledger.emit(const Ledger());
    sync.emit(const SyncStatus(isSyncing: true));
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.loading);
    await vm.close();
  });

  test('failure with data keeps the data on screen', () async {
    final vm = build()..start();
    ledger.emit(withAccount());
    sync.emit(const SyncStatus(lastFailure: OfflineFailure()));
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.ready);
    await vm.close();
  });

  test('retry triggers a sync', () async {
    final vm = build()..start();
    await pumpEventQueue();
    final before = sync.calls;
    await vm.retry();
    expect(sync.calls, before + 1);
    await vm.close();
  });

  test('selectPeriod recomputes for the new period', () async {
    final vm = build()..start();
    ledger.emit(
      withAccount([
        buildTransaction(id: 'old', occurredAt: DateTime.utc(2026, 11, 10, 15)),
        buildTransaction(id: 'new', occurredAt: DateTime.utc(2026, 11, 29, 15)),
      ]),
    );
    await pumpEventQueue();
    expect(vm.state.summary!.totals.inflow, const Money.cents(2000));
    vm.selectPeriod(const PresetPeriod(PeriodPreset.last7Days));
    await pumpEventQueue();
    expect(vm.state.period, const PresetPeriod(PeriodPreset.last7Days));
    expect(vm.state.summary!.totals.inflow, const Money.cents(1000));
    await vm.close();
  });

  test('refresh toggles isRefreshing and forces quotes', () async {
    ledger.emit(withAccount([btcBuy]));
    final vm = build()..start();
    await pumpEventQueue();
    final seen = <bool>[];
    final sub = vm.stream.listen((s) => seen.add(s.isRefreshing));
    await vm.refresh();
    await pumpEventQueue();
    await sub.cancel();
    expect(seen, containsAllInOrder([true, false]));
    expect(quotes.forced.last, isTrue);
    await vm.close();
  });

  test(
    'start refreshes quotes once and portfolio emissions propagate',
    () async {
      ledger.emit(withAccount([btcBuy]));
      final vm = build()..start();
      await pumpEventQueue();
      expect(quotes.refreshedWith, [
        ['bitcoin'],
      ]);
      quotes.emit({
        'bitcoin': Quote(
          coinId: 'bitcoin',
          priceBrl: Decimal.parse('200000'),
          quotedAtUtc: DateTime.utc(2026, 11, 30, 14),
        ),
      });
      await pumpEventQueue();
      expect(vm.state.portfolio.total, const Money.cents(200000));
      expect(vm.state, isA<DashboardState>());
      await vm.close();
    },
  );

  test('refreshes quotes when holdings appear after the first sync', () async {
    final vm = build()..start();
    ledger.emit(withAccount());
    await pumpEventQueue();
    expect(quotes.refreshedWith, isEmpty);
    ledger.emit(withAccount([btcBuy]));
    await pumpEventQueue();
    expect(quotes.refreshedWith, [
      ['bitcoin'],
    ]);
    ledger.emit(withAccount([btcBuy, buildTransaction(id: 'z')]));
    await pumpEventQueue();
    expect(quotes.refreshedWith, hasLength(1));
    await vm.close();
  });
}
