import 'dart:async';

import 'package:lastro/core/result.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/ledger.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/domain/repositories/price_history_repository.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';
import 'package:lastro/domain/repositories/sync_repository.dart';
import 'package:lastro/domain/services/biometric_authenticator.dart';
import 'package:lastro/domain/services/network_status.dart';
import 'package:lastro/domain/time/date_range.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:rxdart/rxdart.dart';

class FetchCall {
  const new(this.filter, this.range, this.after, this.limit);

  final TransactionFilter filter;
  final DateRange range;
  final TransactionCursor? after;
  final int limit;
}

class FakeLedgerRepository implements LedgerRepository {
  final _ledger = StreamController<Ledger>.broadcast();
  Ledger? _last;
  final fetchCalls = <FetchCall>[];
  Result<TransactionPage> Function(FetchCall call) onFetch = (_) =>
      const Ok(TransactionPage(items: []));
  final _byId = <String, StreamController<Transaction?>>{};

  void emit(Ledger ledger) {
    _last = ledger;
    _ledger.add(ledger);
  }

  @override
  Stream<Ledger> watchLedger() async* {
    final last = _last;
    if (last != null) yield last;
    yield* _ledger.stream;
  }

  @override
  Future<Result<TransactionPage>> fetchTransactions(
    TransactionFilter filter, {
    required DateRange range,
    TransactionCursor? after,
    int limit = 30,
  }) async {
    final call = FetchCall(filter, range, after, limit);
    fetchCalls.add(call);
    return onFetch(call);
  }

  StreamController<Transaction?> transactionController(String id) =>
      _byId.putIfAbsent(id, StreamController<Transaction?>.broadcast);

  @override
  Stream<Transaction?> watchTransaction(String id) =>
      transactionController(id).stream;
}

class FakeSyncRepository implements SyncRepository {
  final _status = StreamController<SyncStatus>.broadcast();
  SyncStatus current = const SyncStatus();
  int calls = 0;
  Result<SyncReport> result = const Ok(SyncReport(upserted: 0, discarded: 0));

  void emit(SyncStatus status) {
    current = status;
    _status.add(status);
  }

  @override
  Stream<SyncStatus> watchStatus() async* {
    yield current;
    yield* _status.stream;
  }

  @override
  Future<Result<SyncReport>> sync() async {
    calls++;
    return result;
  }
}

class FakeQuoteRepository implements QuoteRepository {
  final _quotes = StreamController<Map<String, Quote>>.broadcast();
  Map<String, Quote> current = const {};
  final refreshedWith = <List<String>>[];
  final forced = <bool>[];
  Result<void> result = const Ok(null);

  void emit(Map<String, Quote> quotes) {
    current = quotes;
    _quotes.add(quotes);
  }

  @override
  Stream<Map<String, Quote>> watchQuotes() async* {
    yield current;
    yield* _quotes.stream;
  }

  @override
  Future<Result<void>> refresh(
    List<String> coinIds, {
    bool force = false,
  }) async {
    refreshedWith.add(coinIds);
    forced.add(force);
    return result;
  }

  final _failures = BehaviorSubject<FailureEvent?>.seeded(null);

  void emitFailure(FailureEvent? event) => _failures.add(event);

  @override
  Stream<FailureEvent?> watchLastFailure() => _failures.stream;
}

class FakePreferencesRepository implements PreferencesRepository {
  bool hidden = false;
  AppThemePreference theme = AppThemePreference.system;
  String? locale;

  @override
  Future<bool> isBalanceHidden() async => hidden;

  @override
  Future<void> setBalanceHidden(bool hidden) async => this.hidden = hidden;

  @override
  Future<AppThemePreference> themePreference() async => theme;

  @override
  Future<void> setThemePreference(AppThemePreference value) async =>
      theme = value;

  @override
  Future<String?> localeCode() async => locale;

  @override
  Future<void> setLocaleCode(String? code) async => locale = code;
}

class FakeBiometricAuthenticator implements BiometricAuthenticator {
  new(this.outcome);

  AuthOutcome outcome;
  int calls = 0;

  @override
  Future<AuthOutcome> authenticate({required String reason}) async {
    calls++;
    return outcome;
  }
}

class FakeNetworkStatus implements NetworkStatus {
  final _changes = StreamController<bool>.broadcast();
  bool online = true;

  void set(bool value) {
    online = value;
    _changes.add(value);
  }

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onChange => _changes.stream;
}

class FakePriceHistoryRepository implements PriceHistoryRepository {
  final _histories = BehaviorSubject<PriceHistory?>.seeded(null);
  final refreshed = <(String, CryptoRange, bool)>[];

  /// Resultado de cada `refresh`, por período; padrão: sucesso.
  final results = <CryptoRange, Result<void>>{};

  /// Atraso opcional das respostas, para simular troca rápida de período.
  final pending = <CryptoRange, Completer<void>>{};

  void emit(PriceHistory? history) => _histories.add(history);

  @override
  Stream<PriceHistory?> watch(String coinId, CryptoRange range) =>
      _histories.stream.map(
        (h) => h != null && h.coinId == coinId && h.range == range ? h : null,
      );

  @override
  Future<Result<void>> refresh(
    String coinId,
    CryptoRange range, {
    bool force = false,
  }) async {
    refreshed.add((coinId, range, force));
    await pending[range]?.future;
    return results[range] ?? const Ok(null);
  }
}
