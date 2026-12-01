import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Valor monetário formatado; oculto quando [hidden].
class AmountText extends StatelessWidget {
  const new(
    this.money, {
    this.signed = false,
    this.hidden = false,
    this.strike = false,
    this.style,
    super.key,
  });

  final Money money;
  final bool signed;
  final bool hidden;

  /// Riscado: transação que não conta no saldo (falha ou estornada).
  final bool strike;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = hidden
        ? context.money.masked
        : context.money.format(money, signed: signed);
    final widget = Text(
      text,
      style: (style ?? const TextStyle()).copyWith(
        decoration: strike ? TextDecoration.lineThrough : null,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return hidden
        ? Semantics(
            label: context.l10n.hiddenValue,
            excludeSemantics: true,
            child: widget,
          )
        : widget;
  }
}
