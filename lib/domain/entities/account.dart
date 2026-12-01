import 'package:equatable/equatable.dart';
import 'package:lastro/domain/money.dart';

/// Conta do usuário. O saldo de abertura é um retrato em [openingBalanceAt].
class Account extends Equatable {
  const new({
    required this.id,
    required this.holderName,
    required this.openingBalance,
    required this.openingBalanceAt,
  });

  final String id;
  final String holderName;
  final Money openingBalance;
  final DateTime openingBalanceAt;

  @override
  List<Object?> get props => [id, holderName, openingBalance, openingBalanceAt];
}
