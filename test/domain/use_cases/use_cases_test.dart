import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/services/biometric_authenticator.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:lastro/domain/use_cases/fetch_statement_page.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/reveal_balance.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_crypto_portfolio.dart';
import 'package:lastro/domain/use_cases/watch_dashboard_summary.dart';
import 'package:lastro/domain/use_cases/watch_quote.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/domain/use_cases/watch_transaction.dart';

import '../../helpers/builders.dart';
import '../../helpers/fakes.dart';
import '../../helpers/fixed_clock.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));

Transaction cryptoBuy(String id, String coin, String qty) => buildTransaction(
  id: id,
  direction: TransactionDirection.outflow,
  method: TransactionMethod.cryptoBuy,
  crypto: CryptoTrade(
    coinId: coin,
    quantity: Decimal.parse(qty),
    unitPriceBrl: Decimal.parse('1000'),
  ),
);

void main() {
  group('WatchDashboardSummary', () {
    test('computes balance, pending, totals, series and 5 recent', () async {
      final clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
      final ledger = FakeLedgerRepository()
        ..emit(
          Ledger(
            account: buildAccount(openingCents: 100000),
            transactions: [
              for (var i = 0; i < 6; i++)
                buildTransaction(
                  id: 'in_$i',
                  occurredAt: DateTime.utc(2026, 11, 30, 12 - i),
                ),
              buildTransaction(
                id: 'pend',
                cents: 500,
                direction: TransactionDirection.outflow,
                status: TransactionStatus.pending,
                occurredAt: DateTime.utc(2026, 11, 29),
              ),
            ],
          ),
        );
      final summary = await WatchDashboardSummary(
        ledger: ledger,
        clock: clock,
        tz: brt,
      )(const PresetPeriod(PeriodPreset.last7Days)).first;
      expect(summary.availableBalance, const Money.cents(106000));
      expect(summary.pendingNet, const Money.cents(-500));
      expect(
        summary.totals,
        const PeriodTotals(inflow: Money.cents(6000), outflow: Money.zero),
      );
      expect(summary.series, hasLength(7));
      expect(summary.recent.map((t) => t.id), [
        'in_0',
        'in_1',
        'in_2',
        'in_3',
        'in_4',
      ]);
    });

    test(
      'without an account the balance is zero and account is null',
      () async {
        final ledger = FakeLedgerRepository()..emit(const Ledger());
        final summary = await WatchDashboardSummary(
          ledger: ledger,
          clock: FixedClock(DateTime.utc(2026, 11, 30)),
          tz: brt,
        )(Period.defaultPeriod).first;
        expect(summary.account, isNull);
        expect(summary.availableBalance, Money.zero);
      },
    );

    test('recomputes "today" on every emission (midnight)', () async {
      final clock = FixedClock(DateTime.utc(2026, 12, 1, 2, 59));
      final ledger = FakeLedgerRepository();
      final results = <DashboardSummary>[];
      final sub = WatchDashboardSummary(ledger: ledger, clock: clock, tz: brt)(
        const PresetPeriod(PeriodPreset.last7Days),
      ).listen(results.add);
      final data = Ledger(
        account: buildAccount(),
        transactions: [
          buildTransaction(occurredAt: DateTime.utc(2026, 12, 1, 3, 0, 30)),
        ],
      );
      ledger.emit(data);
      await pumpEventQueue();
      clock.set(DateTime.utc(2026, 12, 1, 3, 1));
      ledger.emit(data);
      await pumpEventQueue();
      await sub.cancel();
      expect(results.map((s) => s.totals.inflow), [
        Money.zero,
        const Money.cents(1000),
      ]);
    });
  });

  test('FetchStatementPage resolves the range from clock and tz', () async {
    final ledger = FakeLedgerRepository();
    await FetchStatementPage(
      ledger: ledger,
      clock: FixedClock(DateTime.utc(2026, 11, 30, 15)),
      tz: brt,
    )(
      const TransactionFilter(period: PresetPeriod(PeriodPreset.last7Days)),
      limit: 45,
    );
    expect(
      ledger.fetchCalls.single.range,
      DateRange(DateTime.utc(2026, 11, 24, 3), DateTime.utc(2026, 12, 1, 3)),
    );
    expect(ledger.fetchCalls.single.limit, 45);
  });

  test('needsSync', () {
    final now = DateTime.utc(2026, 11, 30, 12);
    expect(const SyncStatus().needsSync(now), isTrue);
    expect(
      SyncStatus(lastSyncedAtUtc: now.subtract(const Duration(minutes: 4)))
          .needsSync(now),
      isFalse,
    );
    expect(
      SyncStatus(lastSyncedAtUtc: now.subtract(const Duration(minutes: 5)))
          .needsSync(now),
      isTrue,
    );
    expect(
      SyncStatus(
        lastSyncedAtUtc: now,
        lastFailure: const OfflineFailure(),
      ).needsSync(now),
      isTrue,
    );
  });

  test('SyncLedger and WatchSyncStatus delegate to the repository', () async {
    final sync = FakeSyncRepository();
    expect((await SyncLedger(sync)()).isOk, isTrue);
    expect(sync.calls, 1);
    expect(await WatchSyncStatus(sync)().first, const SyncStatus());
  });

  group('quotes', () {
    test('RefreshQuotes asks for held coins sorted', () async {
      final ledger = FakeLedgerRepository()
        ..emit(
          Ledger(
            account: buildAccount(),
            transactions: [
              cryptoBuy('a', 'ethereum', '1'),
              cryptoBuy('b', 'bitcoin', '0.1'),
            ],
          ),
        );
      final quotes = FakeQuoteRepository();
      await RefreshQuotes(ledger: ledger, quotes: quotes)(force: true);
      expect(quotes.refreshedWith, [
        ['bitcoin', 'ethereum'],
      ]);
      expect(quotes.forced, [true]);
    });

    test('RefreshQuotes without holdings does not call the API', () async {
      final ledger = FakeLedgerRepository()
        ..emit(Ledger(account: buildAccount()));
      final quotes = FakeQuoteRepository();
      final result = await RefreshQuotes(ledger: ledger, quotes: quotes)();
      expect(result.isOk, isTrue);
      expect(quotes.refreshedWith, isEmpty);
    });

    test('WatchCryptoPortfolio combines holdings and quotes', () async {
      final ledger = FakeLedgerRepository()
        ..emit(
          Ledger(
            account: buildAccount(),
            transactions: [cryptoBuy('a', 'bitcoin', '0.5')],
          ),
        );
      final quotes = FakeQuoteRepository()
        ..current = {
          'bitcoin': Quote(
            coinId: 'bitcoin',
            priceBrl: Decimal.parse('100'),
            quotedAtUtc: DateTime.utc(2026, 11, 30),
          ),
        };
      final p = await WatchCryptoPortfolio(
        ledger: ledger,
        quotes: quotes,
      )().first;
      expect(p.total, const Money.cents(5000));
      expect(p.isPartial, isFalse);
    });

    test('WatchQuote emits the quote for one coin', () async {
      final quote = Quote(
        coinId: 'solana',
        priceBrl: Decimal.parse('980.25'),
        quotedAtUtc: DateTime.utc(2026, 11, 30),
      );
      final quotes = FakeQuoteRepository()..current = {'solana': quote};
      expect(await WatchQuote(quotes)('solana').first, quote);
      expect(await WatchQuote(quotes)('bitcoin').first, isNull);
    });
  });

  group('RevealBalance', () {
    Future<(Result<void>, FakePreferencesRepository)> reveal(
      AuthOutcome outcome,
    ) async {
      final prefs = FakePreferencesRepository()..hidden = true;
      final result = await RevealBalance(
        authenticator: FakeBiometricAuthenticator(outcome),
        preferences: prefs,
      )(reason: 'Exibir saldo');
      return (result, prefs);
    }

    test('success unhides', () async {
      final (result, prefs) = await reveal(AuthOutcome.success);
      expect(result.isOk, isTrue);
      expect(prefs.hidden, isFalse);
    });

    test('unavailable unhides without auth', () async {
      final (result, prefs) = await reveal(AuthOutcome.unavailable);
      expect(result.isOk, isTrue);
      expect(prefs.hidden, isFalse);
    });

    test('cancelled keeps hidden and reports BiometricFailure', () async {
      final (result, prefs) = await reveal(AuthOutcome.cancelledOrFailed);
      expect(result.failureOrNull, const BiometricFailure());
      expect(prefs.hidden, isTrue);
    });
  });

  test('WatchTransaction forwards the repository stream', () async {
    final ledger = FakeLedgerRepository();
    final tx = buildTransaction(id: 'tx_9');
    final next = WatchTransaction(ledger)('tx_9').first;
    ledger.transactionController('tx_9').add(tx);
    expect(await next, tx);
  });
}
