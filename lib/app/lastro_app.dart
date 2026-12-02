import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lastro/app/dependencies.dart';
import 'package:lastro/app/l10n/delegates.dart';
import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:lastro/app/router.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/presentation/app/balance_visibility_view_model.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/settings/view_model/settings_state.dart';
import 'package:lastro/presentation/settings/view_model/settings_view_model.dart';
import 'package:material_ui/material_ui.dart';

/// Raiz do app: expõe as dependências, cria o estado global e o roteador.
class LastroApp extends StatefulWidget {
  const new({required this.dependencies, super.key});

  final AppDependencies dependencies;

  @override
  State<LastroApp> createState() => _LastroAppState();
}

class _LastroAppState extends State<LastroApp> {
  late final GoRouter _router = buildRouter();
  late final SyncStatusViewModel _sync;
  late final BalanceVisibilityViewModel _balance;
  late final SettingsViewModel _settings;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final deps = widget.dependencies;
    _sync = SyncStatusViewModel(
      watchSyncStatus: deps.watchSyncStatus,
      syncLedger: deps.syncLedger,
      clock: deps.clock,
      networkStatus: deps.networkStatus,
    )..start();
    _balance = BalanceVisibilityViewModel(
      preferences: deps.preferencesRepository,
      revealBalance: deps.revealBalance,
    );
    unawaited(_balance.load());
    _settings = SettingsViewModel(
      preferences: deps.preferencesRepository,
      chaos: deps.chaosController,
      coinGeckoChaos: deps.coinGeckoChaosController,
    );
    unawaited(_settings.load());
    _lifecycle = AppLifecycleListener(onResume: _sync.onAppResumed);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    unawaited(_sync.close());
    unawaited(_balance.close());
    unawaited(_settings.close());
    super.dispose();
  }

  static Locale _resolveLocale(Locale? device, Iterable<Locale> supported) {
    for (final locale in supported) {
      if (locale.languageCode == device?.languageCode) return locale;
    }
    return const Locale('pt');
  }

  @override
  Widget build(BuildContext context) => MultiRepositoryProvider(
    providers: [
      RepositoryProvider.value(value: widget.dependencies),
      RepositoryProvider<TimeZoneConverter>.value(
        value: widget.dependencies.tz,
      ),
      RepositoryProvider<Clock>.value(value: widget.dependencies.clock),
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _sync),
        BlocProvider.value(value: _balance),
        BlocProvider.value(value: _settings),
      ],
      child: BlocBuilder<SettingsViewModel, SettingsState>(
        builder: (context, settings) => MaterialApp.router(
          themeMode: switch (settings.theme) {
            AppThemePreference.system => ThemeMode.system,
            AppThemePreference.light => ThemeMode.light,
            AppThemePreference.dark => ThemeMode.dark,
          },
          locale: settings.localeCode == null
              ? null
              : Locale(settings.localeCode!),
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          theme: lastroLightTheme(),
          darkTheme: lastroDarkTheme(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: _resolveLocale,
          routerConfig: _router,
        ),
      ),
    ),
  );
}
