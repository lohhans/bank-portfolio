import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';

/// Totais de entradas e saídas do período, com seta e sinal.
class TotalsRow extends StatelessWidget {
  const new({required this.totals, required this.hidden, super.key});

  final PeriodTotals totals;
  final bool hidden;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _TotalCard(
          icon: Icons.arrow_downward,
          label: context.l10n.inflows,
          child: AmountText(totals.inflow, signed: true, hidden: hidden),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _TotalCard(
          icon: Icons.arrow_upward,
          label: context.l10n.outflows,
          child: AmountText(-totals.outflow, signed: true, hidden: hidden),
        ),
      ),
    ],
  );
}

class _TotalCard extends StatelessWidget {
  const new({required this.icon, required this.label, required this.child});

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16),
                const SizedBox(width: 4),
                Flexible(child: Text(label)),
              ],
            ),
            const SizedBox(height: 4),
            DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.titleMedium,
              child: child,
            ),
          ],
        ),
      ),
    ),
  );
}
