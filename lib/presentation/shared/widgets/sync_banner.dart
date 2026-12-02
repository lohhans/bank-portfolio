import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/failure_feedback.dart';
import 'package:material_ui/material_ui.dart';

/// Aviso de dados possivelmente desatualizados (sem rede ou falha na
/// última sincronização). Some quando a sincronização dá certo.
class SyncBanner extends StatelessWidget {
  const new({required this.status, required this.onRetry, super.key});

  final SyncStatus status;

  /// Nova tentativa; devolve a falha, se houver, para o snackbar.
  final Future<Failure?> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = status.lastFailure;
    if (failure == null) return const SizedBox.shrink();
    final last = status.lastSyncedAtUtc;
    final message = switch (failure) {
      OfflineFailure() when last == null => context.l10n.offlineBannerNever,
      OfflineFailure() => context.l10n.offlineBanner(
        context.dates.time(last!, context.tz),
      ),
      _ => context.l10n.syncFailedBanner,
    };
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: scheme.tertiaryContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.cloud_off, color: scheme.onTertiaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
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
