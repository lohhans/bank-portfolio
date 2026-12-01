import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/presentation/shared/coin_symbols.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';

/// Carteira cripto, separada do saldo disponível.
class CryptoCard extends StatelessWidget {
  const new({required this.portfolio, required this.hidden, super.key});

  final CryptoPortfolio portfolio;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final quotedAt = portfolio.oldestQuoteAtUtc;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(l10n.cryptoTitle, style: text.titleSmall)),
                if (quotedAt != null)
                  Text(
                    l10n.cryptoQuoteSource(
                      context.dates.time(quotedAt, context.tz),
                    ),
                    style: text.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            for (final p in portfolio.positions)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          coinSymbol(p.coinId),
                          if (hidden)
                            '••••'
                          else
                            context.money.quantity(p.quantity),
                        ].join(' '),
                        style: text.bodyMedium,
                      ),
                    ),
                    if (p.value == null)
                      Text(l10n.quoteUnavailable, style: text.bodySmall)
                    else
                      AmountText(p.value!, hidden: hidden),
                  ],
                ),
              ),
            const Divider(),
            Align(
              alignment: Alignment.centerRight,
              child: AmountText(
                portfolio.total,
                hidden: hidden,
                style: text.titleMedium,
              ),
            ),
            if (portfolio.isPartial)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l10n.cryptoPartial, style: text.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}
