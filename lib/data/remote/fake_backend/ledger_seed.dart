import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:lastro/domain/money.dart';

/// Volume de transações gerado pela semente.
enum SeedVolume {
  normal(Duration(hours: 14)),
  high(Duration(minutes: 52));

  new(this.meanGap);

  final Duration meanGap;
}

/// Ciclo de vida de uma transação simulada ao longo do tempo.
sealed class SeedLifecycle {
  const new();
}

final class Completed extends SeedLifecycle {
  const new();
}

final class PendingThenCompleted extends SeedLifecycle {
  const new(this.settlesAt);

  final DateTime settlesAt;
}

final class Failed extends SeedLifecycle {
  const new();
}

final class CompletedThenReversed extends SeedLifecycle {
  const new(this.reversedAt);

  final DateTime reversedAt;
}

class SeedCrypto {
  const new({
    required this.coinId,
    required this.quantityUnits,
    required this.unitPriceCents,
  });

  final String coinId;

  /// Quantidade em unidades de 10⁻⁸.
  final int quantityUnits;
  final int unitPriceCents;

  String get quantity => _fixed(quantityUnits, 8);

  String get unitPriceBrl => _fixed(unitPriceCents, 2);

  static String _fixed(int units, int scale) {
    final s = units.toString().padLeft(scale + 1, '0');
    final cut = s.length - scale;
    return '${s.substring(0, cut)}.${s.substring(cut)}';
  }
}

class SeedCounterparty {
  const new(this.name, this.maskedDocument);

  final String name;
  final String maskedDocument;
}

/// Transação simulada. O status e o `updated_at` dependem do instante
/// consultado ([toJsonAt]), o que exercita a sincronização incremental.
class SeedTransaction {
  const new({
    required this.id,
    required this.description,
    required this.amountCents,
    required this.direction,
    required this.method,
    required this.occurredAt,
    required this.lifecycle,
    this.counterparty,
    this.crypto,
  });

  final String id;
  final String description;
  final int amountCents;

  /// `in` ou `out`.
  final String direction;
  final String method;
  final DateTime occurredAt;
  final SeedLifecycle lifecycle;
  final SeedCounterparty? counterparty;
  final SeedCrypto? crypto;

  (String, DateTime) _stateAt(DateTime nowUtc) => switch (lifecycle) {
    Completed() => ('completed', occurredAt),
    Failed() => ('failed', occurredAt),
    PendingThenCompleted(:final settlesAt) =>
      nowUtc.isBefore(settlesAt)
          ? ('pending', occurredAt)
          : ('completed', settlesAt),
    CompletedThenReversed(:final reversedAt) =>
      nowUtc.isBefore(reversedAt)
          ? ('completed', occurredAt)
          : ('reversed', reversedAt),
  };

  DateTime updatedAtAt(DateTime nowUtc) => _stateAt(nowUtc).$2;

  Map<String, Object?> toJsonAt(DateTime nowUtc) {
    final (status, updatedAt) = _stateAt(nowUtc);
    final cp = counterparty;
    final c = crypto;
    return {
      'id': id,
      'description': description,
      'amount_cents': amountCents,
      'direction': direction,
      'status': status,
      'method': method,
      'occurred_at': occurredAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      if (cp != null)
        'counterparty': {'name': cp.name, 'document': cp.maskedDocument},
      if (c != null)
        'crypto': {
          'coin_id': c.coinId,
          'quantity': c.quantity,
          'unit_price_brl': c.unitPriceBrl,
        },
    };
  }
}

/// Gerador determinístico do extrato da conta fictícia.
///
/// A sequência é infinita e gerada em ordem cronológica a partir de
/// [openingBalanceAtUtc]; [transactionsUpTo] devolve o prefixo até o instante
/// pedido. Mesmo [seed] e [anchorUtc] produzem sempre o mesmo histórico.
class LedgerSeed {
  new({
    required this.seed,
    required this.anchorUtc,
    this.volume = SeedVolume.normal,
  }) : _random = Random(seed),
       _cursor = anchorUtc.subtract(const Duration(days: 365)),
       _balance = openingBalanceCents {
    final start = openingBalanceAtUtc;
    var salary = DateTime.utc(start.year, start.month, 5, 12);
    if (!salary.isAfter(start)) {
      salary = DateTime.utc(start.year, start.month + 1, 5, 12);
    }
    _nextSalaryAt = salary;
  }

  static const openingBalanceCents = 500000;
  static const holderName = 'Ana Souza';
  static const accountId = 'acc_ana';

  final int seed;
  final DateTime anchorUtc;
  final SeedVolume volume;

