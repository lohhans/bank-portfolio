import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/coin_detail.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/use_cases/refresh_price_history.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/watch_coin_detail.dart';
import 'package:lastro/domain/use_cases/watch_price_history.dart';
import 'package:lastro/domain/use_cases/watch_quote_failure.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_state.dart';
import 'package:lastro/presentation/shared/rate_limit_cooldown.dart';
import 'package:lastro/presentation/shared/view_status.dart';

/// ViewModel do detalhe da moeda. O gráfico tem estado próprio: um erro no
/// histórico não derruba a tela, e só o resultado do período mais recente
/// escolhido é aplicado.
class CoinDetailViewModel extends Cubit<CoinDetailState> {
  new({
    required this._watchCoinDetail,
    required this._watchPriceHistory,
    required this._refreshPriceHistory,
    required this._refreshQuotes,
    required this._watchQuoteFailure,
    required Clock clock,
  }) : _cooldown = RateLimitCooldown(clock: clock),
       super(const CoinDetailState());

  final WatchCoinDetail _watchCoinDetail;
  final WatchPriceHistory _watchPriceHistory;
  final RefreshPriceHistory _refreshPriceHistory;
  final RefreshQuotes _refreshQuotes;
  final WatchQuoteFailure _watchQuoteFailure;
  final RateLimitCooldown _cooldown;

  final _subscriptions = <StreamSubscription<Object?>>[];
  StreamSubscription<PriceHistory?>? _historySub;
  String _coinId = '';
  CoinDetail? _detail;
  FailureEvent? _quoteFailure;
  CryptoRange _range = CryptoRange.month;
  ViewStatus _historyStatus = ViewStatus.initial;
  PriceHistory? _history;
  Failure? _historyFailure;

  void start(String coinId) {
    _coinId = coinId;
    _subscriptions
      ..add(
        _watchCoinDetail(coinId).listen((d) {
          _detail = d;
          _publish();
        }),
      )
      ..add(
        _watchQuoteFailure().listen((e) {
          _quoteFailure = e;
          _publish();
        }),
      );
    unawaited(_refreshQuotes());
    _loadRange(_range);
  }

  void selectRange(CryptoRange range) {
    if (range == _range) return;
    _range = range;
    _loadRange(range);
  }

  /// Pull-to-refresh: cotações e o período atual, ignorando o cache.
  Future<void> refresh() async {
    await Future.wait([
      _refreshQuotes(force: true),
      _refreshRange(_range, force: true),
    ]);
  }

  /// Fim da espera do 429 e "Tentar de novo" do aviso de cotações;
  /// devolve a falha, se houver.
  Future<Failure?> retry() async =>
      (await _refreshQuotes(force: true)).failureOrNull;

  /// "Tentar de novo" dentro do gráfico.
  Future<void> retryHistory() async {
    _historyStatus = ViewStatus.loading;
    _historyFailure = null;
    _publish();
    await _refreshRange(_range, force: true);
  }

  void _loadRange(CryptoRange range) {
    _historyStatus = ViewStatus.loading;
    _historyFailure = null;
    unawaited(_historySub?.cancel());
    _historySub = _watchPriceHistory(_coinId, range).listen((h) {
      // O período anterior continua visível até chegar o novo.
      if (h == null || range != _range) return;
      _history = h;
      _historyStatus = ViewStatus.ready;
      _publish();
    });
    _publish();
    unawaited(_refreshRange(range));
  }

  Future<void> _refreshRange(CryptoRange range, {bool force = false}) async {
    final result = await _refreshPriceHistory(_coinId, range, force: force);
    if (isClosed || range != _range) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      _historyFailure = failure;
      _historyStatus = ViewStatus.failure;
    } else if (_history?.range == range) {
      _historyStatus = ViewStatus.ready;
    }
    _publish();
  }

  void _publish() {
    if (isClosed) return;
    final detail = _detail;
    final status = detail == null
        ? ViewStatus.loading
        : (detail.isKnown ? ViewStatus.ready : ViewStatus.failure);
    emit(
      CoinDetailState(
        status: status,
        detail: detail,
        failure: status == ViewStatus.failure ? const NotFoundFailure() : null,
        range: _range,
        historyStatus: _historyStatus,
        history: _history,
        historyFailure: _historyFailure,
        rateLimitedUntil: _cooldown.untilFrom(_quoteFailure),
        quoteFailure: _quoteFailure,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _historySub?.cancel();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    await super.close();
  }
}
