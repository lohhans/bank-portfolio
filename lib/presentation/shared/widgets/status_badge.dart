import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

class StatusBadge extends StatelessWidget {
  const new(this.status, {super.key});

  final TransactionStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<LastroStatusColors>()!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background(status),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          context.statusLabel(status),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.foreground(status),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
