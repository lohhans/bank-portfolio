import 'package:decimal/decimal.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Máxima e mínima de 24h, capitalização e volume. Dados de mercado: nunca
/// ficam ocultos com o saldo.
class MarketStats extends StatelessWidget {
  const new({required this.quote, super.key});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    String price(Decimal? d) =>
        d == null ? '—' : context.money.format(Money.fromDecimalBrl(d));
    String compact(Decimal? d) => d == null ? '—' : context.money.compact(d);
    final items = [
      (l10n.marketHigh24h, price(quote.high24h)),
      (l10n.marketLow24h, price(quote.low24h)),
      (l10n.marketCap, compact(quote.marketCap)),
      (l10n.marketVolume, compact(quote.volume24h)),
    ];
    return Column(
      children: [
        for (final (label, value) in items)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: text.bodyMedium)),
                  Text(value, style: text.bodyMedium),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
