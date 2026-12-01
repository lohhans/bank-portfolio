import 'dart:developer' as developer;

/// Logger da aplicação. Nunca recebe valores, descrições, documentos,
/// cursores, chaves ou corpos de requisição.
abstract interface class AppLogger {
  void debug(String message);

  void warning(String message, {Object? error});

  void error(String message, {Object? error, StackTrace? stackTrace});
}

/// Escreve no log do `dart:developer` (visível no DevTools); usado no dev.
final class DeveloperLogger implements AppLogger {
  const new();

  @override
  void debug(String message) => developer.log(message, name: 'lastro');

  @override
  void warning(String message, {Object? error}) =>
      developer.log(message, name: 'lastro', level: 900, error: error);

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) =>
      developer.log(
        message,
        name: 'lastro',
        level: 1000,
        error: error,
        stackTrace: stackTrace,
      );
}

/// Descarta tudo.
final class NoopLogger implements AppLogger {
  const new();

  @override
  void debug(String message) {}

  @override
  void warning(String message, {Object? error}) {}

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) {}
}
