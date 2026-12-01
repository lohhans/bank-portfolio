import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/services/ledger_calculator.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

/// Resumo do dashboard para um período. "Hoje" é recalculado a cada emissão,
/// então o período acompanha a virada do dia.
class WatchDashboardSummary {
  new({required this._ledger, required this._clock, required this._tz});

  static const recentCount = 5;

  final LedgerRepository _ledger;
  final Clock _clock;
  final TimeZoneConverter _tz;

  Stream<DashboardSummary> call(Period period) =>
      _ledger.watchLedger().map((ledger) {
        final today = _tz.localDateOf(_clock.nowUtc());
        final txs = ledger.transactions;
        final account = ledger.account;
        return DashboardSummary(
          account: account,
          availableBalance: account == null
              ? Money.zero
              : LedgerCalculator.availableBalance(account, txs),
          pendingNet: LedgerCalculator.pendingNet(txs),
          totals: LedgerCalculator.totals(
            txs,
            period.resolve(today: today, tz: _tz),
          ),
          series: LedgerCalculator.series(
            txs,
            firstDay: period.firstDay(today),
            lastDay: period.lastDay(today),
            size: period.bucketSize(today),
            tz: _tz,
          ),
          recent: txs.take(recentCount).toList(growable: false),
        );
      });
}
