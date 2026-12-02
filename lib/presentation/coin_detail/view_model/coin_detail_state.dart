import 'package:equatable/equatable.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/coin_detail.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/presentation/shared/view_status.dart';

class CoinDetailState extends Equatable {
  const new({
    this.status = ViewStatus.initial,
    this.detail,
    this.failure,
    this.range = CryptoRange.month,
    this.historyStatus = ViewStatus.initial,
    this.history,
    this.historyFailure,
    this.rateLimitedUntil,
    this.quoteFailure,
  });

  final ViewStatus status;
  final CoinDetail? detail;

  /// Motivo da tela de erro (moeda desconhecida).
  final Failure? failure;

  final CryptoRange range;

  /// Situação do gráfico, independente do resto da tela.
  final ViewStatus historyStatus;

  /// Histórico exibido. Durante a troca de período continua o anterior,
  /// esmaecido, até o novo chegar.
  final PriceHistory? history;
  final Failure? historyFailure;

  /// Fim da espera depois de um 429 da CoinGecko; `null` sem limite.
  final DateTime? rateLimitedUntil;

  /// Falha da última atualização das cotações (dados em cache na tela).
  final FailureEvent? quoteFailure;

  @override
  List<Object?> get props => [
    status,
    detail,
    failure,
    range,
    historyStatus,
    history,
    historyFailure,
    rateLimitedUntil,
    quoteFailure,
  ];
}
