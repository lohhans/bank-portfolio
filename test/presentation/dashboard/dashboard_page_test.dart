import 'package:bloc_test/bloc_test.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lastro/app/l10n/delegates.dart';
import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/dashboard/view/dashboard_page.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_state.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/error_view.dart';
import 'package:lastro/presentation/shared/widgets/skeleton_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/builders.dart';
import '../../helpers/fixed_clock.dart';
import '../../helpers/page_fixtures.dart';
import '../../helpers/pump_app.dart';

class MockDashboardVm extends MockCubit<DashboardState>
    implements DashboardViewModel;

class MockBalanceVm extends MockCubit<BalanceVisibilityState>
    implements BalanceVisibilityViewModel;

class MockSyncVm extends MockCubit<SyncStatus> implements SyncStatusViewModel;

String brl(String s) => s.replaceAll('_', ' ').replaceAll('~', '−');

DashboardSummary summary({List<Transaction>? recent}) => DashboardSummary(
  account: buildAccount(),
  balance: fixtureBalance,
  totals: const PeriodTotals(
    inflow: Money.cents(821000),
    outflow: Money.cents(594762),
  ),
  series: [
    for (var i = 0; i < 7; i++)
      FlowBucket(
        start: LocalDate(2026, 11, 24 + i),
        inflow: Money.cents(1000 * i),
        outflow: Money.cents(500 * i),
      ),
  ],
  recent:
      recent ?? [buildTransaction(description: 'Salário ACME', cents: 650000)],
);

