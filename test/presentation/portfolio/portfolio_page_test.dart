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
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/investment_portfolio.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/portfolio/view/allocation_bar.dart';
import 'package:lastro/presentation/portfolio/view/portfolio_page.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_state.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fixed_clock.dart';
import '../../helpers/pump_app.dart';

class MockPortfolioVm extends MockCubit<PortfolioState>
    implements PortfolioViewModel;

class MockBalanceVm extends MockCubit<BalanceVisibilityState>
    implements BalanceVisibilityViewModel;

class MockSyncVm extends MockCubit<SyncStatus> implements SyncStatusViewModel;

String brl(String s) => s.replaceAll('_', ' ').replaceAll('~', '−');

final quotedAt = DateTime.utc(2026, 11, 30, 14, 57);

Quote q(String id, String price, {String change = '0.5'}) => Quote(
  coinId: id,
  priceBrl: Decimal.parse(price),
  change24hPercent: Decimal.parse(change),
  quotedAtUtc: quotedAt,
  sparkline7d: [Decimal.one, Decimal.parse('2'), Decimal.parse('1.5')],
);

/// BTC e ETH com cotação, SOL sem cotação, DOGE encerrada.
InvestmentPortfolio fixturePortfolio() => InvestmentPortfolio(
  open: [
    CoinPosition(
      coinId: 'bitcoin',
      quantity: Decimal.parse('0.01'),
      cost: const Money.cents(300000),
      realized: Money.zero,
      skippedSells: 0,
      quote: q('bitcoin', '354610.12'),
    ),
    CoinPosition(
      coinId: 'ethereum',
      quantity: Decimal.parse('0.1'),
      cost: const Money.cents(150000),
      realized: Money.zero,
      skippedSells: 0,
      quote: q('ethereum', '18250.5', change: '-1.5'),
    ),
    CoinPosition(
      coinId: 'solana',
      quantity: Decimal.one,
      cost: const Money.cents(100000),
      realized: Money.zero,
      skippedSells: 0,
    ),
  ],
  closed: [
    CoinPosition(
      coinId: 'dogecoin',
      quantity: Decimal.zero,
      cost: Money.zero,
      realized: const Money.cents(10000),
      skippedSells: 0,
    ),
  ],
);

