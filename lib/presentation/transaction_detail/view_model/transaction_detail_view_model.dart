import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/use_cases/watch_quote.dart';
import 'package:lastro/domain/use_cases/watch_transaction.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_state.dart';

/// Detalhe de uma transação lida do banco local (mesma fonte do extrato).
class TransactionDetailViewModel extends Cubit<TransactionDetailState> {
  new({required this._watchTransaction, required this._watchQuote})
    : super(const TransactionDetailState());

  /// Mesmo formato aceito pela API; ids fora dele nem chegam ao banco.
  static final idPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  final WatchTransaction _watchTransaction;
  final WatchQuote _watchQuote;
  StreamSubscription<Transaction?>? _txSub;
  StreamSubscription<Quote?>? _quoteSub;

  void start(String id) {
    if (!idPattern.hasMatch(id)) {
      emit(
        const TransactionDetailState(status: ViewStatus.ready, notFound: true),
      );
      return;
    }
    emit(const TransactionDetailState(status: ViewStatus.loading));
    _txSub = _watchTransaction(id).listen(_onTransaction);
  }

  void _onTransaction(Transaction? t) {
    if (t == null) {
      emit(
        const TransactionDetailState(status: ViewStatus.ready, notFound: true),
      );
      return;
    }
    emit(
      TransactionDetailState(
        status: ViewStatus.ready,
        transaction: t,
        currentQuote: state.currentQuote,
      ),
    );
    final coin = t.crypto?.coinId;
    if (coin != null && _quoteSub == null) {
      _quoteSub = _watchQuote(coin).listen(
        (q) => emit(
          TransactionDetailState(
            status: state.status,
            transaction: state.transaction,
            currentQuote: q,
          ),
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _txSub?.cancel();
    await _quoteSub?.cancel();
    await super.close();
  }
}
