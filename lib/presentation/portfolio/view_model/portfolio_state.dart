import 'package:equatable/equatable.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/investment_portfolio.dart';
import 'package:lastro/presentation/shared/view_status.dart';

class PortfolioState extends Equatable {
  const new({
    this.status = ViewStatus.initial,
    this.portfolio = InvestmentPortfolio.empty,
    this.rateLimitedUntil,
    this.failure,
    this.quoteFailure,
  });

  final ViewStatus status;
  final InvestmentPortfolio portfolio;

  /// Fim da espera depois de um 429 da CoinGecko; `null` sem limite.
  final DateTime? rateLimitedUntil;

  /// Motivo da tela de erro (carteira vazia e atualização com falha).
  final Failure? failure;

  /// Falha da última atualização das cotações (dados em cache na tela).
  final FailureEvent? quoteFailure;

  @override
  List<Object?> get props => [
    status,
    portfolio,
    rateLimitedUntil,
    failure,
    quoteFailure,
  ];
}
