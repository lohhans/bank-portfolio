import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lastro/app/l10n/delegates.dart';
import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/services/statement_grouping.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:lastro/domain/use_cases/fetch_statement_page.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/transaction_tile.dart';
import 'package:lastro/presentation/statement/view/statement_page.dart';
import 'package:lastro/presentation/statement/view_model/statement_state.dart';
import 'package:lastro/presentation/statement/view_model/statement_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/builders.dart';
import '../../helpers/fakes.dart';
import '../../helpers/fixed_clock.dart';
import '../../helpers/page_fixtures.dart';
import '../../helpers/pump_app.dart';

class MockStatementVm extends MockCubit<StatementState>
    implements StatementViewModel;

class MockSyncVm extends MockCubit<SyncStatus> implements SyncStatusViewModel;

List<Transaction> sample() => [
  buildTransaction(
    id: 'a',
    description: 'Salário ACME',
    occurredAt: DateTime.utc(2026, 11, 30, 12),
  ),
  buildTransaction(
    id: 'b',
    description: 'PIX para Maria S.',
    direction: TransactionDirection.outflow,
    occurredAt: DateTime.utc(2026, 11, 29, 20),
  ),
];

StatementState ready(
  List<Transaction> items, {
  TransactionFilter filter = const TransactionFilter(),
}) => StatementState(
  status: ViewStatus.ready,
  filter: filter,
  items: items,
  groups: StatementGrouping.byLocalDay(items, testTz),
);

