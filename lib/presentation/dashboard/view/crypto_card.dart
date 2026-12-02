import 'package:go_router/go_router.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/coin_symbols.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/failure_feedback.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:lastro/presentation/shared/widgets/quote_failure_banner.dart';
import 'package:material_ui/material_ui.dart';

/// Resumo da carteira cripto, separada do saldo disponível. Tocar abre a
/// Carteira.
class CryptoCard extends StatelessWidget {
  const new({
    required this.portfolio,
    required this.hidden,
    required this.onRetryQuotes,
    this.quoteFailure,
    super.key,
  });

  final CryptoPortfolio portfolio;
  final bool hidden;

  /// Falha da última atualização das cotações (inclusive 429).
  final FailureEvent? quoteFailure;
  final Future<Failure?> Function() onRetryQuotes;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final quotedAt = portfolio.oldestQuoteAtUtc;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: AppKeys.cryptoCard,
        onTap: () => context.pushNamed(AppRoutes.portfolio),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(l10n.cryptoTitle, style: text.titleSmall),
                  ),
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
              if (quoteFailure case final event?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.sync_problem,
                        size: 18,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          QuoteFailureBanner.message(
                            context,
                            event.failure,
                            quotedAt,
                          ),
                          style: text.bodySmall,
                        ),
                      ),
                      TextButton(
                        key: AppKeys.retryQuotes,
                        onPressed: () =>
                            retryWithFeedback(context, onRetryQuotes),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: AppKeys.openPortfolio,
                  onPressed: () => context.pushNamed(AppRoutes.portfolio),
                  child: Text(l10n.openPortfolio),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
