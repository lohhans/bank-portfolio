import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/domain/services/biometric_authenticator.dart';

/// Exibe o saldo oculto após autenticar o dono do aparelho. Sem biometria nem
/// credencial cadastradas, exibe sem autenticar (limitação documentada).
class RevealBalance {
  new({required this._authenticator, required this._preferences});

  final BiometricAuthenticator _authenticator;
  final PreferencesRepository _preferences;

  Future<Result<void>> call({required String reason}) async {
    final outcome = await _authenticator.authenticate(reason: reason);
    if (outcome == AuthOutcome.cancelledOrFailed) {
      return const Err(BiometricFailure());
    }
    await _preferences.setBalanceHidden(false);
    return const Ok(null);
  }
}
