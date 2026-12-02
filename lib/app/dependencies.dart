import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/observability/sentry_logger.dart';
import 'package:lastro/core/logging/app_logger.dart';
import 'package:lastro/core/time/clock.dart';
import 'package:lastro/data/device/connectivity_network_status.dart';
import 'package:lastro/data/device/local_auth_biometric_authenticator.dart';
import 'package:lastro/data/local/database_key_store.dart';
import 'package:lastro/data/local/database_opener.dart';
import 'package:lastro/data/network/chaos_adapter.dart';
import 'package:lastro/data/network/coingecko_key_interceptor.dart';
import 'package:lastro/data/network/dio_factory.dart';
import 'package:lastro/data/network/pinning.dart';
import 'package:lastro/data/remote/bank_api/bank_api_client.dart';
import 'package:lastro/data/remote/coingecko/coingecko_client.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/data/remote/fake_backend/fake_bank_backend.dart';
import 'package:lastro/data/remote/fake_backend/ledger_seed.dart';
import 'package:lastro/data/repositories/ledger_repository_impl.dart';
import 'package:lastro/data/repositories/preferences_repository_impl.dart';
import 'package:lastro/data/repositories/price_history_repository_impl.dart';
import 'package:lastro/data/repositories/quote_repository_impl.dart';
import 'package:lastro/data/repositories/sync_repository_impl.dart';
import 'package:lastro/domain/repositories/ledger_repository.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/domain/repositories/price_history_repository.dart';
import 'package:lastro/domain/repositories/quote_repository.dart';
import 'package:lastro/domain/repositories/sync_repository.dart';
import 'package:lastro/domain/services/biometric_authenticator.dart';
import 'package:lastro/domain/services/network_status.dart';
import 'package:lastro/domain/time/time_zone_converter.dart';
import 'package:lastro/domain/use_cases/fetch_statement_page.dart';
import 'package:lastro/domain/use_cases/refresh_price_history.dart';
import 'package:lastro/domain/use_cases/refresh_quotes.dart';
import 'package:lastro/domain/use_cases/reveal_balance.dart';
import 'package:lastro/domain/use_cases/sync_ledger.dart';
import 'package:lastro/domain/use_cases/watch_coin_detail.dart';
import 'package:lastro/domain/use_cases/watch_crypto_portfolio.dart';
import 'package:lastro/domain/use_cases/watch_dashboard_summary.dart';
import 'package:lastro/domain/use_cases/watch_investment_portfolio.dart';
import 'package:lastro/domain/use_cases/watch_price_history.dart';
import 'package:lastro/domain/use_cases/watch_quote.dart';
import 'package:lastro/domain/use_cases/watch_quote_failure.dart';
import 'package:lastro/domain/use_cases/watch_sync_status.dart';
import 'package:lastro/domain/use_cases/watch_transaction.dart';
import 'package:local_auth/local_auth.dart';
import 'package:sentry_dio/sentry_dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Raiz de composição: o único lugar que conhece todas as camadas.
class AppDependencies {
  new({
    required this.config,
    required this.clock,
    required this.tz,
    required this.logger,
    required this.ledgerRepository,
    required this.syncRepository,
    required this.quoteRepository,
    required this.priceHistoryRepository,
    required this.preferencesRepository,
    required this.biometricAuthenticator,
    required this.networkStatus,
    this.chaosController,
    this.coinGeckoChaosController,
  });

  static const anchorKey = 'fake_backend_anchor_ms';
  static const ledgerSeed = 20261130;

