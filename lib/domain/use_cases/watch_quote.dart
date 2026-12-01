import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';

class WatchQuote {
  new(this._quotes);

  final QuoteRepository _quotes;

  Stream<Quote?> call(String coinId) =>
      _quotes.watchQuotes().map((quotes) => quotes[coinId]).distinct();
}
