import 'package:flutter/material.dart';

/// Compact icon + label pill used inside cards to communicate small facts:
/// "5 min walk", "$8", "On a stick", "New 2026". Auto-shrinks with the
/// system text scale so a long label still fits.
class InfoPill extends StatelessWidget {
  const InfoPill({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.semanticLabel,
    this.tonal = true,
  });

  final String label;
  final IconData? icon;

  /// Accent color — used for the icon, the border, and (if [tonal]) the
  /// pill background tint. Defaults to colorScheme.primary.
  final Color? color;

  /// Override the announced semantic label. Defaults to [label].
  final String? semanticLabel;

  /// If true, fills the pill with a 10%-alpha tint of [color]. If false the
  /// pill is transparent with only a border.
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = color ?? scheme.primary;
    final bg = tonal
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.10),
            scheme.surfaceContainerLowest,
          )
        : Colors.transparent;

    return Semantics(
      label: semanticLabel ?? label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 24),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
