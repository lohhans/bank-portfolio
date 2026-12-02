import 'package:equatable/equatable.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';

class SettingsState extends Equatable {
  const new({
    this.theme = AppThemePreference.system,
    this.localeCode,
    this.chaos,
    this.coinGeckoChaos,
  });

  final AppThemePreference theme;

  /// `null` segue o idioma do sistema.
  final String? localeCode;

  /// Backend bancário simulado. Só existe no flavor dev.
  final ChaosConfig? chaos;

  /// CoinGecko. Só existe no flavor dev.
  final ChaosConfig? coinGeckoChaos;

  SettingsState copyWith({
    AppThemePreference? theme,
    String? Function()? localeCode,
    ChaosConfig? chaos,
    ChaosConfig? coinGeckoChaos,
  }) => SettingsState(
    theme: theme ?? this.theme,
    localeCode: localeCode == null ? this.localeCode : localeCode(),
    chaos: chaos ?? this.chaos,
    coinGeckoChaos: coinGeckoChaos ?? this.coinGeckoChaos,
  );

  @override
  List<Object?> get props => [theme, localeCode, chaos, coinGeckoChaos];
}
