import 'package:equatable/equatable.dart';
import 'package:lastro/core/failure.dart';

/// Falha de uma atualização e o instante em que ela terminou.
class FailureEvent extends Equatable {
  const new(this.failure, this.atUtc);

  final Failure failure;
  final DateTime atUtc;

  @override
  List<Object?> get props => [failure, atUtc];
}
