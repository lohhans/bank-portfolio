import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/entities/account.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

import '../../helpers/builders.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));
var _seq = 0;

Transaction inflow(
  int cents, {
  TransactionStatus status = TransactionStatus.completed,
  DateTime? at,
  String? id,
}) => buildTransaction(
  id: id ?? 'tx_${_seq++}',
  cents: cents,
  status: status,
  occurredAt: at,
);

Transaction outflow(
  int cents, {
  TransactionStatus status = TransactionStatus.completed,
  DateTime? at,
}) => buildTransaction(
  id: 'tx_${_seq++}',
  cents: cents,
  direction: TransactionDirection.outflow,
  status: status,
  occurredAt: at,
);

Transaction trade(
  String coin,
  String qty, {
  required bool buy,
  TransactionStatus status = TransactionStatus.completed,
}) => buildTransaction(
  id: 'tx_${_seq++}',
  cents: 10000,
  direction: buy ? TransactionDirection.outflow : TransactionDirection.inflow,
  method: buy ? TransactionMethod.cryptoBuy : TransactionMethod.cryptoSell,
  status: status,
  crypto: CryptoTrade(
    coinId: coin,
    quantity: Decimal.parse(qty),
    unitPriceBrl: Decimal.parse('1000'),
  ),
);

final Account account = buildAccount(
  openingCents: 500000,
  openingAt: DateTime.utc(2025, 12),
);
final range = DateRange(
  DateTime.utc(2026, 11, 24, 3),
  DateTime.utc(2026, 12, 1, 3),
);
final wideRange = DateRange(DateTime.utc(2000), DateTime.utc(2100));

