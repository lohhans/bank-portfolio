import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/domain/entities/investment_portfolio.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';

import '../../helpers/builders.dart';

var _seq = 0;

Transaction buy(
  String coin,
  String qty,
  int cents, {
  DateTime? at,
  String? id,
  TransactionStatus status = TransactionStatus.completed,
}) => _trade(coin, qty, cents, buy: true, at: at, id: id, status: status);

Transaction sell(
  String coin,
  String qty,
  int cents, {
  DateTime? at,
  String? id,
  TransactionStatus status = TransactionStatus.completed,
}) => _trade(coin, qty, cents, buy: false, at: at, id: id, status: status);

Transaction _trade(
  String coin,
  String qty,
  int cents, {
  required bool buy,
  DateTime? at,
  String? id,
  TransactionStatus status = TransactionStatus.completed,
}) {
  _seq++;
  return buildTransaction(
    id: id ?? 'tx_${_seq.toString().padLeft(4, '0')}',
    cents: cents,
    direction: buy ? TransactionDirection.outflow : TransactionDirection.inflow,
    method: buy ? TransactionMethod.cryptoBuy : TransactionMethod.cryptoSell,
    status: status,
    occurredAt: at ?? DateTime.utc(2026, 11).add(Duration(minutes: _seq)),
    crypto: CryptoTrade(
      coinId: coin,
      quantity: Decimal.parse(qty),
      unitPriceBrl: Decimal.one,
    ),
  );
}

Quote quote(String coin, String price) => Quote(
  coinId: coin,
  priceBrl: Decimal.parse(price),
  quotedAtUtc: DateTime.utc(2026, 11, 30, 15),
);

CoinPosition only(List<Transaction> txs) =>
    LedgerCalculator.coinPositions(txs).single;

