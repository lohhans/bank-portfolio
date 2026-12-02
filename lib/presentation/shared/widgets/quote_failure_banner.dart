import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/failure_feedback.dart';
import 'package:material_ui/material_ui.dart';

/// Aviso de que a última atualização das cotações falhou, com o motivo e a
/// hora dos dados em cache. O 429 tem aviso próprio (contagem regressiva).
class QuoteFailureBanner extends StatelessWidget {
  const new({
    required this.event,
    required this.quotedAtUtc,
    required this.onRetry,
    super.key,
  });

  final FailureEvent? event;
  final DateTime? quotedAtUtc;
  final Future<Failure?> Function() onRetry;

  /// Texto do aviso, também usado dentro do card de cripto da home.
  static String message(
    BuildContext context,
    Failure failure,
    DateTime? quotedAtUtc,
  ) {
    final reason = failureReason(context, failure);
    return quotedAtUtc == null
        ? context.l10n.quotesFailedBannerNever(reason)
        : context.l10n.quotesFailedBanner(
            reason,
            context.dates.time(quotedAtUtc, context.tz),
          );
  }

  @override
  Widget build(BuildContext context) {
    final failure = event?.failure;
    if (failure == null || failure is RateLimitedFailure) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: scheme.tertiaryContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.sync_problem, color: scheme.onTertiaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message(context, failure, quotedAtUtc),
                  style: TextStyle(color: scheme.onTertiaryContainer),
                ),
              ),
              TextButton(
                onPressed: () => retryWithFeedback(context, onRetry),
                child: Text(context.l10n.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
