import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/presentation/settings/view_model/settings_state.dart';

/// Tema, idioma e (no dev) a simulação de condições adversas de rede.
class SettingsViewModel extends Cubit<SettingsState> {
  new({required this._preferences, ChaosController? chaos})
    : _chaos = chaos,
      super(SettingsState(chaos: chaos?.config));

  final PreferencesRepository _preferences;
  final ChaosController? _chaos;

  Future<void> load() async => emit(
    SettingsState(
      theme: await _preferences.themePreference(),
      localeCode: await _preferences.localeCode(),
      chaos: _chaos?.config,
    ),
  );

  Future<void> setTheme(AppThemePreference value) async {
    await _preferences.setThemePreference(value);
    emit(
      SettingsState(
        theme: value,
        localeCode: state.localeCode,
        chaos: state.chaos,
      ),
    );
  }

  Future<void> setLocale(String? code) async {
    await _preferences.setLocaleCode(code);
    emit(
      SettingsState(theme: state.theme, localeCode: code, chaos: state.chaos),
    );
  }

  void updateChaos(ChaosConfig config) {
    final chaos = _chaos;
    if (chaos == null) return;
    chaos.config = config;
    emit(
      SettingsState(
        theme: state.theme,
        localeCode: state.localeCode,
        chaos: config,
      ),
    );
  }
}
