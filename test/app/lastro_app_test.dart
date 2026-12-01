import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/app/lastro_app.dart';

void main() {
  testWidgets('LastroApp shows the app name', (tester) async {
    await tester.pumpWidget(const LastroApp());
    expect(find.text('Lastro'), findsOneWidget);
  });
}
