import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/presentation/settings/view_model/settings_state.dart';

/// Tema, idioma e (no dev) a simulação de condições adversas de rede.
class SettingsViewModel extends Cubit<SettingsState> {
  new({
    required this._preferences,
    ChaosController? chaos,
    ChaosController? coinGeckoChaos,
  }) : _chaos = chaos,
       _coinGeckoChaos = coinGeckoChaos,
       super(
         SettingsState(
           chaos: chaos?.config,
           coinGeckoChaos: coinGeckoChaos?.config,
         ),
       );

  final PreferencesRepository _preferences;
  final ChaosController? _chaos;
  final ChaosController? _coinGeckoChaos;

  Future<void> load() async => emit(
    SettingsState(
      theme: await _preferences.themePreference(),
      localeCode: await _preferences.localeCode(),
      chaos: _chaos?.config,
      coinGeckoChaos: _coinGeckoChaos?.config,
    ),
  );

  Future<void> setTheme(AppThemePreference value) async {
    await _preferences.setThemePreference(value);
    emit(state.copyWith(theme: value));
  }

  Future<void> setLocale(String? code) async {
    await _preferences.setLocaleCode(code);
    emit(state.copyWith(localeCode: () => code));
  }

  /// Simulação do backend bancário.
  void updateChaos(ChaosConfig config) {
    final chaos = _chaos;
    if (chaos == null) return;
    chaos.config = config;
    emit(state.copyWith(chaos: config));
  }

  /// Simulação da CoinGecko, independente da do backend bancário.
  void updateCoinGeckoChaos(ChaosConfig config) {
    final chaos = _coinGeckoChaos;
    if (chaos == null) return;
    chaos.config = config;
    emit(state.copyWith(coinGeckoChaos: config));
  }
}
