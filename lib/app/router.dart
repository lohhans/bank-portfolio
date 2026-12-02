import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lastro/app/dependencies.dart';
import 'package:lastro/presentation/coin_detail/view/coin_detail_page.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_view_model.dart';
import 'package:lastro/presentation/dashboard/view/dashboard_page.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_view_model.dart';
import 'package:lastro/presentation/portfolio/view/portfolio_page.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_view_model.dart';
import 'package:lastro/presentation/settings/view/settings_page.dart';
import 'package:lastro/presentation/shared/period_query_codec.dart';
import 'package:lastro/presentation/statement/view/statement_page.dart';
import 'package:lastro/presentation/statement/view_model/statement_view_model.dart';
import 'package:lastro/presentation/transaction_detail/view/transaction_detail_page.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_view_model.dart';

/// Nomes das rotas. A navegação usa sempre o nome, nunca o caminho.
abstract final class AppRoutes {
  static const dashboard = 'dashboard';
  static const statement = 'statement';
  static const transactionDetail = 'transaction-detail';
  static const settings = 'settings';
  static const portfolio = 'portfolio';
  static const coinDetail = 'coin-detail';
}

/// O detalhe é rota filha do extrato: a página do extrato continua na pilha,
/// então filtros e posição de rolagem sobrevivem à volta.
GoRouter buildRouter() => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      name: AppRoutes.dashboard,
      builder: (context, state) => BlocProvider(
        create: (context) {
          final deps = context.read<AppDependencies>();
          return DashboardViewModel(
            watchSummary: deps.watchDashboardSummary,
            watchPortfolio: deps.watchCryptoPortfolio,
            watchSyncStatus: deps.watchSyncStatus,
            syncLedger: deps.syncLedger,
            refreshQuotes: deps.refreshQuotes,
            watchQuoteFailure: deps.watchQuoteFailure,
          )..start();
        },
        child: const DashboardPage(),
      ),
      routes: [
        GoRoute(
          path: 'cripto',
          name: AppRoutes.portfolio,
          builder: (context, state) => BlocProvider(
            create: (context) {
              final deps = context.read<AppDependencies>();
              return PortfolioViewModel(
                watchPortfolio: deps.watchInvestmentPortfolio,
                refreshQuotes: deps.refreshQuotes,
                watchQuoteFailure: deps.watchQuoteFailure,
                clock: deps.clock,
              )..start();
            },
            child: const PortfolioPage(),
          ),
          routes: [
            GoRoute(
              path: ':coinId',
              name: AppRoutes.coinDetail,
              builder: (context, state) => BlocProvider(
                create: (context) {
                  final deps = context.read<AppDependencies>();
                  return CoinDetailViewModel(
                    watchCoinDetail: deps.watchCoinDetail,
                    watchPriceHistory: deps.watchPriceHistory,
                    refreshPriceHistory: deps.refreshPriceHistory,
                    refreshQuotes: deps.refreshQuotes,
                    watchQuoteFailure: deps.watchQuoteFailure,
                    clock: deps.clock,
                  )..start(state.pathParameters['coinId'] ?? '');
                },
                child: const CoinDetailPage(),
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'extrato',
          name: AppRoutes.statement,
          builder: (context, state) => BlocProvider(
            create: (context) {
              final deps = context.read<AppDependencies>();
              final vm = StatementViewModel(
                fetchPage: deps.fetchStatementPage,
                watchSyncStatus: deps.watchSyncStatus,
                syncLedger: deps.syncLedger,
                tz: deps.tz,
              );
              final today = deps.tz.localDateOf(deps.clock.nowUtc());
              unawaited(
                vm.start(
                  initialPeriod: PeriodQueryCodec.decode(
                    state.uri.queryParameters['periodo'],
                    today: today,
                  ),
                ),
              );
              return vm;
            },
            child: const StatementPage(),
          ),
          routes: [
            GoRoute(
              path: 'transacao/:id',
              name: AppRoutes.transactionDetail,
              builder: (context, state) => BlocProvider(
                create: (context) {
                  final deps = context.read<AppDependencies>();
                  return TransactionDetailViewModel(
                    watchTransaction: deps.watchTransaction,
                    watchQuote: deps.watchQuote,
                  )..start(state.pathParameters['id'] ?? '');
                },
                child: const TransactionDetailPage(),
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'ajustes',
          name: AppRoutes.settings,
          builder: (context, state) => const SettingsPage(),
        ),
      ],
    ),
  ],
);
