/// Conectividade do aparelho.
abstract interface class NetworkStatus {
  Future<bool> isOnline();

  /// Emite `true`/`false` quando a conectividade muda.
  Stream<bool> get onChange;
}
