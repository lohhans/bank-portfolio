import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/lastro_app.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/presentation/settings/view/settings_page.dart';
import 'package:lastro/presentation/settings/view_model/settings_state.dart';
import 'package:lastro/presentation/settings/view_model/settings_view_model.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_dependencies.dart';

void main() {
  group('SettingsViewModel', () {
    test('load reads preferences; setters persist and emit', () async {
      final prefs = FakePreferencesRepository()
        ..theme = AppThemePreference.dark
        ..locale = 'en';
      final vm = SettingsViewModel(preferences: prefs);
      await vm.load();
      expect(
        vm.state,
        const SettingsState(theme: AppThemePreference.dark, localeCode: 'en'),
      );
      await vm.setTheme(AppThemePreference.light);
      await vm.setLocale(null);
      expect(prefs.theme, AppThemePreference.light);
      expect(prefs.locale, isNull);
      expect(vm.state, const SettingsState(theme: AppThemePreference.light));
      await vm.close();
    });

    test(
      'chaos is null without controller and updates the controller with one',
      () async {
        expect(
          SettingsViewModel(preferences: FakePreferencesRepository())
              .state
              .chaos,
          isNull,
        );
        final chaos = ChaosController(const ChaosConfig());
        final vm = SettingsViewModel(
          preferences: FakePreferencesRepository(),
          chaos: chaos,
        );
        expect(vm.state.chaos, const ChaosConfig());
        vm.updateChaos(const ChaosConfig(offline: true));
        expect(chaos.config.offline, isTrue);
        expect(vm.state.chaos!.offline, isTrue);
        await vm.close();
      },
    );
  });

  testWidgets(
    'settings page hides chaos without controller and toggles offline with one',
    (tester) async {
      final noChaos = SettingsViewModel(
        preferences: FakePreferencesRepository(),
      );
      await tester.pumpApp(
        const SettingsPage(),
        blocs: [BlocProvider<SettingsViewModel>.value(value: noChaos)],
      );
      expect(find.text('Simulação de rede (somente dev)'), findsNothing);
      expect(find.text('Escuro'), findsOneWidget);

      final chaos = ChaosController(const ChaosConfig());
      final withChaos = SettingsViewModel(
        preferences: FakePreferencesRepository(),
        chaos: chaos,
      );
      await tester.pumpApp(
        const SettingsPage(),
        blocs: [BlocProvider<SettingsViewModel>.value(value: withChaos)],
      );
      await tester.ensureVisible(
        find.widgetWithText(SwitchListTile, 'Sem conexão'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Sem conexão'));
      await tester.pump();
      expect(chaos.config.offline, isTrue);
      await noChaos.close();
      await withChaos.close();
    },
  );

  testWidgets('LastroApp applies the stored dark theme', (tester) async {
    final deps = TestDependencies();
    deps.preferences.theme = AppThemePreference.dark;
    await tester.pumpWidget(
      LastroApp(dependencies: deps.build(flavor: Flavor.prod)),
    );
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