void main() {
  late MockPortfolioVm vm;
  late MockBalanceVm balance;
  late MockSyncVm sync;

  setUp(() {
    vm = MockPortfolioVm();
    balance = MockBalanceVm();
    sync = MockSyncVm();
    when(() => balance.state).thenReturn(const BalanceVisibilityState());
    when(() => sync.state).thenReturn(const SyncStatus());
    when(() => vm.refresh()).thenAnswer((_) async {});
    when(() => vm.retry()).thenAnswer((_) async => null);
  });

  List<BlocProvider> blocs() => [
    BlocProvider<PortfolioViewModel>.value(value: vm),
    BlocProvider<BalanceVisibilityViewModel>.value(value: balance),
    BlocProvider<SyncStatusViewModel>.value(value: sync),
  ];

  Future<void> pumpPage(
    WidgetTester tester,
    PortfolioState state, {
    Clock? clock,
  }) async {
    when(() => vm.state).thenReturn(state);
    await tester.pumpApp(const PortfolioPage(), blocs: blocs(), clock: clock);
  }

  PortfolioState ready([InvestmentPortfolio? p]) => PortfolioState(
    status: ViewStatus.ready,
    portfolio: p ?? fixturePortfolio(),
  );

  testWidgets('header shows value, cost and P&L with sign and arrow', (
    tester,
  ) async {
    await pumpPage(tester, ready());
    expect(find.text(brl(r'R$_5.371,15')), findsOneWidget);
    expect(find.text(brl(r'R$_5.500,00')), findsOneWidget);
    expect(find.text(brl(r'+R$_871,15 (+19,36%)')), findsOneWidget);
    expect(find.text(brl(r'+R$_100,00')), findsWidgets);
    expect(find.byIcon(Icons.arrow_upward), findsWidgets);
    expect(find.text('CoinGecko · 11:57'), findsOneWidget);
  });

  testWidgets('allocation legend is in text', (tester) async {
    await pumpPage(tester, ready());
    expect(find.text('BTC 66,03%'), findsOneWidget);
    expect(find.text('ETH 33,97%'), findsOneWidget);
  });

  testWidgets('allocation bar segments are drawn with height', (tester) async {
    await pumpPage(tester, ready());
    final segments = find.descendant(
      of: find.byType(AllocationBar),
      matching: find.byType(ColoredBox),
    );
    expect(segments, findsNWidgets(2));
    for (final e in segments.evaluate()) {
      expect(tester.getSize(find.byWidget(e.widget)).height, 12);
    }
  });

  testWidgets('rows show quantity, value and 24h change', (tester) async {
    await pumpPage(tester, ready());
    final btc = find.byKey(AppKeys.coinRow('bitcoin'));
    expect(
      find.descendant(of: btc, matching: find.text(brl(r'R$_3.546,10'))),
      findsOneWidget,
    );
    expect(
      find.descendant(of: btc, matching: find.textContaining('+0,50%')),
      findsOneWidget,
    );
    final eth = find.byKey(AppKeys.coinRow('ethereum'));
    expect(
      find.descendant(of: eth, matching: find.textContaining('−1,50%')),
      findsOneWidget,
    );
  });

  testWidgets('no quote shows cotação indisponível and partial note', (
    tester,
  ) async {
    await pumpPage(tester, ready());
    await tester.scrollUntilVisible(find.byKey(AppKeys.coinRow('solana')), 200);
    expect(
      find.descendant(
        of: find.byKey(AppKeys.coinRow('solana')),
        matching: find.text('cotação indisponível'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Algumas cotações'), findsOneWidget);
  });

  testWidgets('closed coins go under Encerradas with realized result', (
    tester,
  ) async {
    await pumpPage(tester, ready());
    final closed = find.byKey(AppKeys.coinRow('dogecoin'));
    await tester.scrollUntilVisible(closed, 200);
    expect(find.text('Encerradas'), findsOneWidget);
    expect(
      find.descendant(of: closed, matching: find.text(brl(r'+R$_100,00'))),
      findsOneWidget,
    );
    expect(find.textContaining('DOGECOIN '), findsNothing);
  });

  testWidgets('hidden masks user values but keeps the 24h change', (
    tester,
  ) async {
    when(() => balance.state)
        .thenReturn(const BalanceVisibilityState(hidden: true));
    await pumpPage(tester, ready());
    expect(find.textContaining('5.371'), findsNothing);
    expect(find.textContaining('5.500'), findsNothing);
    expect(find.textContaining('871'), findsNothing);
    expect(find.textContaining('66,03'), findsNothing);
    expect(find.textContaining('0,01'), findsNothing);
    expect(find.textContaining('+0,50%'), findsOneWidget);
  });

  testWidgets('without any quote the header shows no fake zero result', (
    tester,
  ) async {
    await pumpPage(
      tester,
      ready(
        InvestmentPortfolio(
          open: [
            CoinPosition(
              coinId: 'bitcoin',
              quantity: Decimal.one,
              cost: const Money.cents(100000),
              realized: Money.zero,
              skippedSells: 0,
            ),
          ],
        ),
      ),
    );
    // Só o realizado em vendas, que é um valor real (nenhuma venda).
    expect(find.text(brl(r'R$_0,00')), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsNothing);
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('quote failure banner explains the reason over cached data', (
    tester,
  ) async {
    await pumpPage(
      tester,
      PortfolioState(
        status: ViewStatus.ready,
        portfolio: fixturePortfolio(),
        quoteFailure: FailureEvent(const OfflineFailure(), quotedAt),
      ),
    );
    expect(
      find.text(
        'Cotações não atualizadas: sem conexão com a internet. '
        'Mostrando dados de 11:57.',
      ),
      findsOneWidget,
    );
    expect(find.text(brl(r'R$_5.371,15')), findsOneWidget);
  });

  testWidgets('empty state explains where coins come from', (tester) async {
    await pumpPage(tester, const PortfolioState(status: ViewStatus.ready));
    expect(find.textContaining('compras de cripto'), findsOneWidget);
  });

  testWidgets('429 banner counts down and retries once', (tester) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
    await pumpPage(
      tester,
      PortfolioState(
        status: ViewStatus.ready,
        portfolio: fixturePortfolio(),
        rateLimitedUntil: clock.nowUtc().add(const Duration(seconds: 3)),
      ),
      clock: clock,
    );
    expect(find.textContaining('Nova tentativa em 3 s'), findsOneWidget);
    clock.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Nova tentativa em 2 s'), findsOneWidget);
    clock.advance(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    verify(() => vm.retry()).called(1);
  });

  testWidgets('tapping a coin opens its detail by name', (tester) async {
    when(() => vm.state).thenReturn(ready());
    late String location;
    final router = GoRouter(
      initialLocation: '/cripto',
      routes: [
        GoRoute(
          path: '/cripto',
          name: AppRoutes.portfolio,
          builder: (_, _) => const PortfolioPage(),
          routes: [
            GoRoute(
              path: ':coinId',
              name: AppRoutes.coinDetail,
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
          providers: blocs(),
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
    await tester.tap(find.byKey(AppKeys.coinRow('ethereum')));
    await tester.pumpAndSettle();
    expect(location, '/cripto/ethereum');
  });
}
