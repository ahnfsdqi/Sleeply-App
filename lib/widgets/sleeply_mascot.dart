import 'package:flutter/material.dart';
import '../theme/sleeply_theme.dart';

/// Maskot Sleeply (awan kuning beroutline ink) dengan kedipan mata ringan seperti prototipe.
class SleeplyMascot extends StatefulWidget {
  const SleeplyMascot({
    super.key,
    this.size = 96,
    this.eyesOnly = false,
  });

  final double size;
  final bool eyesOnly;

  @override
  State<SleeplyMascot> createState() => _SleeplyMascotState();
}

class _SleeplyMascotState extends State<SleeplyMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        // Kedip cepat pada akhir siklus.
        final blinkScale = (t > 0.92 && t < 0.96)
            ? 0.14
            : 1.0;
        return SizedBox(
          width: widget.size,
          height: widget.eyesOnly ? widget.size * 0.56 : widget.size,
          child: CustomPaint(
            painter: _MascotPainter(
              blinkScale: blinkScale,
              eyesOnly: widget.eyesOnly,
            ),
          ),
        );
      },
    );
  }
}

class _MascotPainter extends CustomPainter {
  const _MascotPainter({
    required this.blinkScale,
    required this.eyesOnly,
  });

  final double blinkScale;
  final bool eyesOnly;

  @override
  void paint(Canvas canvas, Size size) {
    if (eyesOnly) {
      _paintEyesOnly(canvas, size);
      return;
    }

    final sx = size.width / 120.0;
    final sy = size.height / 120.0;
    canvas.save();
    canvas.scale(sx, sy);

    final bodyPath = Path()
      ..moveTo(60, 14)
      ..cubicTo(72, 14, 80, 21, 84, 29)
      ..cubicTo(94, 27, 105, 35, 105, 48)
      ..cubicTo(105, 58, 98, 66, 91, 70)
      ..cubicTo(95, 80, 90, 95, 76, 98)
      ..cubicTo(69, 99, 64, 96, 60, 93)
      ..cubicTo(56, 96, 51, 99, 44, 98)
      ..cubicTo(30, 95, 25, 80, 29, 70)
      ..cubicTo(22, 66, 15, 58, 15, 48)
      ..cubicTo(15, 35, 26, 27, 36, 29)
      ..cubicTo(40, 21, 48, 14, 60, 14)
      ..close();

    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = SleeplyColors.accentYellow
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = SleeplyColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeJoin = StrokeJoin.round,
    );

    _drawEye(canvas, 47, 54, 9, 11 * blinkScale);
    _drawEye(canvas, 73, 54, 9, 11 * blinkScale);

    final smile = Path()
      ..moveTo(54, 72)
      ..quadraticBezierTo(60, 77, 66, 72);
    canvas.drawPath(
      smile,
      Paint()
        ..color = SleeplyColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  void _paintEyesOnly(Canvas canvas, Size size) {
    final sx = size.width / 64.0;
    final sy = size.height / 34.0;
    canvas.save();
    canvas.scale(sx, sy);

    _drawEye(canvas, 21, 17, 8.5, 10.5 * blinkScale);
    _drawEye(canvas, 43, 17, 8.5, 10.5 * blinkScale);

    canvas.restore();
  }

  void _drawEye(Canvas canvas, double cx, double cy, double rx, double ry) {
    final rect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: rx * 2,
      height: ry * 2,
    );
    canvas.drawOval(rect, Paint()..color = Colors.white);
    canvas.drawOval(
      rect,
      Paint()
        ..color = SleeplyColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
    if (blinkScale > 0.3) {
      canvas.drawCircle(
        Offset(cx + 1.5, cy + 1),
        3.8,
        Paint()..color = SleeplyColors.ink,
      );
      canvas.drawCircle(
        Offset(cx + 2.8, cy - 0.8),
        1.3,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.blinkScale != blinkScale || oldDelegate.eyesOnly != eyesOnly;
}
