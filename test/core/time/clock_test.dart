import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/time/clock.dart';

import '../../helpers/fixed_clock.dart';

void main() {
  test('system clock returns UTC', () {
    expect(const SystemClock().nowUtc().isUtc, isTrue);
  });

  test('fixed clock advances and can be set', () {
    final clock = FixedClock(DateTime.utc(2026, 11, 30, 12))
      ..advance(const Duration(minutes: 5));
    expect(clock.nowUtc(), DateTime.utc(2026, 11, 30, 12, 5));
    clock.set(DateTime.utc(2027));
    expect(clock.nowUtc(), DateTime.utc(2027));
  });
}
