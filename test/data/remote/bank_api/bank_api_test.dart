import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/data/network/parsing_exception.dart';
import 'package:lastro/data/remote/bank_api/bank_api_client.dart';
import 'package:lastro/data/remote/bank_api/dtos.dart';

import '../../../helpers/scripted_adapter.dart';

Map<String, Object?> validJson([String id = 'tx_000001']) => {
  'id': id,
  'description': 'PIX para Maria S.',
  'amount_cents': 12000,
  'direction': 'out',
  'status': 'pending',
  'method': 'pix',
  'occurred_at': '2026-11-29T21:40:00.000Z',
  'updated_at': '2026-11-29T21:40:00.000Z',
  'counterparty': {'name': 'Maria Silva', 'document': '***.456.789-**'},
};

Map<String, Object?> cryptoJson() => {
  ...validJson('tx_000002'),
  'method': 'crypto_buy',
  'status': 'completed',
  'counterparty': null,
  'crypto': {
    'coin_id': 'bitcoin',
    'quantity': '0.00141000',
    'unit_price_brl': '354610.00',
  },
};

void main() {
  group('TransactionDto.tryParse', () {
    test('parses a valid transaction', () {
      final dto = TransactionDto.tryParse(validJson())!;
      expect(dto.id, 'tx_000001');
      expect(dto.amountCents, 12000);
      expect(dto.direction, 'out');
      expect(dto.status, 'pending');
      expect(dto.counterpartyName, 'Maria Silva');
      expect(dto.counterpartyDocument, '***.456.789-**');
      expect(dto.occurredAt, DateTime.utc(2026, 11, 29, 21, 40));
      expect(dto.occurredAt.isUtc, isTrue);
    });

    test('offset timestamps are converted to UTC', () {
      final dto = TransactionDto.tryParse({
        ...validJson(),
        'occurred_at': '2026-11-29T23:40:00-03:00',
      })!;
      expect(dto.occurredAt, DateTime.utc(2026, 11, 30, 2, 40));
    });

    test('crypto fields are decimals from strings', () {
      final dto = TransactionDto.tryParse(cryptoJson())!;
      expect(dto.crypto!.coinId, 'bitcoin');
      expect(dto.crypto!.quantity, Decimal.parse('0.00141'));
      expect(dto.crypto!.unitPriceBrl, Decimal.parse('354610.00'));
    });

    test('each invalid field discards the item', () {
      final broken = <Map<String, Object?>>[
        {'id': 'a b'},
        {'id': ''},
        {'id': 'x' * 65},
        {'description': ''},
        {'description': 'x' * 201},
        {'description': 3},
        {'amount_cents': 1.5},
        {'amount_cents': -1},
        {'amount_cents': '10'},
        {'direction': 'x'},
        {'status': 'done'},
        {'method': 'cheque'},
        {'occurred_at': 'ontem'},
        {'updated_at': null},
        {'method': 'crypto_buy'},
        {
          'method': 'crypto_sell',
          'crypto': {'coin_id': '', 'quantity': '1', 'unit_price_brl': '1'},
        },
        {
          'method': 'crypto_buy',
          'crypto': {'coin_id': 'x', 'quantity': '0', 'unit_price_brl': '1'},
        },
        {
          'method': 'crypto_buy',
          'crypto': {'coin_id': 'x', 'quantity': 1, 'unit_price_brl': '1'},
        },
        {'counterparty': 'Maria'},
      ];
      for (final b in broken) {
        expect(
          TransactionDto.tryParse({...validJson(), ...b}),
          isNull,
          reason: '$b',
        );
      }
      expect(TransactionDto.tryParse(null), isNull);
      expect(TransactionDto.tryParse('x'), isNull);
    });
  });

  group('TransactionPageDto', () {
    test('keeps valid items and counts discarded', () {
      final page = TransactionPageDto.fromJson({
        'data': [
          validJson(),
          {'id': 1},
          cryptoJson(),
        ],
        'next_cursor': null,
        'server_time': '2026-11-30T15:00:00Z',
      });
      expect((page.items.length, page.discarded), (2, 1));
      expect(page.nextCursor, isNull);
      expect(page.serverTimeUtc, DateTime.utc(2026, 11, 30, 15));
    });

    test('invalid envelope throws ParsingException', () {
      for (final bad in <Object?>[
        null,
        'x',
        {'data': 'x', 'server_time': '2026-11-30T15:00:00Z'},
        {'data': <Object>[]},
        {'data': <Object>[], 'server_time': 'agora'},
        {
          'data': <Object>[],
          'server_time': '2026-11-30T15:00:00Z',
          'next_cursor': 3,
        },
      ]) {
        expect(
          () => TransactionPageDto.fromJson(bad),
          throwsA(isA<ParsingException>()),
          reason: '$bad',
        );
      }
    });
  });

  group('AccountDto', () {
    test('parses and validates', () {
      final a = AccountDto.fromJson({
        'id': 'acc_ana',
        'holder_name': 'Ana Souza',
        'currency': 'BRL',
        'opening_balance_cents': 500000,
        'opening_balance_at': '2025-11-30T15:00:00Z',
      });
      expect(a.openingBalanceCents, 500000);
      expect(a.openingBalanceAtUtc, DateTime.utc(2025, 11, 30, 15));
      expect(
        () => AccountDto.fromJson({'id': 'acc'}),
        throwsA(isA<ParsingException>()),
      );
      expect(
        () => AccountDto.fromJson({
          'id': 'acc_ana',
          'holder_name': 'Ana',
          'currency': 'USD',
          'opening_balance_cents': 1,
          'opening_balance_at': '2025-11-30T15:00:00Z',
        }),
        throwsA(isA<ParsingException>()),
      );
    });
  });

  group('BankApiClient', () {
    test('sends updated_after in UTC ISO, cursor and limit', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(
          200,
          body: {
            'data': <Object>[],
            'next_cursor': null,
            'server_time': '2026-11-30T15:00:00Z',
          },
        );
      final client = BankApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.lastro.example/v1'))
          ..httpClientAdapter = adapter,
      );
      await client.fetchTransactions(
        updatedAfter: DateTime.utc(2026, 11, 30, 15),
        cursor: 'abc',
      );
      final uri = adapter.requests.single.uri;
      expect(uri.path, '/v1/transactions');
      expect(uri.queryParameters, {
        'updated_after': '2026-11-30T15:00:00.000Z',
        'cursor': 'abc',
        'limit': '100',
      });
    });

    test('first request omits optional params and parses account', () async {
      final adapter = ScriptedAdapter()
        ..enqueue(
          200,
          body: {
            'id': 'acc_ana',
            'holder_name': 'Ana Souza',
            'currency': 'BRL',
            'opening_balance_cents': 500000,
            'opening_balance_at': '2025-11-30T15:00:00Z',
          },
        )
        ..enqueue(
          200,
          body: {
            'data': <Object>[],
            'next_cursor': null,
            'server_time': '2026-11-30T15:00:00Z',
          },
        );
      final client = BankApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.lastro.example/v1'))
          ..httpClientAdapter = adapter,
      );
      expect((await client.fetchAccount()).holderName, 'Ana Souza');
      await client.fetchTransactions();
      expect(adapter.requests.last.uri.queryParameters, {'limit': '100'});
    });
  });
}
