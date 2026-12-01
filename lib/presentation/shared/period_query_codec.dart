import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/time/local_date.dart';

/// Período na URL do extrato: `7d`, `30d`, `90d` ou `c:AAAA-MM-DD:AAAA-MM-DD`.
/// Valores inválidos viram o período padrão.
abstract final class PeriodQueryCodec {
  static const Map<String, PeriodPreset> _presets = {
    '7d': PeriodPreset.last7Days,
    '30d': PeriodPreset.last30Days,
    '90d': PeriodPreset.last90Days,
  };

  static String encode(Period period) => switch (period) {
    PresetPeriod(:final preset) =>
      _presets.entries.firstWhere((e) => e.value == preset).key,
    CustomPeriod(:final start, :final end) => 'c:$start:$end',
  };

  static Period decode(String? raw, {required LocalDate today}) {
    if (raw == null) return Period.defaultPeriod;
    final preset = _presets[raw];
    if (preset != null) return PresetPeriod(preset);
    final parts = raw.split(':');
    if (parts.length != 3 || parts.first != 'c') return Period.defaultPeriod;
    final start = _date(parts[1]);
    final end = _date(parts[2]);
    if (start == null || end == null) return Period.defaultPeriod;
    return CustomPeriod.create(
          start: start,
          end: end,
          today: today,
        ).valueOrNull ??
        Period.defaultPeriod;
  }

  static LocalDate? _date(String value) {
    final d = DateTime.tryParse(value);
    return d == null ? null : LocalDate(d.year, d.month, d.day);
  }
}
