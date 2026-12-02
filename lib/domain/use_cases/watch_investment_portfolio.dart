import 'package:lastro/domain/entities/investment_portfolio.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';
import 'package:rxdart/rxdart.dart';

/// Carteira de investimentos avaliada com as cotações em cache.
class WatchInvestmentPortfolio {
  new({required this._ledger, required this._quotes});

  final LedgerRepository _ledger;
  final QuoteRepository _quotes;

  Stream<InvestmentPortfolio> call() => Rx.combineLatest2(
    _ledger.watchLedger().map(
      (l) => LedgerCalculator.coinPositions(l.transactions),
    ),
    _quotes.watchQuotes(),
    LedgerCalculator.investmentPortfolio,
  );
}
