import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/network/failure_mapper.dart';
import 'package:lastro/data/remote/coingecko/coingecko_client.dart';
import 'package:lastro/domain/entities/failure_event.dart';
import 'package:lastro/domain/entities/quote.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';
import 'package:rxdart/rxdart.dart';

/// Cotações com cache local (validade de 60 s), deduplicação de chamadas
/// iguais e cancelamento da chamada superada por outra com moedas diferentes.
class QuoteRepositoryImpl implements QuoteRepository {
  new({required this._client, required this._db, required this._clock});

  static const ttl = Duration(seconds: 60);

  final CoinGeckoClient _client;
  final AppDatabase _db;
  final Clock _clock;

  String? _inFlightKey;
  Future<Result<void>>? _inFlight;
  CancelToken? _cancelToken;
  final _lastFailure = BehaviorSubject<FailureEvent?>.seeded(null);

  @override
  Stream<FailureEvent?> watchLastFailure() => _lastFailure.stream;

  @override
  Stream<Map<String, Quote>> watchQuotes() => _db.quotesDao.watchAll().map(
    (rows) => {for (final r in rows) r.coinId: _toQuote(r)},
  );

  static Decimal? _decimal(String? value) =>
      value == null ? null : Decimal.tryParse(value);

  static Quote _toQuote(QuoteRow r) => Quote(
    coinId: r.coinId,
    priceBrl: Decimal.parse(r.priceBrl),
    change24hPercent: _decimal(r.change24h),
    quotedAtUtc: DateTime.fromMillisecondsSinceEpoch(r.quotedAtMs, isUtc: true),
    symbol: r.symbol,
    name: r.name,
    high24h: _decimal(r.high24h),
    low24h: _decimal(r.low24h),
    marketCap: _decimal(r.marketCap),
    volume24h: _decimal(r.volume24h),
    sparkline7d: [
      for (final p in (r.sparkline ?? '').split(','))
        if (p.isNotEmpty) ?Decimal.tryParse(p),
    ],
  );

  @override
  Future<Result<void>> refresh(
    List<String> coinIds, {
    bool force = false,
  }) async {
    if (coinIds.isEmpty) return const Ok(null);
    final key = ([...coinIds]..sort()).join(',');
    if (!force && await _isFresh(coinIds)) return const Ok(null);

    final running = _inFlight;
    if (running != null && _inFlightKey == key) return await running;
    _cancelToken?.cancel('substituída por nova consulta');

    final token = CancelToken();
    final future = _fetch(coinIds, token);
    _inFlightKey = key;
    _inFlight = future;
    _cancelToken = token;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) {
        _inFlight = null;
        _inFlightKey = null;
        _cancelToken = null;
      }
    }
  }

  Future<bool> _isFresh(List<String> coinIds) async {
    final rows = await _db.quotesDao.byIds(coinIds);
    if (rows.length != coinIds.toSet().length) return false;
    final now = _clock.nowUtc().millisecondsSinceEpoch;
    return rows.every((r) => now - r.quotedAtMs < ttl.inMilliseconds);
  }

  Future<Result<void>> _fetch(List<String> coinIds, CancelToken token) async {
    Result<void> result;
    try {
      final quotes = await _client.fetchMarkets(coinIds, cancelToken: token);
      if (token.isCancelled) return const Ok(null);
      final fetchedAt = _clock.nowUtc().millisecondsSinceEpoch;
      await _db.quotesDao.upsertAll([
        for (final q in quotes)
          QuotesCompanion.insert(
            coinId: q.coinId,
            priceBrl: q.priceBrl.toString(),
            change24h: Value(q.change24hPercent?.toString()),
            quotedAtMs: fetchedAt,
            symbol: Value(q.symbol),
            name: Value(q.name),
            high24h: Value(q.high24h?.toString()),
            low24h: Value(q.low24h?.toString()),
            marketCap: Value(q.marketCap?.toString()),
            volume24h: Value(q.volume24h?.toString()),
            sparkline: Value(q.sparkline7d.join(',')),
          ),
      ]);
      result = const Ok(null);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) return const Ok(null);
      result = Err(FailureMapper.fromError(e));
    } on Object catch (e) {
      result = Err(FailureMapper.fromError(e));
    }
    final failure = result.failureOrNull;
    _lastFailure.add(
      failure == null ? null : FailureEvent(failure, _clock.nowUtc()),
    );
    return result;
  }
}
