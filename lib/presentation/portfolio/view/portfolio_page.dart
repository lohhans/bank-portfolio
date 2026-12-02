import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/entities/investment_portfolio.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/portfolio/view/allocation_bar.dart';
import 'package:lastro/presentation/portfolio/view/coin_row.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_state.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:lastro/presentation/shared/widgets/empty_view.dart';
import 'package:lastro/presentation/shared/widgets/error_view.dart';
import 'package:lastro/presentation/shared/widgets/quote_failure_banner.dart';
import 'package:lastro/presentation/shared/widgets/rate_limit_banner.dart';
import 'package:lastro/presentation/shared/widgets/skeleton_list.dart';
import 'package:lastro/presentation/shared/widgets/sync_banner.dart';
import 'package:material_ui/material_ui.dart';

/// Carteira cripto: totais, distribuição e moedas abertas e encerradas.
class PortfolioPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.read<PortfolioViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.portfolioTitle)),
      body: Column(
        children: [
          BlocBuilder<SyncStatusViewModel, SyncStatus>(
            builder: (context, sync) => SyncBanner(
              status: sync,
              onRetry: context.read<SyncStatusViewModel>().retry,
            ),
          ),
          BlocBuilder<PortfolioViewModel, PortfolioState>(
            buildWhen: (a, b) =>
                a.quoteFailure != b.quoteFailure ||
                a.portfolio.oldestQuoteAtUtc != b.portfolio.oldestQuoteAtUtc,
            builder: (context, state) => QuoteFailureBanner(
              event: state.quoteFailure,
              quotedAtUtc: state.portfolio.oldestQuoteAtUtc,
              onRetry: vm.retry,
            ),
          ),
          BlocBuilder<PortfolioViewModel, PortfolioState>(
            buildWhen: (a, b) => a.rateLimitedUntil != b.rateLimitedUntil,
            builder: (context, state) => switch (state.rateLimitedUntil) {
              final until? => RateLimitBanner(
                untilUtc: until,
                onExpired: vm.retry,
              ),
              null => const SizedBox.shrink(),
            },
          ),
          Expanded(
            child: BlocBuilder<PortfolioViewModel, PortfolioState>(
              builder: (context, state) => switch (state.status) {
                ViewStatus.initial ||
                ViewStatus.loading => const SkeletonList(),
                ViewStatus.failure => ErrorView(
                  failure: state.failure!,
                  onRetry: vm.retry,
                ),
                ViewStatus.ready when state.portfolio.isEmpty => EmptyView(
                  message: context.l10n.portfolioEmpty,
                ),
                ViewStatus.ready => _Content(portfolio: state.portfolio),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const new({required this.portfolio});

  final InvestmentPortfolio portfolio;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final hidden = context.select<BalanceVisibilityViewModel, bool>(
      (b) => b.state.hidden,
    );
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Semantics(
        header: true,
        child: Text(title, style: text.titleSmall),
      ),
    );
    final allocation = portfolio.allocationBasisPoints;
    return RefreshIndicator(
      onRefresh: context.read<PortfolioViewModel>().refresh,
      child: ListView(
        key: AppKeys.portfolioList,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _Header(portfolio: portfolio, hidden: hidden),
          ),
          if (allocation.isNotEmpty) ...[
            section(l10n.portfolioAllocation),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AllocationBar(basisPoints: allocation, hidden: hidden),
            ),
          ],
          if (portfolio.open.isNotEmpty) section(l10n.portfolioCoins),
          for (final p in portfolio.open) CoinRow(position: p, hidden: hidden),
          if (portfolio.closed.isNotEmpty) section(l10n.portfolioClosed),
          for (final p in portfolio.closed)
            ClosedCoinRow(position: p, hidden: hidden),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const new({required this.portfolio, required this.hidden});

  final InvestmentPortfolio portfolio;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final quotedAt = portfolio.oldestQuoteAtUtc;
    final unrealized = portfolio.unrealized;
    final percent = portfolio.unrealizedPercent;
    // Sem nenhuma cotação, valor e resultado são desconhecidos: "R$ 0,00"
    // com seta para cima pareceria um resultado real.
    final unknown = portfolio.open.every((p) => p.value == null);
    final up = !unrealized.isNegative;
    final resultText = hidden
        ? context.money.masked
        : unknown
        ? '—'
        : [
            context.money.format(unrealized, signed: true),
            if (percent != null)
              '(${context.money.percent(percent, signed: true)})',
          ].join(' ');
    Widget line(String label, Widget value) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: text.bodyMedium)),
          value,
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.portfolioValue, style: text.bodyMedium),
                ),
                if (quotedAt != null)
                  Text(
                    l10n.cryptoQuoteSource(
                      context.dates.time(quotedAt, context.tz),
                    ),
                    style: text.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (unknown && !hidden)
              Text(
                '—',
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              AmountText(
                portfolio.value,
                hidden: hidden,
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            line(
              l10n.portfolioCost,
              AmountText(portfolio.cost, hidden: hidden),
            ),
            line(
              l10n.portfolioUnrealized,
              Semantics(
                label: hidden ? l10n.hiddenValue : null,
                excludeSemantics: hidden,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!hidden && !unknown)
                      Icon(
                        up ? Icons.arrow_upward : Icons.arrow_downward,
                        size: 16,
                        color: up ? scheme.primary : scheme.error,
                      ),
                    Text(resultText),
                  ],
                ),
              ),
            ),
            line(
              l10n.portfolioRealized,
              AmountText(portfolio.realized, signed: true, hidden: hidden),
            ),
            if (portfolio.isPartial)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l10n.cryptoPartial, style: text.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}
