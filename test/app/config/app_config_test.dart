import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/config/app_config.dart';

void main() {
  test('nonEmpty maps blank to null', () {
    expect(AppConfig.nonEmpty(''), isNull);
    expect(AppConfig.nonEmpty('  '), isNull);
    expect(AppConfig.nonEmpty('abc'), 'abc');
  });

  test('base urls are https', () {
    expect(AppConfig.bankApiBaseUrl, startsWith('https://'));
    expect(AppConfig.coinGeckoBaseUrl, startsWith('https://'));
  });

  test('fromEnvironment reads PINNING_ENABLED from the build', () {
    expect(
      AppConfig.fromEnvironment(Flavor.prod).pinningEnabled,
      const bool.fromEnvironment('PINNING_ENABLED'),
    );
  });
}
