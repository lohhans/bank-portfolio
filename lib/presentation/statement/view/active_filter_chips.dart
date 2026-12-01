import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Filtros ativos como chips removíveis.
class ActiveFilterChips extends StatelessWidget {
  const new({required this.filter, required this.onChanged, super.key});

  final TransactionFilter filter;
  final ValueChanged<TransactionFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    void add(String label, TransactionFilter without) => chips.add(
      InputChip(
        label: Text(label),
        deleteButtonTooltipMessage: context.l10n.removeFilter(label),
        onDeleted: () => onChanged(without),
      ),
    );
    for (final d in filter.directions) {
      add(
        d == TransactionDirection.inflow
            ? context.l10n.inflows
            : context.l10n.outflows,
        filter.copyWith(directions: {...filter.directions}..remove(d)),
      );
    }
    for (final s in filter.statuses) {
      add(
        context.statusLabel(s),
        filter.copyWith(statuses: {...filter.statuses}..remove(s)),
      );
    }
    final p = filter.period;
    if (p != Period.defaultPeriod) {
      final label = switch (p) {
        PresetPeriod(:final preset) => switch (preset) {
          PeriodPreset.last7Days => context.l10n.period7,
          PeriodPreset.last30Days => context.l10n.period30,
          PeriodPreset.last90Days => context.l10n.period90,
        },
        CustomPeriod(:final start, :final end) =>
          context.l10n.periodCustomRange(
            context.dates.shortDate(start),
            context.dates.shortDate(end),
          ),
      };
      add(label, filter.copyWith(period: Period.defaultPeriod));
    }
    if (chips.isEmpty) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(spacing: 6, runSpacing: 4, children: chips),
      ),
    );
  }
}