void main() {
  late MockDashboardVm vm;
  late MockBalanceVm balance;
  late MockSyncVm sync;

  setUp(() {
    vm = MockDashboardVm();
    balance = MockBalanceVm();
    sync = MockSyncVm();
    when(() => balance.state).thenReturn(const BalanceVisibilityState());
    when(() => sync.state).thenReturn(
      SyncStatus(lastSyncedAtUtc: DateTime.utc(2026, 11, 30, 14, 57)),
    );
    when(() => vm.retry()).thenAnswer((_) async {});
    when(() => vm.refresh()).thenAnswer((_) async {});
    when(() => balance.reveal(reason: any(named: 'reason')))
        .thenAnswer((_) async {});
    when(() => balance.hide()).thenAnswer((_) async {});
  });

  Future<void> pumpPage(WidgetTester tester, DashboardState state) async {
    when(() => vm.state).thenReturn(state);
    await tester.pumpApp(
      const DashboardPage(),
      blocs: [
        BlocProvider<DashboardViewModel>.value(value: vm),
        BlocProvider<BalanceVisibilityViewModel>.value(value: balance),
        BlocProvider<SyncStatusViewModel>.value(value: sync),
      ],
    );
  }

  testWidgets('loading shows skeleton', (tester) async {
    await pumpPage(tester, const DashboardState(status: ViewStatus.loading));
    expect(find.byType(SkeletonList), findsOneWidget);
  });

  testWidgets('offline failure shows error with retry', (tester) async {
    await pumpPage(
      tester,
      const DashboardState(
        status: ViewStatus.failure,
        failure: OfflineFailure(),
      ),
    );
    expect(find.byType(ErrorView), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    verify(() => vm.retry()).called(1);
  });

  testWidgets('ready shows formatted balance, pending, totals and recent', (
    tester,
  ) async {
    await pumpPage(
      tester,
      DashboardState(status: ViewStatus.ready, summary: summary()),
    );
    expect(find.text(brl(r'R$_12.480,35')), findsOneWidget);
    expect(find.textContaining(brl(r'~R$_120,00')), findsOneWidget);
    expect(find.text(brl(r'+R$_8.210,00')), findsOneWidget);
    expect(find.text(brl(r'~R$_5.947,62')), findsOneWidget);
    expect(find.text('Olá, Ana'), findsOneWidget);
    expect(find.text('Atualizado há 3 min'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Salário ACME'), 200);
    expect(find.text('Salário ACME'), findsOneWidget);
  });

  testWidgets('updated label ages while the screen stays open', (tester) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
    when(() => sync.state).thenReturn(
      SyncStatus(lastSyncedAtUtc: DateTime.utc(2026, 11, 30, 14, 59, 30)),
    );
    when(
      () => vm.state,
    ).thenReturn(DashboardState(status: ViewStatus.ready, summary: summary()));
    await tester.pumpApp(
      const DashboardPage(),
      clock: clock,
      blocs: [
        BlocProvider<DashboardViewModel>.value(value: vm),
        BlocProvider<BalanceVisibilityViewModel>.value(value: balance),
        BlocProvider<SyncStatusViewModel>.value(value: sync),
      ],
    );
    expect(find.text('Atualizado agora'), findsOneWidget);
    clock.advance(const Duration(minutes: 10));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Atualizado há 10 min'), findsOneWidget);
  });

  testWidgets('hidden masks every amount', (tester) async {
    when(() => balance.state)
        .thenReturn(const BalanceVisibilityState(hidden: true));
    await pumpPage(
      tester,
      DashboardState(status: ViewStatus.ready, summary: summary()),
    );
    expect(find.text(brl(r'R$_12.480,35')), findsNothing);
    expect(find.text(brl(r'+R$_8.210,00')), findsNothing);
    expect(find.text(brl(r'R$_••••••')), findsWidgets);
  });

  testWidgets('hidden also masks chart semantics and crypto quantities', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    when(() => balance.state)
        .thenReturn(const BalanceVisibilityState(hidden: true));
    await pumpPage(
      tester,
      DashboardState(
        status: ViewStatus.ready,
        summary: summary(),
        portfolio: CryptoPortfolio(
          positions: [
            CryptoPosition(coinId: 'bitcoin', quantity: Decimal.parse('0.5')),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp(r'8\.210')), findsNothing);
    await tester.scrollUntilVisible(find.text('Investimentos cripto'), 200);
    expect(find.textContaining('0,5'), findsNothing);
    expect(find.textContaining('0.5'), findsNothing);
    handle.dispose();
  });

  testWidgets('eye reveals through the view model when hidden', (tester) async {
    when(() => balance.state)
        .thenReturn(const BalanceVisibilityState(hidden: true));
    await pumpPage(
      tester,
      DashboardState(status: ViewStatus.ready, summary: summary()),
    );
    await tester.tap(find.byKey(AppKeys.balanceToggle));
    verify(() => balance.reveal(reason: any(named: 'reason'))).called(1);
  });

  testWidgets('eye hides when visible', (tester) async {
    await pumpPage(
      tester,
      DashboardState(status: ViewStatus.ready, summary: summary()),
    );
    await tester.tap(find.byKey(AppKeys.balanceToggle));
    verify(() => balance.hide()).called(1);
  });

  group('balance explanation', () {
    final balanceSheet = find.byKey(AppKeys.balanceExplanation);

    testWidgets('tapping the balance card explains each part of it', (
      tester,
    ) async {
      await pumpPage(
        tester,
        DashboardState(status: ViewStatus.ready, summary: summary()),
      );
      await tester.tap(find.text('Olá, Ana'));
      await tester.pumpAndSettle();

      expect(balanceSheet, findsOneWidget);
      Finder inSheet(Finder f) =>
          find.descendant(of: balanceSheet, matching: f);
      expect(inSheet(find.text('Saldo de abertura em 29/11/2025')), findsOne);
      expect(inSheet(find.text(brl(r'R$_5.000,00'))), findsOne);
      expect(inSheet(find.text('14 entradas concluídas')), findsOne);
      expect(inSheet(find.text(brl(r'R$_13.427,97'))), findsOne);
      expect(inSheet(find.text('37 saídas concluídas')), findsOne);
      expect(inSheet(find.text(brl(r'R$_5.947,62'))), findsOne);
      expect(inSheet(find.text(brl(r'R$_12.480,35'))), findsOne);
      expect(
        inSheet(find.textContaining(brl(r'A liquidar: ~R$_120,00 em 1'))),
        findsOne,
      );
      expect(inSheet(find.textContaining('2 transações com falha')), findsOne);
      expect(inSheet(find.textContaining('nunca o saldo')), findsOne);
      expect(
        inSheet(find.textContaining('anteriores à abertura')),
        findsNothing,
      );
      expect(inSheet(find.textContaining('Carteira cripto')), findsNothing);
    });

    testWidgets('info icon opens it and crypto is called out of the balance', (
      tester,
    ) async {
      await pumpPage(
        tester,
        DashboardState(
          status: ViewStatus.ready,
          summary: summary(),
          portfolio: fixtureDashboard().portfolio,
        ),
      );
      await tester.tap(find.byTooltip('Como o saldo é calculado'));
      await tester.pumpAndSettle();

      expect(balanceSheet, findsOneWidget);
      expect(
        find.descendant(
          of: balanceSheet,
          matching: find.textContaining('Carteira cripto'),
        ),
        findsOne,
      );
    });

    testWidgets('hidden balance keeps the rules but masks every amount', (
      tester,
    ) async {
      when(() => balance.state)
          .thenReturn(const BalanceVisibilityState(hidden: true));
      await pumpPage(
        tester,
        DashboardState(status: ViewStatus.ready, summary: summary()),
      );
      await tester.tap(find.byKey(AppKeys.balanceInfo));
      await tester.pumpAndSettle();

      Finder inSheet(Finder f) =>
          find.descendant(of: balanceSheet, matching: f);
      expect(inSheet(find.text('14 entradas concluídas')), findsOne);
      expect(inSheet(find.textContaining(r'R$')), findsWidgets);
      expect(inSheet(find.textContaining(RegExp(r'\d,\d\d'))), findsNothing);
      expect(inSheet(find.textContaining('nunca o saldo')), findsOne);
    });
  });

  testWidgets('crypto card shows total, source and partial warning', (
    tester,
  ) async {
    await pumpPage(
      tester,
      DashboardState(
        status: ViewStatus.ready,
        summary: summary(),
        portfolio: CryptoPortfolio(
          positions: [
            CryptoPosition(coinId: 'ethereum', quantity: Decimal.parse('0.31')),
          ],
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('Investimentos cripto'), 200);
    expect(find.textContaining('cotação indisponível'), findsOneWidget);
    expect(find.textContaining('Algumas cotações'), findsOneWidget);
  });

  testWidgets('crypto card explains a failed quote update and retries', (
    tester,
  ) async {
    when(() => vm.retryQuotes()).thenAnswer((_) async => null);
    await pumpPage(
      tester,
      DashboardState(
        status: ViewStatus.ready,
        summary: summary(),
        portfolio: fixtureDashboard().portfolio,
        quoteFailure: FailureEvent(
          const OfflineFailure(),
          DateTime.utc(2026, 11, 30, 14, 50),
        ),
      ),
    );
    final notice = find.textContaining(
      'Cotações não atualizadas: sem conexão com a internet.',
    );
    await tester.ensureVisible(notice);
    await tester.pumpAndSettle();
    expect(notice, findsOneWidget);
    final retry = find.byKey(AppKeys.retryQuotes);
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    verify(() => vm.retryQuotes()).called(1);
  });

  testWidgets('offline with data shows banner and keeps content', (
    tester,
  ) async {
    when(() => sync.state).thenReturn(
      SyncStatus(
        lastSyncedAtUtc: DateTime.utc(2026, 11, 30, 14),
        lastFailure: const OfflineFailure(),
      ),
    );
    await pumpPage(
      tester,
      DashboardState(status: ViewStatus.ready, summary: summary()),
    );
    expect(find.textContaining('Sem conexão'), findsOneWidget);
    expect(find.text(brl(r'R$_12.480,35')), findsOneWidget);
  });

  testWidgets('see statement navigates with the period', (tester) async {
    when(
      () => vm.state,
    ).thenReturn(DashboardState(status: ViewStatus.ready, summary: summary()));
    String? location;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const DashboardPage(),
          routes: [
            GoRoute(
              path: 'extrato',
              name: AppRoutes.statement,
              builder: (_, state) {
                location = state.uri.toString();
                return const SizedBox();
              },
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<TimeZoneConverter>.value(value: testTz),
          RepositoryProvider<Clock>.value(
            value: FixedClock(DateTime.utc(2026, 11, 30, 15)),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<DashboardViewModel>.value(value: vm),
            BlocProvider<BalanceVisibilityViewModel>.value(value: balance),
            BlocProvider<SyncStatusViewModel>.value(value: sync),
          ],
          child: MaterialApp.router(
            theme: lastroLightTheme(),
            locale: const Locale('pt'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(AppKeys.seeStatement), 200);
    await tester.tap(find.byKey(AppKeys.seeStatement));
    await tester.pumpAndSettle();
    expect(location, '/extrato?periodo=30d');
  });
  testWidgets('crypto card opens the portfolio by name', (tester) async {
    when(() => vm.state).thenReturn(
      DashboardState(
        status: ViewStatus.ready,
        summary: summary(),
        portfolio: fixtureDashboard().portfolio,
      ),
    );
    String? location;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const DashboardPage(),
          routes: [
            GoRoute(
              path: 'cripto',
              name: AppRoutes.portfolio,
              builder: (_, state) {
                location = state.uri.toString();
                return const SizedBox();
              },
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<TimeZoneConverter>.value(value: testTz),
          RepositoryProvider<Clock>.value(
            value: FixedClock(DateTime.utc(2026, 11, 30, 15)),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<DashboardViewModel>.value(value: vm),
            BlocProvider<BalanceVisibilityViewModel>.value(value: balance),
            BlocProvider<SyncStatusViewModel>.value(value: sync),
          ],
          child: MaterialApp.router(
            theme: lastroLightTheme(),
            locale: const Locale('pt'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(AppKeys.openPortfolio));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(AppKeys.openPortfolio));
    await tester.pumpAndSettle();
    expect(location, '/cripto');
  });
}