void main() {
  test('single buy', () {
    final p = only([buy('bitcoin', '0.01', 300000)]);
    expect(p.coinId, 'bitcoin');
    expect(p.quantity, Decimal.parse('0.01'));
    expect(p.cost, const Money.cents(300000));
    expect(p.realized, Money.zero);
    expect(p.averagePrice, Decimal.parse('300000'));
    expect(p.isOpen, isTrue);
  });

  test('two buys average the price', () {
    final p = only([
      buy('bitcoin', '0.01', 300000),
      buy('bitcoin', '0.01', 400000),
    ]);
    expect(p.averagePrice, Decimal.parse('350000'));
    expect(p.cost, const Money.cents(700000));
  });

  test('partial sell keeps average and realizes P&L', () {
    final p = only([
      buy('bitcoin', '0.01', 300000),
      buy('bitcoin', '0.01', 400000),
      sell('bitcoin', '0.01', 450000),
    ]);
    expect(p.realized, const Money.cents(100000));
    expect(p.cost, const Money.cents(350000));
    expect(p.quantity, Decimal.parse('0.01'));
    expect(p.averagePrice, Decimal.parse('350000'));
  });

  test('full sell closes with zero cost', () {
    final p = only([
      buy('ethereum', '1', 1000000),
      sell('ethereum', '1', 900000),
    ]);
    expect(p.isOpen, isFalse);
    expect(p.cost, Money.zero);
    expect(p.realized, const Money.cents(-100000));
    expect(p.averagePrice, isNull);
  });

  test('rebuy after full sell starts a fresh average', () {
    final p = only([
      buy('ethereum', '1', 1000000),
      sell('ethereum', '1', 1200000),
      buy('ethereum', '2', 3000000),
    ]);
    expect(p.averagePrice, Decimal.parse('15000'));
    expect(p.cost, const Money.cents(3000000));
    expect(p.realized, const Money.cents(200000));
  });

  test('sell larger than position is skipped and counted', () {
    final p = only([buy('solana', '1', 100000), sell('solana', '2', 300000)]);
    expect(p.skippedSells, 1);
    expect(p.quantity, Decimal.one);
    expect(p.cost, const Money.cents(100000));
    expect(p.realized, Money.zero);
  });

  test('sell before any buy is skipped', () {
    final at = DateTime.utc(2026, 11, 2);
    final p = only([
      buy('solana', '1', 100000, at: at),
      sell('solana', '1', 120000, at: at.subtract(const Duration(days: 1))),
    ]);
    expect(p.skippedSells, 1);
    expect(p.isOpen, isTrue);
  });

  test('same instant orders by id', () {
    final at = DateTime.utc(2026, 11, 2);
    // Newest-first input like the ledger; 'a' (buy) runs before 'b' (sell).
    final p = only([
      sell('solana', '1', 150000, at: at, id: 'b'),
      buy('solana', '1', 100000, at: at, id: 'a'),
    ]);
    expect(p.skippedSells, 0);
    expect(p.realized, const Money.cents(50000));
    expect(p.isOpen, isFalse);
  });

  test('pending, failed and reversed trades are ignored', () {
    final p = only([
      buy('bitcoin', '1', 100000),
      buy('bitcoin', '1', 999, status: TransactionStatus.pending),
      buy('bitcoin', '1', 999, status: TransactionStatus.failed),
      sell('bitcoin', '1', 999, status: TransactionStatus.reversed),
    ]);
    expect(p.quantity, Decimal.one);
    expect(p.cost, const Money.cents(100000));
  });

  test('rounding of released cost is half-even to cents', () {
    final p = only([buy('bitcoin', '3', 10000), sell('bitcoin', '1', 4000)]);
    expect(p.cost, const Money.cents(6667));
    expect(p.realized, const Money.cents(667));
  });

  test('non-crypto transactions are ignored', () {
    expect(LedgerCalculator.coinPositions([buildTransaction()]), isEmpty);
  });

  test('positions are sorted by coin id', () {
    final ids = LedgerCalculator.coinPositions([
      buy('solana', '1', 1),
      buy('bitcoin', '1', 1),
    ]).map((p) => p.coinId);
    expect(ids, ['bitcoin', 'solana']);
  });

  group('valuation', () {
    test('value, unrealized and percent with a quote', () {
      final p = LedgerCalculator.investmentPortfolio(
        [
          only([buy('bitcoin', '0.01', 300000)]),
        ],
        {'bitcoin': quote('bitcoin', '354610.12')},
      ).open.single;
      expect(p.value, const Money.cents(354610));
      expect(p.unrealized, const Money.cents(54610));
      expect(p.unrealizedPercent, Decimal.parse('18.2'));
    });

    test('portfolio totals, ordering and allocation sum to 10000', () {
      final positions = LedgerCalculator.coinPositions([
        buy('bitcoin', '1', 100000),
        buy('ethereum', '1', 100000),
        buy('solana', '1', 100000),
        buy('cardano', '1', 50000),
        sell('cardano', '1', 60000),
      ]);
      final portfolio = LedgerCalculator.investmentPortfolio(positions, {
        'bitcoin': quote('bitcoin', '1000'),
        'ethereum': quote('ethereum', '1000'),
        'solana': quote('solana', '2000'),
      });
      expect(portfolio.open.map((p) => p.coinId), [
        'solana',
        'bitcoin',
        'ethereum',
      ]);
      expect(portfolio.closed.map((p) => p.coinId), ['cardano']);
      expect(portfolio.value, const Money.cents(400000));
      expect(portfolio.cost, const Money.cents(300000));
      expect(portfolio.unrealized, const Money.cents(100000));
      expect(portfolio.realized, const Money.cents(10000));
      expect(portfolio.unrealizedPercent, Decimal.parse('33.33'));
      final allocation = portfolio.allocationBasisPoints;
      expect(allocation, {'solana': 5000, 'bitcoin': 2500, 'ethereum': 2500});
      expect(allocation.values.reduce((a, b) => a + b), 10000);
      expect(portfolio.isPartial, isFalse);
    });

    test('allocation remainder goes to the largest position', () {
      final portfolio = LedgerCalculator.investmentPortfolio(
        LedgerCalculator.coinPositions([
          buy('bitcoin', '1', 1),
          buy('ethereum', '1', 1),
          buy('solana', '1', 1),
        ]),
        {
          'bitcoin': quote('bitcoin', '1'),
          'ethereum': quote('ethereum', '1'),
          'solana': quote('solana', '1.01'),
        },
      );
      final allocation = portfolio.allocationBasisPoints;
      expect(allocation.values.reduce((a, b) => a + b), 10000);
      expect(allocation['solana'], 3356);
    });

    test('position without quote makes portfolio partial and keeps cost', () {
      final portfolio = LedgerCalculator.investmentPortfolio(
        LedgerCalculator.coinPositions([
          buy('bitcoin', '1', 100000),
          buy('solana', '1', 50000),
        ]),
        {'bitcoin': quote('bitcoin', '1200')},
      );
      expect(portfolio.isPartial, isTrue);
      final solana = portfolio.open.firstWhere((p) => p.coinId == 'solana');
      expect(solana.value, isNull);
      expect(solana.unrealized, isNull);
      expect(solana.unrealizedPercent, isNull);
      expect(solana.cost, const Money.cents(50000));
      expect(portfolio.cost, const Money.cents(150000));
      expect(portfolio.value, const Money.cents(120000));
      expect(portfolio.unrealized, const Money.cents(20000));
      expect(portfolio.allocationBasisPoints, {'bitcoin': 10000});
      expect(portfolio.oldestQuoteAtUtc, DateTime.utc(2026, 11, 30, 15));
    });

    test('empty ledger is empty', () {
      final portfolio = LedgerCalculator.investmentPortfolio(
        const [],
        const {},
      );
      expect(portfolio.isEmpty, isTrue);
      expect(portfolio.value, Money.zero);
      expect(portfolio.unrealizedPercent, isNull);
      expect(portfolio.allocationBasisPoints, isEmpty);
      expect(portfolio, InvestmentPortfolio.empty);
    });
  });

  test('home holdings agree with positions when a sell is inconsistent', () {
    final txs = [
      buy('bitcoin', '1', 100000),
      sell('bitcoin', '2', 300000),
      buy('bitcoin', '1.5', 150000),
    ];
    expect(
      LedgerCalculator.holdings(txs).single.quantity,
      LedgerCalculator.coinPositions(txs).single.quantity,
    );
    expect(
      LedgerCalculator.holdings(txs).single.quantity,
      Decimal.parse('2.5'),
    );
  });
}
