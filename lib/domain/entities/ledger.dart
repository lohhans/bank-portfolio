import 'package:equatable/equatable.dart';
import 'package:lastro/domain/entities/account.dart';
import 'package:lastro/domain/entities/transaction.dart';

/// Retrato completo da conta no banco local. [account] é `null` antes da
/// primeira sincronização; [transactions] vem em ordem decrescente de data.
class Ledger extends Equatable {
  const new({this.account, this.transactions = const []});

  final Account? account;
  final List<Transaction> transactions;

  @override
  List<Object?> get props => [account, transactions];
}
