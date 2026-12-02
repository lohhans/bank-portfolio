import 'package:drift/drift.dart';

@DataClassName('AccountRow')
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get holderName => text()();
  IntColumn get openingBalanceCents => integer()();
  IntColumn get openingBalanceAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Datas em milissegundos UTC desde a época; enums no formato de rede.
@DataClassName('TransactionRow')
@TableIndex(name: 'idx_tx_occurred', columns: {#occurredAtMs, #id})
@TableIndex(name: 'idx_tx_status', columns: {#status})
@TableIndex(name: 'idx_tx_direction', columns: {#direction})
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get description => text()();
  TextColumn get descriptionNormalized => text()();
  IntColumn get amountCents => integer()();
  TextColumn get direction => text()();
  TextColumn get status => text()();
  TextColumn get method => text()();
  IntColumn get occurredAtMs => integer()();
  IntColumn get updatedAtMs => integer()();
  TextColumn get counterpartyName => text().nullable()();
  TextColumn get counterpartyDocument => text().nullable()();
  TextColumn get cryptoCoinId => text().nullable()();
  TextColumn get cryptoQuantity => text().nullable()();
  TextColumn get cryptoUnitPriceBrl => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Linha única (`id = 1`) com o estado da sincronização.
@DataClassName('SyncStateRow')
class SyncStates extends Table {
  IntColumn get id => integer()();
  IntColumn get updatedAfterMs => integer().nullable()();
  IntColumn get lastSyncedAtMs => integer().nullable()();
  TextColumn get lastFailureCode => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QuoteRow')
class Quotes extends Table {
  TextColumn get coinId => text()();
  TextColumn get priceBrl => text()();
  TextColumn get change24h => text().nullable()();
  IntColumn get quotedAtMs => integer()();
  TextColumn get symbol => text().nullable()();
  TextColumn get name => text().nullable()();
  TextColumn get high24h => text().nullable()();
  TextColumn get low24h => text().nullable()();
  TextColumn get marketCap => text().nullable()();
  TextColumn get volume24h => text().nullable()();

  /// Preços de 7 dias como decimais separados por vírgula.
  TextColumn get sparkline => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {coinId};
}

/// Histórico de preço por moeda e período (dias), com o instante da busca.
@DataClassName('PriceHistoryRow')
class PriceHistories extends Table {
  TextColumn get coinId => text()();
  IntColumn get days => integer()();

  /// JSON `[[ms, "decimal"], ...]`.
  TextColumn get points => text()();
  IntColumn get fetchedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {coinId, days};
}
