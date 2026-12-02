import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/presentation/shared/widgets/quote_failure_banner.dart';
import 'package:lastro/presentation/shared/widgets/sync_banner.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

final at = DateTime.utc(2026, 11, 30, 17, 10);

void main() {
  group('SyncBanner retry', () {
    testWidgets('failed retry shows a snackbar with the reason', (
      tester,
    ) async {
      await tester.pumpApp(
        SyncBanner(
          status: SyncStatus(
            lastSyncedAtUtc: at,
            lastFailure: const OfflineFailure(),
          ),
          onRetry: () async => const OfflineFailure(),
        ),
      );
      await tester.tap(find.text('Tentar de novo'));
      await tester.pump();
      expect(
        find.text('Não foi possível atualizar: sem conexão com a internet.'),
        findsOneWidget,
      );
    });

    testWidgets('successful retry shows no snackbar', (tester) async {
      await tester.pumpApp(
        SyncBanner(
          status: const SyncStatus(lastFailure: ServerFailure(503)),
          onRetry: () async => null,
        ),
      );
      await tester.tap(find.text('Tentar de novo'));
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('QuoteFailureBanner', () {
    testWidgets('hidden without failure and for 429 (it has its own banner)', (
      tester,
    ) async {
      await tester.pumpApp(
        QuoteFailureBanner(
          event: null,
          quotedAtUtc: at,
          onRetry: () async => null,
        ),
      );
      expect(find.textContaining('Cotações'), findsNothing);
      await tester.pumpApp(
        QuoteFailureBanner(
          event: FailureEvent(const RateLimitedFailure(), at),
          quotedAtUtc: at,
          onRetry: () async => null,
        ),
      );
      expect(find.textContaining('Cotações'), findsNothing);
    });

    testWidgets('shows the reason and the time of the cached quotes', (
      tester,
    ) async {
      await tester.pumpApp(
        QuoteFailureBanner(
          event: FailureEvent(const OfflineFailure(), at),
          quotedAtUtc: at,
          onRetry: () async => null,
        ),
      );
      expect(
        find.text(
          'Cotações não atualizadas: sem conexão com a internet. '
          'Mostrando dados de 14:10.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('without cached quotes says so', (tester) async {
      await tester.pumpApp(
        QuoteFailureBanner(
          event: FailureEvent(const TimeoutFailure(), at),
          quotedAtUtc: null,
          onRetry: () async => null,
        ),
      );
      expect(
        find.text(
          'Cotações não atualizadas: o servidor demorou demais para '
          'responder.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('failed retry shows a snackbar with the reason', (
      tester,
    ) async {
      await tester.pumpApp(
        QuoteFailureBanner(
          event: FailureEvent(const OfflineFailure(), at),
          quotedAtUtc: at,
          onRetry: () async => const ServerFailure(503),
        ),
      );
      await tester.tap(find.text('Tentar de novo'));
      await tester.pump();
      expect(
        find.text('Não foi possível atualizar: o serviço está indisponível.'),
        findsOneWidget,
      );
    });
  });
}
