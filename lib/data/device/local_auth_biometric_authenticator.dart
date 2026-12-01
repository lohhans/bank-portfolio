import 'package:lastro/domain/services/biometric_authenticator.dart';
import 'package:local_auth/local_auth.dart';

/// Biometria ou credencial do aparelho (PIN, padrão, senha) via `local_auth`.
class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  new(this._auth);

  static const Set<LocalAuthExceptionCode> _unavailable = {
    LocalAuthExceptionCode.noCredentialsSet,
    LocalAuthExceptionCode.noBiometricsEnrolled,
    LocalAuthExceptionCode.noBiometricHardware,
  };

  final LocalAuthentication _auth;

  @override
  Future<AuthOutcome> authenticate({required String reason}) async {
    try {
      if (!await _auth.isDeviceSupported()) return AuthOutcome.unavailable;
      final ok = await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
      return ok ? AuthOutcome.success : AuthOutcome.cancelledOrFailed;
    } on LocalAuthException catch (e) {
      return _unavailable.contains(e.code)
          ? AuthOutcome.unavailable
          : AuthOutcome.cancelledOrFailed;
    }
  }
}
