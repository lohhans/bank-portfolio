import 'package:bloc_test/bloc_test.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/balance_breakdown.dart';
import 'package:lastro/domain/entities/coin_detail.dart';
import 'package:lastro/domain/entities/coin_position.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/investment_portfolio.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/services/statement_grouping.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/coin_detail/view/coin_detail_page.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_state.dart';
import 'package:lastro/presentation/coin_detail/view_model/coin_detail_view_model.dart';
import 'package:lastro/presentation/dashboard/view/balance_explanation_sheet.dart';
import 'package:lastro/presentation/dashboard/view/dashboard_page.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_state.dart';
import 'package:lastro/presentation/dashboard/view_model/dashboard_view_model.dart';
import 'package:lastro/presentation/portfolio/view/portfolio_page.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_state.dart';
import 'package:lastro/presentation/portfolio/view_model/portfolio_view_model.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/statement/view/statement_page.dart';
import 'package:lastro/presentation/statement/view_model/statement_state.dart';
import 'package:lastro/presentation/statement/view_model/statement_view_model.dart';
import 'package:lastro/presentation/transaction_detail/view/transaction_detail_page.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_state.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'builders.dart';
import 'pump_app.dart';

class MockDashboardVm extends MockCubit<DashboardState>
    implements DashboardViewModel;

class MockStatementVm extends MockCubit<StatementState>
    implements StatementViewModel;

class MockDetailVm extends MockCubit<TransactionDetailState>
    implements TransactionDetailViewModel;

class MockBalanceVm extends MockCubit<BalanceVisibilityState>
    implements BalanceVisibilityViewModel;

class MockSyncVm extends MockCubit<SyncStatus> implements SyncStatusViewModel;

class MockPortfolioVm extends MockCubit<PortfolioState>
    implements PortfolioViewModel;

class MockCoinDetailVm extends MockCubit<CoinDetailState>
    implements CoinDetailViewModel;

final _fixtureQuotedAt = DateTime.utc(2026, 11, 30, 14, 57);

Quote _fixtureQuote(String id, String name, String price, String change) =>
    Quote(
      coinId: id,
      name: name,
      priceBrl: Decimal.parse(price),
      change24hPercent: Decimal.parse(change),
      high24h: Decimal.parse(price) * Decimal.parse('1.02'),
      low24h: Decimal.parse(price) * Decimal.parse('0.98'),
      marketCap: Decimal.parse('7012345678901'),
      volume24h: Decimal.parse('98765432.1'),
      quotedAtUtc: _fixtureQuotedAt,
      sparkline7d: [
        for (final p in ['0.97', '0.99', '0.98', '1.01', '1.0', '1.02', '1'])
          Decimal.parse(price) * Decimal.parse(p),
      ],
    );

/// Carteira com BTC e ETH cotados, SOL sem cotação e DOGE encerrada.
PortfolioState fixturePortfolioState() => PortfolioState(
  status: ViewStatus.ready,
  portfolio: InvestmentPortfolio(
    open: [
      CoinPosition(
        coinId: 'bitcoin',
        quantity: Decimal.parse('0.01'),
        cost: const Money.cents(300000),
        realized: Money.zero,
        skippedSells: 0,
        quote: _fixtureQuote('bitcoin', 'Bitcoin', '354610.12', '-1.5'),
      ),
      CoinPosition(
        coinId: 'ethereum',
        quantity: Decimal.parse('0.1'),
        cost: const Money.cents(150000),
        realized: const Money.cents(2500),
        skippedSells: 0,
        quote: _fixtureQuote('ethereum', 'Ethereum', '18250.5', '0.8'),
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
        realized: const Money.cents(-1200),
        skippedSells: 0,
      ),
    ],
  ),
);

CoinDetailState fixtureCoinDetailState() {
  final quote = _fixtureQuote('bitcoin', 'Bitcoin', '354610.12', '-1.5');
  return CoinDetailState(
    status: ViewStatus.ready,
    detail: CoinDetail(
      coinId: 'bitcoin',
      quote: quote,
      position: CoinPosition(
        coinId: 'bitcoin',
        quantity: Decimal.parse('0.01'),
        cost: const Money.cents(300000),
        realized: const Money.cents(12000),
        skippedSells: 1,
        quote: quote,
      ),
      trades: [
        for (final t in fixtureTransactions)
          if (t.crypto?.coinId == 'bitcoin') t,
      ],
    ),
    historyStatus: ViewStatus.ready,
    history: PriceHistory(
      coinId: 'bitcoin',
      range: CryptoRange.month,
      points: [
        for (var i = 0; i < 30; i++)
          PricePoint(
            DateTime.utc(2026, 11, 1 + i),
            Decimal.fromInt(340000 + (i % 7) * 2500 + i * 300),
          ),
      ],
      fetchedAtUtc: _fixtureQuotedAt,
    ),
  );
}

/// Telas principais em estado "pronto" com dados fixos (acessibilidade e
/// golden tests).
enum FixturePage {
  dashboard,
  balanceExplanation,
  portfolio,
  coinDetail,
  statement,
  detail,
}

const longText =
    'Pagamento recorrente de assinatura anual do serviço de streaming premium';

