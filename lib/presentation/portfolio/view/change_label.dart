import 'package:decimal/decimal.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Variação em 24h com seta e sinal (não depende só de cor) e rótulo de
/// acessibilidade com "alta"/"queda". É dado de mercado: nunca é ocultado.
class ChangeLabel extends StatelessWidget {
  const new(this.percent, {super.key});

  final Decimal? percent;

  @override
  Widget build(BuildContext context) {
    final value = percent;
    if (value == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final up = value >= Decimal.zero;
    final scheme = Theme.of(context).colorScheme;
    final color = up ? scheme.primary : scheme.error;
    final text = context.money.percent(value, signed: true);
    final magnitude = context.money.percent(value.abs());
    return Semantics(
      label: up ? l10n.change24hUp(magnitude) : l10n.change24hDown(magnitude),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.arrow_drop_up : Icons.arrow_drop_down,
            size: 18,
            color: color,
          ),
          Text(
            l10n.change24hLabel(text),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
