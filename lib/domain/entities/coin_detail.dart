import 'package:equatable/equatable.dart';
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/transaction.dart';

/// Tudo o que o detalhe de uma moeda mostra a partir do banco local.
class CoinDetail extends Equatable {
  const new({
    required this.coinId,
    required this.trades,
    this.position,
    this.quote,
  });

  final String coinId;

  /// `null` quando não há operação concluída da moeda.
  final CoinPosition? position;
  final Quote? quote;

  /// Compras e vendas da moeda em qualquer situação, mais recentes primeiro.
  final List<Transaction> trades;

  /// A moeda existe para o app (tem posição, cotação ou operações).
  bool get isKnown => position != null || quote != null || trades.isNotEmpty;

  @override
  List<Object?> get props => [coinId, position, quote, trades];
}
