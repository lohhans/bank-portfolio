import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

String rangeLabel(BuildContext context, CryptoRange range) {
  final l10n = context.l10n;
  return switch (range) {
    CryptoRange.day => l10n.rangeDay,
    CryptoRange.week => l10n.rangeWeek,
    CryptoRange.month => l10n.rangeMonth,
    CryptoRange.quarter => l10n.rangeQuarter,
    CryptoRange.year => l10n.rangeYear,
  };
}

String rangeDescription(BuildContext context, CryptoRange range) {
  final l10n = context.l10n;
  return switch (range) {
    CryptoRange.day => l10n.rangeDescDay,
    CryptoRange.week => l10n.rangeDescWeek,
    CryptoRange.month => l10n.rangeDescMonth,
    CryptoRange.quarter => l10n.rangeDescQuarter,
    CryptoRange.year => l10n.rangeDescYear,
  };
}

/// Períodos do gráfico de preço.
class RangeSelector extends StatelessWidget {
  const new({required this.range, required this.onChanged, super.key});

  final CryptoRange range;
  final ValueChanged<CryptoRange> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<CryptoRange>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(48, 48)),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      segments: [
        for (final r in CryptoRange.values)
          ButtonSegment(value: r, label: Text(rangeLabel(context, r))),
      ],
      selected: {range},
      onSelectionChanged: (s) => onChanged(s.single),
    ),
  );
}
