import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/boot_error_app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('boot error screen explains and retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(BootErrorApp(onRetry: () => retries++));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    expect(retries, 1);
  });
}
