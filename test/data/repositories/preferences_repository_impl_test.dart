import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/data/repositories/preferences_repository_impl.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('defaults', () async {
    final repo = PreferencesRepositoryImpl(SharedPreferencesAsync());
    expect(await repo.isBalanceHidden(), isFalse);
    expect(await repo.themePreference(), AppThemePreference.system);
    expect(await repo.localeCode(), isNull);
  });

  test('round-trip', () async {
    final repo = PreferencesRepositoryImpl(SharedPreferencesAsync());
    await repo.setBalanceHidden(true);
    await repo.setThemePreference(AppThemePreference.dark);
    await repo.setLocaleCode('en');
    final again = PreferencesRepositoryImpl(SharedPreferencesAsync());
    expect(await again.isBalanceHidden(), isTrue);
    expect(await again.themePreference(), AppThemePreference.dark);
    expect(await again.localeCode(), 'en');
    await again.setLocaleCode(null);
    expect(await again.localeCode(), isNull);
  });

  test('unknown stored theme falls back to system', () async {
    await SharedPreferencesAsync().setString(
      PreferencesRepositoryImpl.themeKey,
      'neon',
    );
    expect(
      await PreferencesRepositoryImpl(SharedPreferencesAsync())
          .themePreference(),
      AppThemePreference.system,
    );
  });
}
