import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';

/// Falha da última atualização de cotações (`null` depois de um sucesso).
class WatchQuoteFailure {
  new(this._quotes);

  final QuoteRepository _quotes;

  Stream<FailureEvent?> call() => _quotes.watchLastFailure();
}
