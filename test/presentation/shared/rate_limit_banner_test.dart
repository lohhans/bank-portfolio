import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/presentation/shared/widgets/rate_limit_banner.dart';

import '../../helpers/fixed_clock.dart';
import '../../helpers/pump_app.dart';

void main() {
  late FixedClock clock;
  late int retries;

  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 11, 30, 15));
    retries = 0;
  });

  Future<void> pumpBanner(WidgetTester tester, Duration wait) => tester.pumpApp(
    RateLimitBanner(
      untilUtc: clock.nowUtc().add(wait),
      onExpired: () => retries++,
    ),
    clock: clock,
  );

  Future<void> elapse(WidgetTester tester, Duration d) async {
    clock.advance(d);
    await tester.pump(d);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('retries automatically only once per visit', (tester) async {
    await pumpBanner(tester, const Duration(seconds: 2));
    await elapse(tester, const Duration(seconds: 2));
    expect(retries, 1);

    // O 429 persiste: nova espera, sem nova tentativa automática.
    await pumpBanner(tester, const Duration(seconds: 2));
    await elapse(tester, const Duration(seconds: 3));
    expect(retries, 1);
    await tester.tap(find.text('Tentar agora'));
    expect(retries, 2);
  });

  testWidgets('screen readers get a static message, not the countdown', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpBanner(tester, const Duration(seconds: 5));
    expect(
      find.bySemanticsLabel(RegExp(r'Nova tentativa em \d')),
      findsNothing,
    );
    expect(
      find.bySemanticsLabel(RegExp('Cotações limitadas pela CoinGecko')),
      findsOneWidget,
    );
    handle.dispose();
  });
}
