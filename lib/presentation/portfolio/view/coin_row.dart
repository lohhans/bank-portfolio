import 'package:go_router/go_router.dart';
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/presentation/portfolio/view/change_label.dart';
import 'package:lastro/presentation/portfolio/view/sparkline.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/coin_symbols.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';

void _openCoin(BuildContext context, String coinId) =>
    context.pushNamed(AppRoutes.coinDetail, pathParameters: {'coinId': coinId});

/// Posição aberta: símbolo, quantidade, minigráfico de 7 dias, valor e
/// variação em 24h. Abre o detalhe da moeda.
class CoinRow extends StatelessWidget {
  const new({required this.position, required this.hidden, super.key});

  final CoinPosition position;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final quote = position.quote;
    final value = position.value;
    return MergeSemantics(
      child: InkWell(
        key: AppKeys.coinRow(position.coinId),
        onTap: () => _openCoin(context, position.coinId),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(coinSymbol(position.coinId), style: text.titleSmall),
                    Text(
                      hidden
                          ? '••••'
                          : context.money.quantity(position.quantity),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Sparkline(
                  prices: quote?.sparkline7d ?? const [],
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (value == null)
                      Text(context.l10n.quoteUnavailable, style: text.bodySmall)
                    else
                      AmountText(value, hidden: hidden, style: text.bodyLarge),
                    ChangeLabel(quote?.change24hPercent),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Moeda vendida por inteiro: símbolo e resultado realizado.
class ClosedCoinRow extends StatelessWidget {
  const new({required this.position, required this.hidden, super.key});

  final CoinPosition position;
  final bool hidden;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      key: AppKeys.coinRow(position.coinId),
      onTap: () => _openCoin(context, position.coinId),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                coinSymbol(position.coinId),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            AmountText(position.realized, signed: true, hidden: hidden),
          ],
        ),
      ),
    ),
  );
}
