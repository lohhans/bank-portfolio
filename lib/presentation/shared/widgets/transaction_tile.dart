import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:lastro/presentation/shared/widgets/status_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Linha do extrato. Entrada e saída se distinguem por seta, rótulo e sinal,
/// não só pela cor; a linha é lida como uma frase pelo leitor de tela.
class TransactionTile extends StatelessWidget {
  const new({
    required this.transaction,
    required this.onTap,
    this.hidden = false,
    super.key,
  });

  final Transaction transaction;
  final VoidCallback onTap;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final theme = Theme.of(context);
    final isInflow = t.direction == TransactionDirection.inflow;
    // Cor além da seta e do sinal: verde para entrada, coral para saída.
    final flowColors = theme.extension<LastroStatusColors>()!;
    final flowColor = isInflow ? flowColors.inflow : flowColors.outflow;
    final direction = context.directionLabel(t.direction);
    final time = context.dates.time(t.occurredAt, context.tz);
    final amount = context.money.format(t.amount);
    final label = context.l10n.transactionSemantics(
      direction,
      hidden ? context.l10n.hiddenValue : amount,
      t.description,
      context.statusLabel(t.status),
      time,
    );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: flowColor.withValues(
                      alpha: LastroStatusColors.iconTintAlpha,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SizedBox.square(
                    dimension: 36,
                    child: Icon(
                      isInflow ? Icons.arrow_downward : Icons.arrow_upward,
                      size: 20,
                      color: flowColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '$time · $direction',
                            style: theme.textTheme.bodySmall,
                          ),
                          StatusBadge(t.status),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AmountText(
                  t.signedAmount,
                  signed: true,
                  hidden: hidden,
                  strike:
                      !t.countsTowardBalance &&
                      t.status != TransactionStatus.pending,
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
