import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';
import 'package:rxdart/rxdart.dart';

/// Carteira cripto avaliada com as cotações em cache.
class WatchCryptoPortfolio {
  new({required this._ledger, required this._quotes});

  final LedgerRepository _ledger;
  final QuoteRepository _quotes;

  Stream<CryptoPortfolio> call() => Rx.combineLatest2(
    _ledger.watchLedger().map((l) => LedgerCalculator.holdings(l.transactions)),
    _quotes.watchQuotes(),
    LedgerCalculator.portfolio,
  );
}
