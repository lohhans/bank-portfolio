import 'package:fl_chart/fl_chart.dart';
import 'package:lastro/app/theme/lastro_theme.dart';
import 'package:lastro/domain/entities/dashboard_summary.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Barras agrupadas de entradas e saídas por dia ou semana.
///
/// A altura das barras usa centavos convertidos para a escala do gráfico;
/// é só desenho, nenhum cálculo financeiro passa por aqui.
class FlowChart extends StatelessWidget {
  const new({
    required this.series,
    required this.totals,
    this.hidden = false,
    super.key,
  });

  final List<FlowBucket> series;
  final PeriodTotals totals;

  /// Com o saldo oculto, o resumo lido pelo leitor de tela não traz valores.
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<LastroStatusColors>()!;
    final summary = hidden
        ? context.l10n.chartSummary(
            context.l10n.hiddenValue,
            context.l10n.hiddenValue,
          )
        : context.l10n.chartSummary(
            context.money.format(totals.inflow),
            context.money.format(totals.outflow),
          );
    final width = series.length > 20 ? 3.0 : 7.0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
        child: Semantics(
          label: summary,
          child: ExcludeSemantics(
            child: SizedBox(
              height: 120,
              child: BarChart(
                BarChartData(
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(show: false),
                  titlesData: const FlTitlesData(show: false),
                  barTouchData: const BarTouchData(enabled: false),
                  barGroups: [
                    for (var i = 0; i < series.length; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 2,
                        barRods: [
                          BarChartRodData(
                            toY: series[i].inflow.cents.toDouble(),
                            color: colors.inflow,
                            width: width,
                          ),
                          BarChartRodData(
                            toY: series[i].outflow.cents.toDouble(),
                            color: colors.outflow,
                            width: width,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
