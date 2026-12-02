import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/watch_investment_portfolio.dart';
import 'package:lastro/domain/use_cases/watch_quote_failure.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_view_model.dart';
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

void main() {
  late FakeLedgerRepository ledger;
  late FakeQuoteRepository quotes;
  late FixedClock clock;

  setUp(() {
    ledger = FakeLedgerRepository();
    quotes = FakeQuoteRepository();
    clock = FixedClock(DateTime.utc(2026, 12, 1, 12));
  });

  PortfolioViewModel build() => PortfolioViewModel(
    watchPortfolio: WatchInvestmentPortfolio(ledger: ledger, quotes: quotes),
    refreshQuotes: RefreshQuotes(ledger: ledger, quotes: quotes),
    watchQuoteFailure: WatchQuoteFailure(quotes),
    clock: clock,
  );

  test('starts loading and requests quotes', () async {
    final vm = build()..start();
    expect(vm.state.status, ViewStatus.loading);
    ledger.emit(Ledger(account: buildAccount(), transactions: [btcBuy()]));
    await pumpEventQueue();
    expect(quotes.refreshedWith, [
      ['bitcoin'],
    ]);
    await vm.close();
  });

  test('ready with cached data even if the refresh fails', () async {
    quotes.result = const Err(OfflineFailure());
    ledger.emit(Ledger(account: buildAccount(), transactions: [btcBuy()]));
    final vm = build()..start();
    quotes.emitFailure(FailureEvent(const OfflineFailure(), clock.nowUtc()));
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.ready);
    expect(vm.state.portfolio.open.single.coinId, 'bitcoin');
    expect(vm.state.portfolio.isPartial, isTrue);
    await vm.close();
  });

  test('failure only when empty and the refresh failed', () async {
    ledger.emit(Ledger(account: buildAccount()));
    final vm = build()..start();
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.ready);
    expect(vm.state.portfolio.isEmpty, isTrue);
    quotes.emitFailure(FailureEvent(const OfflineFailure(), clock.nowUtc()));
    await pumpEventQueue();
    expect(vm.state.status, ViewStatus.failure);
    expect(vm.state.failure, const OfflineFailure());
    await vm.close();
  });

  test('rate limit sets rateLimitedUntil; success clears it', () async {
    ledger.emit(Ledger(account: buildAccount(), transactions: [btcBuy()]));
    final vm = build()..start();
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
    quotes.emitFailure(null);
    await pumpEventQueue();
    expect(vm.state.rateLimitedUntil, isNull);
    await vm.close();
  });

  test('refresh and retry force quotes', () async {
    ledger.emit(Ledger(account: buildAccount(), transactions: [btcBuy()]));
    final vm = build()..start();
    await pumpEventQueue();
    await vm.refresh();
    await vm.retry();
    expect(quotes.forced, [false, true, true]);
    await vm.close();
  });

  test('exposes the quote failure and retry returns it', () async {
    ledger.emit(Ledger(account: buildAccount(), transactions: [btcBuy()]));
    final vm = build()..start();
    final event = FailureEvent(const OfflineFailure(), clock.nowUtc());
    quotes.emitFailure(event);
    await pumpEventQueue();
    expect(vm.state.quoteFailure, event);
    quotes.result = const Err(OfflineFailure());
    expect(await vm.retry(), const OfflineFailure());
    quotes.result = const Ok(null);
    expect(await vm.retry(), isNull);
    await vm.close();
  });
}
