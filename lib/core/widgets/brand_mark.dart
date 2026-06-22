import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/fair_colors.dart';

/// The Minnesota State Fair app's brand mark — a custom-painted ribbon
/// rosette inspired by a 4-H blue-ribbon prize tag.
///
/// Composition:
///   - 12-point rosette outer petals in the brand accent
///   - Inner disc (white or dark) with a thin "stitching" ring
///   - Two tail ribbons trailing off the bottom
///   - Center "M" in Inter ExtraBold
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 32,
    this.color,
    this.tone,
  });

  final double size;
  final Color? color;
  final BrandMarkTone? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    // Theme-aware defaults: in dark mode the petals must be light (near-white)
    // or the mark renders as a near-black blob on the near-black surface.
    final resolvedColor = color ?? scheme.onSurface;
    // The inner disc must contrast the petals: a light petal needs a dark disc
    // and vice-versa. Default the tone off the active brightness.
    final resolvedTone =
        tone ?? (isDark ? BrandMarkTone.dark : BrandMarkTone.light);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BrandMarkPainter(
          color: resolvedColor,
          tone: resolvedTone,
        ),
      ),
    );
  }
}

enum BrandMarkTone { light, dark }

class _BrandMarkPainter extends CustomPainter {
  _BrandMarkPainter({required this.color, required this.tone});
  final Color color;
  final BrandMarkTone tone;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2 - h * 0.04);
    final rOuter = (w / 2) * 0.92;
    final rRibbon = rOuter * 0.76;
    final rDisc = rOuter * 0.50;

    // Tail ribbons (drawn first so the rosette sits on top).
    final tailColor = HSLColor.fromColor(color).withLightness(0.32).toColor();
    final tailLight = HSLColor.fromColor(color).withLightness(0.46).toColor();
    final tailPaint = Paint()..style = PaintingStyle.fill;

    final leftTail = Path()
      ..moveTo(center.dx - rRibbon * 0.42, center.dy + rOuter * 0.35)
      ..lineTo(center.dx - rRibbon * 0.78, center.dy + rOuter * 1.05)
      ..lineTo(center.dx - rRibbon * 0.28, center.dy + rOuter * 0.90)
      ..close();
    final rightTail = Path()
      ..moveTo(center.dx + rRibbon * 0.42, center.dy + rOuter * 0.35)
      ..lineTo(center.dx + rRibbon * 0.78, center.dy + rOuter * 1.05)
      ..lineTo(center.dx + rRibbon * 0.28, center.dy + rOuter * 0.90)
      ..close();

    tailPaint.color = tailColor;
    canvas.drawPath(leftTail, tailPaint);
    tailPaint.color = tailLight;
    canvas.drawPath(rightTail, tailPaint);

    // 12-point rosette outer petals.
    final petalPath = Path();
    const points = 12;
    for (var i = 0; i < points * 2; i++) {
      final isPeak = i.isEven;
      final r = isPeak ? rOuter : rRibbon * 1.04;
      final theta = -math.pi / 2 + (i * math.pi / points);
      final x = center.dx + r * math.cos(theta);
      final y = center.dy + r * math.sin(theta);
      if (i == 0) {
        petalPath.moveTo(x, y);
      } else {
        petalPath.lineTo(x, y);
      }
    }
    petalPath.close();
    canvas.drawPath(
      petalPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    // Inner ribbon ring (slightly darker).
    canvas.drawCircle(
      center,
      rRibbon,
      Paint()
        ..color = HSLColor.fromColor(color).withLightness(0.32).toColor()
        ..style = PaintingStyle.fill,
    );

    // Inner disc.
    final discColor = tone == BrandMarkTone.light
        ? Colors.white
        : FairColors.slate900;
    canvas.drawCircle(
      center,
      rDisc,
      Paint()
        ..color = discColor
        ..style = PaintingStyle.fill,
    );

    // Thin "stitching" ring around the disc.
    canvas.drawCircle(
      center,
      rDisc,
      Paint()
        ..color = tone == BrandMarkTone.light
            ? FairColors.slate200
            : FairColors.slate800
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.02,
    );

    // Center "M".
    final textPainter = TextPainter(
      text: TextSpan(
        text: 'M',
        style: TextStyle(
          fontSize: rDisc * 1.45,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          height: 1,
          color: tone == BrandMarkTone.light ? color : Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(_BrandMarkPainter old) =>
      old.color != color || old.tone != tone;
}
