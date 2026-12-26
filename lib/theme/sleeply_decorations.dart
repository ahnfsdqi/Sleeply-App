import 'package:flutter/material.dart';
import 'sleeply_theme.dart';

/// Latar krem bertekstur dot-grid 16x16px dengan ambient glow ungu dan kuning seperti prototipe.
class SleeplyTexturedBackground extends StatelessWidget {
  const SleeplyTexturedBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: isDark ? SleeplyColors.nightBg : SleeplyColors.cream,
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _DotGridAndGlowPainter(isDark: isDark),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _DotGridAndGlowPainter extends CustomPainter {
  const _DotGridAndGlowPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final purpleGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.76, -0.92),
        radius: 0.85,
        colors: [
          SleeplyColors.accentPurple.withValues(alpha: isDark ? 0.22 : 0.16),
          SleeplyColors.accentPurple.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, purpleGlow);

    final yellowGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.76, -0.84),
        radius: 0.85,
        colors: [
          SleeplyColors.accentYellow.withValues(alpha: isDark ? 0.12 : 0.20),
          SleeplyColors.accentYellow.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, yellowGlow);

    final dotPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : SleeplyColors.shadowInk.withValues(alpha: 0.11);

    const step = 16.0;
    for (double y = 0; y < size.height; y += step) {
      for (double x = 0; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridAndGlowPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class SleeplyDecorations {
  SleeplyDecorations._();

  static BorderRadius get asymmetricCardRadius => const BorderRadius.only(
        topLeft: Radius.circular(26),
        topRight: Radius.circular(6),
        bottomLeft: Radius.circular(26),
        bottomRight: Radius.circular(26),
      );

  static BorderRadius get asymmetricFrameRadius => const BorderRadius.only(
        topLeft: Radius.circular(28),
        topRight: Radius.circular(6),
        bottomLeft: Radius.circular(28),
        bottomRight: Radius.circular(28),
      );

  static BorderRadius get roundCardRadius => BorderRadius.circular(24);

  static Color cardSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? SleeplyColors.nightSurface
        : SleeplyColors.surface;
  }

  static Color softCreamSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? SleeplyColors.nightCardAlt
        : SleeplyColors.cream;
  }

  static Color borderColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? SleeplyColors.nightBorder
        : SleeplyColors.ink;
  }

  static Color shadowColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.black
        : SleeplyColors.shadowInk;
  }

  static Color inkColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? SleeplyColors.nightInk
        : SleeplyColors.ink;
  }

  static Color mutedColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? SleeplyColors.nightMuted
        : SleeplyColors.muted;
  }

  static BoxDecoration hardShadowCard(
    BuildContext context, {
    Color? color,
    BorderRadius? borderRadius,
    Color? shadowOverride,
    double shadowOffset = 3.0,
  }) {
    return BoxDecoration(
      color: color ?? cardSurface(context),
      borderRadius: borderRadius ?? asymmetricCardRadius,
      border: Border.all(color: borderColor(context), width: 1.5),
      boxShadow: [
        BoxShadow(
          color: shadowOverride ?? shadowColor(context),
          offset: Offset(shadowOffset, shadowOffset),
          blurRadius: 0,
        ),
      ],
    );
  }
}

/// Garis putus-putus horizontal untuk pemisah di dalam kartu.
class DashedDivider extends StatelessWidget {
  const DashedDivider({
    super.key,
    this.color,
    this.height = 1.5,
  });

  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ?? SleeplyDecorations.inkColor(context).withValues(alpha: 0.25);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashedLinePainter(color: effectiveColor, strokeWidth: height),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth;
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, size.height / 2),
        Offset((startX + dashWidth).clamp(0, size.width), size.height / 2),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// Kotak dengan border putus-putus sesuai gaya .ref-dashed-box di prototipe.
class DashedBorderBox extends StatelessWidget {
  const DashedBorderBox({
    super.key,
    required this.child,
    this.borderRadius = 18.0,
    this.backgroundColor,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final double borderRadius;
  final Color? backgroundColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final strokeColor =
        SleeplyDecorations.inkColor(context).withValues(alpha: 0.42);
    return CustomPaint(
      painter: _DashedRRectPainter(
        color: strokeColor,
        radius: borderRadius,
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: backgroundColor ?? SleeplyDecorations.softCreamSurface(context),
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: child,
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + 5.0).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 9.0;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
