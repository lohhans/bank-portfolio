import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';
import 'package:lastro/domain/money.dart';

enum TransactionDirection { inflow, outflow }

enum TransactionStatus { completed, pending, failed, reversed }

enum TransactionMethod {
  pix,
  ted,
  boleto,
  card,
  salary,
  cryptoBuy,
  cryptoSell,
  refund,
}

/// Outra parte de uma transferência.
class Counterparty extends Equatable {
  const new({required this.name, this.maskedDocument});

  final String name;
  final String? maskedDocument;

  @override
  List<Object?> get props => [name, maskedDocument];
}

/// Dados de uma compra ou venda de cripto no momento da execução.
class CryptoTrade extends Equatable {
  const new({
    required this.coinId,
    required this.quantity,
    required this.unitPriceBrl,
  });

  final String coinId;
  final Decimal quantity;
  final Decimal unitPriceBrl;

  @override
  List<Object?> get props => [coinId, quantity, unitPriceBrl];
}

/// Movimentação da conta. [amount] é sempre positivo; [direction] dá o sinal.
class Transaction extends Equatable {
  const new({
    required this.id,
    required this.description,
    required this.amount,
    required this.direction,
    required this.status,
    required this.method,
    required this.occurredAt,
    required this.updatedAt,
    this.counterparty,
    this.crypto,
  });

  final String id;
  final String description;
  final Money amount;
  final TransactionDirection direction;
  final TransactionStatus status;
  final TransactionMethod method;

  /// Instante em UTC.
  final DateTime occurredAt;

  /// Instante em UTC da última mudança (por exemplo, pendente → concluída).
  final DateTime updatedAt;
  final Counterparty? counterparty;
  final CryptoTrade? crypto;

  Money get signedAmount =>
      direction == TransactionDirection.inflow ? amount : -amount;

  /// Só transações concluídas afetam saldo e totais.
  bool get countsTowardBalance => status == TransactionStatus.completed;

  @override
  List<Object?> get props => [
    id,
    description,
    amount,
    direction,
    status,
    method,
    occurredAt,
    updatedAt,
    counterparty,
    crypto,
  ];
}

/// Posição para paginação por keyset: (`occurredAt` desc, `id` desc).
class TransactionCursor extends Equatable {
  const new({required this.occurredAtUtc, required this.id});

  final DateTime occurredAtUtc;
  final String id;

  @override
  List<Object?> get props => [occurredAtUtc, id];
}

/// Página do extrato; [next] é `null` quando não há mais itens.
class TransactionPage extends Equatable {
  const new({required this.items, this.next});

  final List<Transaction> items;
  final TransactionCursor? next;

  @override
  List<Object?> get props => [items, next];
}
