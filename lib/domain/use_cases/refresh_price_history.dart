import 'package:lastro/core/result.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/repositories/price_history_repository.dart';

class RefreshPriceHistory {
  new(this._histories);

  final PriceHistoryRepository _histories;

  Future<Result<void>> call(
    String coinId,
    CryptoRange range, {
    bool force = false,
  }) => _histories.refresh(coinId, range, force: force);
}
