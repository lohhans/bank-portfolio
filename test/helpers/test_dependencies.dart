import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/dependencies.dart';
import 'package:lastro/core/logging/app_logger.dart';
import 'package:lastro/domain/services/biometric_authenticator.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

import 'fakes.dart';
import 'fixed_clock.dart';

/// Dependências do app com repositórios falsos, para testes de widget.
class TestDependencies {
  new({DateTime? now})
    : clock = FixedClock(now ?? DateTime.utc(2026, 11, 30, 15)),
      ledger = FakeLedgerRepository(),
      sync = FakeSyncRepository(),
      quotes = FakeQuoteRepository(),
      preferences = FakePreferencesRepository(),
      biometric = FakeBiometricAuthenticator(AuthOutcome.success);

  final FixedClock clock;
  final FakeLedgerRepository ledger;
  final FakeSyncRepository sync;
  final FakeQuoteRepository quotes;
  final FakePreferencesRepository preferences;
  final FakeBiometricAuthenticator biometric;
  final FakeNetworkStatus network = FakeNetworkStatus();
  final FakePriceHistoryRepository histories = FakePriceHistoryRepository();

  AppDependencies build({Flavor flavor = Flavor.dev}) => AppDependencies(
    config: AppConfig(flavor: flavor),
    clock: clock,
    tz: const FixedOffsetTimeZoneConverter(Duration(hours: -3)),
    logger: const NoopLogger(),
    ledgerRepository: ledger,
    syncRepository: sync,
    quoteRepository: quotes,
    priceHistoryRepository: histories,
    preferencesRepository: preferences,
    biometricAuthenticator: biometric,
    networkStatus: network,
  );
}
