import 'package:equatable/equatable.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/period.dart';

/// Filtros combinados do extrato. Conjuntos vazios significam "todos".
class TransactionFilter extends Equatable {
  const new({
    this.directions = const {},
    this.statuses = const {},
    this.period = Period.defaultPeriod,
    this.query = '',
  });

  static const maxQueryLength = 100;

  static final _controlChars = RegExp(r'[\u0000-\u001F\u007F]');

  final Set<TransactionDirection> directions;
  final Set<TransactionStatus> statuses;
  final Period period;

  /// Texto de busca já sanitizado.
  final String query;

  /// Remove caracteres de controle, espaços nas pontas e limita o tamanho.
  static String sanitizeQuery(String raw) {
    final cleaned = raw.replaceAll(_controlChars, '').trim();
    return cleaned.length <= maxQueryLength
        ? cleaned
        : cleaned.substring(0, maxQueryLength).trim();
  }

  /// Quantidade de filtros ativos exibida no botão "Filtros · N".
  int get activeCount =>
      directions.length +
      statuses.length +
      (period == Period.defaultPeriod ? 0 : 1);

  TransactionFilter copyWith({
    Set<TransactionDirection>? directions,
    Set<TransactionStatus>? statuses,
    Period? period,
    String? query,
  }) => TransactionFilter(
    directions: directions ?? this.directions,
    statuses: statuses ?? this.statuses,
    period: period ?? this.period,
    query: query ?? this.query,
  );

  @override
  List<Object?> get props => [directions, statuses, period, query];
}
