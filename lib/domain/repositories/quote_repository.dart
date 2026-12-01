import 'package:lastro/core/result.dart';
import 'package:lastro/domain/entities/quote.dart';

/// Cotações cripto com cache local.
abstract interface class QuoteRepository {
  Stream<Map<String, Quote>> watchQuotes();

  /// Atualiza as cotações; sem [force], respeita a validade do cache.
  Future<Result<void>> refresh(List<String> coinIds, {bool force = false});
}
