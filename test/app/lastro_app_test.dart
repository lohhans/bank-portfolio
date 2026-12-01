import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/lastro_app.dart';

import '../helpers/test_dependencies.dart';

void main() {
  testWidgets('LastroApp boots on the dashboard and starts a sync', (
    tester,
  ) async {
    final deps = TestDependencies();
    await tester.pumpWidget(LastroApp(dependencies: deps.build()));
    await tester.pump();
    expect(find.text('Lastro'), findsWidgets);
    expect(deps.sync.calls, 1);
  });
}
