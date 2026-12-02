import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/presentation/shared/rate_limit_cooldown.dart';

import '../../helpers/fixed_clock.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 12);
  final cooldown = RateLimitCooldown(clock: FixedClock(now));

  test('429 with retryAfter waits that long from the failure', () {
    final event = FailureEvent(
      const RateLimitedFailure(retryAfter: Duration(seconds: 5)),
      now.subtract(const Duration(seconds: 2)),
    );
    expect(cooldown.untilFrom(event), now.add(const Duration(seconds: 3)));
  });

  test('429 without retryAfter waits 30 s', () {
    final event = FailureEvent(const RateLimitedFailure(), now);
    expect(cooldown.untilFrom(event), now.add(const Duration(seconds: 30)));
  });

  test('cooldown already over is null', () {
    final event = FailureEvent(
      const RateLimitedFailure(retryAfter: Duration(seconds: 5)),
      now.subtract(const Duration(seconds: 6)),
    );
    expect(cooldown.untilFrom(event), isNull);
  });

  test('other failures and no failure are null', () {
    expect(
      cooldown.untilFrom(FailureEvent(const OfflineFailure(), now)),
      isNull,
    );
    expect(cooldown.untilFrom(null), isNull);
  });
}
