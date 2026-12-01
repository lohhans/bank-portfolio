import 'package:decimal/decimal.dart';
import 'package:lastro/domain/entities/account.dart';
import 'package:lastro/domain/entities/crypto_portfolio.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/period.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/local_date.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';

/// Regras financeiras da conta. Única fonte dos cálculos exibidos no app.
abstract final class LedgerCalculator {
  /// Saldo de abertura + concluídas a partir do instante de abertura.
  static Money availableBalance(
    Account account,
    Iterable<Transaction> transactions,
  ) => transactions
      .where(
        (t) =>
            t.countsTowardBalance &&
            !t.occurredAt.isBefore(account.openingBalanceAt),
      )
      .fold(account.openingBalance, (sum, t) => sum + t.signedAmount);

  /// Líquido das pendentes ("a liquidar"), fora do saldo disponível.
  static Money pendingNet(Iterable<Transaction> transactions) => transactions
      .where((t) => t.status == TransactionStatus.pending)
      .fold(Money.zero, (sum, t) => sum + t.signedAmount);

  static Money netCompleted(Iterable<Transaction> transactions) => transactions
      .where((t) => t.countsTowardBalance)
      .fold(Money.zero, (sum, t) => sum + t.signedAmount);

  static PeriodTotals totals(
    Iterable<Transaction> transactions,
    DateRange range,
  ) {
    var inflow = Money.zero;
    var outflow = Money.zero;
    for (final t in transactions) {
      if (!t.countsTowardBalance || !range.contains(t.occurredAt)) continue;
      if (t.direction == TransactionDirection.inflow) {
        inflow += t.amount;
      } else {
        outflow += t.amount;
      }
    }
    return PeriodTotals(inflow: inflow, outflow: outflow);
  }

  /// Série de entradas e saídas concluídas por dia ou semana local, com
  /// baldes vazios preenchidos com zero.
  static List<FlowBucket> series(
    Iterable<Transaction> transactions, {
    required LocalDate firstDay,
    required LocalDate lastDay,
    required BucketSize size,
    required TimeZoneConverter tz,
  }) {
    final step = size == BucketSize.day ? 1 : 7;
    final days = firstDay.inclusiveDaysTo(lastDay);
    if (days <= 0) return const [];
    final count = (days + step - 1) ~/ step;
    final inflows = List.filled(count, Money.zero);
    final outflows = List.filled(count, Money.zero);
    for (final t in transactions) {
      if (!t.countsTowardBalance) continue;
      final day = tz.localDateOf(t.occurredAt);
      if (day.isBefore(firstDay) || day.isAfter(lastDay)) continue;
      final index = (firstDay.inclusiveDaysTo(day) - 1) ~/ step;
      if (t.direction == TransactionDirection.inflow) {
        inflows[index] += t.amount;
      } else {
        outflows[index] += t.amount;
      }
    }
    return [
      for (var i = 0; i < count; i++)
        FlowBucket(
          start: firstDay.addDays(i * step),
          inflow: inflows[i],
          outflow: outflows[i],
        ),
    ];
  }

  /// Quantidade líquida por moeda, só com operações concluídas.
  static List<CryptoHolding> holdings(Iterable<Transaction> transactions) {
    final byCoin = <String, Decimal>{};
    for (final t in transactions) {
      final trade = t.crypto;
      if (trade == null || !t.countsTowardBalance) continue;
      final delta = switch (t.method) {
        TransactionMethod.cryptoBuy => trade.quantity,
        TransactionMethod.cryptoSell => -trade.quantity,
        _ => Decimal.zero,
      };
      byCoin[trade.coinId] = (byCoin[trade.coinId] ?? Decimal.zero) + delta;
    }
    final ids = byCoin.keys.toList()..sort();
    return [
      for (final id in ids)
        if (byCoin[id]! > Decimal.zero)
          CryptoHolding(coinId: id, quantity: byCoin[id]!),
    ];
  }

  /// Avalia as posições com as cotações disponíveis.
  static CryptoPortfolio portfolio(
    List<CryptoHolding> holdings,
    Map<String, Quote> quotes,
  ) {
    var total = Money.zero;
    final positions = <CryptoPosition>[];
    for (final h in holdings) {
      final quote = quotes[h.coinId];
      final value = quote == null
          ? null
          : Money.fromDecimalBrl(h.quantity * quote.priceBrl);
      if (value != null) total += value;
      positions.add(
        CryptoPosition(
          coinId: h.coinId,
          quantity: h.quantity,
          quote: quote,
          value: value,
        ),
      );
    }
    return CryptoPortfolio(positions: positions, total: total);
  }
}
