import 'package:decimal/decimal.dart';
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';

/// Posição pelo custo médio. Com o saldo oculto, todos os valores do
/// usuário ficam mascarados.
class PositionSection extends StatelessWidget {
  const new({required this.position, required this.hidden, super.key});

  final CoinPosition position;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    Widget line(String label, Widget value) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label, style: text.bodyMedium)),
            value,
          ],
        ),
      ),
    );
    final average = position.averagePrice;
    final unrealized = position.unrealized;
    final percent = position.unrealizedPercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (position.isOpen) ...[
          line(
            l10n.positionQuantity,
            Semantics(
              label: hidden ? l10n.hiddenValue : null,
              excludeSemantics: hidden,
              child: Text(
                hidden ? '••••' : context.money.quantity(position.quantity),
              ),
            ),
          ),
          if (average != null)
            line(
              l10n.positionAverage,
              AmountText(Money.fromDecimalBrl(average), hidden: hidden),
            ),
          line(l10n.positionCost, AmountText(position.cost, hidden: hidden)),
          line(
            l10n.positionValue,
            position.value == null
                ? Text(l10n.quoteUnavailable)
                : AmountText(position.value!, hidden: hidden),
          ),
          if (unrealized != null)
            line(
              l10n.portfolioUnrealized,
              Semantics(
                label: hidden ? l10n.hiddenValue : null,
                excludeSemantics: hidden,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!hidden)
                      Icon(
                        unrealized.isNegative
                            ? Icons.arrow_downward
                            : Icons.arrow_upward,
                        size: 16,
                        color: unrealized.isNegative
                            ? scheme.error
                            : scheme.primary,
                      ),
                    Text(
                      hidden
                          ? context.money.masked
                          : [
                              context.money.format(unrealized, signed: true),
                              if (percent != null)
                                '(${_percent(context, percent)})',
                            ].join(' '),
                    ),
                  ],
                ),
              ),
            ),
        ] else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(l10n.positionClosed, style: text.bodyMedium),
          ),
        line(
          l10n.portfolioRealized,
          AmountText(position.realized, signed: true, hidden: hidden),
        ),
        if (position.skippedSells > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.skippedSellsNote(position.skippedSells),
              style: text.bodySmall,
            ),
          ),
      ],
    );
  }

  static String _percent(BuildContext context, Decimal percent) =>
      context.money.percent(percent, signed: true);
}
