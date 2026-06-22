import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/fair_colors.dart';

/// Compact rounded chip that shows a category color, a leading icon, and a
/// short label. Used for filter rows on directory/map screens and inline on
/// cards to communicate "this is food" / "this is a concert" etc.
///
/// Provide a [category] string from [FairColors.category] and the chip will
/// pick the right color, or override with [color] explicitly.
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    this.icon,
    this.category,
    this.color,
    this.dense = false,
  })  : selected = false,
        onTap = null,
        _selectable = false;

  /// Selectable variant — used in filter rows. Tapping toggles selection.
  const CategoryChip.selectable({
    super.key,
    required this.label,
    required this.selected,
    required VoidCallback this.onTap,
    this.icon,
    this.category,
    this.color,
    this.dense = false,
  }) : _selectable = true;

  final String label;
  final IconData? icon;

  /// Category key from [FairColors.category] (e.g. 'food', 'concert').
  final String? category;

  /// Explicit override color. Wins over [category].
  final Color? color;

  final bool dense;
  final bool selected;
  final VoidCallback? onTap;
  final bool _selectable;

  Color _resolveColor(BuildContext context) {
    if (color != null) return color!;
    if (category != null) {
      // Use the brightness-aware accent so dark mode picks the higher-contrast
      // variant instead of the muted light-mode hue on a near-black surface.
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final c = (isDark ? FairColors.categoryDark : FairColors.category)[category!];
      if (c != null) return c;
    }
    return Theme.of(context).colorScheme.primary;
  }

  IconData _resolveIcon() {
    if (icon != null) return icon!;
    switch (category) {
      case 'food':
        return Symbols.restaurant_rounded;
      case 'sweet':
        return Symbols.icecream_rounded;
      case 'drink':
        return Symbols.local_cafe_rounded;
      case 'livestock':
        return Symbols.pets_rounded;
      case 'agriculture':
        return Symbols.eco_rounded;
      case 'midway':
        return Symbols.celebration_rounded;
      case 'kidway':
        return Symbols.child_care_rounded;
      case 'concert':
        return Symbols.music_note_rounded;
      case 'exhibit':
        return Symbols.museum_rounded;
      case 'entertainment':
        return Symbols.theater_comedy_rounded;
      case 'shopping':
        return Symbols.shopping_bag_rounded;
      case 'info':
        return Symbols.info_rounded;
      case 'restroom':
        return Symbols.wc_rounded;
      case 'firstaid':
        return Symbols.medical_services_rounded;
      case 'atm':
        return Symbols.local_atm_rounded;
      case 'parking':
        return Symbols.local_parking_rounded;
      case 'gate':
        return Symbols.door_front_rounded;
      case 'transit':
        return Symbols.directions_bus_rounded;
      default:
        return Symbols.label_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = _resolveColor(context);
    final iconData = _resolveIcon();
    final isSelected = _selectable && selected;

    final bg = isSelected
        ? accent
        : Color.alphaBlend(
            accent.withValues(alpha: 0.10),
            scheme.surfaceContainerLow,
          );
    final fg = isSelected
        ? _contrastingTextOn(accent)
        : scheme.onSurface;
    final iconColor = isSelected ? fg : accent;

    final padding = dense
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 8);

    final iconSize = dense ? 14.0 : 16.0;
    final textStyle = (dense
            ? theme.textTheme.labelSmall
            : theme.textTheme.labelMedium)
        ?.copyWith(color: fg, fontWeight: FontWeight.w600);

    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      constraints: const BoxConstraints(minHeight: 32),
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isSelected ? accent : accent.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconData, size: iconSize, color: iconColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: textStyle,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );

    final semanticLabel = _selectable
        ? '$label, ${isSelected ? 'selected' : 'not selected'}'
        : label;

    if (!_selectable) {
      return Semantics(label: semanticLabel, child: chip);
    }

    // Selectable: ensure 48dp tap target via Material + padded InkWell.
    return Semantics(
      button: true,
      selected: isSelected,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: chip,
            ),
          ),
        ),
      ),
    );
  }

  // Choose ink or white text for AAA contrast on the given color.
  static Color _contrastingTextOn(Color c) {
    // Standard relative-luminance check. Below ~0.5 → use white; above → ink.
    final lum = c.computeLuminance();
    return lum < 0.5 ? Colors.white : FairColors.ink;
  }
}
