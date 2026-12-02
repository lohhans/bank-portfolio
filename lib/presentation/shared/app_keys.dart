import 'package:material_ui/material_ui.dart';

/// Chaves estáveis para testes de widget e de integração.
abstract final class AppKeys {
  static const balanceAmount = Key('balance-amount');
  static const balanceToggle = Key('balance-toggle');
  static const balanceCard = Key('balance-card');
  static const balanceInfo = Key('balance-info');
  static const balanceExplanation = Key('balance-explanation');
  static const seeStatement = Key('see-statement');
  static const settingsButton = Key('settings-button');
  static const filterButton = Key('filter-button');
  static const applyFilters = Key('apply-filters');
  static const clearFilters = Key('clear-filters');
  static const searchField = Key('search-field');
  static const statementList = Key('statement-list');
  static const detailAmount = Key('detail-amount');
  static const copyId = Key('copy-id');
  static const cryptoCard = Key('crypto-card');
  static const openPortfolio = Key('open-portfolio');
  static const retryQuotes = Key('retry-quotes');
  static const dayHeader = Key('day-header');
  static const portfolioList = Key('portfolio-list');
  static const coinDetailList = Key('coin-detail-list');
  static const priceChart = Key('price-chart');
  static Key coinRow(String coinId) => ValueKey('coin-row-$coinId');
}
