/// Resposta com formato inesperado (parsing defensivo).
class ParsingException implements Exception {
  const new(this.reason);

  final String reason;

  @override
  String toString() => 'ParsingException($reason)';
}
