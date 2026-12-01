import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/l10n/delegates.dart';
import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:material_ui/material_ui.dart';

import 'fixed_clock.dart';

const testTz = FixedOffsetTimeZoneConverter(Duration(hours: -3));

extension PumpApp on WidgetTester {
  /// Monta [child] com tema, localização (pt por padrão), fuso UTC−3 e
  /// relógio fixo em 30/11/2026 15:00Z.
  Future<void> pumpApp(
    Widget child, {
    Locale locale = const Locale('pt'),
    ThemeData? theme,
    Clock? clock,
    List<BlocProvider> blocs = const [],
  }) async {
    Widget app = MaterialApp(
      theme: theme ?? lastroLightTheme(),
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );
    if (blocs.isNotEmpty) app = MultiBlocProvider(providers: blocs, child: app);
    await pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<TimeZoneConverter>.value(value: testTz),
          RepositoryProvider<Clock>.value(
            value: clock ?? FixedClock(DateTime.utc(2026, 11, 30, 15)),
          ),
        ],
        child: app,
      ),
    );
    await pump();
  }
}
