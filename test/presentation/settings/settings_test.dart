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
      expect(find.text('Backend bancário (somente dev)'), findsNothing);
      expect(find.text('CoinGecko (somente dev)'), findsNothing);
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

  test('CoinGecko chaos updates only its own controller', () async {
    final bank = ChaosController(const ChaosConfig());
    final coinGecko = ChaosController(const ChaosConfig());
    final vm = SettingsViewModel(
      preferences: FakePreferencesRepository(),
      chaos: bank,
      coinGeckoChaos: coinGecko,
    );
    expect(vm.state.coinGeckoChaos, const ChaosConfig());
    vm.updateCoinGeckoChaos(const ChaosConfig(force429: true));
    expect(coinGecko.config.force429, isTrue);
    expect(bank.config.force429, isFalse);
    expect(vm.state.coinGeckoChaos!.force429, isTrue);
    expect(vm.state.chaos!.force429, isFalse);
    await vm.load();
    expect(vm.state.coinGeckoChaos!.force429, isTrue);
    await vm.close();
  });

  testWidgets('CoinGecko section toggles only the CoinGecko controller', (
    tester,
  ) async {
    final bank = ChaosController(const ChaosConfig());
    final coinGecko = ChaosController(const ChaosConfig());
    final vm = SettingsViewModel(
      preferences: FakePreferencesRepository(),
      chaos: bank,
      coinGeckoChaos: coinGecko,
    );
    await tester.pumpApp(
      const SettingsPage(),
      blocs: [BlocProvider<SettingsViewModel>.value(value: vm)],
    );
    expect(find.text('Backend bancário (somente dev)'), findsOneWidget);
    // A seção da CoinGecko é a última da lista: o 429 visível depois de rolar
    // até o fim é o dela.
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('CoinGecko (somente dev)'), findsOneWidget);
    await tester.tap(
      find
          .widgetWithText(SwitchListTile, 'Forçar limite de requisições (429)')
          .last,
    );
    await tester.pump();
    expect(coinGecko.config.force429, isTrue);
    expect(bank.config.force429, isFalse);
    // A seção da CoinGecko não tem a opção de respostas malformadas: ela é
    // a última da lista, e o último item é a opção de sem conexão.
    final tiles = tester.widgetList<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect((tiles.last.title! as Text).data, 'Sem conexão');
    await vm.close();
  });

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
