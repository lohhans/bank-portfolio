enum AuthOutcome { success, cancelledOrFailed, unavailable }

/// Autenticação do dono do aparelho (biometria ou credencial do sistema).
abstract interface class BiometricAuthenticator {
  Future<AuthOutcome> authenticate({required String reason});
}