void main() {
  test(
    'balance = opening + completed in - completed out; other statuses ignored',
    () {
      final txs = [
        inflow(100000),
        outflow(30000),
        outflow(12000, status: TransactionStatus.pending),
        outflow(23140, status: TransactionStatus.failed),
        inflow(8990, status: TransactionStatus.reversed),
      ];
      expect(
        LedgerCalculator.availableBalance(account, txs),
        const Money.cents(570000),
      );
    },
  );

  test('transactions before openingBalanceAt are ignored', () {
    expect(
      LedgerCalculator.availableBalance(account, [
        inflow(999, at: DateTime.utc(2025, 11, 30)),
      ]),
      const Money.cents(500000),
    );
  });

  test('no transactions keeps opening balance and zero totals', () {
    expect(
      LedgerCalculator.availableBalance(account, const []),
      const Money.cents(500000),
    );
    expect(LedgerCalculator.totals(const [], range), PeriodTotals.zero);
  });

  group('balanceBreakdown', () {
    test('explains every part of the available balance', () {
      final txs = [
        inflow(100000),
        inflow(20000),
        outflow(30000),
        inflow(5000, status: TransactionStatus.pending),
        outflow(12000, status: TransactionStatus.pending),
        outflow(23140, status: TransactionStatus.failed),
        inflow(8990, status: TransactionStatus.reversed),
        inflow(999, at: DateTime.utc(2025, 11, 30)),
      ];
      final b = LedgerCalculator.balanceBreakdown(account, txs);
      expect(b.openingBalance, const Money.cents(500000));
      expect(b.openingBalanceAt, DateTime.utc(2025, 12));
      expect(b.completedInflow, const Money.cents(120000));
      expect(b.inflowCount, 2);
      expect(b.completedOutflow, const Money.cents(30000));
      expect(b.outflowCount, 1);
      expect(b.pendingNet, const Money.cents(-7000));
      expect(b.pendingCount, 2);
      expect(b.notCountedCount, 2);
      expect(b.beforeOpeningCount, 1);
      expect(b.available, const Money.cents(590000));
      expect(b.available, LedgerCalculator.availableBalance(account, txs));
    });

    test('without an account everything is zero', () {
      final b = LedgerCalculator.balanceBreakdown(null, [inflow(1000)]);
      expect(b.openingBalanceAt, isNull);
      expect(b.available, Money.zero);
      expect(b.inflowCount, 0);
    });
  });

  test('pendingNet sums only pending', () {
    expect(
      LedgerCalculator.pendingNet([
        inflow(5000, status: TransactionStatus.pending),
        outflow(12000, status: TransactionStatus.pending),
        outflow(999),
      ]),
      const Money.cents(-7000),
    );
  });

  test('netCompleted ignores non-completed', () {
    expect(
      LedgerCalculator.netCompleted([
        inflow(1000),
        outflow(300),
        outflow(50, status: TransactionStatus.failed),
      ]),
      const Money.cents(700),
    );
  });

  test('totals use only completed inside the half-open range', () {
    final t = LedgerCalculator.totals([
      inflow(1000, at: DateTime.utc(2026, 11, 25)),
      outflow(400, at: DateTime.utc(2026, 11, 26)),
      inflow(50, at: range.endUtc),
      inflow(
        70,
        at: DateTime.utc(2026, 11, 25),
        status: TransactionStatus.pending,
      ),
    ], range);
    expect(t.inflow, const Money.cents(1000));
    expect(t.outflow, const Money.cents(400));
    expect(t.net, const Money.cents(600));
  });

  test('10k completed inflows total exactly', () {
    final txs = List.generate(10000, (i) => inflow(12345, id: 'v_$i'));
    expect(
      LedgerCalculator.totals(txs, wideRange).inflow,
      const Money.cents(123450000),
    );
  });

  test('daily series fills empty days and respects the local day', () {
    final s = LedgerCalculator.series(
      [inflow(1000, at: DateTime.utc(2026, 11, 30, 2, 30))],
      firstDay: const LocalDate(2026, 11, 24),
      lastDay: const LocalDate(2026, 11, 30),
      size: BucketSize.day,
      tz: brt,
    );
    expect(s, hasLength(7));
    expect(s.first.start, const LocalDate(2026, 11, 24));
    expect(
      s.firstWhere((b) => b.start == const LocalDate(2026, 11, 29)).inflow,
      const Money.cents(1000),
    );
    expect(s.last.inflow, Money.zero);
  });

  test('weekly series for 90 days has 13 buckets', () {
    final s = LedgerCalculator.series(
      [outflow(500, at: DateTime.utc(2026, 11, 30, 15))],
      firstDay: const LocalDate(2026, 9, 2),
      lastDay: const LocalDate(2026, 11, 30),
      size: BucketSize.week,
      tz: brt,
    );
    expect(s, hasLength(13));
    expect(s[1].start, const LocalDate(2026, 9, 9));
    expect(s.last.outflow, const Money.cents(500));
  });

  test('holdings net completed buys and sells', () {
    final h = LedgerCalculator.holdings([
      trade('bitcoin', '0.002', buy: true),
      trade('bitcoin', '0.0006', buy: false),
      trade('ethereum', '1', buy: true, status: TransactionStatus.failed),
    ]);
    expect(h, [
      CryptoHolding(coinId: 'bitcoin', quantity: Decimal.parse('0.0014')),
    ]);
  });

  test('fully sold coin is omitted', () {
    expect(
      LedgerCalculator.holdings([
        trade('solana', '0.1', buy: true),
        trade('solana', '0.1', buy: false),
      ]),
      isEmpty,
    );
  });

  test('portfolio values known quotes and flags missing ones', () {
    final quotedAt = DateTime.utc(2026, 11, 30, 17, 32);
    final p = LedgerCalculator.portfolio(
      [
        CryptoHolding(coinId: 'bitcoin', quantity: Decimal.parse('0.0014')),
        CryptoHolding(coinId: 'ethereum', quantity: Decimal.parse('0.31')),
      ],
      {
        'bitcoin': Quote(
          coinId: 'bitcoin',
          priceBrl: Decimal.parse('354610.00'),
          quotedAtUtc: quotedAt,
        ),
      },
    );
    expect(p.positions.first.value, const Money.cents(49645));
    expect(p.positions.last.value, isNull);
    expect(p.total, const Money.cents(49645));
    expect(p.isPartial, isTrue);
    expect(p.oldestQuoteAtUtc, quotedAt);
  });

  test('empty portfolio is not partial', () {
    expect(CryptoPortfolio.empty.isPartial, isFalse);
    expect(CryptoPortfolio.empty.total, Money.zero);
  });
}
