import 'package:lastro/core/time/clock.dart';

/// Relógio controlável para testes.
class FixedClock implements Clock {
  new(DateTime nowUtc) : _now = nowUtc.toUtc();

  DateTime _now;

  @override
  DateTime nowUtc() => _now;

  void advance(Duration d) => _now = _now.add(d);

  void set(DateTime nowUtc) => _now = nowUtc.toUtc();
}
