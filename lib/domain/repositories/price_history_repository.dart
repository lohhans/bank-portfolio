import 'package:lastro/core/result.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/price_history.dart';

/// Histórico de preço por moeda e período, com cache local.
abstract interface class PriceHistoryRepository {
  /// Último histórico salvo (`null` se nunca buscado).
  Stream<PriceHistory?> watch(String coinId, CryptoRange range);

  /// Busca de novo se o salvo venceu ([CryptoRange.ttl]) ou com [force].
  /// Uma busca de outra moeda ou período cancela a anterior.
  Future<Result<void>> refresh(
    String coinId,
    CryptoRange range, {
    bool force = false,
  });
}
