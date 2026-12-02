import 'package:lastro/core/failure.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/domain/entities/failure_event.dart';

/// Até quando esperar depois de um 429: o `Retry-After` da resposta ou,
/// sem ele, [fallback]. `null` se não houve 429 ou a espera já passou.
class RateLimitCooldown {
  new({required this._clock});

  static const fallback = Duration(seconds: 30);

  final Clock _clock;

  DateTime? untilFrom(FailureEvent? event) {
    final failure = event?.failure;
    if (failure is! RateLimitedFailure) return null;
    final until = event!.atUtc.add(failure.retryAfter ?? fallback);
    return until.isAfter(_clock.nowUtc()) ? until : null;
  }
}