  final Random _random;
  final _generated = <SeedTransaction>[];
  final _units = <String, int>{};
  DateTime _cursor;
  late DateTime _nextSalaryAt;
  DateTime? _pendingEventAt;

  /// Saldo conservador usado para nunca gerar saída sem fundos.
  int _balance;

  DateTime get openingBalanceAtUtc =>
      anchorUtc.subtract(const Duration(days: 365));

  List<SeedTransaction> transactionsUpTo(DateTime nowUtc) {
    while (_generated.isEmpty || !_generated.last.occurredAt.isAfter(nowUtc)) {
      _generateNext();
    }
    return _generated
        .takeWhile((t) => !t.occurredAt.isAfter(nowUtc))
        .toList(growable: false);
  }

  int get _salaryScale =>
      SeedVolume.normal.meanGap.inMinutes ~/ volume.meanGap.inMinutes;

  void _generateNext() {
    _pendingEventAt ??= _cursor.add(
      Duration(
        seconds: (volume.meanGap.inSeconds * (0.5 + _random.nextDouble()))
            .round(),
      ),
    );
    final eventAt = _pendingEventAt!;
    if (!_nextSalaryAt.isAfter(eventAt)) {
      final amount = 650000 * max<int>(1, _salaryScale);
      _balance += amount;
      _add(
        description: 'Salário ACME',
        amountCents: amount,
        direction: 'in',
        method: 'salary',
        at: _nextSalaryAt,
        lifecycle: const Completed(),
      );
      _nextSalaryAt = DateTime.utc(
        _nextSalaryAt.year,
        _nextSalaryAt.month + 1,
        5,
        12,
      );
      return;
    }
    _pendingEventAt = null;
    _cursor = eventAt;
    _randomEvent(eventAt);
  }

  void _randomEvent(DateTime at) {
    final roll = _random.nextInt(100);
    if (roll < 30) return _transfer(at, 'pix', 'out', 1000, 30000);
    if (roll < 55) return _card(at);
    if (roll < 65) return _boleto(at);
    if (roll < 75) return _transfer(at, 'pix', 'in', 2000, 60000);
    if (roll < 80) {
      return _transfer(
        at,
        'ted',
        _random.nextBool() ? 'in' : 'out',
        20000,
        150000,
      );
    }
    if (roll < 88) return _cryptoBuy(at);
    if (roll < 92) return _cryptoSell(at);
    if (roll < 95) return _refund(at);
    return _transfer(at, 'pix', 'out', 1000, 30000);
  }

  int _between(int minCents, int maxCents) =>
      minCents + _random.nextInt(maxCents - minCents + 1);

  SeedLifecycle _lifecycle(DateTime at, {required bool reversible}) {
    final roll = _random.nextInt(100);
    if (roll < 88) return const Completed();
    if (roll < 93) {
      return PendingThenCompleted(
        at.add(Duration(minutes: _between(120, 48 * 60))),
      );
    }
    if (roll < 97 || !reversible) return const Failed();
    return CompletedThenReversed(at.add(Duration(hours: _between(24, 120))));
  }

  /// Saídas sem fundos viram falha (saldo insuficiente).
  SeedLifecycle _outflowLifecycle(
    DateTime at,
    int amount, {
    bool reversible = true,
  }) {
    final lifecycle = _lifecycle(at, reversible: reversible);
    if (lifecycle is Failed) return lifecycle;
    if (_balance < amount) return const Failed();
    _balance -= amount;
    return lifecycle;
  }

  void _transfer(DateTime at, String method, String direction, int lo, int hi) {
    final amount = _between(lo, hi);
    final name = _names[_random.nextInt(_names.length)];
    final doc = '***.${_between(100, 999)}.${_between(100, 999)}-**';
    final label = method == 'pix' ? 'PIX' : 'TED';
    final SeedLifecycle lifecycle;
    if (direction == 'out') {
      lifecycle = _outflowLifecycle(at, amount);
    } else {
      lifecycle = _lifecycle(at, reversible: false);
      if (lifecycle is Completed) _balance += amount;
    }
    _add(
      description: direction == 'out' ? '$label para $name' : '$label de $name',
      amountCents: amount,
      direction: direction,
      method: method,
      at: at,
      lifecycle: lifecycle,
      counterparty: SeedCounterparty(name, doc),
    );
  }

  void _card(DateTime at) {
    final amount = _between(800, 18000);
    _add(
      description: _merchants[_random.nextInt(_merchants.length)],
      amountCents: amount,
      direction: 'out',
      method: 'card',
      at: at,
      lifecycle: _outflowLifecycle(at, amount),
    );
  }

