enum AppThemePreference { system, light, dark }

/// Preferências do usuário mantidas entre sessões.
abstract interface class PreferencesRepository {
  Future<bool> isBalanceHidden();

  Future<void> setBalanceHidden(bool hidden);

  Future<AppThemePreference> themePreference();

  Future<void> setThemePreference(AppThemePreference value);

  Future<String?> localeCode();

  Future<void> setLocaleCode(String? code);
}
