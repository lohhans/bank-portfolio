import 'package:lastro/domain/entities/coin_detail.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';
import 'package:rxdart/rxdart.dart';

/// Posição, cotação e operações de uma moeda.
class WatchCoinDetail {
  new({required this._ledger, required this._quotes});

  final LedgerRepository _ledger;
  final QuoteRepository _quotes;

  Stream<CoinDetail> call(String coinId) => Rx.combineLatest2(
    _ledger.watchLedger(),
    _quotes.watchQuotes(),
    (ledger, quotes) {
      final trades = [
        for (final t in ledger.transactions)
          if (t.crypto?.coinId == coinId) t,
      ];
      final quote = quotes[coinId];
      return CoinDetail(
        coinId: coinId,
        position: LedgerCalculator.coinPositions(trades).firstOrNull
            ?.withQuote(quote),
        quote: quote,
        trades: trades,
      );
    },
  ).distinct();
}
