import 'package:decimal/decimal.dart';
import 'package:lastro/data/network/parsing_exception.dart';

final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
const _directions = {'in', 'out'};
const _statuses = {'completed', 'pending', 'failed', 'reversed'};
const _methods = {
  'pix',
  'ted',
  'boleto',
  'card',
  'salary',
  'crypto_buy',
  'crypto_sell',
  'refund',
};

DateTime? _utc(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

Decimal? _positiveDecimal(Object? value) {
  if (value is! String) return null;
  final d = Decimal.tryParse(value);
  return d != null && d > Decimal.zero ? d : null;
}

/// Conta devolvida por `GET /v1/account`.
class AccountDto {
  const new({
    required this.id,
    required this.holderName,
    required this.openingBalanceCents,
    required this.openingBalanceAtUtc,
  });

  factory fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const ParsingException('conta: objeto esperado');
    }
    final id = json['id'];
    final holder = json['holder_name'];
    final cents = json['opening_balance_cents'];
    final at = _utc(json['opening_balance_at']);
    if (id is! String ||
        !_idPattern.hasMatch(id) ||
        holder is! String ||
        holder.isEmpty ||
        json['currency'] != 'BRL' ||
        cents is! int ||
        at == null) {
      throw const ParsingException('conta: campos inválidos');
    }
    return AccountDto(
      id: id,
      holderName: holder,
      openingBalanceCents: cents,
      openingBalanceAtUtc: at,
    );
  }

  final String id;
  final String holderName;
  final int openingBalanceCents;
  final DateTime openingBalanceAtUtc;
}

class CryptoDto {
  const new({
    required this.coinId,
    required this.quantity,
    required this.unitPriceBrl,
  });

  static CryptoDto? tryParse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final coin = json['coin_id'];
    final quantity = _positiveDecimal(json['quantity']);
    final price = _positiveDecimal(json['unit_price_brl']);
    if (coin is! String || coin.isEmpty || quantity == null || price == null) {
      return null;
    }
    return CryptoDto(coinId: coin, quantity: quantity, unitPriceBrl: price);
  }

  final String coinId;
  final Decimal quantity;
  final Decimal unitPriceBrl;
}

/// Transação como trafega na rede. Valores de enum ficam no formato de rede
/// (`in`, `completed`, `crypto_buy`...); o mapper converte para o domínio.
class TransactionDto {
  const new({
    required this.id,
    required this.description,
    required this.amountCents,
    required this.direction,
    required this.status,
    required this.method,
    required this.occurredAt,
    required this.updatedAt,
    this.counterpartyName,
    this.counterpartyDocument,
    this.crypto,
  });

  /// Parsing defensivo: qualquer campo ausente, de tipo errado ou fora do
  /// domínio invalida o item (retorna `null`) em vez de derrubar a página.
  static TransactionDto? tryParse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final description = json['description'];
    final amount = json['amount_cents'];
    final direction = json['direction'];
    final status = json['status'];
    final method = json['method'];
    final occurredAt = _utc(json['occurred_at']);
    final updatedAt = _utc(json['updated_at']);
    if (id is! String || !_idPattern.hasMatch(id)) return null;
    if (description is! String ||
        description.trim().isEmpty ||
        description.length > 200) {
      return null;
    }
    if (amount is! int || amount < 0) return null;
    if (!_directions.contains(direction) ||
        !_statuses.contains(status) ||
        !_methods.contains(method)) {
      return null;
    }
    if (occurredAt == null || updatedAt == null) return null;

    final rawCounterparty = json['counterparty'];
    String? cpName;
    String? cpDocument;
    if (rawCounterparty != null) {
      if (rawCounterparty is! Map<String, Object?>) return null;
      final name = rawCounterparty['name'];
      final doc = rawCounterparty['document'];
      if (name is! String || name.isEmpty || (doc != null && doc is! String)) {
        return null;
      }
      cpName = name;
      cpDocument = doc as String?;
    }

    CryptoDto? crypto;
    final isCrypto = method == 'crypto_buy' || method == 'crypto_sell';
    if (isCrypto || json['crypto'] != null) {
      crypto = CryptoDto.tryParse(json['crypto']);
      if (crypto == null) return null;
    }

    return TransactionDto(
      id: id,
      description: description,
      amountCents: amount,
      direction: direction! as String,
      status: status! as String,
      method: method! as String,
      occurredAt: occurredAt,
      updatedAt: updatedAt,
      counterpartyName: cpName,
      counterpartyDocument: cpDocument,
      crypto: crypto,
    );
  }

  final String id;
  final String description;
  final int amountCents;
  final String direction;
  final String status;
  final String method;
  final DateTime occurredAt;
  final DateTime updatedAt;
  final String? counterpartyName;
  final String? counterpartyDocument;
  final CryptoDto? crypto;
}

/// Página de `GET /v1/transactions`.
class TransactionPageDto {
  const new({
    required this.items,
    required this.discarded,
    required this.serverTimeUtc,
    this.nextCursor,
  });

  factory fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const ParsingException('página: objeto esperado');
    }
    final data = json['data'];
    final serverTime = _utc(json['server_time']);
    final cursor = json['next_cursor'];
    if (data is! List<Object?>) {
      throw const ParsingException('página: data deve ser lista');
    }
    if (serverTime == null) {
      throw const ParsingException('página: server_time inválido');
    }
    if (cursor != null && cursor is! String) {
      throw const ParsingException('página: next_cursor inválido');
    }
    final items = <TransactionDto>[];
    var discarded = 0;
    for (final raw in data) {
      final dto = TransactionDto.tryParse(raw);
      if (dto == null) {
        discarded++;
      } else {
        items.add(dto);
      }
    }
    return TransactionPageDto(
      items: items,
      discarded: discarded,
      serverTimeUtc: serverTime,
      nextCursor: cursor as String?,
    );
  }

  final List<TransactionDto> items;
  final int discarded;
  final String? nextCursor;
  final DateTime serverTimeUtc;
}
