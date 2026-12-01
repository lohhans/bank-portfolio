import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Chips de período (7, 30, 90 dias e personalizado).
class PeriodSelector extends StatelessWidget {
  const new({required this.period, required this.onChanged, super.key});

  final Period period;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = period;
    final presets = {
      PeriodPreset.last7Days: l10n.period7,
      PeriodPreset.last30Days: l10n.period30,
      PeriodPreset.last90Days: l10n.period90,
    };
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final e in presets.entries)
          ChoiceChip(
            label: Text(e.value),
            selected: p is PresetPeriod && p.preset == e.key,
            onSelected: (_) => onChanged(PresetPeriod(e.key)),
          ),
        ChoiceChip(
          label: Text(
            p is CustomPeriod
                ? l10n.periodCustomRange(
                    context.dates.shortDate(p.start),
                    context.dates.shortDate(p.end),
                  )
                : l10n.periodCustom,
          ),
          selected: p is CustomPeriod,
          onSelected: (_) => _pickCustom(context),
        ),
      ],
    );
  }

  Future<void> _pickCustom(BuildContext context) async {
    final tz = context.tz;
    final today = tz.localDateOf(context.clock.nowUtc());
    final now = DateTime(today.year, today.month, today.day);
    final messenger = ScaffoldMessenger.of(context);
    final invalid = context.l10n.periodInvalid;
    final range = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (range == null) return;
    LocalDate local(DateTime d) => LocalDate(d.year, d.month, d.day);
    final result = CustomPeriod.create(
      start: local(range.start),
      end: local(range.end),
      today: today,
    );
    final value = result.valueOrNull;
    if (value == null) {
      messenger.showSnackBar(SnackBar(content: Text(invalid)));
    } else {
      onChanged(value);
    }
  }
}
