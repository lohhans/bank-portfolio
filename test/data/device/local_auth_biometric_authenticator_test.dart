import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/data/device/local_auth_biometric_authenticator.dart';
import 'package:lastro/domain/services/biometric_authenticator.dart';
import 'package:local_auth/local_auth.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuth extends Mock implements LocalAuthentication;

void main() {
  late _MockAuth auth;
  late LocalAuthBiometricAuthenticator authenticator;

  setUp(() {
    auth = _MockAuth();
    authenticator = LocalAuthBiometricAuthenticator(auth);
    when(() => auth.isDeviceSupported()).thenAnswer((_) async => true);
  });

  void answer(Future<bool> Function() result) => when(
    () => auth.authenticate(
      localizedReason: any(named: 'localizedReason'),
      persistAcrossBackgrounding: any(named: 'persistAcrossBackgrounding'),
    ),
  ).thenAnswer((_) => result());

  test('unsupported device is unavailable', () async {
    when(() => auth.isDeviceSupported()).thenAnswer((_) async => false);
    expect(
      await authenticator.authenticate(reason: 'r'),
      AuthOutcome.unavailable,
    );
  });

  test('true is success and false is cancelledOrFailed', () async {
    answer(() async => true);
    expect(await authenticator.authenticate(reason: 'r'), AuthOutcome.success);
    answer(() async => false);
    expect(
      await authenticator.authenticate(reason: 'r'),
      AuthOutcome.cancelledOrFailed,
    );
  });

  test(
    'missing credentials or hardware is unavailable; other errors fail',
    () async {
      for (final code in [
        LocalAuthExceptionCode.noCredentialsSet,
        LocalAuthExceptionCode.noBiometricsEnrolled,
        LocalAuthExceptionCode.noBiometricHardware,
      ]) {
        answer(() async => throw LocalAuthException(code: code));
        expect(
          await authenticator.authenticate(reason: 'r'),
          AuthOutcome.unavailable,
          reason: code.name,
        );
      }
      answer(
        () async => throw const LocalAuthException(
          code: LocalAuthExceptionCode.userCanceled,
        ),
      );
      expect(
        await authenticator.authenticate(reason: 'r'),
        AuthOutcome.cancelledOrFailed,
      );
    },
  );
}
