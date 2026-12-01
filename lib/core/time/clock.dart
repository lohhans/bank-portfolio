/// Fonte de tempo injetável (testes usam um relógio fixo).
abstract interface class Clock {
  DateTime nowUtc();
}

final class SystemClock implements Clock {
  const new();

  @override
  DateTime nowUtc() => DateTime.now().toUtc();
}
