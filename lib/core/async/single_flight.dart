/// Garante uma única execução em andamento: chamadas concorrentes recebem o
/// mesmo `Future` (deduplicação).
class SingleFlight<T> {
  Future<T>? _inFlight;

  bool get isRunning => _inFlight != null;

  Future<T> run(Future<T> Function() task) {
    final running = _inFlight;
    if (running != null) return running;
    final future = Future<T>.sync(task).whenComplete(() => _inFlight = null);
    _inFlight = future;
    return future;
  }
}
