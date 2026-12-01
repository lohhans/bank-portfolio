import 'package:equatable/equatable.dart';

/// Motivos de validação de entrada do usuário.
enum ValidationCode {
  periodStartAfterEnd,
  periodEndInFuture,
  periodTooLong,
  invalidTransactionId,
}

/// Falha tipada: nenhuma exceção crua passa da camada de dados.
sealed class Failure extends Equatable {
  const new();

  @override
  List<Object?> get props => const [];
}

/// Sem conexão com a rede.
final class OfflineFailure extends Failure {
  const new();
}

/// A requisição demorou além do limite.
final class TimeoutFailure extends Failure {
  const new();
}

/// O servidor recusou por excesso de requisições (HTTP 429).
final class RateLimitedFailure extends Failure {
  const new({this.retryAfter});

  final Duration? retryAfter;

  @override
  List<Object?> get props => [retryAfter];
}

/// Resposta HTTP de erro que não é limite de requisições.
final class ServerFailure extends Failure {
  const new(this.statusCode);

  final int statusCode;

  @override
  List<Object?> get props => [statusCode];
}

/// Resposta em formato inesperado.
final class ParsingFailure extends Failure {
  const new(this.reason);

  final String reason;

  @override
  List<Object?> get props => [reason];
}

/// Erro ao ler ou gravar no banco local.
final class StorageFailure extends Failure {
  const new();
}

/// O recurso pedido não existe.
final class NotFoundFailure extends Failure {
  const new();
}

/// O certificado do servidor não corresponde aos pins configurados.
final class PinningFailure extends Failure {
  const new();
}

/// A autenticação biométrica foi cancelada ou falhou.
final class BiometricFailure extends Failure {
  const new();
}

/// Entrada inválida do usuário.
final class ValidationFailure extends Failure {
  const new(this.code);

  final ValidationCode code;

  @override
  List<Object?> get props => [code];
}

/// Erro não previsto.
final class UnexpectedFailure extends Failure {
  const new();
}
