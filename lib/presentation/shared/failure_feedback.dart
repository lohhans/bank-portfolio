import 'package:lastro/core/failure.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Motivo curto de uma falha, para compor frases ("… : sem conexão").
String failureReason(BuildContext context, Failure failure) {
  final l10n = context.l10n;
  return switch (failure) {
    OfflineFailure() => l10n.reasonOffline,
    TimeoutFailure() => l10n.reasonTimeout,
    RateLimitedFailure() => l10n.reasonRateLimited,
    ServerFailure() => l10n.reasonServer,
    ParsingFailure() => l10n.reasonParsing,
    PinningFailure() => l10n.reasonPinning,
    _ => l10n.reasonGeneric,
  };
}

/// Executa uma nova tentativa pedida pelo usuário e, se ela falhar, avisa
/// num snackbar com o motivo (mesmo com dados em cache na tela).
Future<void> retryWithFeedback(
  BuildContext context,
  Future<Failure?> Function() retry,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failure = await retry();
  if (failure == null || !context.mounted || messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          context.l10n.retryFailed(failureReason(context, failure)),
        ),
      ),
    );
}
