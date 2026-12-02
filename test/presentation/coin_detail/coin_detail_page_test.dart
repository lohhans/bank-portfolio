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
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/coin_detail.dart';
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/coin_detail/view/coin_detail_page.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_state.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/builders.dart';
import '../../helpers/fixed_clock.dart';
import '../../helpers/pump_app.dart';

class MockCoinDetailVm extends MockCubit<CoinDetailState>
    implements CoinDetailViewModel;

class MockBalanceVm extends MockCubit<BalanceVisibilityState>
    implements BalanceVisibilityViewModel;

class MockSyncVm extends MockCubit<SyncStatus> implements SyncStatusViewModel;

String brl(String s) => s.replaceAll('_', ' ').replaceAll('~', '−');

final Quote quote = Quote(
  coinId: 'bitcoin',
  name: 'Bitcoin',
  symbol: 'btc',
  priceBrl: Decimal.parse('354610.12'),
  change24hPercent: Decimal.parse('-1.5'),
  high24h: Decimal.parse('360000.5'),
  low24h: Decimal.parse('350000'),
  marketCap: Decimal.parse('7012345678901'),
  volume24h: Decimal.parse('98765432.1'),
  quotedAtUtc: DateTime.utc(2026, 11, 30, 14, 57),
);

final Transaction trade = buildTransaction(
  id: 'tx_btc',
  cents: 300000,
  description: 'Compra de BTC',
  direction: TransactionDirection.outflow,
  method: TransactionMethod.cryptoBuy,
  crypto: CryptoTrade(
    coinId: 'bitcoin',
    quantity: Decimal.parse('0.01'),
    unitPriceBrl: Decimal.parse('300000'),
  ),
);

CoinPosition position({
  String qty = '0.01',
  int cost = 300000,
  int realized = 0,
  int skipped = 0,
}) => CoinPosition(
  coinId: 'bitcoin',
  quantity: Decimal.parse(qty),
  cost: Money.cents(cost),
  realized: Money.cents(realized),
  skippedSells: skipped,
  quote: quote,
);

final PriceHistory monthHistory = PriceHistory(
  coinId: 'bitcoin',
  range: CryptoRange.month,
  points: [
    PricePoint(DateTime.utc(2026, 11), Decimal.parse('100')),
    PricePoint(DateTime.utc(2026, 11, 30), Decimal.parse('110')),
  ],
  fetchedAtUtc: DateTime.utc(2026, 11, 30, 14),
);

CoinDetailState ready({
  CoinPosition? pos,
  ViewStatus historyStatus = ViewStatus.ready,
  PriceHistory? history,
  Failure? historyFailure,
}) => CoinDetailState(
  status: ViewStatus.ready,
  detail: CoinDetail(
    coinId: 'bitcoin',
    position: pos ?? position(),
    quote: quote,
    trades: [trade],
  ),
  historyStatus: historyStatus,
  history: history ?? monthHistory,
  historyFailure: historyFailure,
);