final List<Transaction> fixtureTransactions = [
  buildTransaction(
    id: 'tx_000001',
    cents: 650000,
    description: 'Salário ACME',
    method: TransactionMethod.salary,
    occurredAt: DateTime.utc(2026, 11, 30, 12, 12),
  ),
  buildTransaction(
    id: 'tx_000002',
    cents: 12000,
    description: 'PIX para Maria S.',
    direction: TransactionDirection.outflow,
    status: TransactionStatus.pending,
    occurredAt: DateTime.utc(2026, 11, 29, 21, 40),
    counterparty: const Counterparty(
      name: 'Maria Silva',
      maskedDocument: '***.456.789-**',
    ),
  ),
  buildTransaction(
    id: 'tx_000003',
    cents: 23140,
    description: longText,
    direction: TransactionDirection.outflow,
    status: TransactionStatus.failed,
    method: TransactionMethod.boleto,
    occurredAt: DateTime.utc(2026, 11, 29, 14, 3),
  ),
  buildTransaction(
    id: 'tx_000004',
    cents: 50000,
    description: 'Compra de BTC',
    direction: TransactionDirection.outflow,
    method: TransactionMethod.cryptoBuy,
    occurredAt: DateTime.utc(2026, 11, 28, 13, 5),
    crypto: CryptoTrade(
      coinId: 'bitcoin',
      quantity: Decimal.parse('0.00141'),
      unitPriceBrl: Decimal.parse('354610.00'),
    ),
  ),
  buildTransaction(
    id: 'tx_000005',
    cents: 8990,
    description: 'Estorno Loja Moda+',
    status: TransactionStatus.reversed,
    method: TransactionMethod.refund,
    occurredAt: DateTime.utc(2026, 11, 28, 11, 20),
  ),
];

/// Saldo de R\$ 12.480,35: 5.000,00 + 13.427,97 − 5.947,62.
final fixtureBalance = BalanceBreakdown(
  openingBalance: const Money.cents(500000),
  openingBalanceAt: DateTime.utc(2025, 11, 30),
  completedInflow: const Money.cents(1342797),
  inflowCount: 14,
  completedOutflow: const Money.cents(594762),
  outflowCount: 37,
  pendingNet: const Money.cents(-12000),
  pendingCount: 1,
  notCountedCount: 2,
  beforeOpeningCount: 0,
);

DashboardState fixtureDashboard() => DashboardState(
  status: ViewStatus.ready,
  summary: DashboardSummary(
    account: buildAccount(openingCents: 500000),
    balance: fixtureBalance,
    totals: const PeriodTotals(
      inflow: Money.cents(821000),
      outflow: Money.cents(594762),
    ),
    series: [
      for (var i = 0; i < 30; i++)
        FlowBucket(
          start: const LocalDate(2026, 11, 1).addDays(i),
          inflow: Money.cents((i % 7) * 15000),
          outflow: Money.cents((i % 5) * 9000),
        ),
    ],
    recent: fixtureTransactions,
  ),
  portfolio: CryptoPortfolio(
    positions: [
      CryptoPosition(
        coinId: 'bitcoin',
        quantity: Decimal.parse('0.0042'),
        quote: Quote(
          coinId: 'bitcoin',
          priceBrl: Decimal.parse('354610'),
          quotedAtUtc: DateTime.utc(2026, 11, 30, 17, 32),
        ),
        value: const Money.cents(148936),
      ),
      CryptoPosition(coinId: 'ethereum', quantity: Decimal.parse('0.31')),
    ],
    total: const Money.cents(148936),
  ),
);

StatementState fixtureStatement() => StatementState(
  status: ViewStatus.ready,
  items: fixtureTransactions,
  groups: StatementGrouping.byLocalDay(fixtureTransactions, testTz),
);

TransactionDetailState fixtureDetail() => TransactionDetailState(
  status: ViewStatus.ready,
  transaction: fixtureTransactions[3],
  currentQuote: Quote(
    coinId: 'bitcoin',
    priceBrl: Decimal.parse('360000'),
    quotedAtUtc: DateTime.utc(2026, 11, 30, 17),
  ),
);

/// Página com ViewModels simulados prontos para [MultiBlocProvider].
(Widget, List<BlocProvider>) fixturePage(FixturePage page) {
  final balance = MockBalanceVm();
  when(() => balance.state).thenReturn(const BalanceVisibilityState());
  final sync = MockSyncVm();
  when(
    () => sync.state,
  ).thenReturn(SyncStatus(lastSyncedAtUtc: DateTime.utc(2026, 11, 30, 14, 57)));
  final common = <BlocProvider>[
    BlocProvider<BalanceVisibilityViewModel>.value(value: balance),
    BlocProvider<SyncStatusViewModel>.value(value: sync),
  ];
  switch (page) {
    case FixturePage.dashboard:
      final vm = MockDashboardVm();
      when(() => vm.state).thenReturn(fixtureDashboard());
      return (
        const DashboardPage(),
        [...common, BlocProvider<DashboardViewModel>.value(value: vm)],
      );
    case FixturePage.balanceExplanation:
      return (
        Scaffold(
          body: BalanceExplanationSheet(
            balance: fixtureBalance,
            portfolio: fixtureDashboard().portfolio,
          ),
        ),
        common,
      );
    case FixturePage.portfolio:
      final vm = MockPortfolioVm();
      when(() => vm.state).thenReturn(fixturePortfolioState());
      return (
        const PortfolioPage(),
        [...common, BlocProvider<PortfolioViewModel>.value(value: vm)],
      );
    case FixturePage.coinDetail:
      final vm = MockCoinDetailVm();
      when(() => vm.state).thenReturn(fixtureCoinDetailState());
      return (
        const CoinDetailPage(),
        [...common, BlocProvider<CoinDetailViewModel>.value(value: vm)],
      );
    case FixturePage.statement:
      final vm = MockStatementVm();
      when(() => vm.state).thenReturn(fixtureStatement());
      return (
        const StatementPage(),
        [...common, BlocProvider<StatementViewModel>.value(value: vm)],
      );
    case FixturePage.detail:
      final vm = MockDetailVm();
      when(() => vm.state).thenReturn(fixtureDetail());
      return (
        const TransactionDetailPage(),
        [...common, BlocProvider<TransactionDetailViewModel>.value(value: vm)],
      );
  }
}
