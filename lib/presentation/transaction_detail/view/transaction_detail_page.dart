import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/coin_symbols.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:lastro/presentation/shared/widgets/empty_view.dart';
import 'package:lastro/presentation/shared/widgets/skeleton_list.dart';
import 'package:lastro/presentation/shared/widgets/status_badge.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_state.dart';
import 'package:lastro/presentation/transaction_detail/view_model/transaction_detail_view_model.dart';
import 'package:material_ui/material_ui.dart';

class TransactionDetailPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.detailTitle)),
    body: BlocBuilder<TransactionDetailViewModel, TransactionDetailState>(
      builder: (context, state) {
        final t = state.transaction;
        if (state.status != ViewStatus.ready) return const SkeletonList();
        if (state.notFound || t == null) {
          return Center(child: EmptyView(message: context.l10n.notFound));
        }
        return _Details(transaction: t, state: state);
      },
    ),
  );
}

class _Details extends StatelessWidget {
  const new({required this.transaction, required this.state});

  final Transaction transaction;
  final TransactionDetailState state;

  String _method(BuildContext context) {
    final l10n = context.l10n;
    return switch (transaction.method) {
      TransactionMethod.pix => l10n.methodPix,
      TransactionMethod.ted => l10n.methodTed,
      TransactionMethod.boleto => l10n.methodBoleto,
      TransactionMethod.card => l10n.methodCard,
      TransactionMethod.salary => l10n.methodSalary,
      TransactionMethod.cryptoBuy => l10n.methodCryptoBuy,
      TransactionMethod.cryptoSell => l10n.methodCryptoSell,
      TransactionMethod.refund => l10n.methodRefund,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isInflow = t.direction == TransactionDirection.inflow;
    final crypto = t.crypto;
    final cp = t.counterparty;
    final quote = state.currentQuote;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: MergeSemantics(
              child: Column(
                children: [
                  Icon(
                    isInflow ? Icons.arrow_downward : Icons.arrow_upward,
                    color: scheme.onPrimary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      context.directionLabel(t.direction),
                      _method(context),
                    ].join(' · '),
                    style: TextStyle(color: scheme.onPrimary),
                  ),
                  const SizedBox(height: 4),
                  AmountText(
                    t.signedAmount,
                    key: AppKeys.detailAmount,
                    signed: true,
                    strike:
                        !t.countsTowardBalance &&
                        t.status != TransactionStatus.pending,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  StatusBadge(t.status),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              _Row(l10n.fieldDescription, t.description),
              _Row(
                l10n.fieldDateTime,
                context.dates.dateTime(t.occurredAt, context.tz),
              ),
              _Row(l10n.fieldType, context.directionLabel(t.direction)),
              _Row(l10n.fieldMethod, _method(context)),
              _Row(l10n.fieldStatus, context.statusLabel(t.status)),
              if (cp != null)
                _Row(
                  l10n.fieldCounterparty,
                  [cp.name, ?cp.maskedDocument].join('\n'),
                ),
              if (crypto != null) ...[
                _Row(
                  l10n.fieldQuantity,
                  [
                    context.money.quantity(crypto.quantity),
                    coinSymbol(crypto.coinId),
                  ].join(' '),
                ),
                _Row(
                  l10n.fieldExecutionPrice,
                  context.money.format(
                    Money.fromDecimalBrl(crypto.unitPriceBrl),
                  ),
                ),
                if (quote != null)
                  _Row(
                    l10n.fieldCurrentPrice,
                    context.money.format(Money.fromDecimalBrl(quote.priceBrl)),
                  ),
              ],
              _IdRow(id: t.id),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const new(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IdRow extends StatelessWidget {
  const new({required this.id});

  final String id;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = context.l10n.idCopied;
    await Clipboard.setData(ClipboardData(text: id));
    messenger.showSnackBar(SnackBar(content: Text(copied)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.l10n.fieldId,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: SelectableText(
              id,
              textAlign: TextAlign.end,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          IconButton(
            key: AppKeys.copyId,
            tooltip: context.l10n.copyId,
            icon: const Icon(Icons.copy),
            onPressed: () => _copy(context),
          ),
        ],
      ),
    );
  }
}