void main() {
  late MockCoinDetailVm vm;
  late MockBalanceVm balance;
  late MockSyncVm sync;

  setUp(() {
    vm = MockCoinDetailVm();
    balance = MockBalanceVm();
    sync = MockSyncVm();
    when(() => balance.state).thenReturn(const BalanceVisibilityState());
    when(() => sync.state).thenReturn(const SyncStatus());
    when(() => vm.refresh()).thenAnswer((_) async {});
    when(() => vm.retryHistory()).thenAnswer((_) async {});
    when(() => vm.retry()).thenAnswer((_) async => null);
  });

  List<BlocProvider> blocs() => [
    BlocProvider<CoinDetailViewModel>.value(value: vm),
    BlocProvider<BalanceVisibilityViewModel>.value(value: balance),
    BlocProvider<SyncStatusViewModel>.value(value: sync),
  ];

  Future<void> pumpPage(WidgetTester tester, CoinDetailState state) async {
    when(() => vm.state).thenReturn(state);
    await tester.pumpApp(const CoinDetailPage(), blocs: blocs());
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(
      f,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(AppKeys.coinDetailList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }

  testWidgets('header shows name, price and 24h change', (tester) async {
    await pumpPage(tester, ready());
    expect(find.text('Bitcoin'), findsOneWidget);
    expect(find.text(brl(r'R$_354.610,12')), findsOneWidget);
    expect(find.text(brl('~1,50% 24h')), findsOneWidget);
  });

  testWidgets('range selector switches range', (tester) async {
    await pumpPage(tester, ready());
    await tester.tap(find.text('7d'));
    verify(() => vm.selectRange(CryptoRange.week)).called(1);
  });

  testWidgets('chart has a text summary for screen readers', (tester) async {
    await pumpPage(tester, ready());
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'Preço de R\$ 100,00 a R\$ 110,00 nos últimos 30 '
          r'dias, variação de \+10,00%',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('chart error shows retry inside the chart only', (tester) async {
    await pumpPage(
      tester,
      CoinDetailState(
        status: ViewStatus.ready,
        detail: CoinDetail(
          coinId: 'bitcoin',
          position: position(),
          quote: quote,
          trades: [trade],
        ),
        historyStatus: ViewStatus.failure,
        historyFailure: const ParsingFailure('histórico'),
      ),
    );
    final chart = find.byKey(AppKeys.priceChart);
    expect(
      find.descendant(of: chart, matching: find.text('Tentar de novo')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: chart, matching: find.text('Tentar de novo')),
    );
    verify(() => vm.retryHistory()).called(1);
    expect(find.text(brl(r'R$_354.610,12')), findsOneWidget);
  });

  testWidgets('failed new range does not pass the old line off as it', (
    tester,
  ) async {
    await pumpPage(
      tester,
      CoinDetailState(
        status: ViewStatus.ready,
        detail: CoinDetail(
          coinId: 'bitcoin',
          position: position(),
          quote: quote,
          trades: [trade],
        ),
        range: CryptoRange.year,
        historyStatus: ViewStatus.failure,
        history: monthHistory,
        historyFailure: const OfflineFailure(),
      ),
    );
    final chart = find.byKey(AppKeys.priceChart);
    expect(
      find.descendant(of: chart, matching: find.text('Tentar de novo')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('últimos 30 dias')), findsNothing);
  });

  testWidgets('quote failure banner shows on the coin detail', (tester) async {
    await pumpPage(
      tester,
      CoinDetailState(
        status: ViewStatus.ready,
        detail: CoinDetail(
          coinId: 'bitcoin',
          position: position(),
          quote: quote,
          trades: [trade],
        ),
        historyStatus: ViewStatus.ready,
        history: monthHistory,
        quoteFailure: FailureEvent(const OfflineFailure(), DateTime.utc(2026)),
      ),
    );
    expect(
      find.textContaining('Cotações não atualizadas: sem conexão'),
      findsOneWidget,
    );
  });

  testWidgets('market stats are compact', (tester) async {
    await pumpPage(tester, ready());
    await scrollTo(tester, find.text(brl(r'R$_7_tri')));
    expect(find.text(brl(r'R$_98,8_mi')), findsOneWidget);
    expect(find.text(brl(r'R$_360.000,50')), findsOneWidget);
    expect(find.text(brl(r'R$_350.000,00')), findsOneWidget);
  });

  testWidgets('position shows average price, cost, value and result', (
    tester,
  ) async {
    await pumpPage(tester, ready());
    await scrollTo(tester, find.text(brl(r'+R$_546,10 (+18,20%)')));
    expect(find.text('0,01'), findsOneWidget);
    expect(find.text(brl(r'R$_300.000,00')), findsOneWidget);
    expect(find.text(brl(r'R$_3.000,00')), findsWidgets);
    expect(find.text(brl(r'R$_3.546,10')), findsOneWidget);
  });

  testWidgets('closed coin shows only the realized result', (tester) async {
    await pumpPage(
      tester,
      ready(pos: position(qty: '0', cost: 0, realized: 10000)),
    );
    await scrollTo(tester, find.text(brl(r'+R$_100,00')));
    expect(find.text('Você vendeu toda a posição.'), findsOneWidget);
    expect(find.text('Preço médio'), findsNothing);
  });

  testWidgets('skipped sells are explained', (tester) async {
    await pumpPage(tester, ready(pos: position(skipped: 1)));
    await scrollTo(tester, find.textContaining('1 venda foi ignorada'));
    expect(find.textContaining('1 venda foi ignorada'), findsOneWidget);
  });

  testWidgets('hidden masks the position but not price or market', (
    tester,
  ) async {
    when(() => balance.state)
        .thenReturn(const BalanceVisibilityState(hidden: true));
    await pumpPage(tester, ready());
    expect(find.text(brl(r'R$_354.610,12')), findsOneWidget);
    await scrollTo(tester, find.text('Minha posição'));
    expect(find.text(brl(r'R$_7_tri')), findsOneWidget);
    expect(find.textContaining('3.546'), findsNothing);
    expect(find.textContaining('546,10'), findsNothing);
    expect(find.text('0,01'), findsNothing);
  });

  testWidgets('unknown coin shows not found', (tester) async {
    await pumpPage(
      tester,
      const CoinDetailState(
        status: ViewStatus.failure,
        failure: NotFoundFailure(),
      ),
    );
    expect(find.text('Moeda não encontrada.'), findsOneWidget);
  });

  testWidgets('trade opens the transaction detail by name', (tester) async {
    when(() => vm.state).thenReturn(ready());
    late String location;
    final router = GoRouter(
      initialLocation: '/cripto/bitcoin',
      routes: [
        GoRoute(
          path: '/cripto/:coinId',
          builder: (_, _) => const CoinDetailPage(),
        ),
        GoRoute(
          path: '/extrato/transacao/:id',
          name: AppRoutes.transactionDetail,
          builder: (_, state) {
            location = state.uri.toString();
            return const SizedBox();
          },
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
    final tile = find.text('Compra de BTC');
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(AppKeys.coinDetailList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(location, '/extrato/transacao/tx_btc');
  });
}
