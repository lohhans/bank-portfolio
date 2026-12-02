import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/coin_detail/view/market_stats.dart';
import 'package:lastro/presentation/coin_detail/view/position_section.dart';
import 'package:lastro/presentation/coin_detail/view/price_chart.dart';
import 'package:lastro/presentation/coin_detail/view/range_selector.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_state.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_view_model.dart';
import 'package:lastro/presentation/portfolio/view/change_label.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/coin_symbols.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/empty_view.dart';
import 'package:lastro/presentation/shared/widgets/error_view.dart';
import 'package:lastro/presentation/shared/widgets/quote_failure_banner.dart';
import 'package:lastro/presentation/shared/widgets/rate_limit_banner.dart';
import 'package:lastro/presentation/shared/widgets/skeleton_list.dart';
import 'package:lastro/presentation/shared/widgets/sync_banner.dart';
import 'package:lastro/presentation/shared/widgets/transaction_tile.dart';
import 'package:material_ui/material_ui.dart';

/// Detalhe de uma moeda: preço, gráfico por período, mercado, minha posição
/// e operações do extrato.
class CoinDetailPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.read<CoinDetailViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: BlocSelector<CoinDetailViewModel, CoinDetailState, String>(
          selector: (s) => switch (s.detail) {
            final d? => d.quote?.name ?? coinSymbol(d.coinId),
            null => '',
          },
          builder: (context, title) => Text(title),
        ),
      ),
      body: Column(
        children: [
          BlocBuilder<SyncStatusViewModel, SyncStatus>(
            builder: (context, sync) => SyncBanner(
              status: sync,
              onRetry: context.read<SyncStatusViewModel>().retry,
            ),
          ),
          BlocBuilder<CoinDetailViewModel, CoinDetailState>(
            buildWhen: (a, b) =>
                a.quoteFailure != b.quoteFailure ||
                a.detail?.quote?.quotedAtUtc != b.detail?.quote?.quotedAtUtc,
            builder: (context, state) => QuoteFailureBanner(
              event: state.quoteFailure,
              quotedAtUtc: state.detail?.quote?.quotedAtUtc,
              onRetry: vm.retry,
            ),
          ),
          BlocBuilder<CoinDetailViewModel, CoinDetailState>(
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
            child: BlocBuilder<CoinDetailViewModel, CoinDetailState>(
              builder: (context, state) => switch (state.status) {
                ViewStatus.initial ||
                ViewStatus.loading => const SkeletonList(),
                ViewStatus.failure when state.failure is NotFoundFailure =>
                  EmptyView(message: context.l10n.coinNotFound),
                ViewStatus.failure => ErrorView(
                  failure: state.failure!,
                  onRetry: vm.retry,
                ),
                ViewStatus.ready => _Content(state: state),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const new({required this.state});

  final CoinDetailState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final vm = context.read<CoinDetailViewModel>();
    final hidden = context.select<BalanceVisibilityViewModel, bool>(
      (b) => b.state.hidden,
    );
    final detail = state.detail!;
    final quote = detail.quote;
    final position = detail.position;
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Semantics(
        header: true,
        child: Text(title, style: text.titleSmall),
      ),
    );
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: child,
    );
    return RefreshIndicator(
      onRefresh: vm.refresh,
      child: ListView(
        key: AppKeys.coinDetailList,
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          padded(
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(coinSymbol(detail.coinId), style: text.titleSmall),
                      Text(
                        quote == null
                            ? l10n.quoteUnavailable
                            : context.money.format(
                                Money.fromDecimalBrl(quote.priceBrl),
                              ),
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                ChangeLabel(quote?.change24hPercent),
              ],
            ),
          ),
          const SizedBox(height: 16),
          padded(RangeSelector(range: state.range, onChanged: vm.selectRange)),
          const SizedBox(height: 12),
          padded(
            PriceChart(
              range: state.range,
              status: state.historyStatus,
              history: state.history,
              failure: state.historyFailure,
              onRetry: vm.retryHistory,
            ),
          ),
          if (quote != null) ...[
            section(l10n.marketSection),
            padded(MarketStats(quote: quote)),
          ],
          if (position != null) ...[
            section(l10n.positionTitle),
            padded(PositionSection(position: position, hidden: hidden)),
          ],
          if (detail.trades.isNotEmpty) ...[
            section(l10n.tradesTitle),
            for (final t in detail.trades)
              TransactionTile(
                transaction: t,
                hidden: hidden,
                onTap: () => context.pushNamed(
                  AppRoutes.transactionDetail,
                  pathParameters: {'id': t.id},
                ),
              ),
          ],
        ],
      ),
    );
  }
}
