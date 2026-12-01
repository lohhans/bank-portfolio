import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/page_fixtures.dart';
import '../../helpers/pump_app.dart';

String brl(String s) => s.replaceAll('_', ' ').replaceAll('~', '−');

void main() {
  for (final page in FixturePage.values) {
    for (final theme in [lastroLightTheme(), lastroDarkTheme()]) {
      testWidgets('${page.name} a11y guidelines (${theme.brightness.name})', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final (widget, blocs) = fixturePage(page);
        await tester.pumpApp(widget, blocs: blocs, theme: theme);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }

    testWidgets('${page.name} has no overflow at text scale 2.0', (
      tester,
    ) async {
      final (widget, blocs) = fixturePage(page);
      await tester.pumpApp(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: widget,
        ),
        blocs: blocs,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('english locale renders English copy and en money', (
    tester,
  ) async {
    final (widget, blocs) = fixturePage(FixturePage.dashboard);
    await tester.pumpApp(widget, blocs: blocs, locale: const Locale('en'));
    expect(find.text('Available balance'), findsOneWidget);
    expect(find.text(brl(r'R$_12,480.35')), findsOneWidget);
  });
}
