import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/use_cases/refresh_price_history.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/watch_coin_detail.dart';
import 'package:lastro/domain/use_cases/watch_price_history.dart';
import 'package:lastro/domain/use_cases/watch_quote_failure.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_view_model.dart';
import 'package:lastro/presentation/shared/view_status.dart';

import '../../helpers/builders.dart';
import '../../helpers/fakes.dart';
import '../../helpers/fixed_clock.dart';

Transaction btcBuy() => buildTransaction(
  id: 'b1',
  cents: 300000,
  direction: TransactionDirection.outflow,
  method: TransactionMethod.cryptoBuy,
  crypto: CryptoTrade(
    coinId: 'bitcoin',
    quantity: Decimal.parse('0.01'),
    unitPriceBrl: Decimal.parse('300000'),
  ),
);

PriceHistory history(CryptoRange range, String price) => PriceHistory(
  coinId: 'bitcoin',
  range: range,
  points: [PricePoint(DateTime.utc(2026), Decimal.parse(price))],
  fetchedAtUtc: DateTime.utc(2026),
);

void main() {
  late FakeLedgerRepository ledger;
  late FakeQuoteRepository quotes;
  late FakePriceHistoryRepository histories;
  late FixedClock clock;

  setUp(() {
    ledger = FakeLedgerRepository()
      ..emit(Ledger(account: buildAccount(), transactions: [btcBuy()]));
    quotes = FakeQuoteRepository();
    histories = FakePriceHistoryRepository();
    clock = FixedClock(DateTime.utc(2026, 12, 1, 12));
  });

  CoinDetailViewModel build() => CoinDetailViewModel(
    watchCoinDetail: WatchCoinDetail(ledger: ledger, quotes: quotes),
    watchPriceHistory: WatchPriceHistory(histories),
    refreshPriceHistory: RefreshPriceHistory(histories),
    refreshQuotes: RefreshQuotes(ledger: ledger, quotes: quotes),
    watchQuoteFailure: WatchQuoteFailure(quotes),
    clock: clock,
  );

  test('starts on 30d and loads history and quotes', () async {
    final vm = build()..start('bitcoin');
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.ready);
    expect(vm.state.range, CryptoRange.month);
    expect(histories.refreshed, [('bitcoin', CryptoRange.month, false)]);
    expect(quotes.refreshedWith, isNotEmpty);
    histories.emit(history(CryptoRange.month, '10'));
    await pumpEventQueue();
    expect(vm.state.historyStatus, ViewStatus.ready);
    expect(vm.state.history!.range, CryptoRange.month);
    await vm.close();
  });

  test('switching range keeps previous history while loading', () async {
    final vm = build()..start('bitcoin');
    histories.emit(history(CryptoRange.month, '10'));
    await pumpEventQueue();
    histories.pending[CryptoRange.week] = Completer<void>();
    vm.selectRange(CryptoRange.week);
    await pumpEventQueue();
    expect(vm.state.range, CryptoRange.week);
    expect(vm.state.historyStatus, ViewStatus.loading);
    expect(vm.state.history!.range, CryptoRange.month);
    histories.emit(history(CryptoRange.week, '7'));
    histories.pending[CryptoRange.week]!.complete();
    await pumpEventQueue();
    expect(vm.state.historyStatus, ViewStatus.ready);
    expect(vm.state.history!.range, CryptoRange.week);
    await vm.close();
  });

  test('only the last range result is applied', () async {
    final vm = build()..start('bitcoin');
    await pumpEventQueue();
    histories
      ..pending[CryptoRange.day] = Completer<void>()
      ..pending[CryptoRange.year] = Completer<void>()
      ..results[CryptoRange.day] = const Err(OfflineFailure());
    vm
      ..selectRange(CryptoRange.day)
      ..selectRange(CryptoRange.year);
    histories.emit(history(CryptoRange.year, '365'));
    histories.pending[CryptoRange.year]!.complete();
    await pumpEventQueue();
    histories.pending[CryptoRange.day]!.complete();
    await pumpEventQueue();
    expect(vm.state.range, CryptoRange.year);
    expect(vm.state.historyStatus, ViewStatus.ready);
    expect(vm.state.historyFailure, isNull);
    expect(vm.state.history!.range, CryptoRange.year);
    await vm.close();
  });

  test('history failure does not fail the screen', () async {
    histories.results[CryptoRange.month] = const Err(
      ParsingFailure('histórico'),
    );
    final vm = build()..start('bitcoin');
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.ready);
    expect(vm.state.historyStatus, ViewStatus.failure);
    expect(vm.state.historyFailure, const ParsingFailure('histórico'));
    histories.results.remove(CryptoRange.month);
    await vm.retryHistory();
    expect(histories.refreshed.last, ('bitcoin', CryptoRange.month, true));
    await vm.close();
  });

  test('unknown coin is not found', () async {
    final vm = build()..start('dogecoin');
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.failure);
    expect(vm.state.failure, const NotFoundFailure());
    await vm.close();
  });

  test('429 sets rateLimitedUntil', () async {
    final vm = build()..start('bitcoin');
    quotes.emitFailure(
      FailureEvent(
        const RateLimitedFailure(retryAfter: Duration(seconds: 5)),
        clock.nowUtc(),
      ),
    );
    await pumpEventQueue();
    expect(
      vm.state.rateLimitedUntil,
      clock.nowUtc().add(const Duration(seconds: 5)),
    );
    await vm.close();
  });

  test('refresh forces quotes and the current range', () async {
    final vm = build()..start('bitcoin');
    await pumpEventQueue();
    await vm.refresh();
    expect(quotes.forced.last, isTrue);
    expect(histories.refreshed.last, ('bitcoin', CryptoRange.month, true));
    await vm.close();
  });

  test('exposes the quote failure and retry returns it', () async {
    final vm = build()..start('bitcoin');
    final event = FailureEvent(const OfflineFailure(), clock.nowUtc());
    quotes.emitFailure(event);
    await pumpEventQueue();
    expect(vm.state.quoteFailure, event);
    quotes.result = const Err(OfflineFailure());
    expect(await vm.retry(), const OfflineFailure());
    await vm.close();
  });
}
