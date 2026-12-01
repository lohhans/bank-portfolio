import 'package:lastro/core/failure.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Erro de tela inteira com nova tentativa.
class ErrorView extends StatelessWidget {
  const new({required this.failure, required this.onRetry, super.key});

  final Failure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (icon, message) = switch (failure) {
      OfflineFailure() => (Icons.wifi_off, l10n.errorOffline),
      RateLimitedFailure() => (Icons.hourglass_top, l10n.errorRateLimited),
      _ => (Icons.error_outline, l10n.errorGeneric),
    };
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              l10n.errorTitle,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
          ],
        ),
      ),
    );
  }
}
