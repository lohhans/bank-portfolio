import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lastro/domain/services/statement_grouping.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/empty_view.dart';
import 'package:lastro/presentation/shared/widgets/transaction_tile.dart';
import 'package:lastro/presentation/statement/view_model/statement_state.dart';
import 'package:lastro/presentation/statement/view_model/statement_view_model.dart';
import 'package:material_ui/material_ui.dart';

/// Lista agrupada por dia, com cabeçalho fixo e carregamento ao rolar.
class StatementList extends StatelessWidget {
  const new({required this.state, super.key});

  static const _loadMoreThreshold = 400.0;

  final StatementState state;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<StatementViewModel>();
    final l10n = context.l10n;
    final hasFilters =
        state.filter.activeCount > 0 || state.filter.query.isNotEmpty;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < _loadMoreThreshold && state.hasMore) {
          unawaited(vm.loadMore());
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: vm.refresh,
        child: CustomScrollView(
          key: AppKeys.statementList,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (state.items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: hasFilters
                      ? EmptyView(
                          message: l10n.emptyFiltered,
                          actionLabel: l10n.clearFilters,
                          onAction: vm.clearFilters,
                          key: AppKeys.clearFilters,
                        )
                      : EmptyView(message: l10n.emptyStatement),
                ),
              ),
            for (final group in state.groups)
              SliverMainAxisGroup(
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _DayHeader(
                      group: group,
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: group.items.length,
                    itemBuilder: (context, i) {
                      final t = group.items[i];
                      return TransactionTile(
                        key: ValueKey(t.id),
                        transaction: t,
                        onTap: () => context.pushNamed(
                          AppRoutes.transactionDetail,
                          pathParameters: {'id': t.id},
                        ),
                      );
                    },
                  ),
                ],
              ),
            SliverToBoxAdapter(child: _Footer(state: state)),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const new({required this.state});

  final StatementState state;

  @override
  Widget build(BuildContext context) {
    if (state.loadMoreFailure != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(context.l10n.loadMoreFailed),
            TextButton(
              onPressed: context.read<StatementViewModel>().loadMore,
              child: Text(context.l10n.retry),
            ),
          ],
        ),
      );
    }
    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return const SizedBox(height: 24);
  }
}

class _DayHeader extends SliverPersistentHeaderDelegate {
  new({required this.group, required this.textScaler});

  final DayGroup group;
  final TextScaler textScaler;

  double get _extent => 24 + textScaler.scale(22);

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final theme = Theme.of(context);
    final today = context.tz.localDateOf(context.clock.nowUtc());
    final label = context.dates.dayHeader(
      group.day,
      today: today,
      todayLabel: context.l10n.today,
      yesterdayLabel: context.l10n.yesterday,
    );
    final net = context.money.format(group.netCompleted, signed: true);
    // Faixa com fundo próprio e texto em negrito: separa bem os dias e
    // continua legível quando fica fixa no topo ao rolar.
    final style = theme.textTheme.titleSmall?.copyWith(
      color: theme.colorScheme.onSurface,
      fontWeight: FontWeight.w700,
    );
    return Semantics(
      header: true,
      child: ColoredBox(
        key: AppKeys.dayHeader,
        color: theme.colorScheme.surfaceContainerHigh,
        // Ocupa exatamente a altura declarada do cabeçalho fixo.
        child: SizedBox(
          height: _extent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: Text(label, style: style)),
                Semantics(
                  label: context.l10n.dayNet(net),
                  excludeSemantics: true,
                  child: Text(net, style: style),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_DayHeader old) =>
      old.group != group || old.textScaler != textScaler;
}
