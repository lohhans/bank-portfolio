import 'package:equatable/equatable.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/presentation/shared/view_status.dart';

class TransactionDetailState extends Equatable {
  const new({
    this.status = ViewStatus.initial,
    this.transaction,
    this.currentQuote,
    this.notFound = false,
  });

  final ViewStatus status;
  final Transaction? transaction;

  /// Cotação atual da moeda, para comparar com a da execução.
  final Quote? currentQuote;
  final bool notFound;

  @override
  List<Object?> get props => [status, transaction, currentQuote, notFound];
}
