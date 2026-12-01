import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/async/debouncer.dart';

void main() {
  test('debouncer runs only the last action after 300ms', () {
    fakeAsync((async) {
      final d = Debouncer();
      final calls = <int>[];
      d.run(() => calls.add(1));
      async.elapse(const Duration(milliseconds: 200));
      d.run(() => calls.add(2));
      async.elapse(const Duration(milliseconds: 299));
      expect(calls, isEmpty);
      async.elapse(const Duration(milliseconds: 1));
      expect(calls, [2]);
    });
  });

  test('debouncer cancel drops the pending action', () {
    fakeAsync((async) {
      final d = Debouncer();
      var ran = false;
      d
        ..run(() => ran = true)
        ..cancel();
      async.elapse(const Duration(seconds: 1));
      expect(ran, isFalse);
    });
  });
}