void main() {
  late MockStatementVm vm;
  late MockSyncVm sync;

  setUpAll(() => registerFallbackValue(const TransactionFilter()));

  setUp(() {
    vm = MockStatementVm();
    sync = MockSyncVm();
    when(() => sync.state).thenReturn(const SyncStatus());
    when(() => vm.applyFilter(any())).thenAnswer((_) async {});
    when(() => vm.clearFilters()).thenAnswer((_) async {});
    when(() => vm.loadMore()).thenAnswer((_) async {});
    when(() => vm.refresh()).thenAnswer((_) async {});
  });

  Future<void> pumpPage(WidgetTester tester, StatementState state) async {
    when(() => vm.state).thenReturn(state);
    await tester.pumpApp(
      const StatementPage(),
      blocs: [
        BlocProvider<StatementViewModel>.value(value: vm),
        BlocProvider<SyncStatusViewModel>.value(value: sync),
      ],
    );
  }

  testWidgets('groups render with day headers and tiles', (tester) async {
    await pumpPage(tester, ready(sample()));
    expect(find.textContaining('Hoje'), findsOneWidget);
    expect(find.textContaining('Ontem'), findsOneWidget);
    expect(find.byType(TransactionTile), findsNWidgets(2));
  });

  testWidgets('empty with filters offers clear filters', (tester) async {
    await pumpPage(
      tester,
      ready(
        const [],
        filter: const TransactionFilter(statuses: {TransactionStatus.pending}),
      ),
    );
    expect(find.text('Nenhuma transação para esses filtros.'), findsOneWidget);
    await tester.tap(find.text('Limpar filtros'));
    verify(() => vm.clearFilters()).called(1);
  });

  testWidgets('empty without filters explains there is nothing yet', (
    tester,
  ) async {
    await pumpPage(tester, ready(const []));
    expect(find.text('Nenhuma transação ainda.'), findsOneWidget);
    expect(find.byKey(AppKeys.clearFilters), findsNothing);
  });

  testWidgets('filter sheet returns the chosen combination', (tester) async {
    await pumpPage(tester, ready(sample()));
    await tester.tap(find.byKey(AppKeys.filterButton));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Saídas'));
    await tester.tap(find.widgetWithText(FilterChip, 'Pendente'));
    await tester.tap(find.widgetWithText(FilterChip, 'Falhou'));
    await tester.pump();
    await tester.tap(find.byKey(AppKeys.applyFilters));
    await tester.pumpAndSettle();
    verify(
      () => vm.applyFilter(
        const TransactionFilter(
          directions: {TransactionDirection.outflow},
          statuses: {TransactionStatus.pending, TransactionStatus.failed},
        ),
      ),
    ).called(1);
  });

  testWidgets(
    'active filters show as removable chips and count in the button',
    (tester) async {
      const filter = TransactionFilter(
        directions: {TransactionDirection.outflow},
        statuses: {TransactionStatus.pending},
      );
      await pumpPage(tester, ready(sample(), filter: filter));
      expect(find.text('Filtros · 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Remover filtro Pendente'));
      verify(
        () => vm.applyFilter(
          const TransactionFilter(directions: {TransactionDirection.outflow}),
        ),
      ).called(1);
    },
  );

  testWidgets('search field forwards text', (tester) async {
    await pumpPage(tester, ready(sample()));
    await tester.enterText(find.byKey(AppKeys.searchField), 'pix');
    verify(() => vm.onSearchChanged('pix')).called(1);
  });

  testWidgets('scrolling near the end loads more', (tester) async {
    final many = [
      for (var i = 0; i < 40; i++)
        buildTransaction(
          id: 'm$i',
          occurredAt: DateTime.utc(
            2026,
            11,
            30,
            12,
          ).subtract(Duration(minutes: i)),
        ),
    ];
    await pumpPage(
      tester,
      ready(many).copyWith(
        next: TransactionCursor(
          occurredAtUtc: many.last.occurredAt,
          id: many.last.id,
        ),
      ),
    );
    await tester.drag(
      find.byKey(AppKeys.statementList),
      const Offset(0, -3000),
    );
    await tester.pump();
    verify(() => vm.loadMore()).called(greaterThanOrEqualTo(1));
  });

  testWidgets('filters and scroll survive opening a detail and going back', (
    tester,
  ) async {
    final ledger = FakeLedgerRepository();
    final items = [
      for (var i = 0; i < 60; i++)
        buildTransaction(
          id: 'tx_${i.toString().padLeft(3, '0')}',
          direction: TransactionDirection.outflow,
          occurredAt: DateTime.utc(
            2026,
            11,
            30,
            14,
          ).subtract(Duration(hours: i)),
        ),
    ];
    ledger.onFetch = (_) => Ok(TransactionPage(items: items));
    final clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
    final realVm = StatementViewModel(
      fetchPage: FetchStatementPage(ledger: ledger, clock: clock, tz: testTz),
      watchSyncStatus: WatchSyncStatus(FakeSyncRepository()),
      syncLedger: SyncLedger(FakeSyncRepository()),
      tz: testTz,
    );
    await realVm.applyFilter(
      const TransactionFilter(directions: {TransactionDirection.outflow}),
    );
    final router = GoRouter(
      initialLocation: '/extrato',
      routes: [
        GoRoute(
          path: '/extrato',
          builder: (_, _) =>
              BlocProvider.value(value: realVm, child: const StatementPage()),
          routes: [
            GoRoute(
              path: 'transacao/:id',
              name: AppRoutes.transactionDetail,
              builder: (_, state) =>
                  Scaffold(body: Text('detalhe ${state.pathParameters['id']}')),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<TimeZoneConverter>.value(value: testTz),
          RepositoryProvider<Clock>.value(value: clock),
        ],
        child: BlocProvider<SyncStatusViewModel>.value(
          value: sync,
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
    await tester.drag(
      find.byKey(AppKeys.statementList),
      const Offset(0, -1500),
    );
    await tester.pumpAndSettle();
    final scrollable = find
        .descendant(
          of: find.byKey(AppKeys.statementList),
          matching: find.byType(Scrollable),
        )
        .first;
    final offsetBefore = tester
        .state<ScrollableState>(scrollable)
        .position
        .pixels;
    final fetchesBefore = ledger.fetchCalls.length;
    await tester.tap(find.byType(TransactionTile).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.textContaining('detalhe tx_'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(realVm.state.filter.directions, {TransactionDirection.outflow});
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      offsetBefore,
    );
    expect(offsetBefore, greaterThan(0));
    expect(ledger.fetchCalls.length, fetchesBefore);
    await realVm.close();
  });

  testWidgets('day header is a highlighted band with bold date and total', (
    tester,
  ) async {
    final (widget, blocs) = fixturePage(FixturePage.statement);
    await tester.pumpApp(widget, blocs: blocs);
    final header = find.byKey(AppKeys.dayHeader).first;
    expect(header, findsOneWidget);
    final theme = Theme.of(tester.element(header));
    final band = tester.widget<ColoredBox>(header);
    expect(band.color, isNot(theme.scaffoldBackgroundColor));
    expect(band.color, theme.colorScheme.surfaceContainerHigh);
    final texts = tester.widgetList<Text>(
      find.descendant(of: header, matching: find.byType(Text)),
    );
    expect(texts, hasLength(2));
    for (final t in texts) {
      expect(t.style?.fontWeight, FontWeight.w700);
    }
  });
}
