import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/dashboard/view/balance_card.dart';
import 'package:lastro/presentation/dashboard/view/balance_explanation_sheet.dart';
import 'package:lastro/presentation/dashboard/view/crypto_card.dart';
import 'package:lastro/presentation/dashboard/view/flow_chart.dart';
import 'package:lastro/presentation/dashboard/view/recent_transactions.dart';
import 'package:lastro/presentation/dashboard/view/totals_row.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_state.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/period_query_codec.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/error_view.dart';
import 'package:lastro/presentation/shared/widgets/period_selector.dart';
import 'package:lastro/presentation/shared/widgets/skeleton_list.dart';
import 'package:lastro/presentation/shared/widgets/sync_banner.dart';
import 'package:material_ui/material_ui.dart';

class DashboardPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            key: AppKeys.settingsButton,
            tooltip: l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.pushNamed(AppRoutes.settings),
          ),
        ],
      ),
      body: Column(
        children: [
          BlocBuilder<SyncStatusViewModel, SyncStatus>(
            builder: (context, sync) => SyncBanner(
              status: sync,
              onRetry: context.read<SyncStatusViewModel>().retry,
            ),
          ),
          Expanded(
            child: BlocBuilder<DashboardViewModel, DashboardState>(
              builder: (context, state) => switch (state.status) {
                ViewStatus.initial ||
                ViewStatus.loading => const SkeletonList(),
                ViewStatus.failure => ErrorView(
                  failure: state.failure!,
                  onRetry: context.read<DashboardViewModel>().retry,
                ),
                ViewStatus.ready => _DashboardContent(state: state),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const new({required this.state});

  final DashboardState state;

  @override
  Widget build(BuildContext context) {
    final summary = state.summary!;
    final vm = context.read<DashboardViewModel>();
    final hidden = context.select<BalanceVisibilityViewModel, bool>(
      (b) => b.state.hidden,
    );
    return RefreshIndicator(
      onRefresh: vm.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          BalanceCard(
            summary: summary,
            hidden: hidden,
            onExplain: () => showBalanceExplanation(
              context,
              balance: summary.balance,
              portfolio: state.portfolio,
            ),
          ),
          const SizedBox(height: 16),
          PeriodSelector(period: state.period, onChanged: vm.selectPeriod),
          const SizedBox(height: 12),
          TotalsRow(totals: summary.totals, hidden: hidden),
          const SizedBox(height: 12),
          FlowChart(
            series: summary.series,
            totals: summary.totals,
            hidden: hidden,
          ),
          if (state.portfolio.positions.isNotEmpty) ...[
            const SizedBox(height: 12),
            CryptoCard(
              portfolio: state.portfolio,
              hidden: hidden,
              quoteFailure: state.quoteFailure,
              onRetryQuotes: vm.retryQuotes,
            ),
          ],
          const SizedBox(height: 12),
          RecentTransactions(transactions: summary.recent, hidden: hidden),
          const SizedBox(height: 12),
          FilledButton(
            key: AppKeys.seeStatement,
            onPressed: () => context.pushNamed(
              AppRoutes.statement,
              queryParameters: {
                'periodo': PeriodQueryCodec.encode(state.period),
              },
            ),
            child: Text(context.l10n.seeStatement),
          ),
        ],
      ),
    );
  }
}
