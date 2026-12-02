import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/router.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/presentation/shared/app_routes.dart';
import 'package:lastro/presentation/shared/period_query_codec.dart';

void main() {
  test('named locations', () {
    final r = buildRouter();
    expect(
      r.namedLocation(AppRoutes.statement, queryParameters: {'periodo': '7d'}),
      '/extrato?periodo=7d',
    );
    expect(
      r.namedLocation(
        AppRoutes.transactionDetail,
        pathParameters: {'id': 'tx_1'},
      ),
      '/extrato/transacao/tx_1',
    );
    expect(r.namedLocation(AppRoutes.settings), '/ajustes');
    expect(r.namedLocation(AppRoutes.dashboard), '/');
  });

  test('period codec round-trips and rejects garbage', () {
    const today = LocalDate(2026, 11, 30);
    final custom = (CustomPeriod.create(
      start: const LocalDate(2026, 11, 1),
      end: today,
      today: today,
    ) as Ok<CustomPeriod>).value;
    for (final p in [
      const PresetPeriod(PeriodPreset.last7Days),
      const PresetPeriod(PeriodPreset.last90Days),
      custom,
    ]) {
      expect(
        PeriodQueryCodec.decode(PeriodQueryCodec.encode(p), today: today),
        p,
      );
    }
    expect(PeriodQueryCodec.encode(custom), 'c:2026-11-01:2026-11-30');
    for (final raw in [
      null,
      '',
      '12d',
      'c:2026-12-01:2026-11-01',
      'c:x',
      'c:2026-11-01',
    ]) {
      expect(
        PeriodQueryCodec.decode(raw, today: today),
        Period.defaultPeriod,
        reason: raw,
      );
    }
  });
}
