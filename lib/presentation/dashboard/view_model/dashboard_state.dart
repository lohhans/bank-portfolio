import 'package:equatable/equatable.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/presentation/shared/view_status.dart';

class DashboardState extends Equatable {
  const new({
    this.status = ViewStatus.initial,
    this.period = Period.defaultPeriod,
    this.summary,
    this.portfolio = CryptoPortfolio.empty,
    this.failure,
    this.isRefreshing = false,
    this.quoteFailure,
  });

  final ViewStatus status;
  final Period period;
  final DashboardSummary? summary;
  final CryptoPortfolio portfolio;

  /// Motivo da tela de erro quando ainda não há dados locais.
  final Failure? failure;
  final bool isRefreshing;

  /// Falha da última atualização das cotações (mostrada no card de cripto).
  final FailureEvent? quoteFailure;

  @override
  List<Object?> get props => [
    status,
    period,
    summary,
    portfolio,
    failure,
    isRefreshing,
    quoteFailure,
  ];
}
