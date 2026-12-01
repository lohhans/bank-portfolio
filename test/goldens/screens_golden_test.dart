@Tags(['golden'])
library;

import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/l10n/delegates.dart';
import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fixed_clock.dart';
import '../helpers/page_fixtures.dart';
import '../helpers/pump_app.dart';

Widget _screen(FixturePage page, ThemeData theme, {double textScale = 1}) {
  final (widget, blocs) = fixturePage(page);
  return SizedBox(
    width: 390,
    height: 844,
    child: MultiRepositoryProvider(
      providers: [
        RepositoryProvider<TimeZoneConverter>.value(value: testTz),
        RepositoryProvider<Clock>.value(
          value: FixedClock(DateTime.utc(2026, 11, 30, 15)),
        ),
      ],
      child: MultiBlocProvider(
        providers: blocs,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          locale: const Locale('pt'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: widget,
        ),
      ),
    ),
  );
}

void main() {
  for (final page in FixturePage.values) {
    unawaited(
      goldenTest(
        '${page.name} screen',
        fileName: page.name,
        builder: () => GoldenTestGroup(
          columns: 3,
          children: [
            GoldenTestScenario(
              name: 'claro',
              child: _screen(page, lastroLightTheme()),
            ),
            GoldenTestScenario(
              name: 'escuro',
              child: _screen(page, lastroDarkTheme()),
            ),
            GoldenTestScenario(
              name: 'fonte 2x',
              child: _screen(page, lastroLightTheme(), textScale: 2),
            ),
          ],
        ),
      ),
    );
  }
}
