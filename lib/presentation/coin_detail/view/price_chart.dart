import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/crypto_range.dart';
import 'package:lastro/domain/entities/price_history.dart';
import 'package:lastro/domain/money.dart';
import 'package:lastro/presentation/coin_detail/view/range_selector.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:material_ui/material_ui.dart';

/// Gráfico de linha do preço no período, com toque mostrando data e preço.
/// Durante a troca de período mostra o histórico anterior esmaecido; um
/// erro fica restrito a esta área, com nova tentativa.
class PriceChart extends StatelessWidget {
  const new({
    required this.range,
    required this.status,
    required this.history,
    required this.failure,
    required this.onRetry,
    super.key,
  });

  /// Período selecionado; o histórico exibido pode ser de outro durante a
  /// troca.
  final CryptoRange range;
  final ViewStatus status;
  final PriceHistory? history;
  final Failure? failure;
  final VoidCallback onRetry;

  static const height = 200.0;

  @override
  Widget build(BuildContext context) {
    final h = history;
    final Widget body;
    // Falha no período selecionado: nunca mostrar a linha de outro período
    // como se fosse a dele.
    if (status == ViewStatus.failure && h?.range != range) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.historyError, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: onRetry, child: Text(context.l10n.retry)),
          ],
        ),
      );
    } else if (h == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = Stack(
        children: [
          AnimatedOpacity(
            opacity: status == ViewStatus.loading ? 0.35 : 1,
            duration: const Duration(milliseconds: 200),
            child: _Line(history: h),
          ),
          if (status == ViewStatus.loading)
            const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(),
            ),
        ],
      );
    }
    return SizedBox(key: AppKeys.priceChart, height: height, child: body);
  }
}

class _Line extends StatelessWidget {
  const new({required this.history});

  final PriceHistory history;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    String brl(Decimal d) => context.money.format(Money.fromDecimalBrl(d));
    String when(PricePoint p) => context.dates.dateTime(p.atUtc, context.tz);
    final change = history.changePercent;
    final summary = l10n.chartSemantics(
      brl(history.min),
      brl(history.max),
      rangeDescription(context, history.range),
      change == null ? '—' : context.money.percent(change, signed: true),
    );
    final points = history.points;
    // `double` só como coordenada de desenho.
    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].priceBrl.toDouble()),
    ];
    return Semantics(
      label: summary,
      container: true,
      excludeSemantics: true,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (points.length - 1).toDouble().clamp(1, double.infinity),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItems: (touched) => [
                for (final t in touched)
                  LineTooltipItem(
                    '${when(points[t.spotIndex])}'
                    '\n${brl(points[t.spotIndex].priceBrl)}',
                    TextStyle(color: scheme.onInverseSurface),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              color: scheme.primary,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: scheme.primary.withValues(alpha: 0.08),
              ),
            ),
          ],
        ),
        duration: Duration.zero,
      ),
    );
  }
}
