import 'package:decimal/decimal.dart';
import 'package:lastro/presentation/shared/coin_symbols.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Distribuição da carteira: barra proporcional (decorativa) e legenda em
/// texto. Com o saldo oculto, só os símbolos aparecem.
class AllocationBar extends StatelessWidget {
  const new({required this.basisPoints, required this.hidden, super.key});

  /// Pontos-base por moeda, somando 10000, na ordem de exibição.
  final Map<String, int> basisPoints;
  final bool hidden;

  static List<Color> palette(ColorScheme scheme) => [
    scheme.primary,
    scheme.tertiary,
    scheme.secondary,
    scheme.error,
    scheme.outline,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = palette(Theme.of(context).colorScheme);
    final entries = basisPoints.entries.toList();
    Color colorAt(int i) => colors[i % colors.length];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!hidden)
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < entries.length; i++)
                      Expanded(
                        flex: entries[i].value,
                        child: ColoredBox(color: colorAt(i)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (var i = 0; i < entries.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colorAt(i),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(_legend(context, entries[i].key, entries[i].value)),
                ],
              ),
          ],
        ),
      ],
    );
  }

  String _legend(BuildContext context, String coinId, int basisPoints) {
    final symbol = coinSymbol(coinId);
    if (hidden) return symbol;
    return '$symbol ${context.money.percent(_percent(basisPoints))}';
  }

  static Decimal _percent(int basisPoints) =>
      (Decimal.fromInt(basisPoints) / Decimal.fromInt(100)).toDecimal();
}
