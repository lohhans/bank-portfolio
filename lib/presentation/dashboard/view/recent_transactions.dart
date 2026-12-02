import 'package:go_router/go_router.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/empty_view.dart';
import 'package:lastro/presentation/shared/widgets/transaction_tile.dart';
import 'package:material_ui/material_ui.dart';

class RecentTransactions extends StatelessWidget {
  const new({required this.transactions, required this.hidden, super.key});

  final List<Transaction> transactions;
  final bool hidden;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            context.l10n.recent,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        if (transactions.isEmpty)
          EmptyView(message: context.l10n.noTransactions)
        else
          for (final t in transactions)
            TransactionTile(
              transaction: t,
              hidden: hidden,
              onTap: () => context.pushNamed(
                AppRoutes.transactionDetail,
                pathParameters: {'id': t.id},
              ),
            ),
      ],
    ),
  );
}
