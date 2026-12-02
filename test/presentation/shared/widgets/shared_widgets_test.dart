import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:lastro/presentation/shared/widgets/empty_view.dart';
import 'package:lastro/presentation/shared/widgets/error_view.dart';
import 'package:lastro/presentation/shared/widgets/skeleton_list.dart';
import 'package:lastro/presentation/shared/widgets/status_badge.dart';
import 'package:lastro/presentation/shared/widgets/sync_banner.dart';
import 'package:lastro/presentation/shared/widgets/transaction_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/builders.dart';
import '../../../helpers/pump_app.dart';

String brl(String s) => s.replaceAll('_', ' ').replaceAll('~', '−');

void main() {
  testWidgets('inflow and outflow differ by icon, label and sign', (
    tester,
  ) async {
    await tester.pumpApp(
      Column(
        children: [
          TransactionTile(
            transaction: buildTransaction(
              id: 'a',
              cents: 650000,
              description: 'Salário ACME',
            ),
            onTap: () {},
          ),
          TransactionTile(
            transaction: buildTransaction(
              id: 'b',
              cents: 12000,
              direction: TransactionDirection.outflow,
              status: TransactionStatus.pending,
              description: 'PIX para Maria S.',
            ),
            onTap: () {},
          ),
        ],
      ),
    );
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(find.textContaining('Entrada'), findsOneWidget);
    expect(find.textContaining('Saída'), findsOneWidget);
    expect(find.text(brl(r'+R$_6.500,00')), findsOneWidget);
    expect(find.text(brl(r'~R$_120,00')), findsOneWidget);
  });

  testWidgets('inflow and outflow icons use their own colors', (tester) async {
    Future<Icon> iconOf(TransactionDirection d) async {
      await tester.pumpApp(
        TransactionTile(
          transaction: buildTransaction(direction: d),
          onTap: () {},
        ),
      );
      return tester.widget<Icon>(find.byType(Icon).first);
    }

    const colors = LastroStatusColors.light;
    final inflow = await iconOf(TransactionDirection.inflow);
    final outflow = await iconOf(TransactionDirection.outflow);
    expect(inflow.icon, Icons.arrow_downward);
    expect(inflow.color, colors.inflow);
    expect(outflow.icon, Icons.arrow_upward);
    expect(outflow.color, colors.outflow);
    expect(colors.inflow, isNot(colors.outflow));
  });

  testWidgets('failed and reversed are struck through', (tester) async {
    for (final status in [
      TransactionStatus.failed,
      TransactionStatus.reversed,
      TransactionStatus.completed,
    ]) {
      await tester.pumpApp(
        TransactionTile(
          transaction: buildTransaction(status: status),
          onTap: () {},
        ),
      );
      final text = tester.widget<Text>(find.text(brl(r'+R$_10,00')));
      expect(
        text.style?.decoration,
        status == TransactionStatus.completed
            ? isNot(TextDecoration.lineThrough)
            : TextDecoration.lineThrough,
        reason: status.name,
      );
    }
  });

  testWidgets('tile semantics is one sentence and tap works', (tester) async {
    var tapped = false;
    final handle = tester.ensureSemantics();
    await tester.pumpApp(
      TransactionTile(
        transaction: buildTransaction(
          cents: 12000,
          direction: TransactionDirection.outflow,
          description: 'PIX para Maria S.',
          occurredAt: DateTime.utc(2026, 11, 29, 21, 40),
        ),
        onTap: () => tapped = true,
      ),
    );
    expect(
      tester.getSemantics(find.byType(TransactionTile)).label,
      'Saída de ${brl(r'R$_120,00')}, PIX para Maria S., Concluída, 18:40',
    );
    await tester.tap(find.byType(TransactionTile));
    expect(tapped, isTrue);
    handle.dispose();
  });

  testWidgets('status badge text per status', (tester) async {
    const labels = {
      TransactionStatus.completed: 'Concluída',
      TransactionStatus.pending: 'Pendente',
      TransactionStatus.failed: 'Falhou',
      TransactionStatus.reversed: 'Estornada',
    };
    for (final e in labels.entries) {
      await tester.pumpApp(StatusBadge(e.key));
      expect(find.text(e.value), findsOneWidget);
    }
  });

  testWidgets(
    'banner hidden without failure; offline message and retry otherwise',
    (tester) async {
      var retried = false;
      await tester.pumpApp(
        SyncBanner(status: const SyncStatus(), onRetry: () async => null),
      );
      expect(find.byType(MaterialBanner), findsNothing);
      expect(find.textContaining('Sem conexão'), findsNothing);

      await tester.pumpApp(
        SyncBanner(
          status: SyncStatus(
            lastSyncedAtUtc: DateTime.utc(2026, 11, 30, 17, 10),
            lastFailure: const OfflineFailure(),
          ),
          onRetry: () async {
            retried = true;
            return null;
          },
        ),
      );
      expect(
        find.textContaining('Sem conexão. Mostrando dados de 14:10'),
        findsOneWidget,
      );
      await tester.tap(find.text('Tentar de novo'));
      expect(retried, isTrue);

      await tester.pumpApp(
        SyncBanner(
          status: const SyncStatus(lastFailure: ServerFailure(500)),
          onRetry: () async => null,
        ),
      );
      expect(find.textContaining('Não foi possível atualizar'), findsOneWidget);
    },
  );

  testWidgets('error view messages and retry', (tester) async {
    var retries = 0;
    await tester.pumpApp(
      ErrorView(failure: const OfflineFailure(), onRetry: () => retries++),
    );
    expect(find.textContaining('Sem conexão com a internet'), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    expect(retries, 1);
    await tester.pumpApp(
      ErrorView(failure: const RateLimitedFailure(), onRetry: () {}),
    );
    expect(find.textContaining('Muitas requisições'), findsOneWidget);
    await tester.pumpApp(
      ErrorView(failure: const UnexpectedFailure(), onRetry: () {}),
    );
    expect(find.textContaining('Algo deu errado'), findsOneWidget);
  });

  testWidgets('hidden amount shows mask and reads "Valor oculto"', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpApp(const AmountText(Money.cents(1248035), hidden: true));
    expect(find.text(brl(r'R$_••••••')), findsOneWidget);
    expect(tester.getSemantics(find.byType(AmountText)).label, 'Valor oculto');
    handle.dispose();
  });

  testWidgets('empty view action and skeleton', (tester) async {
    var cleared = false;
    await tester.pumpApp(
      EmptyView(
        message: 'Nada aqui',
        actionLabel: 'Limpar filtros',
        onAction: () => cleared = true,
      ),
    );
    await tester.tap(find.text('Limpar filtros'));
    expect(cleared, isTrue);
    await tester.pumpApp(const SkeletonList(itemCount: 3));
    expect(find.byType(SkeletonList), findsOneWidget);
  });
}
