import 'package:bloc_test/bloc_test.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/use_cases/watch_quote.dart';
import 'package:lastro/domain/use_cases/watch_transaction.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/transaction_tile.dart';
import 'package:lastro/presentation/transaction_detail/view/transaction_detail_page.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_state.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/builders.dart';
import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

class MockDetailVm extends MockCubit<TransactionDetailState>
    implements TransactionDetailViewModel;

String brl(String s) => s.replaceAll('_', ' ').replaceAll('~', '−');

final Transaction cryptoTx = buildTransaction(
  id: 'tx_000123',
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
);

void main() {
  group('TransactionDetailViewModel', () {
    late FakeLedgerRepository ledger;
    late FakeQuoteRepository quotes;

    setUp(() {
      ledger = FakeLedgerRepository();
      quotes = FakeQuoteRepository();
    });

    TransactionDetailViewModel build() => TransactionDetailViewModel(
      watchTransaction: WatchTransaction(ledger),
      watchQuote: WatchQuote(quotes),
    );

    test('invalid id is not found without querying', () async {
      final vm = build()..start('a b');
      await pumpEventQueue();
      expect(vm.state.notFound, isTrue);
      expect(vm.state.status, ViewStatus.ready);
      await vm.close();
    });

    test('unknown id is not found', () async {
      final vm = build()..start('tx_1');
      await pumpEventQueue();
      ledger.transactionController('tx_1').add(null);
      await pumpEventQueue();
      expect(vm.state.notFound, isTrue);
      await vm.close();
    });

    test('crypto transaction subscribes to its quote', () async {
      final quote = Quote(
        coinId: 'bitcoin',
        priceBrl: Decimal.parse('360000'),
        quotedAtUtc: DateTime.utc(2026, 11, 30, 14),
      );
      quotes.current = {'bitcoin': quote};
      final vm = build()..start('tx_000123');
      expect(vm.state.status, ViewStatus.loading);
      await pumpEventQueue();
      ledger.transactionController('tx_000123').add(cryptoTx);
      await pumpEventQueue();
      expect(vm.state.transaction, cryptoTx);
      expect(vm.state.currentQuote, quote);
      expect(vm.state.status, ViewStatus.ready);
      await vm.close();
    });
  });

  group('TransactionDetailPage', () {
    late MockDetailVm vm;

    setUp(() => vm = MockDetailVm());

    Future<void> pumpPage(
      WidgetTester tester,
      TransactionDetailState state,
    ) async {
      when(() => vm.state).thenReturn(state);
      await tester.pumpApp(
        const TransactionDetailPage(),
        blocs: [BlocProvider<TransactionDetailViewModel>.value(value: vm)],
      );
    }

    testWidgets('amount matches the statement formatting', (tester) async {
      await pumpPage(
        tester,
        TransactionDetailState(status: ViewStatus.ready, transaction: cryptoTx),
      );
      final detail = tester.widget<Text>(
        find.descendant(
          of: find.byKey(AppKeys.detailAmount),
          matching: find.byType(Text),
        ),
      );
      await tester.pumpApp(
        TransactionTile(transaction: cryptoTx, onTap: () {}),
      );
      expect(find.text(detail.data!), findsOneWidget);
      expect(detail.data, brl(r'~R$_500,00'));
    });

    testWidgets('copy puts the id on the clipboard and confirms', (
      tester,
    ) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      await pumpPage(
        tester,
        TransactionDetailState(status: ViewStatus.ready, transaction: cryptoTx),
      );
      await tester.ensureVisible(find.byKey(AppKeys.copyId));
      await tester.tap(find.byKey(AppKeys.copyId));
      await tester.pump();
      expect(copied, ['tx_000123']);
      expect(find.text('Identificador copiado'), findsOneWidget);
    });

    testWidgets('crypto rows show quantity and execution price', (
      tester,
    ) async {
      await pumpPage(
        tester,
        TransactionDetailState(status: ViewStatus.ready, transaction: cryptoTx),
      );
      expect(find.text('0,00141 BTC'), findsOneWidget);
      expect(find.text(brl(r'R$_354.610,00')), findsOneWidget);
      expect(find.text('Compra de cripto'), findsWidgets);
      expect(find.text('28/11/2026 · 10:05'), findsOneWidget);
    });

    testWidgets('not found view', (tester) async {
      await pumpPage(
        tester,
        const TransactionDetailState(status: ViewStatus.ready, notFound: true),
      );
      expect(find.text('Transação não encontrada.'), findsOneWidget);
    });
  });
}
