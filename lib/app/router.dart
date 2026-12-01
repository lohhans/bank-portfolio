import 'package:go_router/go_router.dart';
import 'package:lastro/presentation/dashboard/view/dashboard_page.dart';
import 'package:lastro/presentation/settings/view/settings_page.dart';
import 'package:lastro/presentation/statement/view/statement_page.dart';
import 'package:lastro/presentation/transaction_detail/view/transaction_detail_page.dart';

/// Nomes das rotas. A navegação usa sempre o nome, nunca o caminho.
abstract final class AppRoutes {
  static const dashboard = 'dashboard';
  static const statement = 'statement';
  static const transactionDetail = 'transaction-detail';
  static const settings = 'settings';
}

/// O detalhe é rota filha do extrato: a página do extrato continua na pilha,
/// então filtros e posição de rolagem sobrevivem à volta.
GoRouter buildRouter() => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      name: AppRoutes.dashboard,
      builder: (context, state) => const DashboardPage(),
      routes: [
        GoRoute(
          path: 'extrato',
          name: AppRoutes.statement,
          builder: (context, state) => const StatementPage(),
          routes: [
            GoRoute(
              path: 'transacao/:id',
              name: AppRoutes.transactionDetail,
              builder: (context, state) => const TransactionDetailPage(),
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
