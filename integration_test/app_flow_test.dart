import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/dependencies.dart';
import 'package:lastro/app/lastro_app.dart';
import 'package:lastro/data/remote/coingecko/fake_coingecko_adapter.dart';
import 'package:lastro/data/remote/fake_backend/ledger_seed.dart';
import 'package:lastro/data/repositories/preferences_repository_impl.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/formatters/money_formatter.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:lastro/presentation/shared/widgets/transaction_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/fixed_clock.dart';

Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  int seconds = 30,
}) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Tempo esgotado esperando $finder');
}

String amountIn(WidgetTester tester, Finder scope) => tester
    .widget<Text>(find.descendant(of: scope, matching: find.byType(Text)).first)
    .data!;

/// Saldo esperado calculado direto da semente do backend simulado.
Money expectedBalance(LedgerSeed seed, DateTime now) {
  var cents = LedgerSeed.openingBalanceCents;
  for (final t in seed.transactionsUpTo(now)) {
    final json = t.toJsonAt(now);
    if (json['status'] != 'completed' ||
        t.occurredAt.isBefore(seed.openingBalanceAtUtc)) {
      continue;
    }
    cents += json['direction'] == 'in' ? t.amountCents : -t.amountCents;
  }
  return Money.cents(cents);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dashboard → statement → filter → detail → back keeps filters', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 11, 30, 15);
    final prefs = SharedPreferencesAsync();
    await prefs.setInt(AppDependencies.anchorKey, now.millisecondsSinceEpoch);
    await prefs.setString(PreferencesRepositoryImpl.localeKey, 'pt');
    await prefs.setBool(PreferencesRepositoryImpl.balanceHiddenKey, false);

    final deps = await AppDependencies.create(
      const AppConfig(flavor: Flavor.dev),
      clock: FixedClock(now),
      coinGeckoAdapter: const FakeCoinGeckoAdapter(),
      databaseName: 'it_${DateTime.now().microsecondsSinceEpoch}.sqlite',
    );
    await tester.pumpWidget(LastroApp(dependencies: deps));

    // Saldo exibido = saldo calculado pelo domínio sobre os mesmos dados.
    await waitFor(tester, find.byKey(AppKeys.balanceAmount));
    final seed = LedgerSeed(seed: AppDependencies.ledgerSeed, anchorUtc: now);
    expect(
      amountIn(tester, find.byKey(AppKeys.balanceAmount)),
      MoneyFormatter('pt').format(expectedBalance(seed, now)),
    );

    await tester.scrollUntilVisible(find.byKey(AppKeys.seeStatement), 300);
    await tester.tap(find.byKey(AppKeys.seeStatement));
    await waitFor(tester, find.byKey(AppKeys.filterButton));

    await tester.tap(find.byKey(AppKeys.filterButton));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Saídas'));
    await tester.tap(find.widgetWithText(FilterChip, 'Concluída'));
    await tester.pump();
    await tester.tap(find.byKey(AppKeys.applyFilters));
    await tester.pumpAndSettle();
    await waitFor(tester, find.byType(TransactionTile));

    final firstTile = find.byType(TransactionTile).first;
    final tileAmount = amountIn(
      tester,
      find.descendant(of: firstTile, matching: find.byType(AmountText)),
    );
    await tester.tap(firstTile);
    await waitFor(tester, find.byKey(AppKeys.copyId));
    expect(amountIn(tester, find.byKey(AppKeys.detailAmount)), tileAmount);

    await tester.ensureVisible(find.byKey(AppKeys.copyId));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AppKeys.copyId));
    await waitFor(tester, find.text('Identificador copiado'));

    // pageBack() procura o BackButton do pacote antigo; o do material_ui é
    // outro tipo.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Saídas'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Concluída'), findsOneWidget);
    expect(find.text('Filtros · 2'), findsOneWidget);
  });

  testWidgets('home → carteira → moeda → transação', (tester) async {
    final now = DateTime.utc(2026, 11, 30, 15);
    final prefs = SharedPreferencesAsync();
    await prefs.setInt(AppDependencies.anchorKey, now.millisecondsSinceEpoch);
    await prefs.setString(PreferencesRepositoryImpl.localeKey, 'pt');
    await prefs.setBool(PreferencesRepositoryImpl.balanceHiddenKey, false);

    final deps = await AppDependencies.create(
      const AppConfig(flavor: Flavor.dev),
      clock: FixedClock(now),
      coinGeckoAdapter: const FakeCoinGeckoAdapter(),
      databaseName: 'it_${DateTime.now().microsecondsSinceEpoch}.sqlite',
    );
    await tester.pumpWidget(LastroApp(dependencies: deps));

    await waitFor(tester, find.byKey(AppKeys.openPortfolio));
    await tester.ensureVisible(find.byKey(AppKeys.openPortfolio));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AppKeys.openPortfolio));

    final btc = find.byKey(AppKeys.coinRow('bitcoin'));
    await waitFor(tester, btc);
    await tester.tap(btc);

    // Preço fixo da CoinGecko simulada, vindo de /coins/markets.
    await waitFor(
      tester,
      find.text(MoneyFormatter('pt').format(const Money.cents(35461000))),
    );
    final trade = find
        .descendant(
          of: find.byKey(AppKeys.coinDetailList),
          matching: find.byType(TransactionTile),
        )
        .first;
    await tester.dragUntilVisible(
      trade,
      find.byKey(AppKeys.coinDetailList),
      const Offset(0, -300),
    );
    await tester.ensureVisible(trade);
    await tester.pumpAndSettle();
    final tileAmount = amountIn(
      tester,
      find.descendant(of: trade, matching: find.byType(AmountText)),
    );
    await tester.tap(trade);
    await waitFor(tester, find.byKey(AppKeys.detailAmount));
    expect(amountIn(tester, find.byKey(AppKeys.detailAmount)), tileAmount);
  });
}
