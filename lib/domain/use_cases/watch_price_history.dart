import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/repositories/price_history_repository.dart';

class WatchPriceHistory {
  new(this._histories);

  final PriceHistoryRepository _histories;

  Stream<PriceHistory?> call(String coinId, CryptoRange range) =>
      _histories.watch(coinId, range);
}
