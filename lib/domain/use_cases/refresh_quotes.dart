import 'package:lastro/core/result.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';

/// Atualiza as cotações só das moedas que o usuário possui.
class RefreshQuotes {
  new({required this._ledger, required this._quotes});

  final LedgerRepository _ledger;
  final QuoteRepository _quotes;

  Future<Result<void>> call({bool force = false}) async {
    final ledger = await _ledger.watchLedger().first;
    final ids = LedgerCalculator.holdings(
      ledger.transactions,
    ).map((h) => h.coinId).toList()..sort();
    if (ids.isEmpty) return const Ok(null);
    return await _quotes.refresh(ids, force: force);
  }
}
