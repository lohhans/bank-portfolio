import 'package:equatable/equatable.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';

class SettingsState extends Equatable {
  const new({
    this.theme = AppThemePreference.system,
    this.localeCode,
    this.chaos,
  });

  final AppThemePreference theme;

  /// `null` segue o idioma do sistema.
  final String? localeCode;

  /// Só existe no flavor dev.
  final ChaosConfig? chaos;

  @override
  List<Object?> get props => [theme, localeCode, chaos];
}
