/// Período do gráfico de preço de uma moeda.
enum CryptoRange {
  day(1, Duration(minutes: 5)),
  week(7, Duration(hours: 1)),
  month(30, Duration(hours: 1)),
  quarter(90, Duration(hours: 6)),
  year(365, Duration(hours: 6));

  new(this.days, this.ttl);

  /// Valor de `days` pedido à CoinGecko.
  final int days;

  /// Por quanto tempo o histórico salvo vale antes de buscar de novo.
  final Duration ttl;
}
