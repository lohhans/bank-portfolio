import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:lastro/core/text/normalize.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/remote/bank_api/dtos.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';

/// Converte entre formato de rede, linha do banco e entidade do domínio.
abstract final class TransactionMapper {
  static const Map<String, TransactionDirection> _directions = {
    'in': TransactionDirection.inflow,
    'out': TransactionDirection.outflow,
  };

  static const Map<String, TransactionMethod> _methods = {
    'pix': TransactionMethod.pix,
    'ted': TransactionMethod.ted,
    'boleto': TransactionMethod.boleto,
    'card': TransactionMethod.card,
    'salary': TransactionMethod.salary,
    'crypto_buy': TransactionMethod.cryptoBuy,
    'crypto_sell': TransactionMethod.cryptoSell,
    'refund': TransactionMethod.refund,
  };

  static String directionToWire(TransactionDirection d) =>
      _directions.entries.firstWhere((e) => e.value == d).key;

  static String statusToWire(TransactionStatus s) => s.name;

  static TransactionsCompanion toCompanion(TransactionDto dto) {
    final crypto = dto.crypto;
    return TransactionsCompanion.insert(
      id: dto.id,
      description: dto.description,
      descriptionNormalized: normalizeForSearch(dto.description),
      amountCents: dto.amountCents,
      direction: dto.direction,
      status: dto.status,
      method: dto.method,
      occurredAtMs: dto.occurredAt.millisecondsSinceEpoch,
      updatedAtMs: dto.updatedAt.millisecondsSinceEpoch,
      counterpartyName: Value(dto.counterpartyName),
      counterpartyDocument: Value(dto.counterpartyDocument),
      cryptoCoinId: Value(crypto?.coinId),
      cryptoQuantity: Value(crypto?.quantity.toString()),
      cryptoUnitPriceBrl: Value(crypto?.unitPriceBrl.toString()),
    );
  }

  static DateTime _utc(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  static Transaction toEntity(TransactionRow row) {
    final coin = row.cryptoCoinId;
    final quantity = row.cryptoQuantity;
    final price = row.cryptoUnitPriceBrl;
    final name = row.counterpartyName;
    return Transaction(
      id: row.id,
      description: row.description,
      amount: Money.cents(row.amountCents),
      direction: _directions[row.direction]!,
      status: TransactionStatus.values.byName(row.status),
      method: _methods[row.method]!,
      occurredAt: _utc(row.occurredAtMs),
      updatedAt: _utc(row.updatedAtMs),
      counterparty: name == null
          ? null
          : Counterparty(name: name, maskedDocument: row.counterpartyDocument),
      crypto: coin == null || quantity == null || price == null
          ? null
          : CryptoTrade(
              coinId: coin,
              quantity: Decimal.parse(quantity),
              unitPriceBrl: Decimal.parse(price),
            ),
    );
  }
}
