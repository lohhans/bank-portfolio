import 'package:decimal/decimal.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/mappers/account_mapper.dart';
import 'package:lastro/data/mappers/transaction_mapper.dart';
import 'package:lastro/data/remote/bank_api/dtos.dart';
import 'package:lastro/data/repositories/ledger_repository_impl.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/transaction_filter.dart';

const brt = FixedOffsetTimeZoneConverter(Duration(hours: -3));
final everything = DateRange(DateTime.utc(2000), DateTime.utc(2100));

TransactionDto dto(
  String id, {
  DateTime? at,
  String description = 'Compra',
  String direction = 'out',
  String status = 'completed',
  String method = 'card',
  int cents = 1000,
  Map<String, Object?>? crypto,
}) => TransactionDto.tryParse({
  'id': id,
  'description': description,
  'amount_cents': cents,
  'direction': direction,
  'status': status,
  'method': method,
  'occurred_at': (at ?? DateTime.utc(2026, 11, 30, 12)).toIso8601String(),
  'updated_at': (at ?? DateTime.utc(2026, 11, 30, 12)).toIso8601String(),
  'crypto': ?crypto,
})!;

void main() {
  late AppDatabase db;
  late LedgerRepositoryImpl repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LedgerRepositoryImpl(db: db, tz: brt);
  });

  tearDown(() => db.close());

  Future<void> insert(List<TransactionDto> dtos) => db.transactionsDao
      .upsertAll(dtos.map(TransactionMapper.toCompanion).toList());

  Future<List<String>> ids(TransactionFilter f) async =>
      (await repo.fetchTransactions(
        f,
        range: everything,
      )).valueOrNull!.items.map((t) => t.id).toList();

  test(
    'watchLedger emits empty ledger before data and mapped data after',
    () async {
      expect(await repo.watchLedger().first, const Ledger());
      await db.transactionsDao.upsertAccount(
        AccountMapper.toCompanion(
          AccountDto.fromJson({
            'id': 'acc_ana',
            'holder_name': 'Ana Souza',
            'currency': 'BRL',
            'opening_balance_cents': 500000,
            'opening_balance_at': '2025-11-30T15:00:00Z',
          }),
        ),
      );
      await insert([dto('tx_1')]);
      final ledger = await repo.watchLedger().firstWhere(
        (l) => l.transactions.isNotEmpty,
      );
      expect(ledger.account!.openingBalance, const Money.cents(500000));
      expect(
        ledger.transactions.single.direction,
        TransactionDirection.outflow,
      );
    },
  );

  test('mapping round-trip keeps cents, UTC instants and decimals', () async {
    await insert([
      dto(
        'tx_c',
        method: 'crypto_buy',
        cents: 50000,
        at: DateTime.utc(2026, 11, 28, 13, 5),
        crypto: {
          'coin_id': 'bitcoin',
          'quantity': '0.00141',
          'unit_price_brl': '354610.00',
        },
      ),
    ]);
    final t = (await repo.watchTransaction('tx_c').first)!;
    expect(t.amount, const Money.cents(50000));
    expect(t.method, TransactionMethod.cryptoBuy);
    expect(t.occurredAt, DateTime.utc(2026, 11, 28, 13, 5));
    expect(t.occurredAt.isUtc, isTrue);
    expect(t.crypto!.quantity, Decimal.parse('0.00141'));
    expect(t.crypto!.unitPriceBrl, Decimal.parse('354610.00'));
  });

  test('empty sets mean all; filters combine', () async {
    await insert([
      dto('a', direction: 'in', method: 'pix'),
      dto('b', status: 'pending', at: DateTime.utc(2026, 11, 30, 11)),
      dto('c', at: DateTime.utc(2026, 11, 30, 10)),
    ]);
    expect(await ids(const TransactionFilter()), ['a', 'b', 'c']);
    expect(
      await ids(
        const TransactionFilter(
          directions: {TransactionDirection.outflow},
          statuses: {TransactionStatus.completed},
        ),
      ),
      ['c'],
    );
  });

  test('range is applied', () async {
    await insert([dto('in'), dto('out', at: DateTime.utc(2026, 12, 2))]);
    final page = await repo.fetchTransactions(
      const TransactionFilter(),
      range: DateRange(DateTime.utc(2026, 11, 30), DateTime.utc(2026, 12)),
    );
    expect(page.valueOrNull!.items.map((t) => t.id), ['in']);
  });

  test('search ignores accents and case', () async {
    await insert([
      dto('j', description: 'PIX para João'),
      dto('m', description: 'PIX para Maria'),
    ]);
    for (final q in ['joao', 'JOÃO', 'João']) {
      expect(await ids(TransactionFilter(query: q)), ['j'], reason: q);
    }
  });

  test('search treats % and _ literally', () async {
    await insert([
      dto('p', description: 'Taxa 100%'),
      dto('r', description: '100 reais'),
    ]);
    expect(await ids(const TransactionFilter(query: '100%')), ['p']);
    expect(await ids(const TransactionFilter(query: '_')), isEmpty);
  });

  test('a page never splits a local day', () async {
    // 35 transações no mesmo dia local (30/11 em UTC−3).
    await insert([
      for (var i = 0; i < 35; i++)
        dto(
          'd${i.toString().padLeft(2, '0')}',
          at: DateTime.utc(2026, 11, 30, 4).add(Duration(minutes: i)),
        ),
    ]);
    final page = (await repo.fetchTransactions(
      const TransactionFilter(),
      range: everything,
    )).valueOrNull!;
    expect(page.items, hasLength(35));
    expect(page.next, isNull);
  });

  test('a full day plus an older day paginate in two pages', () async {
    await insert([
      for (var i = 0; i < 30; i++)
        dto(
          'a${i.toString().padLeft(2, '0')}',
          at: DateTime.utc(2026, 11, 30, 4).add(Duration(minutes: i)),
        ),
      for (var i = 0; i < 10; i++)
        dto(
          'b${i.toString().padLeft(2, '0')}',
          at: DateTime.utc(2026, 11, 29, 4).add(Duration(minutes: i)),
        ),
    ]);
    final first = (await repo.fetchTransactions(
      const TransactionFilter(),
      range: everything,
    )).valueOrNull!;
    expect(first.items, hasLength(30));
    expect(first.next, isNotNull);
    final second = (await repo.fetchTransactions(
      const TransactionFilter(),
      range: everything,
      after: first.next,
    )).valueOrNull!;
    expect(second.items, hasLength(10));
    expect(second.next, isNull);
  });

  test('keyset has no gaps or duplicates with equal occurredAt', () async {
    // 70 linhas em 5 instantes, espalhadas por 5 dias diferentes.
    await insert([
      for (var i = 0; i < 70; i++)
        dto(
          'k${i.toString().padLeft(2, '0')}',
          at: DateTime.utc(2026, 11, 20 + i % 5, 12),
        ),
    ]);
    final seen = <String>[];
    TransactionCursor? after;
    do {
      final page = (await repo.fetchTransactions(
        const TransactionFilter(),
        range: everything,
        after: after,
        limit: 8,
      )).valueOrNull!;
      seen.addAll(page.items.map((t) => t.id));
      after = page.next;
    } while (after != null);
    expect(seen, hasLength(70));
    expect(seen.toSet(), hasLength(70));
  });

  test(
    'watchTransaction emits null for unknown id and updates on change',
    () async {
      expect(await repo.watchTransaction('x').first, isNull);
      await insert([dto('x', status: 'pending')]);
      expect(
        (await repo.watchTransaction('x').first)!.status,
        TransactionStatus.pending,
      );
      await insert([dto('x')]);
      expect(
        (await repo.watchTransaction('x').first)!.status,
        TransactionStatus.completed,
      );
    },
  );
}
