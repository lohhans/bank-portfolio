import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/remote/bank_api/dtos.dart';
import 'package:lastro/domain/entities/account.dart';
import 'package:lastro/domain/money.dart';

abstract final class AccountMapper {
  static AccountsCompanion toCompanion(AccountDto dto) =>
      AccountsCompanion.insert(
        id: dto.id,
        holderName: dto.holderName,
        openingBalanceCents: dto.openingBalanceCents,
        openingBalanceAtMs: dto.openingBalanceAtUtc.millisecondsSinceEpoch,
      );

  static Account toEntity(AccountRow row) => Account(
    id: row.id,
    holderName: row.holderName,
    openingBalance: Money.cents(row.openingBalanceCents),
    openingBalanceAt: DateTime.fromMillisecondsSinceEpoch(
      row.openingBalanceAtMs,
      isUtc: true,
    ),
  );
}
