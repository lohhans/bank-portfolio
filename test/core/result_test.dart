import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/core/result.dart';

void main() {
  test('when dispatches ok and err', () {
    expect(const Ok<int>(2).when(ok: (v) => v * 2, err: (_) => -1), 4);
    expect(
      const Err<int>(OfflineFailure())
          .when<Object?>(ok: (_) => null, err: (f) => f),
      const OfflineFailure(),
    );
  });

  test('accessors expose value or failure', () {
    expect(const Ok<int>(1).isOk, isTrue);
    expect(const Ok<int>(1).valueOrNull, 1);
    expect(const Ok<int>(1).failureOrNull, isNull);
    expect(const Err<int>(TimeoutFailure()).valueOrNull, isNull);
    expect(
      const Err<int>(TimeoutFailure()).failureOrNull,
      const TimeoutFailure(),
    );
  });

  test('failures compare by value', () {
    expect(const ServerFailure(500), const ServerFailure(500));
    expect(const ServerFailure(500), isNot(const ServerFailure(503)));
    expect(
      const RateLimitedFailure(retryAfter: Duration(seconds: 2)),
      const RateLimitedFailure(retryAfter: Duration(seconds: 2)),
    );
    expect(
      const ValidationFailure(ValidationCode.periodTooLong),
      isNot(const ValidationFailure(ValidationCode.periodEndInFuture)),
    );
  });
}
