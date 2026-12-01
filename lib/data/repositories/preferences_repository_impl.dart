import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferências não sensíveis, persistidas entre sessões.
class PreferencesRepositoryImpl implements PreferencesRepository {
  new(this._prefs);

  static const balanceHiddenKey = 'balance_hidden';
  static const themeKey = 'theme_preference';
  static const localeKey = 'locale_code';

  final SharedPreferencesAsync _prefs;

  @override
  Future<bool> isBalanceHidden() async =>
      await _prefs.getBool(balanceHiddenKey) ?? false;

  @override
  Future<void> setBalanceHidden(bool hidden) =>
      _prefs.setBool(balanceHiddenKey, hidden);

  @override
  Future<AppThemePreference> themePreference() async {
    final stored = await _prefs.getString(themeKey);
    return AppThemePreference.values.firstWhere(
      (v) => v.name == stored,
      orElse: () => AppThemePreference.system,
    );
  }

  @override
  Future<void> setThemePreference(AppThemePreference value) =>
      _prefs.setString(themeKey, value.name);

  @override
  Future<String?> localeCode() => _prefs.getString(localeKey);

  @override
  Future<void> setLocaleCode(String? code) => code == null
      ? _prefs.remove(localeKey)
      : _prefs.setString(localeKey, code);
}
