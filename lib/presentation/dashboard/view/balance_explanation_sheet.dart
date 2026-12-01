import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/entities/balance_breakdown.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';

/// Abre a explicação de como o saldo disponível é montado.
Future<void> showBalanceExplanation(
  BuildContext context, {
  required BalanceBreakdown balance,
  required CryptoPortfolio portfolio,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      BalanceExplanationSheet(balance: balance, portfolio: portfolio),
);

/// Conta do saldo com os valores reais e o que fica de fora dela.
///
/// Segue a visibilidade global: com o saldo oculto, os valores aparecem
/// mascarados e só as regras ficam legíveis.
class BalanceExplanationSheet extends StatelessWidget {
  const new({required this.balance, required this.portfolio, super.key});

  final BalanceBreakdown balance;
  final CryptoPortfolio portfolio;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final hidden = context.select<BalanceVisibilityViewModel, bool>(
      (b) => b.state.hidden,
    );
    String amount(Money money, {bool signed = false}) => hidden
        ? context.money.masked
        : context.money.format(money, signed: signed);
    final openingAt = balance.openingBalanceAt;
    final openingLabel = openingAt == null
        ? l10n.balanceOpening('—')
        : l10n.balanceOpening(
            context.dates.fullDate(context.tz.localDateOf(openingAt)),
          );
    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(title, style: text.titleSmall),
      ),
    );

    return SafeArea(
      child: SingleChildScrollView(
        key: AppKeys.balanceExplanation,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.balanceInfo, style: text.titleLarge),
            ),
            const SizedBox(height: 12),
            _Line(
              label: openingLabel,
              amount: balance.openingBalance,
              hidden: hidden,
            ),
            _Line(
              label: l10n.balanceInflows(balance.inflowCount),
              amount: balance.completedInflow,
              sign: '+',
              hidden: hidden,
            ),
            _Line(
              label: l10n.balanceOutflows(balance.outflowCount),
              amount: balance.completedOutflow,
              sign: '−',
              hidden: hidden,
            ),
            const Divider(height: 20),
            _Line(
              label: l10n.availableBalance,
              amount: balance.available,
              sign: '=',
              hidden: hidden,
              emphasis: true,
            ),
            section(l10n.balanceLeftOut),
            _Note(
              icon: Icons.schedule_outlined,
              text: l10n.balancePendingNote(
                balance.pendingCount,
                amount(balance.pendingNet),
              ),
            ),
            _Note(
              icon: Icons.block_outlined,
              text: l10n.balanceNotCountedNote(balance.notCountedCount),
            ),
            if (balance.beforeOpeningCount > 0)
              _Note(
                icon: Icons.history_outlined,
                text: l10n.balanceBeforeOpeningNote(balance.beforeOpeningCount),
              ),
            if (portfolio.positions.isNotEmpty)
              _Note(
                icon: Icons.currency_bitcoin_outlined,
                text: l10n.balanceCryptoNote(amount(portfolio.total)),
              ),
            section(l10n.balanceFiltersTitle),
            _Note(
              icon: Icons.filter_alt_off_outlined,
              text: l10n.balanceFiltersNote,
            ),
            _Note(
              icon: Icons.phone_android_outlined,
              text: l10n.balanceSourceNote,
            ),
          ],
        ),
      ),
    );
  }
}

/// Uma parcela da conta: rótulo à esquerda, sinal e valor à direita.
class _Line extends StatelessWidget {
  const new({
    required this.label,
    required this.amount,
    required this.hidden,
    this.sign,
    this.emphasis = false,
  });

  final String label;
  final Money amount;
  final bool hidden;
  final String? sign;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = emphasis
        ? text.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : text.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            child: ExcludeSemantics(child: Text(sign ?? '', style: style)),
          ),
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          AmountText(amount, hidden: hidden, style: style),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const new({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.outline),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}
