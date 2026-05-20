import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Which decorative shape to paint.
enum MnMotifVariant {
  /// A simplified loon silhouette — Minnesota's state bird.
  loon,

  /// A stylized pine tree (single triangle stack on a trunk).
  pine,

  /// A two-line wavy "lake" hairline — used for footers.
  lake,
}

/// Lightweight CustomPainter-based Minnesota motif. No images, no fonts —
/// just pure paths so it scales crisply to any size and tints to any color.
class MnMotif extends StatelessWidget {
  const MnMotif({
    super.key,
    this.variant = MnMotifVariant.loon,
    this.color,
    this.strokeWidth = 1.5,
    this.size = const Size(72, 48),
  });

  final MnMotifVariant variant;
  final Color? color;
  final double strokeWidth;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final paintColor =
        color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Semantics(
      label: switch (variant) {
        MnMotifVariant.loon => 'Decorative loon illustration',
        MnMotifVariant.pine => 'Decorative pine tree illustration',
        MnMotifVariant.lake => 'Decorative lake hairline',
      },
      excludeSemantics: true,
      child: CustomPaint(
        size: size,
        painter: _MnMotifPainter(
          variant: variant,
          color: paintColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _MnMotifPainter extends CustomPainter {
  _MnMotifPainter({
    required this.variant,
    required this.color,
    required this.strokeWidth,
  });

  final MnMotifVariant variant;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    switch (variant) {
      case MnMotifVariant.loon:
        _paintLoon(canvas, size);
      case MnMotifVariant.pine:
        _paintPine(canvas, size);
      case MnMotifVariant.lake:
        _paintLake(canvas, size);
    }
  }

  void _paintLoon(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final w = size.width;
    final h = size.height;
    // Body: a tilted ellipse-like bean.
    final body = Path()
      ..moveTo(w * 0.18, h * 0.62)
      ..cubicTo(
        w * 0.05, h * 0.78,
        w * 0.55, h * 0.95,
        w * 0.85, h * 0.65,
      )
      ..cubicTo(
        w * 0.92, h * 0.55,
        w * 0.78, h * 0.50,
        w * 0.55, h * 0.55,
      )
      ..cubicTo(
        w * 0.35, h * 0.55,
        w * 0.28, h * 0.55,
        w * 0.18, h * 0.62,
      )
      ..close();
    canvas.drawPath(body, fill);

    // Neck.
    final neck = Path()
      ..moveTo(w * 0.30, h * 0.58)
      ..cubicTo(
        w * 0.30, h * 0.30,
        w * 0.18, h * 0.30,
        w * 0.18, h * 0.18,
      )
      ..lineTo(w * 0.28, h * 0.18)
      ..cubicTo(
        w * 0.34, h * 0.34,
        w * 0.42, h * 0.42,
        w * 0.42, h * 0.58,
      )
      ..close();
    canvas.drawPath(neck, fill);

    // Head.
    canvas.drawCircle(Offset(w * 0.22, h * 0.16), w * 0.07, fill);

    // Beak (small triangle).
    final beak = Path()
      ..moveTo(w * 0.16, h * 0.16)
      ..lineTo(w * 0.06, h * 0.18)
      ..lineTo(w * 0.16, h * 0.20)
      ..close();
    canvas.drawPath(beak, fill);

    // Water ripple under the loon.
    final ripple = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final rPath = Path();
    final yWater = h * 0.92;
    rPath.moveTo(0, yWater);
    for (var x = 0.0; x < w; x += 8) {
      rPath.relativeQuadraticBezierTo(2, -2, 4, 0);
      rPath.relativeQuadraticBezierTo(2, 2, 4, 0);
    }
    canvas.drawPath(rPath, ripple);
  }

  void _paintPine(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final w = size.width;
    final h = size.height;

    // Trunk.
    final trunk = Rect.fromLTWH(
      w * 0.46,
      h * 0.78,
      w * 0.08,
      h * 0.20,
    );
    canvas.drawRect(trunk, fill);

    // Three stacked triangle tiers.
    void tier(double topY, double width) {
      final p = Path()
        ..moveTo(w * 0.50, topY)
        ..lineTo(w * 0.50 - width / 2, topY + h * 0.28)
        ..lineTo(w * 0.50 + width / 2, topY + h * 0.28)
        ..close();
      canvas.drawPath(p, fill);
    }

    tier(h * 0.02, w * 0.45);
    tier(h * 0.24, w * 0.62);
    tier(h * 0.48, w * 0.78);
  }

  void _paintLake(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final w = size.width;
    final h = size.height;
    // Two parallel wavy hairlines — evokes lake ripples.
    for (int line = 0; line < 2; line++) {
      final y = h * (0.4 + line * 0.22);
      final amp = h * 0.10;
      final path = Path()..moveTo(0, y);
      const segments = 12;
      final dx = w / segments;
      for (int i = 0; i < segments; i++) {
        final cx = dx * i + dx / 2;
        final cy = y + math.sin(i * math.pi) * amp * (line == 0 ? 1 : -1);
        final endX = dx * (i + 1);
        path.quadraticBezierTo(cx, cy, endX, y);
      }
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _MnMotifPainter old) =>
      old.variant != variant ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}
