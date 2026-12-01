import 'package:equatable/equatable.dart';
import 'package:lastro/domain/entities/account.dart';
import 'package:lastro/domain/entities/balance_breakdown.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/time/local_date.dart';

/// Entradas e saídas concluídas num período.
class PeriodTotals extends Equatable {
  const new({required this.inflow, required this.outflow});

  static const zero = PeriodTotals(inflow: Money.zero, outflow: Money.zero);

  final Money inflow;
  final Money outflow;

  Money get net => inflow - outflow;

  @override
  List<Object?> get props => [inflow, outflow];
}

/// Um balde da série do gráfico (dia ou semana local iniciando em [start]).
class FlowBucket extends Equatable {
  const new({required this.start, required this.inflow, required this.outflow});

  final LocalDate start;
  final Money inflow;
  final Money outflow;

  @override
  List<Object?> get props => [start, inflow, outflow];
}

/// Tudo que o dashboard mostra, calculado no domínio a partir do extrato.
class DashboardSummary extends Equatable {
  const new({
    required this.balance,
    required this.totals,
    required this.series,
    required this.recent,
    this.account,
  });

  final Account? account;
  final BalanceBreakdown balance;
  final PeriodTotals totals;
  final List<FlowBucket> series;
  final List<Transaction> recent;

  Money get availableBalance => balance.available;
  Money get pendingNet => balance.pendingNet;

  @override
  List<Object?> get props => [account, balance, totals, series, recent];
}
