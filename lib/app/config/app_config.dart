/// Variantes de build do app.
enum Flavor { dev, prod }

/// Configuração lida do ambiente de build (`--dart-define-from-file`).
///
/// Nenhum segredo fica no código: as chaves chegam por variável de build e
/// valores vazios viram `null`.
class AppConfig {
  const new({
    required this.flavor,
    this.coinGeckoApiKey,
    this.sentryDsn,
    this.pinningEnabled = false,
  });

  factory fromEnvironment(Flavor flavor) => AppConfig(
    flavor: flavor,
    coinGeckoApiKey: nonEmpty(
      const String.fromEnvironment('COINGECKO_API_KEY'),
    ),
    sentryDsn: nonEmpty(const String.fromEnvironment('SENTRY_DSN')),
    // O valor só é `false` na análise; no build vem de PINNING_ENABLED.
    // ignore: avoid_redundant_argument_values
    pinningEnabled: const bool.fromEnvironment('PINNING_ENABLED'),
  );

  static const bankApiBaseUrl = 'https://api.lastro.example/v1';
  static const coinGeckoBaseUrl = 'https://api.coingecko.com/api/v3';

  final Flavor flavor;
  final String? coinGeckoApiKey;
  final String? sentryDsn;
  final bool pinningEnabled;

  /// Converte texto em branco para `null`.
  static String? nonEmpty(String value) =>
      value.trim().isEmpty ? null : value.trim();
}
