import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/investment_portfolio.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/watch_investment_portfolio.dart';
import 'package:lastro/domain/use_cases/watch_quote_failure.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_state.dart';
import 'package:lastro/presentation/shared/rate_limit_cooldown.dart';
import 'package:lastro/presentation/shared/view_status.dart';

/// ViewModel da Carteira. Mostra sempre o que está no cache; a tela só vira
/// erro quando não há nada para mostrar e a atualização falhou.
class PortfolioViewModel extends Cubit<PortfolioState> {
  new({
    required this._watchPortfolio,
    required this._refreshQuotes,
    required this._watchQuoteFailure,
    required Clock clock,
  }) : _cooldown = RateLimitCooldown(clock: clock),
       super(const PortfolioState());

  final WatchInvestmentPortfolio _watchPortfolio;
  final RefreshQuotes _refreshQuotes;
  final WatchQuoteFailure _watchQuoteFailure;
  final RateLimitCooldown _cooldown;

  final _subscriptions = <StreamSubscription<Object?>>[];
  InvestmentPortfolio? _portfolio;
  FailureEvent? _lastFailure;

  void start() {
    _publish();
    _subscriptions
      ..add(
        _watchPortfolio().listen((p) {
          _portfolio = p;
          _publish();
        }),
      )
      ..add(
        _watchQuoteFailure().listen((e) {
          _lastFailure = e;
          _publish();
        }),
      );
    unawaited(_refreshQuotes());
  }

  /// Pull-to-refresh: ignora a validade do cache.
  Future<void> refresh() async {
    await _refreshQuotes(force: true);
  }

  /// "Tentar de novo" e fim da espera do 429; devolve a falha, se houver.
  Future<Failure?> retry() async =>
      (await _refreshQuotes(force: true)).failureOrNull;

  void _publish() {
    if (isClosed) return;
    final portfolio = _portfolio;
    final failure = _lastFailure?.failure;
    final status = portfolio == null
        ? ViewStatus.loading
        : (portfolio.isEmpty && failure != null
              ? ViewStatus.failure
              : ViewStatus.ready);
    emit(
      PortfolioState(
        status: status,
        portfolio: portfolio ?? InvestmentPortfolio.empty,
        rateLimitedUntil: _cooldown.untilFrom(_lastFailure),
        failure: status == ViewStatus.failure ? failure : null,
        quoteFailure: _lastFailure,
      ),
    );
  }

  @override
  Future<void> close() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    await super.close();
  }
}
