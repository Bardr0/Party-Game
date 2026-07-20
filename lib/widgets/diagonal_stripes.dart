import 'package:flutter/material.dart';

/// Patrón de franjas diagonales usado como portada por defecto de una
/// colección sin imagen (`repeating-linear-gradient(45deg, ...)` en el HTML).
class DiagonalStripes extends StatelessWidget {
  const DiagonalStripes({super.key, required this.color, this.stripeWidth = 10});

  final Color color;
  final double stripeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DiagonalStripesPainter(color: color, stripeWidth: stripeWidth),
      child: const SizedBox.expand(),
    );
  }
}

class _DiagonalStripesPainter extends CustomPainter {
  _DiagonalStripesPainter({required this.color, required this.stripeWidth});

  final Color color;
  final double stripeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()..color = color;
    final period = stripeWidth * 2;
    final diagonal = size.width + size.height;
    var x = -size.height;
    while (x < diagonal) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + size.height, 0)
        ..lineTo(x + size.height + stripeWidth, 0)
        ..lineTo(x + stripeWidth, size.height)
        ..close();
      canvas.drawPath(path, paint);
      x += period;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiagonalStripesPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.stripeWidth != stripeWidth;
  }
}
