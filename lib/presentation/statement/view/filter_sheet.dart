import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/period_selector.dart';
import 'package:material_ui/material_ui.dart';

/// Abre o painel de filtros e devolve o filtro escolhido (ou `null`).
Future<TransactionFilter?> showFilterSheet(
  BuildContext context, {
  required TransactionFilter initial,
}) => showModalBottomSheet<TransactionFilter>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => FilterSheet(initial: initial),
);

class FilterSheet extends StatefulWidget {
  const new({required this.initial, super.key});

  final TransactionFilter initial;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late Set<TransactionDirection> _directions = {...widget.initial.directions};
  late Set<TransactionStatus> _statuses = {...widget.initial.statuses};
  late Period _period = widget.initial.period;

  void _clear() => setState(() {
    _directions = {};
    _statuses = {};
    _period = Period.defaultPeriod;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    Widget label(String value) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text(value, style: text.labelLarge),
    );
    final types = <String, Set<TransactionDirection>>{
      l10n.filterAll: {},
      l10n.inflows: {TransactionDirection.inflow},
      l10n.outflows: {TransactionDirection.outflow},
    };
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(l10n.filters, style: text.titleMedium)),
                TextButton(onPressed: _clear, child: Text(l10n.clear)),
              ],
            ),
            label(l10n.filterType),
            Wrap(
              spacing: 8,
              children: [
                for (final e in types.entries)
                  ChoiceChip(
                    label: Text(e.key),
                    selected:
                        _directions.length == e.value.length &&
                        _directions.containsAll(e.value),
                    onSelected: (_) => setState(() => _directions = e.value),
                  ),
              ],
            ),
            label(l10n.filterStatus),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final s in TransactionStatus.values)
                  FilterChip(
                    label: Text(context.statusLabel(s)),
                    selected: _statuses.contains(s),
                    onSelected: (on) => setState(
                      () => on ? _statuses.add(s) : _statuses.remove(s),
                    ),
                  ),
              ],
            ),
            label(l10n.filterPeriod),
            PeriodSelector(
              period: _period,
              onChanged: (p) => setState(() => _period = p),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: AppKeys.applyFilters,
                onPressed: () => Navigator.of(context).pop(
                  widget.initial.copyWith(
                    directions: _directions,
                    statuses: _statuses,
                    period: _period,
                  ),
                ),
                child: Text(l10n.applyFilters),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
