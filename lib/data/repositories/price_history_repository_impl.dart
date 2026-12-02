import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:lastro/core/result.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/network/failure_mapper.dart';
import 'package:lastro/data/remote/coingecko/coingecko_client.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/repositories/price_history_repository.dart';

/// Histórico com cache local por moeda e período, deduplicação de buscas
/// iguais em andamento e cancelamento da busca superada por outra (troca
/// rápida de período): a resposta tardia da busca cancelada nunca é gravada.
class PriceHistoryRepositoryImpl implements PriceHistoryRepository {
  new({required this._client, required this._db, required this._clock});

  final CoinGeckoClient _client;
  final AppDatabase _db;
  final Clock _clock;

  String? _inFlightKey;
  Future<Result<void>>? _inFlight;
  CancelToken? _cancelToken;

  /// Último pedido recebido. Um pedido superado por outro enquanto checava
  /// o cache desiste, para que só o mais novo chegue à rede.
  String? _latestKey;

  @override
  Stream<PriceHistory?> watch(String coinId, CryptoRange range) => _db
      .priceHistoryDao
      .watch(coinId, range.days)
      .map((row) => row == null ? null : _toHistory(row, range));

  @override
  Future<Result<void>> refresh(
    String coinId,
    CryptoRange range, {
    bool force = false,
  }) async {
    final key = '$coinId:${range.days}';
    _latestKey = key;
    if (!force && await _isFresh(coinId, range)) return const Ok(null);
    if (_latestKey != key) return const Ok(null);

    final running = _inFlight;
    if (running != null && _inFlightKey == key) return await running;
    _cancelToken?.cancel('substituída por outro período');

    final token = CancelToken();
    final future = _fetch(coinId, range, token);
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

  Future<bool> _isFresh(String coinId, CryptoRange range) async {
    final row = await _db.priceHistoryDao.get(coinId, range.days);
    if (row == null) return false;
    final age = _clock.nowUtc().millisecondsSinceEpoch - row.fetchedAtMs;
    return age < range.ttl.inMilliseconds;
  }

  Future<Result<void>> _fetch(
    String coinId,
    CryptoRange range,
    CancelToken token,
  ) async {
    try {
      final points = await _client.fetchMarketChart(
        coinId,
        range.days,
        cancelToken: token,
      );
      if (token.isCancelled) return const Ok(null);
      await _db.priceHistoryDao.upsert(
        PriceHistoriesCompanion.insert(
          coinId: coinId,
          days: range.days,
          points: jsonEncode([
            for (final p in points)
              [p.atUtc.millisecondsSinceEpoch, p.priceBrl.toString()],
          ]),
          fetchedAtMs: _clock.nowUtc().millisecondsSinceEpoch,
        ),
      );
      return const Ok(null);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || token.isCancelled) return const Ok(null);
      return Err(FailureMapper.fromError(e));
    } on Object catch (e) {
      if (token.isCancelled) return const Ok(null);
      return Err(FailureMapper.fromError(e));
    }
  }

  static PriceHistory? _toHistory(PriceHistoryRow row, CryptoRange range) {
    final decoded = jsonDecode(row.points);
    if (decoded is! List<Object?>) return null;
    final points = <PricePoint>[
      for (final entry in decoded)
        if (entry case [final int ms, final String price]
            when Decimal.tryParse(price) != null)
          PricePoint(
            DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
            Decimal.parse(price),
          ),
    ];
    if (points.isEmpty) return null;
    return PriceHistory(
      coinId: row.coinId,
      range: range,
      points: points,
      fetchedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.fetchedAtMs,
        isUtc: true,
      ),
    );
  }
}
