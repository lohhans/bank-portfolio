import 'package:lastro/domain/entities/account.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';

Transaction buildTransaction({
  String id = 'tx_1',
  int cents = 1000,
  TransactionDirection direction = TransactionDirection.inflow,
  TransactionStatus status = TransactionStatus.completed,
  TransactionMethod method = TransactionMethod.pix,
  DateTime? occurredAt,
  String description = 'Teste',
  Counterparty? counterparty,
  CryptoTrade? crypto,
}) {
  final at = occurredAt ?? DateTime.utc(2026, 11, 30, 12);
  return Transaction(
    id: id,
    description: description,
    amount: Money.cents(cents),
    direction: direction,
    status: status,
    method: method,
    occurredAt: at,
    updatedAt: at,
    counterparty: counterparty,
    crypto: crypto,
  );
}

Account buildAccount({int openingCents = 0, DateTime? openingAt}) => Account(
  id: 'acc_1',
  holderName: 'Ana Souza',
  openingBalance: Money.cents(openingCents),
  openingBalanceAt: openingAt ?? DateTime.utc(2025, 11, 30),
);
