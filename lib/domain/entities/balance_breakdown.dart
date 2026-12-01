import 'package:equatable/equatable.dart';
import 'package:lastro/domain/money.dart';

/// De onde vem o saldo disponível: abertura + entradas concluídas − saídas
/// concluídas, e o que fica de fora da conta.
class BalanceBreakdown extends Equatable {
  const new({
    required this.openingBalance,
    required this.openingBalanceAt,
    required this.completedInflow,
    required this.inflowCount,
    required this.completedOutflow,
    required this.outflowCount,
    required this.pendingNet,
    required this.pendingCount,
    required this.notCountedCount,
    required this.beforeOpeningCount,
  });

  static const empty = BalanceBreakdown(
    openingBalance: Money.zero,
    openingBalanceAt: null,
    completedInflow: Money.zero,
    inflowCount: 0,
    completedOutflow: Money.zero,
    outflowCount: 0,
    pendingNet: Money.zero,
    pendingCount: 0,
    notCountedCount: 0,
    beforeOpeningCount: 0,
  );

  /// Retrato do saldo em [openingBalanceAt]; `null` sem conta sincronizada.
  final Money openingBalance;
  final DateTime? openingBalanceAt;

  /// Concluídas a partir da abertura.
  final Money completedInflow;
  final int inflowCount;
  final Money completedOutflow;
  final int outflowCount;

  /// Pendentes ("a liquidar"): fora do saldo até serem concluídas.
  final Money pendingNet;
  final int pendingCount;

  /// Falhas e estornadas: nunca entram no saldo.
  final int notCountedCount;

  /// Concluídas antes da abertura: já estão no saldo de abertura.
  final int beforeOpeningCount;

  Money get available => openingBalance + completedInflow - completedOutflow;

  @override
  List<Object?> get props => [
    openingBalance,
    openingBalanceAt,
    completedInflow,
    inflowCount,
    completedOutflow,
    outflowCount,
    pendingNet,
    pendingCount,
    notCountedCount,
    beforeOpeningCount,
  ];
}