  void _boleto(DateTime at) {
    final amount = _between(6000, 45000);
    _add(
      description: _bills[_random.nextInt(_bills.length)],
      amountCents: amount,
      direction: 'out',
      method: 'boleto',
      at: at,
      lifecycle: _outflowLifecycle(at, amount, reversible: false),
    );
  }

  void _refund(DateTime at) {
    final amount = _between(1000, 15000);
    _balance += amount;
    _add(
      description: 'Estorno ${_merchants[_random.nextInt(_merchants.length)]}',
      amountCents: amount,
      direction: 'in',
      method: 'refund',
      at: at,
      lifecycle: const Completed(),
    );
  }

  String _pickCoin() {
    final roll = _random.nextInt(100);
    if (roll < 50) return 'bitcoin';
    if (roll < 85) return 'ethereum';
    return 'solana';
  }

  int _priceCents(String coin) => switch (coin) {
    'bitcoin' => _between(30000000, 40000000),
    'ethereum' => _between(1500000, 2500000),
    _ => _between(70000, 120000),
  };

  static int _amountFor(int units, int priceCents) {
    final quantity = Decimal.parse(SeedCrypto._fixed(units, 8));
    final price = Decimal.parse(SeedCrypto._fixed(priceCents, 2));
    return Money.fromDecimalBrl(quantity * price).cents;
  }

  void _cryptoBuy(DateTime at) {
    final coin = _pickCoin();
    final price = _priceCents(coin);
    final budget = _between(10000, 100000);
    final units = budget * 100000000 ~/ price;
    if (units == 0) return;
    final amount = _amountFor(units, price);
    final lifecycle = _random.nextInt(100) < 95
        ? (_balance >= amount ? const Completed() : const Failed())
        : const Failed();
    if (lifecycle is Completed) {
      _balance -= amount;
      _units[coin] = (_units[coin] ?? 0) + units;
    }
    _add(
      description: 'Compra de ${_symbols[coin]}',
      amountCents: amount,
      direction: 'out',
      method: 'crypto_buy',
      at: at,
      lifecycle: lifecycle,
      crypto: SeedCrypto(
        coinId: coin,
        quantityUnits: units,
        unitPriceCents: price,
      ),
    );
  }

  void _cryptoSell(DateTime at) {
    final held = _units.entries.where((e) => e.value > 0).toList();
    if (held.isEmpty) return _cryptoBuy(at);
    final entry = held[_random.nextInt(held.length)];
    final units = entry.value * _between(10, 60) ~/ 100;
    if (units == 0) return _cryptoBuy(at);
    final price = _priceCents(entry.key);
    final amount = _amountFor(units, price);
    _units[entry.key] = entry.value - units;
    _balance += amount;
    _add(
      description: 'Venda de ${_symbols[entry.key]}',
      amountCents: amount,
      direction: 'in',
      method: 'crypto_sell',
      at: at,
      lifecycle: const Completed(),
      crypto: SeedCrypto(
        coinId: entry.key,
        quantityUnits: units,
        unitPriceCents: price,
      ),
    );
  }

  void _add({
    required String description,
    required int amountCents,
    required String direction,
    required String method,
    required DateTime at,
    required SeedLifecycle lifecycle,
    SeedCounterparty? counterparty,
    SeedCrypto? crypto,
  }) {
    _generated.add(
      SeedTransaction(
        id: 'tx_${_generated.length.toString().padLeft(6, '0')}',
        description: description,
        amountCents: amountCents,
        direction: direction,
        method: method,
        occurredAt: at,
        lifecycle: lifecycle,
        counterparty: counterparty,
        crypto: crypto,
      ),
    );
  }

  static const _symbols = {
    'bitcoin': 'BTC',
    'ethereum': 'ETH',
    'solana': 'SOL',
  };

  static const _names = [
    'Maria Silva',
    'João Pereira',
    'Carla Souza',
    'Pedro Alves',
    'Beatriz Lima',
    'Lucas Rocha',
    'Fernanda Costa',
    'Rafael Gomes',
  ];

  static const _merchants = [
    'Mercado Bom Preço',
    'Transporte por app',
    'Restaurante Sabor Caseiro',
    'Farmácia Saúde',
    'Posto Avenida',
    'Streaming de vídeo',
    'Livraria Página',
    'Padaria Pão Quente',
    'Cinema Centro',
    'Loja Moda+',
  ];

  static const _bills = [
    'Conta de luz',
    'Conta de água',
    'Internet fibra',
    'Condomínio',
    'Plano de saúde',
    'Fatura do celular',
  ];
}
