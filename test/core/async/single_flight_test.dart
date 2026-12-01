import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/async/single_flight.dart';

void main() {
  test(
    'single flight shares one execution between concurrent callers',
    () async {
      final sf = SingleFlight<int>();
      final c = Completer<int>();
      var runs = 0;
      final a = sf.run(() {
        runs++;
        return c.future;
      });
      final b = sf.run(() {
        runs++;
        return c.future;
      });
      expect(sf.isRunning, isTrue);
      c.complete(7);
      expect([await a, await b], [7, 7]);
      expect(runs, 1);
    },
  );

  test('single flight starts again after completion and after error', () async {
    final sf = SingleFlight<int>();
    var runs = 0;
    await expectLater(
      sf.run(() async {
        runs++;
        throw StateError('x');
      }),
      throwsStateError,
    );
    expect(
      await sf.run(() async {
        runs++;
        return 1;
      }),
      1,
    );
    expect(runs, 2);
    expect(sf.isRunning, isFalse);
  });
}
