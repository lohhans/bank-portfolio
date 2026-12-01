import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';

/// Bloco de saldo em destaque (identidade "Lastro"). Tocar no card, ou no
/// ícone de informação, abre a explicação de como o saldo é calculado.
class BalanceCard extends StatelessWidget {
  const new({
    required this.summary,
    required this.hidden,
    required this.onExplain,
    super.key,
  });

  final DashboardSummary summary;
  final bool hidden;
  final VoidCallback onExplain;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final onHero = scheme.onPrimary;
    final text = Theme.of(context).textTheme;
    final name = summary.account?.holderName.split(' ').first ?? '';
    final balanceVm = context.read<BalanceVisibilityViewModel>();
    return BlocListener<BalanceVisibilityViewModel, BalanceVisibilityState>(
      listenWhen: (a, b) => !a.authFailed && b.authFailed,
      listener: (context, _) =>
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.authFailed))),
      child: Material(
        key: AppKeys.balanceCard,
        color: scheme.primary,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onExplain,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.greeting(name),
                  style: text.bodyMedium?.copyWith(color: onHero),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      l10n.availableBalance,
                      style: text.bodyMedium?.copyWith(color: onHero),
                    ),
                    IconButton(
                      key: AppKeys.balanceInfo,
                      tooltip: l10n.balanceInfo,
                      color: onHero,
                      iconSize: 18,
                      icon: const Icon(Icons.info_outline),
                      onPressed: onExplain,
                    ),
                    const Spacer(),
                    IconButton(
                      key: AppKeys.balanceToggle,
                      tooltip: hidden ? l10n.showBalance : l10n.hideBalance,
                      color: onHero,
                      icon: Icon(
                        hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => hidden
                          ? balanceVm.reveal(reason: l10n.revealReason)
                          : balanceVm.hide(),
                    ),
                  ],
                ),
                AmountText(
                  summary.availableBalance,
                  key: AppKeys.balanceAmount,
                  hidden: hidden,
                  style: text.headlineMedium?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.pendingAmount(
                    hidden
                        ? context.money.masked
                        : context.money.format(summary.pendingNet),
                  ),
                  style: text.bodySmall?.copyWith(color: onHero),
                ),
                BlocBuilder<SyncStatusViewModel, SyncStatus>(
                  builder: (context, sync) => _UpdatedLabel(
                    lastSyncedAtUtc: sync.lastSyncedAtUtc,
                    color: onHero,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Atualizado há N min", reconstruído a cada minuto para não afirmar que
/// dados antigos são recentes enquanto a tela fica aberta.
class _UpdatedLabel extends StatefulWidget {
  const new({required this.lastSyncedAtUtc, required this.color});

  final DateTime? lastSyncedAtUtc;
  final Color color;

  @override
  State<_UpdatedLabel> createState() => _UpdatedLabelState();
}

class _UpdatedLabelState extends State<_UpdatedLabel> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.lastSyncedAtUtc;
    if (last == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final minutes = context.clock.nowUtc().difference(last).inMinutes;
    final label = minutes < 1
        ? l10n.updatedNow
        : minutes < 60
        ? l10n.updatedMinutesAgo(minutes)
        : l10n.updatedAt(context.dates.dateTime(last, context.tz));
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: widget.color),
      ),
    );
  }
}
