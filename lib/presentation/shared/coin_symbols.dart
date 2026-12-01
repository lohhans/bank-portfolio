const _symbols = {'bitcoin': 'BTC', 'ethereum': 'ETH', 'solana': 'SOL'};

/// Símbolo exibido para o id da CoinGecko (desconhecido → id em maiúsculas).
String coinSymbol(String coinId) => _symbols[coinId] ?? coinId.toUpperCase();
