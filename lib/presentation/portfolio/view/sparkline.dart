import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

/// Minigráfico decorativo de preços (fora da semântica). Os `double` aqui
/// são só coordenadas de desenho, nunca valores em contas.
class Sparkline extends StatelessWidget {
  const new({required this.prices, required this.color, super.key});

  final List<Decimal> prices;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 28,
      child: prices.length < 2
          ? null
          : CustomPaint(painter: _SparklinePainter(prices, color)),
    ),
  );
}

class _SparklinePainter extends CustomPainter {
  new(List<Decimal> prices, this.color)
    : _values = [for (final p in prices) p.toDouble()];

  final List<double> _values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final min = _values.reduce((a, b) => a < b ? a : b);
    final max = _values.reduce((a, b) => a > b ? a : b);
    final span = max - min == 0 ? 1.0 : max - min;
    final path = Path();
    for (var i = 0; i < _values.length; i++) {
      final x = size.width * i / (_values.length - 1);
      final y = size.height - (size.height * (_values[i] - min) / span);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.color != color || old._values != _values;
}
