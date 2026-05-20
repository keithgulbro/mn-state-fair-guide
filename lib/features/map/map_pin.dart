import 'package:flutter/material.dart';

import '../../core/theme/fair_colors.dart';

/// A reusable circular pin used for every marker on the map.
///
/// Looks like a glossy "candy" disc — colored fill, white border, soft drop
/// shadow, icon centered. Designed to read at 3x DPI without losing
/// definition. Two sizes:
///   - default 36dp (used for buildings)
///   - `compact: true` (28dp) for high-density vendor pins
///
/// We don't add a "tail" / Mapbox pin droplet shape on purpose: at the
/// zoom levels the fairgrounds uses (16.5–19), a droplet covers too much
/// ground beneath it. Circles register as "this exact point" much better.
class MapPin extends StatelessWidget {
  const MapPin({
    super.key,
    required this.color,
    required this.icon,
    this.compact = false,
    this.emphasised = false,
    this.label,
  });

  /// The accent color (category color, typically).
  final Color color;

  /// Centered icon glyph (Material Symbol).
  final IconData icon;

  /// Smaller variant for dense areas (vendors at high zoom).
  final bool compact;

  /// Adds a soft halo to draw the eye — used for signature vendors.
  final bool emphasised;

  /// Optional label drawn next to the pin (e.g. building short name).
  /// Wrapping is the caller's job — keep it short.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 28.0 : 36.0;
    final iconSize = compact ? 16.0 : 20.0;
    final onColor =
        color.computeLuminance() < 0.5 ? Colors.white : FairColors.ink;

    final disc = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            // Subtle top-left highlight makes the disc feel 3D / "candy".
            Color.alphaBlend(Colors.white.withValues(alpha: 0.18), color),
            color,
          ],
        ),
        border: Border.all(
          color: Colors.white,
          width: compact ? 2 : 2.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(icon, color: onColor, size: iconSize),
      ),
    );

    final core = emphasised
        ? DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 14,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: disc,
          )
        : disc;

    if (label == null) return core;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        core,
        const SizedBox(width: 4),
        Flexible(
          child: _PinLabel(text: label!),
        ),
      ],
    );
  }
}

/// A small white pill behind text — used when we want to attach a name
/// next to a pin and have it stay legible over photographic tiles.
class _PinLabel extends StatelessWidget {
  const _PinLabel({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
          width: 0.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