  /// Monta as dependências reais. Parâmetros opcionais existem para o teste
  /// de integração (relógio fixo, CoinGecko simulada, banco isolado).
  static Future<AppDependencies> create(
    AppConfig config, {
    Clock clock = const SystemClock(),
    HttpClientAdapter? coinGeckoAdapter,
    String databaseName = 'lastro.sqlite',
  }) async {
    final isDev = config.flavor == Flavor.dev;
    final networkStatus = ConnectivityNetworkStatus();
    final hasSentry = config.sentryDsn != null;
    final logger = isDev
        ? const DeveloperLogger()
        : (hasSentry ? const SentryLogger() : const NoopLogger());
    final prefs = SharedPreferencesAsync();

    // A âncora fixa o histórico simulado na primeira execução.
    var anchorMs = await prefs.getInt(anchorKey);
    if (anchorMs == null) {
      anchorMs = clock.nowUtc().millisecondsSinceEpoch;
      await prefs.setInt(anchorKey, anchorMs);
    }
    final chaos = ChaosController(
      isDev ? const ChaosConfig() : ChaosConfig.none,
    );
    final bankDio = createDio(
      baseUrl: AppConfig.bankApiBaseUrl,
      adapter: FakeBankBackend(
        seed: LedgerSeed(
          seed: ledgerSeed,
          anchorUtc: DateTime.fromMillisecondsSinceEpoch(anchorMs, isUtc: true),
        ),
        clock: clock,
        chaos: chaos,
        isOnline: networkStatus.isOnline,
      ),
      logger: logger,
      logRequests: isDev,
    );
    // No dev, a CoinGecko tem simulação de rede própria, separada da do
    // backend bancário.
    final coinGeckoChaos = isDev ? ChaosController(const ChaosConfig()) : null;
    final realCoinGeckoAdapter =
        coinGeckoAdapter ??
        (config.pinningEnabled ? await _pinnedAdapter() : null);
    final coinGeckoDio = createDio(
      baseUrl: AppConfig.coinGeckoBaseUrl,
      adapter: coinGeckoChaos == null
          ? realCoinGeckoAdapter
          : ChaosHttpAdapter(
              inner: realCoinGeckoAdapter ?? IOHttpClientAdapter(),
              chaos: coinGeckoChaos,
            ),
      logger: logger,
      logRequests: isDev,
      extra: [CoinGeckoKeyInterceptor(config.coinGeckoApiKey)],
    );
    if (hasSentry) {
      bankDio.addSentry();
      coinGeckoDio.addSentry();
    }
    final db = await openEncryptedDatabase(
      keyStore: DatabaseKeyStore(const FlutterSecureStorage()),
      fileName: databaseName,
    );
    const tz = DeviceTimeZoneConverter();
    return AppDependencies(
      config: config,
      clock: clock,
      tz: tz,
      logger: logger,
      ledgerRepository: LedgerRepositoryImpl(db: db, tz: tz),
      syncRepository: SyncRepositoryImpl(
        api: BankApiClient(bankDio),
        db: db,
        clock: clock,
        logger: logger,
      ),
      quoteRepository: QuoteRepositoryImpl(
        client: CoinGeckoClient(coinGeckoDio),
        db: db,
        clock: clock,
      ),
      priceHistoryRepository: PriceHistoryRepositoryImpl(
        client: CoinGeckoClient(coinGeckoDio),
        db: db,
        clock: clock,
      ),
      preferencesRepository: PreferencesRepositoryImpl(prefs),
      biometricAuthenticator: LocalAuthBiometricAuthenticator(
        LocalAuthentication(),
      ),
      networkStatus: networkStatus,
      chaosController: isDev ? chaos : null,
      coinGeckoChaosController: coinGeckoChaos,
    );
  }

  /// Raízes da cadeia da CoinGecko (GTS Root R4) e reservas.
  static const pinnedCas = [
    'assets/certs/gts_root_r4.pem',
    'assets/certs/gts_root_r1.pem',
    'assets/certs/isrg_root_x1.pem',
  ];

  static Future<HttpClientAdapter> _pinnedAdapter() async =>
      createPinnedAdapter([
        for (final path in pinnedCas)
          (await rootBundle.load(path)).buffer.asUint8List(),
      ]);

  final AppConfig config;
  final Clock clock;
  final TimeZoneConverter tz;
  final AppLogger logger;
  final LedgerRepository ledgerRepository;
  final SyncRepository syncRepository;
  final QuoteRepository quoteRepository;
  final PriceHistoryRepository priceHistoryRepository;
  final PreferencesRepository preferencesRepository;
  final BiometricAuthenticator biometricAuthenticator;
  final NetworkStatus networkStatus;

  /// Simulação do backend bancário. Só existe no flavor dev.
  final ChaosController? chaosController;

  /// Simulação da CoinGecko. Só existe no flavor dev.
  final ChaosController? coinGeckoChaosController;

  late final watchDashboardSummary = WatchDashboardSummary(
    ledger: ledgerRepository,
    clock: clock,
    tz: tz,
  );
  late final fetchStatementPage = FetchStatementPage(
    ledger: ledgerRepository,
    clock: clock,
    tz: tz,
  );
  late final watchTransaction = WatchTransaction(ledgerRepository);
  late final syncLedger = SyncLedger(syncRepository);
  late final watchSyncStatus = WatchSyncStatus(syncRepository);
  late final watchCryptoPortfolio = WatchCryptoPortfolio(
    ledger: ledgerRepository,
    quotes: quoteRepository,
  );
  late final refreshQuotes = RefreshQuotes(
    ledger: ledgerRepository,
    quotes: quoteRepository,
  );
  late final watchQuote = WatchQuote(quoteRepository);
  late final watchQuoteFailure = WatchQuoteFailure(quoteRepository);
  late final watchInvestmentPortfolio = WatchInvestmentPortfolio(
    ledger: ledgerRepository,
    quotes: quoteRepository,
  );
  late final watchCoinDetail = WatchCoinDetail(
    ledger: ledgerRepository,
    quotes: quoteRepository,
  );
  late final watchPriceHistory = WatchPriceHistory(priceHistoryRepository);
  late final refreshPriceHistory = RefreshPriceHistory(priceHistoryRepository);
  late final revealBalance = RevealBalance(
    authenticator: biometricAuthenticator,
    preferences: preferencesRepository,
  );
}
