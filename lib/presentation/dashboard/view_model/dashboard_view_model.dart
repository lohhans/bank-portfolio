import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_crypto_portfolio.dart';
import 'package:lastro/domain/use_cases/watch_dashboard_summary.dart';
import 'package:lastro/domain/use_cases/watch_quote_failure.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_state.dart';
import 'package:lastro/presentation/shared/view_status.dart';

/// ViewModel do dashboard. Dados vêm do banco local; a tela só vira erro
/// quando não há nenhum dado salvo e a sincronização falhou.
class DashboardViewModel extends Cubit<DashboardState> {
  new({
    required this._watchSummary,
    required this._watchPortfolio,
    required WatchSyncStatus watchSyncStatus,
    required SyncLedger syncLedger,
    required this._refreshQuotes,
    required this._watchQuoteFailure,
  }) : _watchSync = watchSyncStatus,
       _sync = syncLedger,
       super(const DashboardState());

  final WatchDashboardSummary _watchSummary;
  final WatchCryptoPortfolio _watchPortfolio;
  final WatchSyncStatus _watchSync;
  final SyncLedger _sync;
  final RefreshQuotes _refreshQuotes;
  final WatchQuoteFailure _watchQuoteFailure;
  FailureEvent? _quoteFailure;

  final _subscriptions = <StreamSubscription<Object?>>[];
  StreamSubscription<DashboardSummary>? _summarySub;
  Period _period = Period.defaultPeriod;
  DashboardSummary? _summary;
  CryptoPortfolio _portfolio = CryptoPortfolio.empty;
  SyncStatus _syncStatus = const SyncStatus();
  bool _refreshing = false;
  Set<String> _coinsRequested = const {};

  void start() {
    _publish();
    _subscribeSummary();
    _subscriptions
      ..add(
        _watchPortfolio().listen((p) {
          _portfolio = p;
          _refreshQuotesIfCoinsChanged(p);
          _publish();
        }),
      )
      ..add(
        _watchSync().listen((s) {
          _syncStatus = s;
          _publish();
        }),
      )
      ..add(
        _watchQuoteFailure().listen((e) {
          _quoteFailure = e;
          _publish();
        }),
      );
  }

  /// Pede cotações quando o conjunto de moedas muda (por exemplo, quando a
  /// primeira sincronização traz as compras de cripto). O repositório cuida
  /// da validade do cache e da deduplicação.
  void _refreshQuotesIfCoinsChanged(CryptoPortfolio portfolio) {
    final coins = {for (final p in portfolio.positions) p.coinId};
    if (coins.isEmpty || _coinsRequested.containsAll(coins)) return;
    _coinsRequested = coins;
    unawaited(_refreshQuotes());
  }

  void selectPeriod(Period period) {
    if (period == _period) return;
    _period = period;
    _subscribeSummary();
    _publish();
  }

  Future<void> refresh() async {
    _refreshing = true;
    _publish();
    await Future.wait([_sync(), _refreshQuotes(force: true)]);
    _refreshing = false;
    _publish();
  }

  Future<void> retry() async {
    await _sync();
  }

  /// "Tentar de novo" do card de cripto; devolve a falha, se houver.
  Future<Failure?> retryQuotes() async =>
      (await _refreshQuotes(force: true)).failureOrNull;

  void _subscribeSummary() {
    unawaited(_summarySub?.cancel());
    _summarySub = _watchSummary(_period).listen((s) {
      _summary = s;
      _publish();
    });
  }

  void _publish() {
    if (isClosed) return;
    final summary = _summary;
    final hasData = summary?.account != null;
    final failure = _syncStatus.lastFailure;
    final status = hasData
        ? ViewStatus.ready
        : (failure != null ? ViewStatus.failure : ViewStatus.loading);
    emit(
      DashboardState(
        status: status,
        period: _period,
        summary: hasData ? summary : null,
        portfolio: _portfolio,
        failure: hasData ? null : failure,
        isRefreshing: _refreshing,
        quoteFailure: _quoteFailure,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _summarySub?.cancel();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    await super.close();
  }
}
